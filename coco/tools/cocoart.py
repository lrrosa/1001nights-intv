#!/usr/bin/env python3
"""
1001 Nights Adventure, CoCo port -- art.

Background cards are 6 artifact pixels x 16 lines (an Intellivision card is
8 x 8: x 3/4, every line doubled).  Pixels are 2-bit artifact colours:
0 black, 1 blue, 2 orange, 3 white.  Art is written with these letters:

    .  black     b  blue      o  orange    w  white
    B  dark blue (blue/black checker)      O  brick (orange/black checker)
    c  light blue (white/blue checker)     y  cream (white/orange checker)
    g  green (blue/orange checker)         G  grey (white/black lines)
    D  darkest blue (a blue/black checker on every other line)
    e  dark green (green on every other line)
    s  silver (white/black checker: a lilac grey on the screen)

Checkers use the screen position, so neighbouring cards join up (every card
starts on an even pixel and an even line).  Cards without CoCo art of their
own are converted from the Intellivision card.

Character frames are converted from tools/sprites.py: the 16x32 frame is
doubled (scale2x, which keeps diagonals smooth), resampled to the CoCo's
24 hi-res pixels (12 artifact pixels) and 64 lines, and given a black
outline so the prince stays readable in front of walls.
"""
import os, sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, os.path.join(ROOT, "tools"))
import gfx_bg          # noqa: E402
import mockup          # noqa: E402
import sprites         # noqa: E402

BLACK, BLUE, ORANGE, WHITE = 0, 1, 2, 3
# what XRoar shows for each pair of hi-res pixels (NTSC, default renderer)
RGB = {0: (0, 0, 0), 1: (0, 128, 255), 2: (255, 128, 0), 3: (255, 255, 255)}


