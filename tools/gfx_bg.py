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


_FLOOR_M = """
........
#.#.#.#.
#.#.#.#.
#.#.#.#.
#.#.#.#.
#.#.#.#.
#.#.#.#.
########
"""


def _up(art):
    """a floor piece raised by one pixel"""
    rows = art.strip("\n").split("\n")
    return rows[1:] + ["........"]


def _overlay(a, b):
    return "\n".join("".join("#" if "#" in (p, q) else "." for p, q in zip(ra, rb))
                     for ra, rb in zip(a, b))


def _plate_cards():
    """pressure plate: a piece of floor band one pixel higher than the floor,
    cut off from it by a slanted seam on each side (the band's own end
    pieces, as at the edge of a gap).  LS = floor end + raised start,
    M = raised middle, RS = raised end + floor start (drawn in the tile to
    the right of the plate)."""
    le = _band_lend().split("\n")
    re_ = _band_rend().split("\n")
    start = [".." + r[:6] for r in _up(_band_lend())]   # 1 px gap after the floor end
    return (_overlay(re_, start),
            "\n".join(_up(_FLOOR_M)),
            _overlay(_up(_band_rend()), le))


CARDS = [
("FLOOR_M", _FLOOR_M),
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
("PLATE_LS", _plate_cards()[0]),
("PLATE_M", _plate_cards()[1]),
("PLATE_RS", _plate_cards()[2]),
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
# scimitar lying on the floor: grip, straight crossguard and a slim blade
# that curves gently up to a thin point (a wide flared blade with a loop
# guard read as an oil lamp)
("SWORD_L", """
........
........
........
...#....
...#....
########
...#####
...#....
"""),
("SWORD_R", """
........
........
........
.......#
...####.
#####...
###.....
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
# open exit: a flight of stairs rising inside the doorway, bottom left to
# top right, each step a slab with a dark seam under it, between the door
# posts: STAIRS_A (lower-left cell, with the left post) runs on into
# STAIRS_B (upper-right cell, with the right post); under the upper steps
# STAIRS_C carries the lower slabs on to the right post; DOOR_POST is the
# upper-left cell.  (GROM card 192 is the same post, but a GROM card can't
# take the grey wall colour in colour-stack mode: colours 8-15 turn it into
# a coloured-squares card.)
("STAIRS_A", """
#.....##
#.......
#...####
#.......
#.######
#.......
########
#.......
"""),
("STAIRS_B", """
......##
.......#
....####
.......#
..######
.......#
########
.......#
"""),
("STAIRS_C", """
########
.......#
########
.......#
########
.......#
########
.......#
"""),
("DOOR_POST", """
#.......
#.......
#.......
#.......
#.......
#.......
#.......
#.......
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
# skull and a crossed bone lying on the floor (bones tile, drawn in the right
# half so a torch fits on the left).  This slot was the hollow empty-HP
# triangle; lost hit points are now HP_FULL in black (src/game.asm).
("BONES", """
........
........
........
....###.
...#####
#..#.#.#
.#.#####
#.#.#.#.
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
]

# ---------------------------------------------------------------------------
# Per-theme cards.  These GRAM slots are reloaded when a level starts, so the
# same slots show different pieces in each theme.  Every bitmap is stored once
# (TART_xxx); each theme is a list of references, one per slot.
# ---------------------------------------------------------------------------
#
# A theme (THEMES below) names a bitmap for each of 11 roles.  The roles in
# SHARED_ROLES have no slot of their own: each theme points them at a slot
# that already holds the same bitmap, or at XTRA when it is a picture of its
# own (palace pillar base, tower window's lower right).  That fits the three
# themes into 10 slots; the game looks the shared roles up in TH_<ROLE>.
THEME_ROLES = ["PTOP", "PSHAFT", "PBOT", "PBACK",       # pillar: front + back
               "WSIDE_E", "WSIDE_O", "WSIDE_B",        # wall shadow (even/odd/bottom row)
               "DECO_A", "DECO_B", "DECO_C", "DECO_D"] # patch (dungeon, palace) / window (tower)
SHARED_ROLES = ["PBOT", "DECO_D"]
THEME_SLOTS = [r for r in THEME_ROLES if r not in SHARED_ROLES] + ["XTRA"]


def theme_slots(t):
    """theme role dict -> (slot -> bitmap, shared role -> slot)"""
    slots = {s: t[s] for s in THEME_SLOTS if s != "XTRA"}
    where = {}
    for r in SHARED_ROLES:
        same = [s for s in slots if slots[s] == t[r]]
        if same:
            where[r] = same[0]
        else:
            assert "XTRA" not in slots, "two shared roles need XTRA: %r" % t
            slots["XTRA"] = t[r]
            where[r] = "XTRA"
    slots.setdefault("XTRA", slots[THEME_SLOTS[0]])     # unused in this theme
    return slots, where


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
#.#.##..
###.#...
###..#..
###.##..
##.###..
#.##.#..
.#####..
""",
"SIDE_O": """
######..
##.###..
#####.#.
####.##.
###.###.
##..#.#.
#.#.###.
.##.###.
""",
# dungeon / tower pillar: stone blocks with a dotted side face
"STONE_TOP": """
#######.
.#####..
.#####..
#######.
#######.
#######.
#######.
.#####..
""",
# solid inside the silhouette so the character standing behind never shows
# through (MOB priority is per 8-px column and every 0 pixel lets the
# sprite in): no dots, no mortar line across the stone -- the blocks are
# set apart by bevelled corners, a 1-px notch on both edges at each joint
"STONE_SHAFT": """
.#####..
#######.
#######.
#######.
#######.
#######.
#######.
.#####..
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
..####..
..####..
..####..
..####..
..####..
""",
"PAL_SHAFT": """
..####..
..####..
..####..
..####..
..####..
..####..
..####..
..####..
""",
# fluted shaft for the back strip (nothing behind it, so the groove is free)
"PAL_FLUTE": """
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
..####..
..####..
..####..
..####..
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
# bare bricks behind (dungeon): wall stone shapes, outline only
TART["BK_J"] = """
..######
.#......
.#......
.#......
.#......
.#......
..######
........
"""
TART["BK_N"] = """
######..
......#.
......#.
......#.
......#.
......#.
######..
........
"""
# lower course: the same two cards swapped (N, J) -- two half stones, closed
# only where they face each other

_STONE = dict(PTOP="STONE_TOP", PSHAFT="STONE_SHAFT", PBOT="STONE_SHAFT", PBACK="STONE_BACK",
              WSIDE_E="SIDE_E", WSIDE_O="SIDE_O", WSIDE_B="SIDE_B")
_WINDOW = dict(DECO_A="WIN_TL", DECO_B="WIN_TR", DECO_C="WIN_BL", DECO_D="WIN_BR")
THEMES = [   # same order as the level themes: dungeon, palace, tower
    dict(_STONE, DECO_A="BK_J", DECO_B="BK_N", DECO_C="BK_N", DECO_D="BK_J"),
    dict(_STONE, PTOP="PAL_TOP", PSHAFT="PAL_SHAFT", PBOT="PAL_BASE", PBACK="PAL_FLUTE",
         DECO_A="BK_J", DECO_B="BK_N", DECO_C="BK_N", DECO_D="BK_J"),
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
    packed = []
    for t in THEMES:
        assert sorted(t) == sorted(THEME_ROLES), t
        slots, where = theme_slots(t)
        packed.append((slots, where))
        for slot in THEME_SLOTS:
            if slots[slot] not in used:
                used.append(slots[slot])
    lines.append("THEME_TAB:  DECLE   " + ", ".join("TH_LIST%d" % i for i in range(len(THEMES))))
    for i, (slots, _) in enumerate(packed):
        lines.append("TH_LIST%d:   DECLE   " % i + ", ".join("TART_" + slots[slot] for slot in THEME_SLOTS))
    # card number of each shared role, per theme
    for r in SHARED_ROLES:
        lines.append("%-11s DECLE   " % ("TH_" + r + ":") + ", ".join("C_" + where[r] for _, where in packed))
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
