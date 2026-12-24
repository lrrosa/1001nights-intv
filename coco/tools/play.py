#!/usr/bin/env python3
"""
Play the levels in XRoar, from the start to the exit door.

    python coco/tools/play.py [LEVEL...] [-v]

LEVEL: a number or a level's file (default: all 12, and tests/levels/full.txt).

The route comes from tools/check.py's rules (World.moves: walk, jump, running
jump, climb, drop...), plates and gates included; the keys are pressed as a
player would, and after each move the prince must be where the move leads.
Guards on the way are fought until they are dead.  Liberties: his hit points
are filled up again and again, he has the sword from the start, and before a
move he is put at the right spot of the tile he stands on, which a player
does with careful steps.
"""
import heapq, os, sys
from concurrent.futures import ProcessPoolExecutor

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import render          # noqa: E402
import xrtest          # noqa: E402
import check           # noqa: E402  (../tools)
import levels as T     # noqa: E402

L, R, U, D, J, A = 1, 2, 4, 8, 16, 32
A_STAND, A_RUN, A_HANG, A_FIGHT, A_DEAD = 0, 2, 5, 8, 12
COST = {"walk": 1, "jump": 4, "runjump": 6, "srunjump": 6, "climb": 5, "drop": 5, "loose": 30,
        "jumpfall": 60, "runfall": 60, "srunfall": 60}


class Lost(Exception):
    pass


class Guard(Exception):
    """he drew his sword"""


