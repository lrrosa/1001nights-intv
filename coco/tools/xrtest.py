#!/usr/bin/env python3
"""
Run the CoCo build in XRoar and drive it through XRoar's GDB target.

    python coco/tools/xrtest.py SCRIPT... [--machine=cocous] [--show]
                                [--prefix=P] [--tape=FILE.wav]

Several scripts run at the same time, each in an XRoar of its own.  A script
fails when one of its `expect` lines does not hold.

SCRIPT lines (one command each, '#' starts a comment):
    level N         (first line) start at level N at once; `level 0`: from
                    the title.  Without it: level 1
    wait N          run N ticks (20 per second; screens tick too)
    until SYM V [N] run until the byte at SYM is V, N ticks at most (200)
    in KEYS         hold keys until changed: any of L R U D J A P, or '-' for
                    none (C: the C key, on the screens)
    poke SYM V...   write bytes V at symbol SYM (+n allowed: rect0+2)
    poke16 SYM V    write word V (a number or a symbol) at SYM
    peek SYM [N]    print N bytes (default 1) at SYM
    expect SYM V... the bytes at SYM must be V (hex; .. any)
    expect16 SYM V  the word at SYM must be V (a number or a symbol)
    screen          the game must be in a screen (title, story, level name)
    playing         the game must be in a level
    shot            save the visible screen as coco/build/SCRIPT_NN.png

Screens are rendered from video RAM with a plain 2-bit artifact model
(00 black, 11 white, 01 blue, 10 orange).  --show runs XRoar with its
window (to see the real artifact colours); the default is headless and
as fast as possible.  --tape records the cassette output, which is the
sound DAC, while the script has the motor on (poke PIA1CA 0x3C; 0x34 off).
"""
import os, random, re, socket, subprocess, sys, time

HERE = os.path.dirname(os.path.abspath(__file__))
COCO = os.path.dirname(HERE)
ROOT = os.path.dirname(COCO)
BUILD = os.path.join(COCO, "build")

