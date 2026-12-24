#!/usr/bin/env python3
"""
1001 Nights Adventure - level converter.

Each level lives in levels/levelNN.txt:

    name: THE DUNGEON
    theme: dungeon            (dungeon | palace | tower)
    guard: 1                  (guard skill 0..7)
    sword: auto               (yes | no | auto: the prince starts with his
                               sword unless the level has one to find)
    sorcerer: no              (yes: the strong guard is the sorcerer)
    seed: 7                   (optional: pattern of the brick patches;
                               default = the level's number)
    map:
    <room rows>

The map is a grid of rooms.  A room is 10 tiles x 3 rows, every tile
written as two characters (type + modifier), so a room row is 20 chars.
Rooms on the same map row are separated by one space; map rows are
separated by a blank line.  A room made only of '-' is "no room".

Type characters
    .  empty          _  floor          #  wall          |  pillar
    ~  loose floor    ^  spikes         r  debris        k  bones
    s  sword
    G  gate (closed)  g  gate (open)    P  raise plate   D  drop plate
    E  exit door      C  slicer
    h  heal potion    L  life potion    x  poison        f  feather potion
Modifier characters
    .  none   t torch   b wall patch (dungeon)   w window (palace, tower)
       (on bones only a torch: they would cover a patch or window)
    @  player start, facing right       a  player start, facing left
    >  guard facing right   <  guard facing left
    }  strong guard right   {  strong guard left
    for G g P D E: hex digit = gate id (ids 8-F stay open once raised).
    For C: hex digit = phase.
"""
import os, sys, glob

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

T_EMPTY, T_FLOOR, T_WALL, T_PILLAR, T_LOOSE, T_SPIKES, T_GATE, T_PLATE, \
    T_DROP, T_POTION, T_SWORD, T_SLICER, T_EXIT, T_DEBRIS, T_BONES = range(15)

TYPE = {'.': T_EMPTY, '_': T_FLOOR, '#': T_WALL, '|': T_PILLAR, '~': T_LOOSE,
        '^': T_SPIKES, 'G': T_GATE, 'g': T_GATE, 'P': T_PLATE, 'D': T_DROP,
        'h': T_POTION, 'L': T_POTION, 'x': T_POTION, 'f': T_POTION,
        's': T_SWORD, 'C': T_SLICER, 'E': T_EXIT, 'r': T_DEBRIS, 'k': T_BONES}
POTION = {'h': 0, 'L': 1, 'x': 2, 'f': 3}
DECO = {'.': 0, 't': 1, 'b': 2, 'w': 3}
THEMES = {'dungeon': 0, 'palace': 1, 'tower': 2}
IDTYPES = set('GgPDEC')


class LevelError(Exception):
    pass


def parse_level(path, text=None):
    """(header, grid) of a level file -- or of its text, when given"""
    if text is None:
        text = open(path).read()
    hdr = {}
    lines = text.split("\n")
    i = 0
    while i < len(lines):
        ln = lines[i].rstrip()
        i += 1
        if ln.strip() == "map:":
            break
        if ":" in ln:
            k, v = ln.split(":", 1)
            hdr[k.strip()] = v.strip()
    body = [l.rstrip("\n") for l in lines[i:]]
    if hdr.get("format") == "world":
        return hdr, parse_world(path, body)
    # group into map rows
    groups, cur = [], []
    for l in body:
        if l.strip() == "":
            if cur:
                groups.append(cur); cur = []
        else:
            cur.append(l)
    if cur:
        groups.append(cur)
    grid = []
    for gi, g in enumerate(groups):
        if len(g) != 3:
            raise LevelError("%s: map row %d has %d lines (need 3)" % (path, gi, len(g)))
        segs = []
        for l in g:
            l = l.rstrip()
            parts = []
            if " | " in l or hdr.get("format") == "spaced":
                # spaced format: pairs separated by single spaces, rooms by " | "
                for seg in l.split(" | "):
                    seg = seg.strip()
                    if seg in ("", "--", "-"):
                        parts.append("-" * 20)
                        continue
                    toks = seg.split()
                    if len(toks) != 10 or any(len(t) != 2 for t in toks):
                        raise LevelError("%s: map row %d: room segment needs 10 pairs: %r" % (path, gi, seg))
                    parts.append("".join(toks))
            else:
                p = 0
                while p < len(l):
                    seg = l[p:p + 20]
                    if len(seg) < 20:
                        seg = seg + "-" * (20 - len(seg))
                    parts.append(seg)
                    p += 21
            segs.append(parts)
        n = max(len(s) for s in segs)
        row = []
        for k in range(n):
            rr = [(segs[j][k] if k < len(segs[j]) else "-" * 20) for j in range(3)]
            if all(set(x) <= set("- ") for x in rr):
                row.append(None)
            else:
                row.append(rr)
        grid.append(row)
    return hdr, grid


