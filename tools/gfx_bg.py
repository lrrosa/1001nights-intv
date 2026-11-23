#!/usr/bin/env python3
"""
1001 Nights Adventure - background card generator.

Cards are drawn as 8x8 ASCII art ('#' = set pixel).  The script emits
src/gfx_bg.asm containing:
    * EQUs  C_<NAME>  = GRAM card number
    * BG_CARDS: packed card data (4 words per card) loaded at BG_FIRST
    * extra animation frames (not loaded at boot) as ANIM_<NAME>
"""
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

BG_FIRST = 18       # cards 0-15 sprites, 16-17 falling slab

def _band_lend():
    rows = ["........"]
    for y in range(1, 7):
        e = 6 - y
        rows.append("".join("#" if (x == e or (x > e and x % 2 == 0)) else "." for x in range(8)))
    rows.append("########")
    return "\n".join(rows)


def _band_rend():
    rows = ["........"]
    for y in range(1, 7):
        e = 5 - y
        rows.append("".join("#" if (x == e or (0 <= x < e and x % 2 == 0)) else "." for x in range(8)))
    rows.append("........")
    return "\n".join(rows)


def _plate(part, x0):
    """raised pressure plate: a striped slab whose flat top stands 4 px above
    the floor band, with long ramps (2 px per row).  part 0 = top card (row
    above the floor), part 1 = floor-row card (shared by both halves)."""
    rows = []
    for r in range(12):
        e = (4, 4, 2, 0)[r] if r < 4 else 0
        line = ""
        for x in range(16):
            if r == 0:
                on = False
            elif r >= 8:                    # the floor under the slab
                on = r == 11 or x % 2 == 0
            elif r == 1:                    # flat top
                on = e <= x <= 14 - e
            elif r < 4:                     # ramps
                on = x in (e, e + 1, 13 - e, 14 - e) or (e < x < 14 - e and x % 2 == 0)
            else:                           # sides and bottom edge
                on = r == 7 or x % 2 == 0
            line += "#" if on else "."
        rows.append(line[x0:x0 + 8])
    if part == 0:
        return "\n".join(["........"] * 4 + rows[0:4])
    return "\n".join(rows[4:12])


CARDS = [
("FLOOR_M", """
........
#.#.#.#.
#.#.#.#.
#.#.#.#.
#.#.#.#.
#.#.#.#.
#.#.#.#.
########
"""),
("FLOOR_LE", _band_lend()),
("FLOOR_RE", _band_rend()),
("WALL_J", """
..######
.#######
.###.###
.#######
.#######
.#####.#
..######
........
"""),
("WALL_N", """
#######.
######.#
########
########
##.#####
########
#######.
........
"""),
("LOOSE", """
........
#.#...#.
#.#.#.#.
..#.#...
#.#.#.#.
#...#.#.
#.#.#.#.
###.####
"""),
("LOOSE_UP", """
#.#...#.
#.#.#.#.
..#.#...
#.#.#.#.
#...#.#.
#.#.#.#.
###.####
........
"""),
("PLATE_TL", _plate(0, 0)),
("PLATE_TR", _plate(0, 8)),
("PLATE", _plate(1, 0)),
("DEBRIS", """
.#...##.
###.####
#.#.#.#.
#.###.#.
#.#.#.#.
###.#.#.
#.#.#.#.
########
"""),
("SPIKE_LO", """
........
........
........
........
........
........
.#...#..
##.#.##.
"""),
("SPIKE_HI", """
........
........
.#...#..
.#...#..
.#.#.#.#
##.#.##.
##.#.##.
##.###.#
"""),
("GATE_F", """
.#.#.#..
.#.#.#..
.#.#.#..
######..
.#.#.#..
.#.#.#..
.#.#.#..
######..
"""),
("GATE_2", """
.#.#.#..
.#.#.#..
........
........
........
........
........
........
"""),
("GATE_4", """
.#.#.#..
.#.#.#..
######..
.#.#.#..
........
........
........
........
"""),
("GATE_6", """
.#.#.#..
.#.#.#..
######..
.#.#.#..
.#.#.#..
.#.#.#..
........
........
"""),
("POTION_S", """
........
........
...##...
...##...
..#..#..
.######.
.######.
..####..
"""),
("POTION_B", """
...##...
...##...
..#..#..
.#....#.
.######.
.######.
.######.
..####..
"""),
("SWORD_L", """
........
........
........
........
........
.#......
##.#####
.#......
"""),
("SWORD_R", """
........
........
........
........
........
........
#######.
........
"""),
# slicer blades in perspective: plates along the floor depth (1:1 slant).
# open: jaws pulled into the ceiling slab (row 0) and the floor (row 2);
# closed: one blade from ceiling to floor (SLC_TC on rows 0 and 1).
("SLC_TO", """
#####...
#####...
###.....
###.....
#.......
#.......
........
........
"""),
("SLC_TC", """
######..
######..
######..
######..
######..
######..
######..
######..
"""),
("SLC_BO", """
....##..
....##..
..####..
..###...
####....
###.....
##......
#.......
"""),
("SLC_BC", """
######..
######..
######..
#####...
####....
###.....
##......
#.......
"""),
("ARCH_L", """
.......#
.....###
...##...
..#.....
.#......
.#......
#.......
#.......
"""),
("ARCH_R", """
#.......
###.....
...##...
.....#..
......#.
......#.
.......#
.......#
"""),
("PANEL_L", """
#.#.#.#.
#.#.#.#.
#.#.#.#.
#######.
#.#.#.#.
#.#.#.#.
#.#.#.#.
#######.
"""),
("PANEL_R", """
.#.#.#.#
.#.#.#.#
.#.#.#.#
.#######
.#.#.#.#
.#.#.#.#
.#.#.#.#
.#######
"""),
("OPEN_L", """
#.......
#.......
#.......
#....###
#....#..
#..###..
#..#....
####....
"""),
("OPEN_R", """
.......#
.......#
###....#
..#....#
..###..#
....#..#
....####
.......#
"""),
("FLAME", """
........
...#....
...##...
..###...
..####..
..###...
...#....
..###...
"""),
("TBASE", """
..####..
..####..
...##...
...##...
...##...
...##...
...#....
........
"""),
("HP_FULL", """
...#....
..###...
.#####..
#######.
........
........
........
........
"""),
("HP_EMPTY", """
...#....
..#.#...
.#...#..
#######.
........
........
........
........
"""),
]


