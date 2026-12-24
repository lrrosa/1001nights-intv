#!/usr/bin/env python3
"""
1001 Nights Adventure, CoCo port -- pictures of rooms for the level editor
(editor/core.py), without the emulator.

A room comes from its tiles as the level files write them, so one of a level
that is not finished yet shows too.  Its cards are render.py's, its people
the engine's (draw.s: draw_player, pillar_front); checkrooms.py compares
both with the game.  As in the editor's Intellivision pictures, exit doors
are open and spikes are out, to tell them from floors.

TV is what the screen makes of the pixels: on a composite screen a pixel's
colour depends on the two on each side of it.  The table was read off
XRoar's window (its default, 5-bit rendering) with a screen of random dots.
"""
import os, sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(HERE)), "tools"))
import cocoart         # noqa: E402
import levels          # noqa: E402
import mkdata          # noqa: E402
import render          # noqa: E402
import sprites         # noqa: E402

W, H = 240, 192                 # a room: 10 x 3 tiles of 24 x 64 pixels

# the colour of a pixel at an even column, by the five pixels around it (the
# first is the high bit); at an odd one blue and orange change places
_K, _W, _B, _O = (0, 0, 0), (255, 255, 255), (0, 128, 255), (255, 128, 0)
_NAVY, _MAROON, _RUST, _SEA = (0, 0, 60), (60, 0, 0), (180, 60, 30), (0, 50, 120)
_GREEN, _PURPLE, _MINT, _PINK = (0, 40, 0), (40, 0, 40), (210, 255, 210), (255, 210, 255)
_SKY, _PEACH, _CYAN, _CREAM = (70, 200, 255), (255, 140, 100), (100, 240, 255), (255, 240, 200)
_EVEN = [_K, _K, _SEA, _GREEN, _PEACH, _PEACH, _PINK, _CREAM,
         _SEA, _NAVY, _B, _B, _MINT, _W, _CYAN, _W,
         _MAROON, _MAROON, _K, _GREEN, _O, _O, _W, _CREAM,
         _PURPLE, _PURPLE, _B, _B, _CREAM, _CREAM, _W, _W]
_SWAP = {_SEA: _RUST, _GREEN: _PURPLE, _PEACH: _SKY, _PINK: _MINT, _CREAM: _CYAN, _NAVY: _MAROON, _B: _O}
_SWAP.update({b: a for a, b in _SWAP.items()})
TV = [_EVEN, [_SWAP.get(c, c) for c in _EVEN]]

FRAMES = {n: (cocoart.frame(cv), a) for n, cv, a in sprites.F if n in ("STAND", "GUARD")}


def put(scr, frame, anchor, x, feet_y, left=False, colours=(0, 1, 2, 3)):
    """a frame (cocoart.frame) with its feet at Intellivision (x, feet_y),
    as the engine draws it; colours: what its four become (KINDMAP)"""
    data, opq = frame
    bx = x - (15 - anchor) if left else x - anchor
    sx = 4 + (3 * bx) // 4
    top = 2 * (feet_y - sprites.FEET_ROW)
    for y in range(64):
        if not 0 <= top + y < 192:
            continue
        d = cocoart.bits_to_pairs(data[y])
        m = cocoart.bits_to_pairs(opq[y])
        if left:
            d, m = d[::-1], m[::-1]
        for p in range(12):
            if m[p] and 0 <= sx + p < 128:
                scr[top + y][sx + p] = colours[d[p]]


def person(scr, tl, name, idx, left, colours=(0, 1, 2, 3)):
    """STAND or GUARD on tile idx of a room (its 30 tiles tl), behind the
    front of its row's pillars"""
    r, c = divmod(idx, 10)
    clean = [row[:] for row in scr]
    put(scr, *FRAMES[name], c * 16 + 8, r * 32 + 28, left, colours)
    for k in range(10):
        if tl[r * 10 + k] & 15 == levels.T_PILLAR:
            for y in range(r * 64, r * 64 + 64):
                for x in range(4 + k * 12, 10 + k * 12):
                    scr[y][x] = clean[y][x] or scr[y][x]


def guard_colours(skill, strong, sorcerer):
    """guard.s spawn_guard: the colours of a guard's kind"""
    return mkdata.KINDMAP[(7 if sorcerer else 6) if strong else (skill & 3) + 1]


def tile_value(tok):
    """a level file's tile as levels.convert makes it; what it would refuse
    counts as nothing"""
    t, m = tok[0], tok[1]
    if t in levels.IDTYPES:
        return levels.TYPE[t] | (int(m, 16) if m in "0123456789ABCDEFabcdef" else 0) << 4
    if t in levels.POTION:
        return levels.T_POTION | levels.POTION[t] << 4
    return levels.TYPE.get(t, levels.T_EMPTY) | levels.DECO.get(m, 0) << 4


def room(tiles, below=None, theme=0, skill=0, sorcerer=False):
    """a room's 30 tiles, two letters each, and the 10 on top of the room
    below (None: no room) -> 192 lines of 128 colours, as render.room_pixels"""
    tl = [tile_value(t) for t in tiles]
    lv = {"theme": theme, "tiles": [tl, [tile_value(t) for t in below or []]],
          "links": [(0, 0, 0, 2 if below else 0)], "gates": {}}
    gates = {tl[i] >> 4: 0 for i, t in enumerate(tiles) if t[0] in "gE"}
    tanim = {i: 1 for i, t in enumerate(tiles) if t[0] == "^"}
    scr = render.room_pixels(lv, 0, tanim, gates)
    for who in ("<>{}", "@a"):              # the prince over the guard
        for i, t in enumerate(tiles):
            if t[1] in who and t[0] in "_|~^rks":
                if who == "@a":
                    person(scr, tl, "STAND", i, t[1] == "a")
                else:
                    person(scr, tl, "GUARD", i, t[1] in "<{", guard_colours(skill, t[1] in "{}", sorcerer))
    return scr


def room_bits(scr):
    """the room's part of a screen, W x H pixels, 8 in a byte"""
    return b"".join(bytes(row[x] << 6 | row[x + 1] << 4 | row[x + 2] << 2 | row[x + 3]
                          for x in range(4, 124, 4)) for row in scr)


def tv_rgb(bits, width, outside=0):
    """lines of pixels (8 in a byte) -> RGB bytes, as the screen shows them;
    outside: the pixels at both sides"""
    out, n = bytearray(), width // 8
    for i in range(0, len(bits), n):
        v = int.from_bytes(bits[i:i + n], "big") << 2
        if outside:
            v |= 3 << (width + 2) | 3
        for x in range(width):
            out += bytes(TV[x & 1][v >> (width - 1 - x) & 31])
    return bytes(out)
