#!/usr/bin/env python3
"""
Compare the rooms the CoCo build draws (src/render.s, run in XRoar) with the
ones tools/render.py draws, pixel by pixel.

    python coco/tools/checkrooms.py [LEVEL...]

LEVEL: a number or a level's file (default: all 12, and tests/levels/full.txt).

In every room: as the prince enters it, with every gate and door half open,
then with each trap, plate and loose floor in each of its states, one tile
at a time (dyn_redraw), and gone; its flames and potions in each frame; the
rubble of the slabs that land there.  Then gates in every position, rooms made
at random (the level editor can put side by side what the 12 levels do not)
and the line of hit points.  Last, the prince at the start and every guard at
his post, against preview.py's.
"""
import os, random, sys
from concurrent.futures import ProcessPoolExecutor

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import preview         # noqa: E402
import render          # noqa: E402
import sprites         # noqa: E402
import xrtest          # noqa: E402
from levels import (DECO, T_BONES, T_DEBRIS, T_DROP, T_EXIT, T_FLOOR, T_GATE, T_LOOSE,  # noqa: E402
                    T_PLATE, T_POTION, T_SLICER, T_SPIKES, T_SWORD, T_WALL)

# tanim values that look different (src/objects.s), the resting one last
STATES = {T_PLATE: (1, 0), T_DROP: (1, 0), T_LOOSE: (1, 2, 0), T_SPIKES: (14, 5, 0),
          T_SLICER: (1, 2, 0)}
LANDS = (T_FLOOR, T_DEBRIS, T_BONES, T_PLATE, T_DROP)   # what a slab breaks (levels.convert)
SKIP = 16                       # the status line
SUM_AT = 0x7F80                 # RAM the game does not use


def sum_code(start, end):
    """6809 code: two 16-bit sums over the words from start to end, at tmp
    ($20: the words; $22: the first sum after each word).  Reading a whole
    picture through the debugger takes far longer"""
    hi, lo = start >> 8, start & 255
    return bytes([0x8E, hi, lo,  0xCC, 0, 0,  0xDD, 0x20,  0xDD, 0x22,          # ldx ldd std std
                  0xDC, 0x20,  0xE3, 0x81,  0xDD, 0x20,  0xD3, 0x22,  0xDD, 0x22,  # ldd addd std addd std
                  0x8C, end >> 8, end & 255,  0x25, 0xF1,  0x39])               # cmpx blo rts


def sums(data):
    a = b = 0
    for i in range(0, len(data), 2):
        a = (a + (data[i] << 8 | data[i + 1])) & 0xFFFF
        b = (b + a) & 0xFFFF
    return a.to_bytes(2, "big") + b.to_bytes(2, "big")


RANDOM_ROOMS = 10               # per level


def pack(rows):
    return b"".join(bytes(r[x] << 6 | r[x + 1] << 4 | r[x + 2] << 2 | r[x + 3] for x in range(0, 128, 4))
                    for r in rows)


def random_room(rnd, ids):
    """30 tiles, many of them walls"""
    out = []
    for _ in range(30):
        t = T_WALL if rnd.random() < 0.25 else rnd.randrange(15)
        m = rnd.choice(ids) if t in (T_GATE, T_EXIT) else rnd.randrange(4) if t == T_POTION \
            else rnd.choice(list(DECO.values())) if render.DECOR[t] else 0
        out.append(m << 4 | t)
    return out