# ---------------------------------------------------------------------------
# Per-theme cards.  These GRAM slots are reloaded when a level starts, so the
# same slots show different pieces in each theme.  Every bitmap is stored once
# (TART_xxx); each theme is a list of references, one per slot.
# ---------------------------------------------------------------------------
THEME_SLOTS = ["PTOP", "PSHAFT", "PBOT", "PBACK",       # pillar: front + back
               "WSIDE_E", "WSIDE_O", "WSIDE_B",        # wall shadow (even/odd/bottom row)
               "DECO_A", "DECO_B", "DECO_C", "DECO_D"] # patch (dungeon) / window


def _cut(art):
    """remove the lower-right triangle (bottom wall-shadow card)"""
    rows = [r for r in art.strip("\n").split("\n")]
    return "\n".join("".join(ch if x <= 7 - y else "." for x, ch in enumerate(r))
                     for y, r in enumerate(rows))


TART = {
# wall shadow: the wall's stone courses seen in perspective -- darker colour,
# mortar lines rising to the right like the slanted floor ends (depth)
"SIDE_E": """
###.###.
###.##..
###.#...
###..#..
###.##..
##.###..
#.####..
.#####..
""",
"SIDE_O": """
######..
######..
#####.#.
####.##.
###.###.
##..###.
#.#.###.
.##.###.
""",
# dungeon / tower pillar: stone blocks with a dotted side face
"STONE_TOP": """
#######.
.###....
#####.#.
#.###...
#####.#.
#####...
.###..#.
......#.
""",
"STONE_SHAFT": """
.###....
#####.#.
#####...
#####.#.
#.###...
#####.#.
.###....
......#.
""",
"STONE_BACK": """
.###....
.###.#..
.###....
.##..#..
.###....
.###.#..
.###....
.....#..
""",
# palace pillar: round column with capital and base
"PAL_TOP": """
########
.######.
..####..
..#.##..
..#.##..
..#.##..
..#.##..
..#.##..
""",
"PAL_SHAFT": """
..#.##..
..#.##..
..#.##..
..#.##..
..#.##..
..#.##..
..#.##..
..#.##..
""",
"PAL_BASE": """
..#.##..
..#.##..
..#.##..
..#.##..
.######.
..####..
.######.
########
""",
# window (palace, tower)
"WIN_TL": """
......##
....##..
...#....
..#..#..
..#.....
.#......
.#...#..
.#......
""",
"WIN_TR": """
##......
..##....
....#...
.#...#..
.....#..
......#.
......#.
......#.
""",
"WIN_BL": """
.#......
.#..#...
.#......
.#......
.#......
.#......
.#######
########
""",
"WIN_BR": """
......#.
......#.
.#....#.
......#.
......#.
......#.
#######.
########
""",
}
TART["SIDE_B"] = _cut(TART["SIDE_O"])
# bare bricks behind (dungeon): wall stone shapes, outline + half-tone inside
TART["BK_J"] = """
..######
.#.#.#.#
.##.#.#.
.#.#.#.#
.##.#.#.
.#.#.#.#
..######
........
"""
TART["BK_N"] = """
######..
.#.#.##.
#.#.#.#.
.#.#.##.
#.#.#.#.
.#.#.##.
######..
........
"""

_STONE = dict(PTOP="STONE_TOP", PSHAFT="STONE_SHAFT", PBOT="STONE_SHAFT", PBACK="STONE_BACK",
              WSIDE_E="SIDE_E", WSIDE_O="SIDE_O", WSIDE_B="SIDE_B")