def px_of(ch, x, y):
    chk = (x + y) & 1
    if ch == ".": return 0
    if ch == "b": return 1
    if ch == "o": return 2
    if ch == "w": return 3
    if ch == "B": return 1 if chk == 0 else 0
    if ch == "O": return 2 if chk == 0 else 0
    if ch == "c": return 3 if chk == 0 else 1
    if ch == "y": return 3 if chk == 0 else 2
    if ch == "g": return 1 if chk == 0 else 2
    if ch == "G": return 3 if y % 2 == 0 else 0
    if ch == "s": return 3 if chk == 0 else 0
    if ch == "e": return (1 if chk == 0 else 2) if y % 2 == 0 else 0
    if ch == "D": return 1 if y % 2 == 0 and (x + y // 2) % 2 == 0 else 0
    raise ValueError("bad colour letter %r" % ch)


def grid(text):
    rows = text.strip("\n").split("\n")
    rows = [r.strip() for r in rows]
    if len(rows) != 16 or any(len(r) != 6 for r in rows):
        raise ValueError("card art must be 16 lines of 6: %r" % rows)
    return rows


def paint(rows, pal):
    """letters -> colours; pal maps template letters (T L M D S...) to colour
    letters"""
    return [[px_of(pal.get(ch, ch), x, y) for x, ch in enumerate(r)] for y, r in enumerate(rows)]


# ---- palettes for the templates --------------------------------------------
# The three themes share the drawings; each has its own colours, as on the
# Intellivision (room.asm THEMECOL): the dungeon blue, the palace white
# stone with orange floors, the tower grey stone with green floors.
# walls: T top highlight, L light, M body, D shadow, S speckle; sides: M
# body, E edge; floors: K back edge, M top, T lit front edge, D front face,
# X Y rubble, light and dark;
# pillars (dungeon, tower): what the dungeon's colours become
THEME_PAL = {
    "dungeon": dict(WALL={"T": "c", "L": "b", "M": "B", "D": ".", "S": "b"},
                    SIDE={"M": "B", "E": "b"},
                    FLOOR={"K": "b", "M": "B", "T": "w", "D": "b", "X": "c", "Y": "B"},
                    PILLAR={}),
    "palace": dict(WALL={"T": "w", "L": "w", "M": "c", "D": ".", "S": "b"},
                   SIDE={"M": "B", "E": "b"},
                   FLOOR={"K": "o", "M": "O", "T": "w", "D": "o", "X": "y", "Y": "O"},
                   PILLAR={}),
    "tower": dict(WALL={"T": "w", "L": "w", "M": "s", "D": ".", "S": "."},
                  SIDE={"M": "O", "E": "o"},
                  FLOOR={"K": "g", "M": "e", "T": "w", "D": "g", "X": "s", "Y": "g"},
                  PILLAR={"c": "s", "b": "O", "B": "O"}),
}
WALL_PAL, SIDE_PAL, FLOOR_PAL, PILLAR_PAL = {}, {}, {}, {}


def set_theme(name):
    """the theme card() draws in"""
    for pal, key in ((WALL_PAL, "WALL"), (SIDE_PAL, "SIDE"), (FLOOR_PAL, "FLOOR"),
                     (PILLAR_PAL, "PILLAR")):
        pal.clear()
        pal.update(THEME_PAL[name][key])


set_theme("dungeon")

WALL_J = grid("""
.TTTTT
.TLLLL
.LMMMM
.LMMMM
.LMMMM
.LMMMM
.LMMSM
.LMMMM
.LMMMM
.LMMMM
.LMMMM
.LMMMM
.LMMMM
.MDDDD
.DDDDD
......
""")
WALL_N = grid("""
TTTTTM
LLLLMD
MMMMMD
MMMMMD
MMMMMD
MSMMMD
MMMMMD
MMMMMD
MMMMMD
MMMMMD
MMMSMD
MMMMMD
MMMMMD
DDDDDD
DDDDDD
......
""")

# floor band: back edge K, top surface M, lit front edge T, front face D
FLOOR_M = grid("""
......
......
KKKKKK
MMMMMM
MMMMMM
MMMMMM
MMMMMM
MMMMMM
MMMMMM
MMMMMM
MMMMMM
TTTTTT
DDDDDD
DDDDDD
DDDDDD
......
""")


def side_rows(bottom=False):
    """the shadowed side face right of a wall: courses run back diagonally
    (rising to the right, 1:1 in Intellivision pixels).  bottom: the last
    card row, cut off along the diagonal where the face meets the floor."""
    rows = []
    for y in range(16):
        m = 5 - (y * 6) // 16              # mortar column on this line
        r = ""
        for x in range(6):
            if x == m:
                r += "."
            elif bottom and x > m:
                r += "."
            else:
                r += "E" if x == 0 else "M"
        rows.append(r)
    return rows


# brick patches on the back wall: shaded bricks (a dark blue top, darkest
# blue below), darker than the walls in front, black mortar between them.
# The Intellivision draws 2 courses over the tile's 2x2 cards (BK_J / BK_N,
# 12 lines high here); the CoCo draws 3 lower ones in the same running bond,
# so adjacent patches still join up.  Each quarter gets a card of its own:
# BKP_A-D, top left, top right, bottom left, bottom right.
BK_PATCH = """
.BBBBBBBBBB.
.DDDDDDDDDD.
.DDDDDDDDDD.
.DDDDDDDDDD.
.DDDDDDDDDD.
.DDDDDDDDDD.
.DDDDDDDDDD.
.DDDDDDDDDD.
............
............
............
BBBBB..BBBBB
DDDDD..DDDDD
DDDDD..DDDDD
DDDDD..DDDDD
DDDDD..DDDDD
DDDDD..DDDDD
DDDDD..DDDDD
DDDDD..DDDDD
............
............
............
.BBBBBBBBBB.
.DDDDDDDDDD.
.DDDDDDDDDD.
.DDDDDDDDDD.
.DDDDDDDDDD.
.DDDDDDDDDD.
.DDDDDDDDDD.
.DDDDDDDDDD.
............
............
""".strip("\n").split("\n")
BKP = {q: grid("\n".join(r[x:x + 6] for r in BK_PATCH[y:y + 16]))
       for q, (x, y) in zip("ABCD", ((0, 0), (6, 0), (0, 16), (6, 16)))}
for _th in gfx_bg.THEMES:
    if _th.get("DECO_A") == "BK_J":
        _th.update(DECO_A="BKP_A", DECO_B="BKP_B", DECO_C="BKP_C", DECO_D="BKP_D")

PILLAR_TOP = grid("""
wwwwww
cccccB
......
wccbB.
wccbB.
wccbB.
wccbB.
wcbbB.
wccbB.
wccbB.
wccbB.
wccbB.
wccbB.
wccbB.
BBBBB.
......
""")
PILLAR_SHAFT = grid("""
wccbB.
wccbB.
wccbB.
wccbB.
wccbB.
wccbB.
wcbbB.
wccbB.
wccbB.
wccbB.
wccbB.
wccbB.
wccbB.
wccbB.
BBBBB.
......
""")
PILLAR_BACK = grid("""
.bBB..
.bBB..
.bBB..
.bBB..
.bBB..
.bBB..
.bBB..
.bBB..
.bBB..
.bBB..
.bBB..
.bBB..
.bBB..
.bBB..
.BBB..
......
""")

# the palace's columns: round and smooth, a capital and a base
_COLUMN = "wyyoO."
PALACE_TOP = grid("\n".join(["wwwwww", "yyyyyO", "yooooO", "......", ".wyoO.", ".wyoO.",
                             ".OOOO.", "......"] + [_COLUMN] * 8))
PALACE_SHAFT = grid("\n".join([_COLUMN] * 16))
PALACE_BASE = grid("\n".join([_COLUMN] * 7 + ["......", ".wyoO.", ".wyoO.", "wyyyoO", "wyyyoO",
                              "wwwwww", "yyyooO", "oooooO", "......"]))
PALACE_BACK = grid("\n".join([".oOO.."] * 16))

# the flasks (X: the colour, POTION_LETTER): round, as the Intellivision's --
# a neck, the empty top of the glass, a wide body on a narrower base.  Three
# frames: bubbles, out of the neck of the small one, inside the large one
FLASKS = {"POTION_S": [grid("""
......
......
......
......
..XX..
..XX..
..XX..
.X..X.
X....X
XXXXXX
XXXXXX
XXXXXX
XXXXXX
XXXXXX
.XXXX.
.XXXX.
"""), grid("""
...X..
...X..
......
......
..XX..
..XX..
..XX..
.X..X.
X....X
XXXXXX
XXXXXX
XXX.XX
XXX.XX
XXXXXX
.XXXX.
.XXXX.
"""), grid("""
..X...
..X...
...X..
......
..XX..
..XX..
..XX..
.X..X.
X....X
XXXXXX
XX.XXX
XX.XXX
XXXXXX
XXXXXX
.XXXX.
.XXXX.
""")],
          "POTION_B": [grid("""
..XX..
..XX..
..XX..
..XX..
.X..X.
X....X
X....X
X....X
XXXXXX
XXXXXX
XXXXXX
XXXXXX
XXXXXX
XXXXXX
.XXXX.
.XXXX.
"""), grid("""
..XX..
..XX..
..XX..
..XX..
.X..X.
X....X
X..X.X
X..X.X
XXXXXX
XXXXXX
XXXXXX
XXX.XX
XXX.XX
XXXXXX
.XXXX.
.XXXX.
"""), grid("""
..XX..
..XX..
..XX..
..XX..
.X..X.
X.X..X
X.X..X
X....X
XXXXXX
XXXXXX
XXXX.X
XXXX.X
XXXXXX
XXXXXX
.XXXX.
.XXXX.
""")]}


# torch flame: 3 frames, cycled like the Intellivision's (the tip flickers,
# the hot core stays)
FLAME_FRAMES = [grid("""
......
......
..o...
..oo..
..oo..
.oyo..
.oyoo.
.oywo.
.oywo.
.oyyo.
..yo..
..oo..
..o...
.OOOO.
..OO..
......
"""), grid("""
......
...o..
...o..
..oo..
..ooo.
..oyo.
.ooyo.
.oywo.
.oywo.
.oyyo.
..yo..
..oo..
..o...
.OOOO.
..OO..
......
"""), grid("""
......
......
......
.o....
.oo...
.ooo..
.oyoo.
ooywo.
.oywoo
.oyyo.
..yo..
..oo..
..o...
.OOOO.
..OO..
......
""")]
TBASE = grid("""
..OO..
..OO..
..OO..
..OO..
..OO..
...O..
......
......
......
......
......
......
......
......
......
......
""")

# a gate, seen at an angle: its crossbars rise to the back as the ends of the
# floors do (floor_edge: 5 lines every 2 pixels), a pixel wide, by half pixels
# ("bo" is a white one between two).  Its three bars hold on to them: only one
# line of a bar is dark, right under the crossing.  12 lines (GATE_PERIOD),
# again and again; it ends along a crossbar (render.gate_rows)
GATE_F = grid("""
.w.ww.
.w.www
.w.wow
.w.w.w
.wbo.w
.ww..w
.www.w
.wow.w
.w.w.w
bo.w.w
w..w.w
ww.wbo
......
......
......
......
""")
GATE_PERIOD = 12

# the exit door's two leaves, a lattice seen from the front, a seam between them
PANEL_L = grid("\n".join(["w.w.w."] * 6 + ["wwwww.", "G.G.G."] + ["w.w.w."] * 6 + ["wwwww.", "G.G.G."]))
PANEL_R = grid("\n".join([".w.w.w"] * 6 + [".wwwww", ".G.G.G"] + [".w.w.w"] * 6 + [".wwwww", ".G.G.G"]))

# rubble: broken stones all over the floor, two rows of them, the one behind
# half a stone to the side and a line over the floor's back edge
DEBRIS = grid("""
......
....XX
XKXXYY
XXYXYY
XYY.XX
XXXXYY
.XX...
XYYX.X
XYYXXY
.XXXYY
XYYXXX
TT.TTT
DDDDDD
DDDDDD
DDDDDD
......
""")

# ---- traps at floor level ----------------------------------------------------
# On the Intellivision a card has one colour of its own, so spikes and blades
# stop at the card above the floor band.  Here they come out of the floor: an
# overlay for the band card ("NAME/FLOOR_M" in card(); _ = the floor shows
# through) and the card above it.  The prince walks on line 8 of the band.
# Spikes stand in two rows, one behind the other: each comes out of a hole.
SPIKES_OUT = grid("""
......
......
......
......
.w....
.w....
.w....
.w..w.
.wb.w.
.wb.w.
.wb.w.
.wb.wb
.wb.wb
.wb.wb
wwb.wb
wwb.wb
""")
SPIKES_OUT_F = grid("""
wwb.wb
wwbwwb
wwbwwb
wwbwwb
wwbwwb
...wwb
___wwb
___wwb
___wwb
___...
______
______
______
______
______
______
""")
SPIKES_HALF = grid("""
......
......
......
......
......
......
......
......
......
......
......
......
.w....
.w....
.w....
.w....
""")
SPIKES_HALF_F = grid("""
.wb.w.
.wb.w.
_wb_w_
_wb_wb
_wb_wb
..._wb
____wb
____wb
____wb
___...
______
______
______
______
______
______
""")
# back in the floor: the holes, the tips just showing in them
SPIKES_IN_F = grid("""
______
______
______
_w____
.w.___
...___
______
____w_
___.w.
___...
______
______
______
______
______
______
""")
# the blade: its slot runs from the front of the floor to the back (the
# floor's own slope), the lower jaw stands in it, high at the back
BLADE_JAW = grid("""
......
......
....w.
....w.
...ww.
...ww.
...ww.
...ww.
..www.
..www.
..www.
..www.
..www.
.wwww.
.wwww.
.wwww.
""")
BLADE_JAW_F = grid("""
.wwww.
.wwww.
_wwww.
wwwww.
wwww._
wwww._
www.__
www.__
ww.___
ww.___
w.____
______
______
______
______
______
""")
BLADE_SHUT_F = grid("""
wwwww.
wwwww.
wwwww.
wwwww.
wwww._
wwww._
www.__
www.__
ww.___
ww.___
w.____
______
______
______
______
______
""")
OVERLAYS = {"SPK_OUT_F": SPIKES_OUT_F, "SPK_HALF_F": SPIKES_HALF_F, "SPK_IN_F": SPIKES_IN_F,
            "SLC_JAW_F": BLADE_JAW_F, "SLC_SHUT_F": BLADE_SHUT_F}


# hit points (X: the colour): a triangle as the Intellivision's, the same on
# both sides, and its outline for one that is lost.  Away from the top line,
# where white would run into the screen's white border
HIT_POINTS = {"HP_FULL": grid("""
......
......
......
......
..X...
..X...
.XXX..
.XXX..
.XXX..
XXXXX.
XXXXX.
XXXXX.
......
......
......
......
"""), "HP_LOST": grid("""
......
......
......
......
..X...
..X...
.X.X..
.X.X..
.X.X..
X...X.
XXXXX.
XXXXX.
......
......
......
......
""")}


def overlay(name, base, colour):
    """trap `name` over the floor card `base`"""
    out = card(base, colour)
    for y, r in enumerate(OVERLAYS[name]):
        for x, ch in enumerate(r):
            if ch != "_":
                out[y][x] = px_of(ch, x, y)
    return out


# CoCo art per card name: (rows, palette)
CARDS = {
    "SPK_OUT": (SPIKES_OUT, {}),
    "SPK_HALF": (SPIKES_HALF, {}),
    "SLC_JAW": (BLADE_JAW, {}),
    "WALL_J": (WALL_J, WALL_PAL),
    "WALL_N": (WALL_N, WALL_PAL),
    "SIDE_E": (side_rows(), SIDE_PAL),
    "SIDE_O": (side_rows(), SIDE_PAL),
    "SIDE_B": (side_rows(True), SIDE_PAL),
    "BKP_A": (BKP["A"], {}),
    "BKP_B": (BKP["B"], {}),
    "BKP_C": (BKP["C"], {}),
    "BKP_D": (BKP["D"], {}),
    "STONE_TOP": (PILLAR_TOP, PILLAR_PAL),
    "STONE_SHAFT": (PILLAR_SHAFT, PILLAR_PAL),
    "STONE_BACK": (PILLAR_BACK, PILLAR_PAL),
    "PAL_TOP": (PALACE_TOP, {}),
    "PAL_SHAFT": (PALACE_SHAFT, {}),
    "PAL_BASE": (PALACE_BASE, {}),
    "PAL_FLUTE": (PALACE_BACK, {}),
    "FLAME": (FLAME_FRAMES[0], {}),
    "TBASE": (TBASE, {}),
    "GATE_F": (GATE_F, {}),
    "PANEL_L": (PANEL_L, {}),
    "DEBRIS": (DEBRIS, FLOOR_PAL),
    "PANEL_R": (PANEL_R, {}),
    "FLOOR_M": (FLOOR_M, FLOOR_PAL),
}
# floor pieces: the Intellivision card gives the outline, the floor band the
# texture
FLOOR_SHAPES = ["FLOOR_LE", "FLOOR_RE", "LOOSE"]
# a piece of floor 2 lines higher (a plate that is up, a loose floor that
# shakes), slanted at both ends like every floor: its left card, after a
# floor (LS) or after nothing (LE); its right card (M); the first card of the
# next tile, a floor (RS) or nothing (RE: that goes over the floor card of a
# tile that has its own, render.on_raised)
RAISED = {"PLATE_LS": "FLOOR_M", "PLATE_LE": "FLOOR_M", "PLATE_M": "FLOOR_M", "PLATE_RS": "FLOOR_M",
          "PLATE_RE": "FLOOR_M", "LOOSEUP_LS": "LOOSE", "LOOSEUP_LE": "LOOSE", "LOOSEUP_M": "LOOSE"}

# Intellivision colour -> CoCo letter, for the cards converted as they are
INTV2LETTER = {0: ".", 1: "b", 2: "o", 3: "y", 4: "B", 5: "b", 6: "y", 7: "w",
               8: "w", 9: "b", 10: "o", 11: "O", 12: "o", 13: "c", 14: "y", 15: "B"}

# 8 Intellivision pixels -> 6 CoCo pixels: the source columns whose centres
# fall inside each CoCo pixel
GROUPS8 = [(0,), (1, 2), (3,), (4,), (5, 6), (7,)]


def intv_rows(name):
    return mockup.CARD[name] if not name.startswith("@") else None


def _span(bits):
    xs = [x for x in range(8) if bits & (0x80 >> x)]
    return (xs[0], xs[-1]) if xs else None


def floor_shape(name):
    """inside of a floor piece per CoCo line, from the Intellivision card:
    each card row's span from its first to its last set pixel.  The
    Intellivision floor's stripes (#.#.#.#.) end one pixel short of the
    card's edge: a row that reaches pixel 6 goes on into the next card."""
    rows = intv_rows(name)
    out = []
    for y in range(16):
        sp = _span(rows[y // 2])
        if not sp:
            out.append(None)
            continue
        x0 = next(i for i, g in enumerate(GROUPS8) if sp[0] in g)
        x1 = 5 if sp[1] >= 6 else next(i for i, g in enumerate(GROUPS8) if sp[1] in g)
        out.append((x0, x1))
    return out


# cards the engine cycles through 3 frames (as gfx_bg.ANIMS on the Intellivision)
ANIMATED = ("FLAME", "POTION_S", "POTION_B")
# potions tell what they do by colour: red heal, purple life, green poison,
# light blue float -> 4 colours that stay apart on the CoCo
POTION_LETTER = {2: "o", 15: "b", 5: "g", 13: "c"}


def anim_frames(name, colour):
    """the 3 frames of an animated card, 16 rows x 6 colours each"""
    if name == "FLAME":
        return [paint(f, {}) for f in FLAME_FRAMES]
    return [paint(f, {"X": POTION_LETTER[colour]}) for f in FLASKS[name]]


def convert(rows, letter):
    """an 8x8 Intellivision card (8 row bytes) drawn in colour letter
    `letter` -> 16 rows x 6 colours"""
    return [[px_of(letter, x, y) if any(rows[y // 2] & (0x80 >> s) for s in g) else 0
             for x, g in enumerate(GROUPS8)] for y in range(16)]


def floor_edge():
    """per line, the first pixel of a floor that begins in a card (6: none)"""
    return [sh[0] if sh else 6 for sh in floor_shape("FLOOR_LE")]


def side_foot(colour):
    """the lowest part of a wall's side, to go over the floor right of the
    wall: down to the slanted edge where a floor begins, a dark seam between
    the two.  Lines and pixels from floor_edge() on are the floor's"""
    side = card("SIDE_O", colour)
    return [[p if e == 6 or x < e - 1 else 0 for x, p in enumerate(row)]
            for row, e in zip(side[:12], floor_edge())] + [[0] * 6] * 4


def side_top():
    """per line, the first pixel of a wall's side under the end of the floor
    on top of it: up to the floor's slanted end, a dark seam between the two
    (6: none)"""
    return [6 if y < 2 else sh[1] + 2 if sh else 1 for y, sh in enumerate(floor_shape("FLOOR_RE"))]


def raised_card(name, colour):
    """see RAISED.  Seams are a dark pixel wide: on the right that is the
    slab's side"""
    ground = card("FLOOR_M", colour)
    slab = card(RAISED[name], colour)[2:] + [[0] * 6] * 2
    edge = floor_edge()
    edge = [max(edge[2:4])] * 2 + edge[2:] + [0] * 2        # (none above its back edge)
    end = name[-2:]
    out = []
    for y in range(16):
        lo, up = edge[y], edge[y + 2]
        row = []
        for x in range(6):
            if end in ("LS", "LE"):
                p = slab[y][x] if x >= up else ground[y][x] if end == "LS" and x < up - 1 else 0
            elif end in ("RS", "RE"):
                p = slab[y][x] if x < up else ground[y][x] if end == "RS" and x >= lo else 0
            else:
                p = slab[y][x]
            row.append(p)
        out.append(row)
    return out


def card(name, colour):
    """16 rows x 6 colours for the Intellivision card `name` drawn in
    Intellivision colour `colour` (or a palette letter)"""
    if name in RAISED:
        return raised_card(name, colour)
    if name == "SIDE_F":
        return side_foot(colour)
    if name in HIT_POINTS:
        return paint(HIT_POINTS[name], {"X": INTV2LETTER[colour]})
    if name in ("LOOSE_LE", "DEBRIS_LE"):
        # a loose floor, or rubble, with nothing on its left
        return [[p if x >= e else 0 for x, p in enumerate(row)]
                for row, e in zip(card(name[:-3], colour), floor_edge())]
    if "/" in name:
        return overlay(*name.split("/"), colour)
    if name in ANIMATED:
        return anim_frames(name, colour)[0]
    if name in CARDS:
        rows, pal = CARDS[name]
        return paint(rows, pal)
    if name in FLOOR_SHAPES:
        tex = paint(FLOOR_M, FLOOR_PAL)
        shape = floor_shape(name)
        out = [[tex[y][x] if shape[y] and shape[y][0] <= x <= shape[y][1] else 0
                for x in range(6)] for y in range(16)]
        if name == "LOOSE":
            # cracks where the loose floor's card misses a floor stripe
            fm, lo = intv_rows("FLOOR_M"), intv_rows("LOOSE")
            for y in range(2, 16):
                for x, g in enumerate(GROUPS8):
                    if all(fm[y // 2] & (0x80 >> s) and not lo[y // 2] & (0x80 >> s) for s in g):
                        out[y][x] = 0
        return out
    if name.startswith("@"):
        g = ord(name[1]) - 32
        rows = list(mockup.GROM[g * 8:g * 8 + 8])
    else:
        rows = intv_rows(name)
    return convert(rows, colour if isinstance(colour, str) else INTV2LETTER[colour])


# ---- characters --------------------------------------------------------------
# body part -> how it is drawn: "w" hi-res white (artifact fringes at the
# edges, like most CoCo games), or a solid artifact colour
# ("W": solid white artifact pixels).  Blue vest and turban, white trousers:
# the Intellivision prince's two-tone look, readable against the walls.
PRINCE = {sprites.SKIN: "o", sprites.SHOES: "o", sprites.CLOTH: "b",
          sprites.PANTS: "W", sprites.STEEL: "W"}
PRIORITY = [sprites.SKIN, sprites.STEEL, sprites.SHOES, sprites.CLOTH, sprites.PANTS]


def scale2x(px):
    h, w = len(px), len(px[0])
    out = [[0] * (2 * w) for _ in range(2 * h)]
    for y in range(h):
        for x in range(w):
            p = px[y][x]
            a = px[y - 1][x] if y > 0 else 0
            b = px[y][x + 1] if x < w - 1 else 0
            c = px[y][x - 1] if x > 0 else 0
            d = px[y + 1][x] if y < h - 1 else 0
            e0 = a if c == a and c != d and a != b else p
            e1 = b if a == b and a != c and b != d else p
            e2 = c if d == c and d != b and c != a else p
            e3 = d if b == d and b != a and d != c else p
            out[2 * y][2 * x], out[2 * y][2 * x + 1] = e0, e1
            out[2 * y + 1][2 * x], out[2 * y + 1][2 * x + 1] = e2, e3
    return out


def frame(cv, scheme=PRINCE, outline=True):
    """sprites.py canvas -> (data rows, opaque rows): 64 lines of 24 hi-res
    bits each (3 bytes a line)"""
    big = scale2x(cv.px)                         # 32 x 64 labels
    hi = []                                      # 64 x 24 labels
    for y in range(64):
        row = []
        for j in range(24):
            a, b = j * 4 / 3, (j + 1) * 4 / 3
            cov = {}
            for s in range(32):
                o = min(b, s + 1) - max(a, s)
                if o > 0 and big[y][s]:
                    cov[big[y][s]] = cov.get(big[y][s], 0) + o
            if cov and sum(cov.values()) >= 0.5:
                best = max(cov.values())
                row.append(min((l for l in cov if cov[l] == best), key=PRIORITY.index))
            else:
                row.append(0)
        hi.append(row)
    data, opaque = [], []
    for y in range(64):
        bits, op = [], []
        for p in range(12):
            l0, l1 = hi[y][2 * p], hi[y][2 * p + 1]
            kinds = [scheme[l] for l in (l0, l1) if l]
            if not kinds:
                bits += [0, 0]
            elif all(k == "w" for k in kinds):
                bits += [1 if l0 else 0, 1 if l1 else 0]
            else:
                k = next(k for k in kinds if k != "w")
                bits += {"o": [1, 0], "b": [0, 1], "W": [1, 1]}[k]
            op.append(1 if kinds else 0)
        data.append(bits)
        opaque.append(op)
    if outline:
        # black edge: one artifact pixel left and right, one line above and
        # below
        o2 = [row[:] for row in opaque]
        for y in range(64):
            for x in range(12):
                if opaque[y][x]:
                    continue
                near = any(opaque[y][xx] for xx in range(max(0, x - 1), min(12, x + 2)))
                near = near or (y > 0 and opaque[y - 1][x]) or (y < 63 and opaque[y + 1][x])
                if near:
                    o2[y][x] = 1
        opaque = o2
    # the mask covers whole artifact pixels, so mirroring by pixel pairs works
    return data, [[b for p in row for b in (p, p)] for row in opaque]


def pack_bits(bits):
    out = []
    for i in range(0, len(bits), 8):
        v = 0
        for b in bits[i:i + 8]:
            v = (v << 1) | b
        out.append(v)
    return out


def card_bytes(c):
    """16 x 6 colours -> 64 bytes: 16 lines x 2 bytes starting on a byte,
    then 16 x 2 starting half a byte in (odd card columns)"""
    even, odd = [], []
    for row in c:
        v = 0
        for p in row:
            v = (v << 2) | p                  # 12 bits
        even += [(v >> 4) & 0xFF, (v << 4) & 0xF0]
        odd += [(v >> 8) & 0x0F, v & 0xFF]
    return tuple(even + odd)


def bits_to_pairs(bits):
    return [(bits[2 * p] << 1) | bits[2 * p + 1] for p in range(len(bits) // 2)]