def check_level(n):
    """differences found in level n: list of texts; rooms, pictures compared"""
    lv, gm = xrtest.level_game(n)
    name = os.path.basename(str(n))
    bad, pics = [], 0
    try:
        g, sym = gm.g, gm.sym
        clean = sym["CLEAN"] + SKIP * 32
        if sym["code_end"] > SUM_AT:
            raise SystemExit("checkrooms.py: the game now needs the RAM at %04X" % SUM_AT)
        sym["_sums"] = SUM_AT
        g.write(SUM_AT, sum_code(clean, sym["CLEAN"] + sym["SCRSIZE"]))

        def compare(ri, what, tanim=None, gates=None, animph=0):
            nonlocal pics
            pics += 1
            want = pack(render.room_pixels(lv, ri, tanim or {}, gates, animph)[SKIP:])
            gm.call("_sums")
            if g.read(0x20, 4) != sums(want):
                got = g.read(clean, len(want))
                k = [i for i in range(len(want)) if got[i] != want[i]]
                bad.append("level %s room %d, %s: %d bytes differ, first at line %d byte %d (%02x, not %02x)"
                           % (name, ri + 1, what, len(k), k[0] // 32 + SKIP, k[0] % 32, got[k[0]], want[k[0]]))

        ids = sorted(lv["gates"])
        rest = {i: (24 if lv["gates"][i][2] else 0) for i in ids}
        half = {i: (5 + 3 * k) % 25 for k, i in enumerate(ids)}

        def enter(ri, pos):
            gm.poke("room", ri + 1)
            gm.poke("animph", 0)
            for i in ids:
                gm.poke("gatest+%d" % i, pos[i])
            gm.call("draw_room")

        def animate(ri, what, tanim=None):
            for ph in (1, 2, 0):
                gm.poke("animph", ph)
                gm.call("anim_draw")
                compare(ri, "%s, frame %d" % (what, ph), tanim, half, ph)

        def slab(ri, idx, tanim=None):
            """a slab lands on a tile of the room on the screen"""
            tl = lv["tiles"][ri]
            t = tl[idx] & 15
            tl[idx] = T_DEBRIS | (0 if t in (T_PLATE, T_DROP) else tl[idx] & 0xF0)
            gm.poke("slb_land", *divmod(sym["ROOM_TILES"] + ri * 30 + idx, 256))
            gm.poke("slb_lroom", ri + 1)
            gm.poke("slb_lidx", idx)
            gm.call("slab_land")
            compare(ri, "a slab on tile %d (type %d)" % (idx, t), tanim, half)

        rows = set()
        for ri in range(len(lv["rooms"])):
            for what, pos in (("as entered", rest), ("gates half open", half)):
                enter(ri, pos)
                compare(ri, what, gates=pos)
            if any(t & 15 == T_POTION or render.DECOR[t & 15] and t >> 4 == DECO["t"] for t in lv["tiles"][ri]):
                animate(ri, "flames and potions")
            for idx in range(30):
                t = lv["tiles"][ri][idx] & 15
                for st in STATES.get(t, ()):
                    gm.poke("tanim+%d" % idx, st)
                    gm.call("dyn_redraw", a=idx)
                    compare(ri, "tile %d (type %d) in state %d" % (idx, t, st), {idx: st}, half)
                if t in (T_LOOSE, T_POTION, T_SWORD):       # gone, and back
                    keep = lv["tiles"][ri][idx]
                    for v in (0 if t == T_LOOSE else 1, keep):
                        lv["tiles"][ri][idx] = v
                        gm.poke("ROOM_TILES+%d" % (ri * 30 + idx), v)
                        gm.call("dyn_redraw", a=idx)
                        compare(ri, "tile %d is type %d" % (idx, v & 15), gates=half)
                if t in (T_DEBRIS, T_GATE, T_EXIT):
                    gm.call("dyn_redraw", a=idx)
                    compare(ri, "tile %d again" % idx, gates=half)
                if t == T_GATE and idx // 10 not in rows:       # every position, once in each row
                    rows.add(idx // 10)
                    gid = lv["tiles"][ri][idx] >> 4
                    for pos in [*range(25), half[gid]]:
                        gm.poke("gatest+%d" % gid, pos)
                        for j in range(30):
                            if lv["tiles"][ri][j] == lv["tiles"][ri][idx]:
                                gm.call("dyn_redraw", a=j)
                        compare(ri, "gate %d at %d" % (gid, pos), gates={**half, gid: pos})
            keep = lv["tiles"][ri][:]                       # the slabs that land here
            for idx in sorted({land & 255 for _, land in lv["objs"] if land >> 8 == ri + 1}):
                slab(ri, idx)
            lv["tiles"][ri] = keep
            gm.poke("ROOM_TILES+%d" % (ri * 30), *keep)
        rnd = random.Random(name)
        for k in range(RANDOM_ROOMS):
            ri = k % len(lv["rooms"])
            keep = lv["tiles"][ri]
            tl = lv["tiles"][ri] = random_room(rnd, ids)
            gm.poke("ROOM_TILES+%d" % (ri * 30), *tl)
            enter(ri, half)
            what = "random room %s" % bytes(tl).hex()
            compare(ri, what, gates=half)
            tanim = {i: rnd.choice(STATES[t & 15]) for i, t in enumerate(tl) if t & 15 in STATES}
            for i, st in tanim.items():
                gm.poke("tanim+%d" % i, st)
                gm.call("dyn_redraw", a=i)
            compare(ri, what + " " + str(tanim), tanim, half)
            animate(ri, what, tanim)
            for idx in [i for i, t in enumerate(tl) if t & 15 in LANDS][:5]:
                slab(ri, idx, tanim)
            animate(ri, what + ", slabs landed", tanim)
            lv["tiles"][ri] = keep
            gm.poke("ROOM_TILES+%d" % (ri * 30), *keep)
        # the hit points: the prince's of his most, the guard's
        gm.poke("msgtmr", 0)
        gm.poke("gch+%d" % sym["O_ACT"], 0)
        for k in range(8):
            most, gmost = rnd.randint(3, 10), rnd.randint(1, 8)
            hp, ghp = rnd.randint(0, most), rnd.randint(0, gmost)
            gm.poke("php", hp)
            gm.poke("pmaxhp", most)
            gm.poke("gch+%d" % sym["O_HP"], ghp)
            gm.poke("gch+%d" % sym["O_MAXHP"], gmost)
            gm.poke("gch+%d" % sym["O_ON"], k > 0)
            gm.call("status_draw")
            pics += 1
            if g.read(sym["CLEAN"], SKIP * 32) != pack(render.status_pixels(hp, most, ghp if k else 0, gmost)):
                bad.append("level %s: %d of %d hit points, the guard %d of %d%s, are not drawn as they should"
                           % (name, hp, most, ghp, gmost, "" if k else " (not there)"))
        # the prince at the start, the guards where the level has them
        srn, sidx, sdir = lv["start"]
        for ri, gd in enumerate(lv["guards"]):
            if not gd and ri + 1 != srn:
                continue
            enter(ri, rest)
            gm.call("enter_room")
            want = render.room_pixels(lv, ri, {}, rest)
            tl = lv["tiles"][ri]
            if gd:
                gm.poke("gch+%d" % sym["O_FRAME"], sprites.NAMES.index("GUARD"))
                preview.person(want, tl, "GUARD", (gd & 63) - 1, bool(gd & 128),
                               preview.guard_colours(lv["guard"], gd & 64, lv["flags"] & 2))
            gm.poke("pon", ri + 1 == srn)
            if ri + 1 == srn:
                x, y = sidx % 10 * 16 + 8, sidx // 10 * 32 + 28
                gm.poke("px", x >> 8, x)
                gm.poke("py", y >> 8, y)
                gm.poke("prow", sidx // 10)
                gm.poke("pdir", sdir)
                gm.poke("pframe", sprites.NAMES.index("STAND"))
                preview.person(want, tl, "STAND", sidx, bool(sdir))
            gm.call("draw_frame")
            pics += 1
            got = g.read(int.from_bytes(gm.read("back", 2), "big") + SKIP * 32, (192 - SKIP) * 32)
            if got != pack(want[SKIP:]):
                k = next(i for i, (a, b) in enumerate(zip(got, pack(want[SKIP:]))) if a != b)
                bad.append("level %s room %d: its people are not drawn as they should, first at line %d byte %d"
                           % (name, ri + 1, k // 32 + SKIP, k % 32))
    finally:
        gm.close()
    return bad, len(lv["rooms"]), pics


def main():
    ls = xrtest.levels_asked(sys.argv[1:])
    with ProcessPoolExecutor(xrtest.JOBS) as ex:
        res = list(ex.map(check_level, ls))
    bad = [b for r in res for b in r[0]]
    for b in bad[:40]:
        print(b)
    print("%d levels, %d rooms, %d pictures compared: %s"
          % (len(res), sum(r[1] for r in res), sum(r[2] for r in res),
             "%d differ" % len(bad) if bad else "all the same"))
    raise SystemExit(1 if bad else 0)


if __name__ == "__main__":
    main()