_WINDOW = dict(DECO_A="WIN_TL", DECO_B="WIN_TR", DECO_C="WIN_BL", DECO_D="WIN_BR")
THEMES = [   # same order as the level themes: dungeon, palace, tower
    dict(_STONE, DECO_A="BK_J", DECO_B="BK_N", DECO_C="BK_J", DECO_D="BK_N"),
    dict(_STONE, PTOP="PAL_TOP", PSHAFT="PAL_SHAFT", PBOT="PAL_BASE", PBACK="PAL_SHAFT", **_WINDOW),
    dict(_STONE, **_WINDOW),
]


# Animation frames (copied into GRAM at runtime)
ANIMS = [
("FLAME", ["""
........
...#....
...##...
..###...
..####..
..###...
...#....
........
""", """
....#...
...#....
..##....
..###...
..###...
..###...
...#....
........
""", """
........
....#...
...##...
...###..
..####..
..###...
...#....
........
"""]),
("POTION_S", ["""
........
........
...##...
...##...
..#..#..
.######.
.######.
..####..
""", """
....#...
........
...##...
...##...
..#..#..
.###.##.
.######.
..####..
""", """
...#....
....#...
...##...
...##...
..#..#..
.##.###.
.######.
..####..
"""]),
("POTION_B", ["""
...##...
...##...
..#..#..
.#....#.
.######.
.######.
.######.
..####..
""", """
...##...
...##...
..#..#..
.#..#.#.
.######.
.###.##.
.######.
..####..
""", """
...##...
...##...
..#..#..
.#.#..#.
.######.
.####.#.
.######.
..####..
"""]),
]

# Falling slab bitmap (16 wide x 6 tall), rows as strings
SLAB = [
"################",
"#.#.#.#.#.#.#.#.",
".#.#.#.#.#.#.#.#",
"################",
"#.......#.......",
"################",
]


def parse(art):
    rows = [r for r in art.strip("\n").split("\n")]
    rows = (rows + ["........"] * 8)[:8]
    out = []
    for r in rows:
        r = (r + "........")[:8]
        v = 0
        for i, ch in enumerate(r):
            if ch == '#':
                v |= 0x80 >> i
        out.append(v)
    return out


def pack(rows):
    return [rows[i] | (rows[i + 1] << 8) for i in range(0, 8, 2)]


def main():
    lines = [";; Generated by tools/gfx_bg.py -- DO NOT EDIT", ""]
    lines.append("BG_FIRST    EQU %d" % BG_FIRST)
    lines.append("BG_COUNT    EQU %d" % len(CARDS))
    for i, (n, _) in enumerate(CARDS):
        lines.append("C_%-10s EQU %d" % (n, BG_FIRST + i))
    th_first = BG_FIRST + len(CARDS)
    lines.append("TH_FIRST    EQU %d" % th_first)
    lines.append("TH_COUNT    EQU %d" % len(THEME_SLOTS))
    for i, n in enumerate(THEME_SLOTS):
        lines.append("C_%-10s EQU %d" % (n, th_first + i))
    last = th_first + len(THEME_SLOTS)
    assert last <= 64, "too many cards: %d" % last
    lines.append("")
    lines.append("BG_CARDS:")
    for n, art in CARDS:
        w = pack(parse(art))
        lines.append("        DECLE   " + ", ".join("$%04X" % v for v in w) + "   ; " + n)
    lines.append("")
    # per-theme slot lists and the shared bitmaps
    used = []
    for t in THEMES:
        assert sorted(t) == sorted(THEME_SLOTS), t
        for slot in THEME_SLOTS:
            if t[slot] not in used:
                used.append(t[slot])
    lines.append("THEME_TAB:  DECLE   " + ", ".join("TH_LIST%d" % i for i in range(len(THEMES))))
    for i, t in enumerate(THEMES):
        lines.append("TH_LIST%d:   DECLE   " % i + ", ".join("TART_" + t[slot] for slot in THEME_SLOTS))
    for n in used:
        w = pack(parse(TART[n]))
        lines.append("TART_%-11s DECLE   " % (n + ":") + ", ".join("$%04X" % v for v in w))
    lines.append("")
    for n, frames in ANIMS:
        lines.append("ANIM_%s:" % n)
        for art in frames:
            w = pack(parse(art))
            lines.append("        DECLE   " + ", ".join("$%04X" % v for v in w))
    lines.append("")
    # slab rows: 16-bit words, left byte in high? store (left<<8)|right
    lines.append("SLAB_ROWS   EQU %d" % len(SLAB))
    lines.append("SLAB_BMP:")
    for r in SLAB:
        v = 0
        for i, ch in enumerate(r):
            if ch == '#':
                v |= 0x8000 >> i
        lines.append("        DECLE   $%04X" % v)
    with open(os.path.join(ROOT, "src", "gfx_bg.asm"), "w") as f:
        f.write("\n".join(lines) + "\n")
    print("bg cards:", len(CARDS), "+ theme slots:", len(THEME_SLOTS), "last card:", last - 1,
          "| theme bitmaps:", len(used))


if __name__ == "__main__":
    main()