def parse_world(path, body):
    """format: world -- the level is one big tile grid: every line holds
    two-character tiles separated by blanks ('|' tokens are ignored, so they
    can mark room borders), every 3 lines form one row of rooms, every 10
    tiles one room.  A room made only of '--' tiles does not exist.  Blank
    lines and lines starting with ';' are ignored."""
    rows = []
    for ln, l in enumerate(body):
        if not l.strip() or l.lstrip().startswith(";"):
            continue
        toks = [t for t in l.split() if t != "|"]
        for t in toks:
            if len(t) != 2:
                raise LevelError("%s: map line %d: bad tile %r" % (path, ln + 1, t))
        rows.append(toks)
    if not rows or len(rows) % 3:
        raise LevelError("%s: the world needs a multiple of 3 lines (has %d)" % (path, len(rows)))
    w = max(len(r) for r in rows)
    if w % 10 or any(len(r) != w for r in rows):
        raise LevelError("%s: every world line needs the same number of tiles, a multiple of 10 (%s)"
                         % (path, sorted(set(len(r) for r in rows))))
    grid = []
    for gy in range(len(rows) // 3):
        row = []
        for gx in range(w // 10):
            rr = ["".join(rows[gy * 3 + j][gx * 10:gx * 10 + 10]) for j in range(3)]
            if all(set(x) <= set("-") for x in rr):
                row.append(None)
            else:
                row.append(rr)
        grid.append(row)
    return grid


def yesno(path, hdr, key, default):
    v = hdr.get(key, "auto").lower()
    if v == "auto":
        return default
    if v in ("yes", "no"):
        return v == "yes"
    raise LevelError("%s: '%s:' must be yes, no or auto (got %r)" % (path, key, v))


def convert(path, num, text=None):
    """level file (or its text) -> dict of everything the ROM needs.
    num is the level's number in the game (1-based)."""
    hdr, grid = parse_level(path, text)
    name = hdr.get("name", "LEVEL %d" % num).upper()
    if hdr.get("theme", "dungeon") not in THEMES:
        raise LevelError("%s: unknown theme %r (dungeon, palace or tower)" % (path, hdr.get("theme")))
    theme = THEMES[hdr.get("theme", "dungeon")]
    try:
        guard = int(hdr.get("guard", "0"))
        seed = int(hdr.get("seed", str(num)))
    except ValueError:
        raise LevelError("%s: 'guard:' and 'seed:' must be numbers" % path)
    if not 0 <= guard <= 7:
        raise LevelError("%s: guard skill must be 0..7 (got %d)" % (path, guard))
    if len(name) > 20 or any(not 32 <= ord(ch) < 96 for ch in name):
        raise LevelError("%s: the name must be at most 20 letters, digits or "
                         "punctuation (got %r)" % (path, name))
    # number the rooms
    rooms = []          # list of (gx, gy, rows)
    pos = {}
    for gy, row in enumerate(grid):
        for gx, rm in enumerate(row):
            if rm is not None:
                rooms.append((gx, gy, rm))
                pos[(gx, gy)] = len(rooms)
    if len(rooms) > 31:
        raise LevelError("%s: too many rooms (%d)" % (path, len(rooms)))
    tiles = []          # per room: 30 ints
    guards = []
    start = None
    gates = {}
    plates = []
    for ri, (gx, gy, rm) in enumerate(rooms):
        rn = ri + 1
        tl = []
        gd = 0
        for r in range(3):
            line = rm[r]
            for c in range(10):
                t, m = line[c * 2], line[c * 2 + 1]
                if t == '-':
                    t = '.'
                if t not in TYPE:
                    raise LevelError("%s room %d (%d,%d) r%d c%d: bad tile '%s%s'" % (path, rn, gx, gy, r, c, t, m))
                ty = TYPE[t]
                mod = 0
                idx = r * 10 + c
                if t in IDTYPES:
                    try:
                        mod = int(m, 16)
                    except ValueError:
                        raise LevelError("%s room %d r%d c%d: '%s' needs a hex id, got '%s'" % (path, rn, r, c, t, m))
                    if t in 'Gg' or t == 'E':
                        if mod in gates:
                            raise LevelError("%s: gate id %X used twice" % (path, mod))
                        gates[mod] = (rn, idx, 1 if t == 'g' else 0, t)
                    if t in 'PD':
                        plates.append((rn, idx, mod))
                elif t in POTION:
                    mod = POTION[t]
                    if m not in '.-':
                        raise LevelError("%s room %d r%d c%d: potion cannot carry '%s'" % (path, rn, r, c, m))
                else:
                    if m == t:
                        m = '.'
                    if m in DECO:
                        mod = DECO[m]
                        # patch and window share GRAM slots (per-theme cards)
                        if (m == 'b' and theme == 2) or (m == 'w' and theme != 2):
                            raise LevelError("%s room %d r%d c%d: '%s' is not available in this theme "
                                             "(b = dungeon/palace only, w = tower only)" % (path, rn, r, c, m))
                        if t == 'k' and m in 'bw':
                            raise LevelError("%s room %d r%d c%d: the bones would cover the '%s' "
                                             "(only a torch fits on bones)" % (path, rn, r, c, m))
                    elif m in '@a':
                        if start:
                            raise LevelError("%s: two player starts" % path)
                        start = (rn, idx, 0 if m == '@' else 1)
                    elif m in '<>{}':
                        if gd:
                            raise LevelError("%s room %d: only one guard per room" % (path, rn))
                        gd = (idx + 1) | (0x80 if m in '<{' else 0) | (0x40 if m in '{}' else 0)
                    elif m == '-':
                        pass
                    else:
                        raise LevelError("%s room %d r%d c%d: bad modifier '%s'" % (path, rn, r, c, m))
                    if m in '@a<>{}' and ty in (T_EMPTY, T_WALL):
                        raise LevelError("%s room %d r%d c%d: actor needs a floor" % (path, rn, r, c))
                tl.append(ty | (mod << 4))
        tiles.append(tl)
        guards.append(gd)
    if not start:
        raise LevelError("%s: no player start" % path)
    for (rn, idx, gid) in plates:
        if gid not in gates:
            raise LevelError("%s: plate in room %d tile %d opens missing gate %X" % (path, rn, idx, gid))
    # links
    links = []
    # dungeon and palace walls: sprinkle brick patches on plain background
    # tiles so the rooms do not look empty (fixed pseudo-random choice per
    # level/room)
    if theme in (0, 1):
        import random
        for ri, tl in enumerate(tiles):
            rnd = random.Random(seed * 1009 + ri * 37)
            for idx in range(30):
                c = idx % 10
                if tl[idx] not in (T_EMPTY, T_FLOOR) or c == 0:
                    continue
                left = tl[idx - 1]
                above = tl[idx - 10] if idx >= 10 else None
                if left & 15 in (T_WALL, T_PILLAR) or left >> 4 or (above is not None and above >> 4 == DECO['b']):
                    continue
                if rnd.random() < 0.16:
                    tl[idx] |= DECO['b'] << 4
    for (gx, gy, rm) in rooms:
        links.append((pos.get((gx - 1, gy), 0), pos.get((gx + 1, gy), 0),
                      pos.get((gx, gy - 1), 0), pos.get((gx, gy + 1), 0)))
    # objects
    objs = []
    for ri in range(len(rooms)):
        for idx in range(30):
            ty = tiles[ri][idx] & 15
            if ty in (T_LOOSE, T_POTION, T_SWORD):
                land = 0
                if ty == T_LOOSE:
                    rn, r, c = ri + 1, idx // 10, idx % 10
                    while True:
                        r += 1
                        if r > 2:
                            rn = links[rn - 1][3]
                            r = 0
                            if rn == 0:
                                break
                        t2 = tiles[rn - 1][r * 10 + c] & 15
                        if t2 == T_EMPTY:
                            continue
                        if t2 == T_LOOSE:
                            raise LevelError("%s: loose floor room %d tile %d lands on loose floor" % (path, ri + 1, idx))
                        if t2 in (T_FLOOR, T_DEBRIS, T_BONES, T_PLATE, T_DROP):
                            land = (rn << 8) | (r * 10 + c)
                        break
                objs.append((((ri + 1) << 8) | idx, land))
    if len(objs) > 32:
        raise LevelError("%s: too many dynamic objects (%d > 32)" % (path, len(objs)))
    # the prince keeps his sword unless the level has one lying around
    has_sword = any(t & 15 == T_SWORD for tl in tiles for t in tl)
    flags = ((1 if yesno(path, hdr, "sword", not has_sword) else 0) |
             (2 if yesno(path, hdr, "sorcerer", False) else 0))
    return dict(name=name, theme=theme, guard=guard, rooms=rooms, tiles=tiles,
                guards=guards, links=links, objs=objs, gates=gates, start=start,
                grid=grid, pos=pos, flags=flags, hdr=hdr)


def emit(levels, path=None):
    out = [";; Generated by tools/levels.py -- DO NOT EDIT", ""]
    out.append("NUM_LEVELS  EQU %d" % len(levels))
    out.append("LEVEL_TABLE:")
    for n in range(len(levels)):
        out.append("        DECLE   LVL%d" % (n + 1))
    for n, L in enumerate(levels):
        p = "LVL%d" % (n + 1)
        rn, idx, d = L["start"]
        out.append("")
        out.append(";; ---- Level %d: %s (%d rooms, %d objects, %d gates)" %
                   (n + 1, L["name"], len(L["rooms"]), len(L["objs"]), len(L["gates"])))
        out.append("%s:" % p)
        out.append("        DECLE   %d, %d, %d, %d, %d" % (L["theme"], L["guard"], rn, idx | (d << 8), len(L["rooms"])))
        out.append("        DECLE   %s_R, %s_K, %s_G, %d, %s_O, %s_T, %s_N, %d" %
                   (p, p, p, len(L["objs"]), p, p, p, L["flags"]))
        out.append("%s_N:" % p)
        out.append("        DECLE   " + ", ".join(str(ord(ch)) for ch in L["name"]) + ", 0")
        out.append("%s_R:" % p)
        for tl in L["tiles"]:
            w = [tl[i] | (tl[i + 1] << 8) for i in range(0, 30, 2)]
            out.append("        DECLE   " + ", ".join("$%04X" % v for v in w))
        out.append("%s_K:" % p)
        for (l, r, u, dn) in L["links"]:
            out.append("        DECLE   $%04X, $%04X" % (l | (r << 8), u | (dn << 8)))
        out.append("%s_G:" % p)
        gl = L["guards"]
        for i in range(0, len(gl), 8):
            out.append("        DECLE   " + ", ".join("$%02X" % g for g in gl[i:i + 8]))
        out.append("%s_O:" % p)
        if L["objs"]:
            for (a, b) in L["objs"]:
                out.append("        DECLE   $%04X, $%04X" % (a, b))
        out.append("%s_T:" % p)
        gw = []
        for gid in range(16):
            if gid in L["gates"]:
                rn2, idx2, op, _ = L["gates"][gid]
                gw.append((rn2 << 8) | idx2 | (0x8000 if op else 0))
            else:
                gw.append(0)
        out.append("        DECLE   " + ", ".join("$%04X" % v for v in gw[:8]))
        out.append("        DECLE   " + ", ".join("$%04X" % v for v in gw[8:]))
    with open(path or os.path.join(ROOT, "src", "levels.asm"), "w") as f:
        f.write("\n".join(out) + "\n")


def preview(L, path):
    import mockup
    from PIL import Image, ImageDraw
    grid = L["grid"]
    gw = max(len(r) for r in grid)
    gh = len(grid)
    S = 2
    img = Image.new("RGB", (gw * 164 * S, gh * 100 * S), (40, 40, 40))
    theme = ["dungeon", "palace", "dungeon"][L["theme"]]
    for (gx, gy), rn in L["pos"].items():
        rm = grid[gy][gx]
        dn = grid[gy + 1][gx] if (gx, gy + 1) in L["pos"] else None
        im = mockup.render_room([r.replace('-', '.') for r in rm], theme,
                                below=dn[0].replace('-', '.') if dn else None)
        # draw actors as simple markers
        d = ImageDraw.Draw(im)
        for r in range(3):
            for c in range(10):
                m = rm[r][c * 2 + 1]
                if m in '@a<>{}':
                    x = c * 16 + 8; y = r * 32 + 28
                    col = (255, 180, 31) if m in '@a' else (255, 61, 16)
                    d.rectangle([x - 3, y - 22, x + 3, y], fill=col)
        d.text((2, 0), str(rn), fill=(255, 255, 0))
        img.paste(im.resize((160 * S, 96 * S), Image.NEAREST), (gx * 164 * S, gy * 100 * S))
    img.save(path)


def main():
    files = sorted(glob.glob(os.path.join(ROOT, "levels", "level*.txt")))
    levels = []
    ok = True
    os.makedirs(os.path.join(ROOT, "build"), exist_ok=True)
    for n, f in enumerate(files):
        try:
            L = convert(f, n + 1)
            levels.append(L)
            preview(L, os.path.join(ROOT, "build", "map_%02d.png" % (n + 1)))
            print("level %2d: %-24s rooms=%2d objs=%2d gates=%2d" %
                  (n + 1, L["name"], len(L["rooms"]), len(L["objs"]), len(L["gates"])))
        except LevelError as e:
            print("ERROR:", e)
            ok = False
    if not ok:
        sys.exit(1)
    emit(levels)


if __name__ == "__main__":
    main()