class Player:
    def __init__(self, n, verbose=False):
        self.n, self.verbose = n, verbose
        self.lv, self.gm = xrtest.level_game(n)
        self.w = check.World(self.lv)
        self.at = {rn: g for g, rn in self.w.pos.items()}       # room -> its place
        self.gm.poke("hassword", 1)
        self.fights, self.fighting = [], False
        self.log, self.ticks, self.rooms, self.moves = [], 0, set(), 0
        self.late, self.changes = [], []        # fields of late ticks, of room changes
        self.look()

    def say(self, *a):
        if self.verbose:
            print("   ", *a, flush=True)

    # ---- the game, tick by tick
    def look(self):
        m = self.gm.g.read(0, 0x60)
        self.frames = m[0]
        w = lambda a: int.from_bytes(m[a:a + 2], "big", signed=True)
        self.room, self.px, self.py, self.dir, self.act = m[4], w(6), w(8), m[0x0A], m[0x0E]
        row = m[0x0F]
        self.row = row - 256 if row > 127 else row
        self.state = m[0x5E]
        gx, gy = self.at[self.room]
        self.R, self.C = gy * 3 + self.row, gx * 10 + self.px // 16
        self.rooms.add(self.room)

    def tick(self, keys=0, n=1):
        for _ in range(n):
            before, room = self.frames, self.room
            self.gm.poke("dbg_in", keys)
            self.gm.go()
            self.ticks += 1
            if self.gm.regs()["pc"] != self.gm.sym["mainloop"]:
                raise Lost("the game left the level")
            self.look()
            n = (self.frames - before) & 255    # a tick is 3 fields
            if self.room != room:
                self.changes.append(n)
            elif n > 3:
                self.late.append(n)
            if self.act == A_DEAD or self.state == 1:
                raise Lost("dead at room %d row %d x %d" % (self.room, self.row, self.px))
            if self.act == A_FIGHT and not self.fighting:
                raise Guard

    def rest(self, limit=80, keys=0):
        """until he stands (or hangs)"""
        for _ in range(limit):
            if self.act in (A_STAND, A_HANG):
                return
            self.tick(keys)
        raise Lost("action %d never ends, room %d row %d x %d" % (self.act, self.room, self.row, self.px))

    def put(self, ofs, d):
        """stand at pixel ofs of this tile, facing d"""
        x = self.px // 16 * 16 + ofs
        self.gm.poke("px", x >> 8, x)
        self.gm.poke("pdir", 0 if d > 0 else 1)
        self.look()

    def tile(self, Rw, C):
        """a tile as it is now (type, modifier)"""
        g = self.w.pos.get((C // 10, Rw // 3)) if C >= 0 and Rw >= 0 else None
        if g is None:
            return None, 0
        t = self.gm.byte("ROOM_TILES+%d" % ((g - 1) * 30 + Rw % 3 * 10 + C % 10))
        return t & 15, t >> 4

    # ---- the plan
    def refresh(self):
        """the level as it is now"""
        t = self.gm.g.read(self.gm.sym["ROOM_TILES"], 30 * len(self.lv["rooms"]))
        self.w.tiles = [list(t[i:i + 30]) for i in range(0, len(t), 30)]
        g = self.gm.g.read(self.gm.sym["gatest"], 16)
        return frozenset(i for i in self.w.gate_open if g[i] & 0x1F == 0)

    def plan(self):
        """[(how, from, to), ...] to the exit"""
        # in a hurry through a gate, running beats jumping unless time is short
        for jump in (6, 0):
            path = self.search(jump)
            if path is not None:
                return path
        raise Lost("no way to the exit from room %d row %d column %d" % (self.room, self.row, self.C % 10))

    def search(self, jump):
        w = self.w
        S0 = self.refresh()
        perm = lambda g: g >= 8 or g in w.exit_ids
        exits = {p: g for p, g in w.gates.items() if g in w.exit_ids}
        base = lambda how: how.rstrip("0123456789")

        def set_open(S):
            for g in w.gate_open:
                w.gate_open[g] = g in S

        def event(p):
            t = w.raw(*p)
            return (t & 15, t >> 4) if t != check.VOID and t & 15 in (T.T_PLATE, T.T_DROP) else None

        def enter(q, S):
            e = event(q)
            if e is None:
                return S
            if e[0] == T.T_PLATE and perm(e[1]):
                return S | {e[1]}
            return S if e[0] == T.T_DROP and perm(e[1]) else S - {e[1]}

        def moves(p):
            for R2, C2, dmg, how in list(w.moves(*p)):
                if dmg < 9:
                    yield (R2, C2), how

        def edges(p, S):
            set_open(S)
            out = [((q, enter(q, S)), COST[base(how)], [(how, p, q)]) for q, how in moves(p)]
            e = event(p)
            if e and e[0] == T.T_PLATE and not perm(e[1]):
                set_open(S | {e[1]})
                gpos = [q for q, i in w.gates.items() if i == e[1]]
                dist, prev, hq = {p: 0}, {}, [(0, p)]
                while hq:
                    da, a = heapq.heappop(hq)
                    if da > dist[a] or (a != p and event(a)):
                        continue
                    for q, how in moves(a):
                        t = da + check.move_cost(how) + (jump if how != "walk" else 0)
                        if t <= check.TIMED - check.MARGIN and t < dist.get(q, 1 << 30):
                            dist[q], prev[q] = t, (how, a)
                            heapq.heappush(hq, (t, q))
                for q in prev:
                    if q in gpos or q == p:
                        continue
                    path, a = [], q
                    while a != p:
                        how, b = prev[a]
                        path.append((how, b, a))
                        a = b
                    # (no need to hurry if it does not go through a gate, or fly over it)
                    if any((b[0], c) in gpos for _, a, b in path if a[0] == b[0]
                           for c in range(min(a[1], b[1]), max(a[1], b[1]) + 1)):
                        out.append(((q, enter(q, S - {e[1]})), 5 + sum(COST[base(m[0])] for m in path), path[::-1]))
            return out
        st = ((self.R, self.C), S0)
        dist, prev, hq, k = {st: 0}, {}, [(0, 0, st)], 0
        while hq:
            da, _, s = heapq.heappop(hq)
            if da > dist[s]:
                continue
            if exits.get(s[0]) in s[1] and s[0] in exits:
                out = []
                while s != st:
                    path, b = prev[s]
                    out = path + out
                    s = b
                return out
            for nx, c, path in edges(*s):
                if da + c < dist.get(nx, 1 << 30):
                    dist[nx], prev[nx] = da + c, (path, s)
                    k += 1
                    heapq.heappush(hq, (da + c, k, nx))
        return None

    # ---- the moves
    def key(self, d):
        return R if d > 0 else L

    def run_to(self, C, keys=0):
        """run to the middle of column C (this row)"""
        d = 1 if C > self.C else -1
        self.put(self.px % 16, d)
        row = self.R
        for _ in range(200):
            gx = self.at[self.room][0]
            left = ((C * 16 + 8) - (gx * 160 + self.px)) * d
            if left <= 9:
                break
            self.tick(self.key(d) | keys)
            if self.R != row:
                raise Lost("fell at room %d row %d x %d" % (self.room, self.row, self.px))
        self.rest()

    def step_to(self, C):
        """careful steps to column C"""
        d = 1 if C > self.C else -1
        self.put(self.px % 16, d)
        for _ in range(12):
            if (self.C - C) * d >= 0:
                return
            self.tick(self.key(d) | A)
            self.tick()
            self.rest()

    def blade_open(self, Rw, C):
        """wait until the blade there has just opened again"""
        i = Rw % 3 * 10 + C % 10
        last = 0
        for _ in range(100):
            a = self.gm.byte("tanim+%d" % i)
            if last == 2 and a != 2:
                return
            last = a
            self.tick()
        raise Lost("the blade at row %d column %d never moves" % (Rw % 3, C % 10))

    def walk(self, C):
        """along the row to column C"""
        d = 1 if C > self.C else -1
        while self.C != C:
            ahead = [self.tile(self.R, self.C + d * k)[0] for k in range(1, abs(C - self.C) + 1)]
            here = self.tile(self.R, self.C)[0]
            if ahead[0] == T.T_SPIKES or here == T.T_SPIKES:
                self.step_to(self.C + d)
                continue
            n = 0
            while n < len(ahead) and ahead[n] not in (T.T_SPIKES, T.T_SLICER):
                n += 1
            if n:                       # plain floor (loose ones too: on we run)
                self.run_to(self.C + d * n)
            elif len(ahead) == 1:       # to stop under a blade: not a place to stay
                raise Lost("a stop under the blade")
            else:
                self.put(12 if d > 0 else 3, d)
                # (another room: the blade there is seen from its edge only)
                if (self.C + d) // 10 == self.C // 10:
                    self.blade_open(self.R, self.C + d)
                self.run_to(self.C + 2 * d)

    def move(self, how, p, q):
        base, d = how.rstrip("0123456789"), 1 if q[1] > p[1] else -1
        Rw, C = p
        if base == "jump" or base == "jumpfall":
            self.put(8, d)
            self.tick(self.key(d) | J)
            self.tick()
            self.rest()
        elif base in ("runjump", "srunjump", "runfall", "srunfall"):
            self.put(1 if d > 0 else 14, d)
            self.tick(self.key(d))
            self.tick(self.key(d) | J)
            for _ in range(40):         # in the air, until he runs on or fell
                self.tick(self.key(d))
                if self.act in (A_STAND, A_RUN):
                    break
            if self.act == A_RUN and (self.R, self.C) == q:
                self.put(3 if d > 0 else 12, d)         # stops within the tile
            self.rest()
        elif base == "climb":
            for k in range(4):
                self.put(10 if d > 0 else 5, d)
                self.tick(U)
                self.tick()
                self.rest()
                if self.act == A_HANG:
                    break
                self.tick(0, 40)        # a loose floor overhead comes down first
            else:
                raise Lost("no ledge to grab")
            self.tick(U)
            self.tick()
            self.rest()
        elif base == "drop":
            self.put(8, -d)             # his back to the edge
            self.tick(D)
            self.tick()
            self.rest()
            if self.act != A_HANG:
                raise Lost("he does not climb down")
            self.tick(D)
            self.tick()
            self.rest()
        elif base == "loose":
            for _ in range(60):
                self.tick()
                if self.R != Rw:
                    break
            self.rest()
        else:
            raise Lost("move %s?" % how)

    def fight(self):
        """thrust at the guard until he is dead"""
        self.fighting = True
        t0, hits, hp = self.ticks, 0, None
        while True:
            m = self.gm.read("gch", 17)
            if hp is not None and m[13] < hp:
                hits += 1
            hp = m[13]
            if not m[16] or m[8] == A_DEAD:
                break
            if self.ticks - t0 > 2000:
                raise Lost("a fight without end in room %d" % self.room)
            self.gm.poke("php", 3)
            d = int.from_bytes(m[:2], "big", signed=True) - self.px
            if self.act != A_FIGHT:
                self.tick()
            elif abs(d) > 26:
                self.tick(self.key(d))
            else:
                self.tick(A)
                self.tick()
        for _ in range(60):
            if self.act == A_STAND:
                break
            self.tick()
        self.fighting = False
        if not self.gm.byte("gdead+%d" % self.room):
            raise Lost("the guard of room %d is not dead" % self.room)
        self.fights.append("room %d: %d hits, %d ticks" % (self.room, hits, self.ticks - t0))
        self.say("fight,", self.fights[-1])

    def leave(self):
        """through the exit door"""
        for _ in range(60):
            if self.gm.byte("gatest+%d" % self.tile(self.R, self.C)[1]) & 0x1F == 0:
                break
            self.tick()
        self.put(8, 1)
        self.tick(U)
        for _ in range(40):
            self.tick()
            if self.state == 2:
                return
        raise Lost("the door does not let him out")

    def play(self):
        tries = 0
        exits = {p for p, g in self.w.gates.items() if g in self.w.exit_ids}
        while True:
            try:
                self.rest()
                path = self.plan()
                i = 0
                while i < len(path):
                    how, p, q = path[i]
                    if (self.R, self.C) != p:
                        raise Lost("at %s, not at %s" % ((self.R, self.C), p))
                    self.gm.poke("php", 3)
                    self.moves += 1
                    if how == "walk":           # as far as it goes on
                        d = q[1] - p[1]
                        while i + 1 < len(path) and path[i + 1][0] == "walk" \
                                and path[i + 1][2][1] - path[i + 1][1][1] == d:
                            i += 1
                        q = path[i][2]
                        self.say("walk", p, q, "tick", self.ticks)
                        self.walk(q[1])
                    else:
                        self.say(how, p, q, "tick", self.ticks)
                        self.move(how, p, q)
                    i += 1
                    if (self.R, self.C) != q:
                        raise Lost("%s from %s: at %s, not at %s" % (how, p, (self.R, self.C), q))
                if (self.R, self.C) in exits:
                    self.leave()
                    return
            except Guard:
                self.fight()
            except Lost as e:
                tries += 1
                self.log.append(str(e))
                self.say("lost:", e)
                if tries > 12 or "dead" in str(e) or "left" in str(e):
                    raise


def play(arg):
    n, verbose = arg
    p = None
    try:
        p = Player(n, verbose)
        p.play()
        ok, what = True, ""
    except (Lost, xrtest.Failed, OSError) as e:
        ok, what = False, ": %s" % e
    finally:
        if p:
            p.gm.close()
    s = "level %2s  %s" % (os.path.basename(str(n)), "done" if ok else "FAILED" + what)
    if p:
        s += "  (%d moves, %d of %d rooms, %d guards%s; %d ticks, %d late%s, a new room in %.1f fields)" % (
            p.moves, len(p.rooms), len(p.lv["rooms"]), len(p.fights),
            ", tried again: " + "; ".join(p.log) if p.log else "", p.ticks, len(p.late),
            " (up to %d fields)" % max(p.late) if p.late else "",
            sum(p.changes) / max(1, len(p.changes)))
    return ok, s


def main():
    ls = xrtest.levels_asked([a for a in sys.argv[1:] if a != "-v"])
    verbose = "-v" in sys.argv
    if len(ls) == 1:
        res = [play((ls[0], verbose))]
    else:
        with ProcessPoolExecutor(xrtest.JOBS) as ex:
            res = list(ex.map(play, [(n, verbose) for n in ls]))
    for _, s in res:
        print(s)
    print("%d of %d levels played to the exit" % (sum(ok for ok, _ in res), len(res)))
    raise SystemExit(0 if all(ok for ok, _ in res) else 1)


if __name__ == "__main__":
    main()