KEYS = {"L": 1, "R": 2, "U": 4, "D": 8, "J": 16, "A": 32, "P": 64, "C": 128}
PAL = {0: (0, 0, 0), 1: (40, 110, 255), 2: (255, 120, 20), 3: (255, 255, 255)}
JOBS = max(1, min(12, (os.cpu_count() or 2) // 2))     # XRoars at the same time
MAX_WRITE = 240                 # XRoar refuses larger packets
REGS = [("cc", 1), ("a", 1), ("b", 1), ("dp", 1), ("x", 2), ("y", 2), ("u", 2), ("s", 2), ("pc", 2)]


class Failed(Exception):
    pass


def find_xroar():
    env = os.environ.get("XROAR")
    if env:
        return env
    cand = os.path.join(ROOT, "..", "..", "..", "Tandy", "TRS Color",
                        "xroar-1.13.1-w64", "xroar.exe")
    if os.path.exists(cand):
        return os.path.normpath(cand)
    return "xroar"


def command(xroar, machine="cocous"):
    """how to start XRoar.  Run it in its own folder: it takes the ROMs from
    `roms` there (a path with a drive letter breaks -rompath)"""
    cmd = [xroar, "-machine", machine, "-ram", "64"]
    if os.path.isdir(os.path.join(os.path.dirname(xroar), "roms")):
        cmd += ["-rompath", "roms"]
    return cmd


def symbols(build=BUILD):
    sym = {}
    for ln in open(os.path.join(build, "nights.sym")):
        p = ln.split()
        if len(p) == 3 and p[1] == "equ":
            sym[p[0]] = int(p[2])
    return sym


def free_port():
    """a TCP port nobody uses.  A random one: Windows gives the same `any
    port` to processes that ask at the same time"""
    while True:
        p = random.SystemRandom().randrange(20000, 48000)
        with socket.socket() as s:
            try:
                s.bind(("127.0.0.1", p))
                return p
            except OSError:
                pass


class Gdb:
    def __init__(self, port, tries=100):
        for _ in range(tries):
            try:
                self.s = socket.create_connection(("127.0.0.1", port), timeout=10)
                break
            except OSError:
                time.sleep(0.1)
        else:
            raise Failed("could not connect to XRoar's GDB target")
        self.s.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)
        self.buf = b""

    def _byte(self):
        while not self.buf:
            d = self.s.recv(4096)
            if not d:
                raise Failed("XRoar closed the connection")
            self.buf += d
        c, self.buf = self.buf[:1], self.buf[1:]
        return c

    def packet(self):
        while self._byte() != b"$":
            pass
        data = b""
        while True:
            c = self._byte()
            if c == b"#":
                break
            data += c
        self._byte(); self._byte()
        self.s.sendall(b"+")
        return data.decode()

    def send(self, data, reply=True):
        pkt = "$%s#%02x" % (data, sum(data.encode()) & 255)
        self.s.sendall(pkt.encode())
        for _ in range(5):
            c = self._byte()
            if c == b"+":
                break
            if c == b"-":
                self.s.sendall(pkt.encode())
        else:
            raise Failed("XRoar refuses a packet of %d bytes" % len(pkt))
        return self.packet() if reply else None

    def read(self, addr, n):
        out = b""
        while n:
            k = min(n, 512)
            r = self.send("m%x,%x" % (addr, k))
            if r.startswith("E"):
                raise Failed("read %04X failed: %s" % (addr, r))
            out += bytes.fromhex(r)
            addr += k; n -= k
        return out

    def write(self, addr, data):
        data = bytes(data)
        for i in range(0, len(data), MAX_WRITE):
            part = data[i:i + MAX_WRITE]
            r = self.send("M%x,%x:%s" % (addr + i, len(part), part.hex()))
            if r != "OK":
                raise Failed("write %04X failed: %s" % (addr + i, r))

    def cont(self):
        self.send("c", reply=False)


class Game:
    """the build running in an XRoar of its own, stopped at a breakpoint"""

    def __init__(self, level=1, machine="cocous", show=False, tape=None, build=BUILD, xroar=None):
        self.build, self.xroar = build, xroar or find_xroar()
        self.sym = symbols(build)
        for k in range(3):
            try:
                self.start(level, machine, show, tape)
                return
            except (Failed, OSError):       # (another program took the port)
                if k == 2:
                    raise

    def start(self, level, machine, show, tape):
        port = free_port()
        cmd = command(self.xroar, machine) + [
            "-gdb", "-gdb-port", str(port), "-run", os.path.abspath(os.path.join(self.build, "nights.bin"))]
        if tape:
            if os.path.exists(tape):
                os.remove(tape)
            cmd[1:1] = ["-tape-write", tape, "-tape-ao-rate", "22050"]
        if not show:
            # headless; normal speed while BASIC boots (time to connect), then
            # as fast as possible once the program starts
            cmd[1:1] = ["-ui", "null", "-ao", "null",
                        "-trap", "pc=%d" % self.sym["start"], "-trap-no-ratelimit"]
        self.proc = subprocess.Popen(cmd, stdin=subprocess.DEVNULL,
                                     stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                                     cwd=os.path.dirname(self.xroar) or None)
        try:
            self.g = Gdb(port)
            self.g.s.settimeout(60)
            self.g.send("?")
            # XRoar's target does not stop on ^C while running: the runner
            # steps the game with breakpoints, one stop per tick
            self.brk("title_screen")
            self.go()
            self.poke("dbg_level", level)
            self.unbrk("title_screen")
            self.brk("mainloop")
            self.brk("scr_hook")
            self.go()
        except BaseException:
            self.close()
            raise

    def close(self):
        if self.proc.poll() is None:
            self.proc.kill()
            self.proc.wait()

    def addr(self, name):
        m = re.match(r"^([A-Za-z_][A-Za-z_0-9]*)(?:\+(\d+))?$", name)
        if not m or m.group(1) not in self.sym:
            raise Failed("unknown symbol %r" % name)
        return self.sym[m.group(1)] + int(m.group(2) or 0)

    def brk(self, name):
        if self.g.send("Z0,%x,1" % self.addr(name)) != "OK":
            raise Failed("XRoar refused the breakpoint")

    def unbrk(self, name):
        self.g.send("z0,%x,1" % self.addr(name))

    def go(self):
        """on to the next breakpoint"""
        self.g.cont()
        self.g.packet()

    def wait(self, n):
        for _ in range(n):
            self.go()

    def read(self, name, n=1):
        return self.g.read(self.addr(name), n)

    def byte(self, name):
        return self.read(name)[0]

    def poke(self, name, *v):
        self.g.write(self.addr(name), bytes(x & 255 for x in v))

    def regs(self):
        r = bytes.fromhex(self.g.send("g"))
        out, i = {}, 0
        for n, k in REGS:
            out[n] = int.from_bytes(r[i:i + k], "big")
            i += k
        return out

    def set_reg(self, name, v):
        i = [n for n, _ in REGS].index(name)
        k = REGS[i][1]
        r = self.g.send("P%x=%0*x" % (i, 2 * k, v))
        if r != "OK":
            raise Failed("set %s failed: %s" % (name, r))

    def call(self, name, **regs):
        """run the routine `name` with these registers, from a stop at
        `mainloop`, and stop there again"""
        s = self.regs()["s"]
        self.g.write(s - 2, self.sym["mainloop"].to_bytes(2, "big"))
        self.set_reg("s", s - 2)
        for n, v in regs.items():
            self.set_reg(n, v)
        self.set_reg("pc", self.addr(name))
        self.go()
        r = self.regs()
        if r["pc"] != self.sym["mainloop"] or r["s"] != s:
            raise Failed("%s did not return" % name)
        return r

    def visible(self):
        """the 6K screen on show"""
        back = self.read("back", 2)
        return self.g.read(0x1C00 if back == b"\x04\x00" else 0x0400, 6144)


def render(vram, path):
    from PIL import Image
    img = Image.new("RGB", (256, 192))
    px = img.load()
    for y in range(192):
        for xb in range(32):
            b = vram[y * 32 + xb]
            for k in range(4):
                c = PAL[(b >> (6 - 2 * k)) & 3]
                px[xb * 8 + k * 2, y] = c
                px[xb * 8 + k * 2 + 1, y] = c
    img.resize((512, 384), Image.NEAREST).save(path)


def level_game(what):
    """a level (as render.load gives it) and a Game that begins in it: one of
    the game's, by its number, or the one in a file, built by the editor"""
    import render
    if isinstance(what, int):
        return render.load(what), Game(what)
    sys.path.append(os.path.join(os.path.dirname(COCO), "editor"))
    import core
    with open(what, encoding="utf-8") as f:
        text = f.read()
    # (a folder for each tool, so that two of them can run at the same time)
    name = "-".join(core.slug(os.path.splitext(os.path.basename(f))[0]) for f in (sys.argv[0], what))
    r = core.build([dict(text=text)], name, test=True, machine=core.COCO)
    if not r["ok"]:
        raise Failed("\n".join(r["errors"]))
    return render.more_bricks(core.LV.convert(what, 1, text), 1), Game(1, build=r["dir"])


def levels_asked(args):
    """what level_game takes, from a command line: numbers and files (none:
    the game's levels, and the one with as much as a level can have)"""
    import render
    return [int(a) if a.isdigit() else a for a in args] or \
        [*range(1, render.NUM_LEVELS + 1), os.path.join(COCO, "tests", "levels", "full.txt")]


def run_script(script, prefix=None, machine="cocous", show=False, tape=None, out=print):
    """run a script; True if every `expect` held"""
    prefix = prefix or os.path.splitext(os.path.basename(script))[0]
    lines = []
    for no, ln in enumerate(open(script, encoding="utf-8"), 1):
        p = ln.split("#")[0].split()
        if p:
            lines.append((no, p))
    level = 1
    if lines and lines[0][1][0] == "level":
        level = int(lines[0][1][1])
        lines = lines[1:]
    bad = checks = shots = 0
    gm = Game(level, machine, show, tape)
    g = gm.g
    try:
        def value(v):
            return gm.addr(v) if re.match(r"[A-Za-z_]", v) else int(v, 0)

        def fail(what):
            nonlocal bad
            bad += 1
            out("%s:%d: %s" % (os.path.basename(script), no, what))

        for no, p in lines:
            if p[0] == "wait":
                gm.wait(int(p[1]))
            elif p[0] == "until":
                n = int(p[3]) if len(p) > 3 else 200
                checks += 1
                while gm.byte(p[1]) != int(p[2], 0) and n:
                    gm.go()
                    n -= 1
                if gm.byte(p[1]) != int(p[2], 0):
                    fail("%s is %02x, never %s" % (p[1], gm.byte(p[1]), p[2]))
            elif p[0] == "in":
                v = 0
                for ch in p[1] if len(p) > 1 else "-":
                    v |= KEYS.get(ch, 0)
                gm.poke("dbg_in", v)
            elif p[0] == "poke":
                gm.poke(p[1], *[int(v, 0) for v in p[2:]])
            elif p[0] == "poke16":      # big-endian word
                g.write(gm.addr(p[1]), (value(p[2]) & 0xFFFF).to_bytes(2, "big"))
            elif p[0] == "peek":
                n = int(p[2]) if len(p) > 2 else 1
                out("%s: %s %s" % (prefix, p[1], gm.read(p[1], n).hex(" ")))
            elif p[0] == "expect":
                got = gm.read(p[1], len(p) - 2).hex(" ").split()
                checks += 1
                if any(w != ".." and int(w, 16) != int(v, 16) for w, v in zip(p[2:], got)):
                    fail("%s is %s, not %s" % (p[1], " ".join(got), " ".join(p[2:])))
            elif p[0] == "expect16":
                got = int.from_bytes(gm.read(p[1], 2), "big")
                checks += 1
                if got != value(p[2]) & 0xFFFF:
                    fail("%s is %04x, not %s" % (p[1], got, p[2]))
            elif p[0] in ("screen", "playing"):
                checks += 1
                at = {gm.sym["scr_hook"]: "screen", gm.sym["mainloop"]: "playing"}[gm.regs()["pc"]]
                if at != p[0]:
                    fail("it is %s, not %s" % (at, p[0]))
            elif p[0] == "shot":
                path = os.path.join(BUILD, "%s_%02d.png" % (prefix, shots))
                render(gm.visible(), path)
                out("shot %s" % path)
                shots += 1
            else:
                raise Failed("%s:%d: bad command %s" % (os.path.basename(script), no, p[0]))
        if show:
            for b in ("mainloop", "scr_hook"):
                gm.unbrk(b)
            g.cont()
            out("XRoar keeps running; close its window when done")
            gm.proc.wait()
    except Failed as e:
        bad += 1
        out("%s: %s" % (prefix, e))
    finally:
        gm.close()
    out("%-10s %s" % (prefix, "FAILED: %d" % bad if bad else "ok (%d checks)" % checks))
    return not bad


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    opts = dict((a[2:].split("=", 1) + [""])[:2] for a in sys.argv[1:] if a.startswith("--"))
    if not args or not set(opts) <= {"machine", "show", "prefix", "tape", "jobs"}:
        raise SystemExit(__doc__)
    kw = {"machine": opts.get("machine", "cocous"), "show": "show" in opts,
          "prefix": opts.get("prefix"),
          "tape": os.path.abspath(opts["tape"]) if "tape" in opts else None}
    if len(args) == 1:
        raise SystemExit(0 if run_script(args[0], **kw) else 1)
    from concurrent.futures import ThreadPoolExecutor
    kw["prefix"] = None

    def one(a):
        said = []
        try:
            ok = run_script(a, out=said.append, **kw)
        except Exception as e:          # noqa: BLE001 -- one test, not the run
            ok = False
            said.append("%s: %s" % (a, e))
        print("\n".join(said), flush=True)
        return ok

    with ThreadPoolExecutor(int(opts.get("jobs") or JOBS)) as ex:
        res = list(ex.map(one, args))
    print("%d of %d tests ok" % (sum(res), len(res)))
    raise SystemExit(0 if all(res) else 1)


if __name__ == "__main__":
    main()
