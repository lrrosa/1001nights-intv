#!/usr/bin/env python3
"""
1001 Nights Adventure, CoCo port -- how a room is drawn.

The Python twin of src/render.s: which card goes in each of a tile's 8 cells
(4 card rows x 2 columns), from the tile, its left neighbour, the tile under
a wall on its left, and the state of traps and doors (the Intellivision's
RENDER_TILE and DRAW_SPILL).  mkdata.py takes the card slots from here;
checkrooms.py compares every room with what the CoCo draws.

    python coco/tools/render.py     checks the rules against the
                                    Intellivision's (tools/mockup.py) in
                                    every room of every level
"""
import os, random, sys

HERE = os.path.dirname(os.path.abspath(__file__))
COCO = os.path.dirname(HERE)
ROOT = os.path.dirname(COCO)
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(ROOT, "tools"))
import cocoart         # noqa: E402
import gfx_bg          # noqa: E402
import levels          # noqa: E402
import mockup          # noqa: E402
from levels import *   # noqa: E402,F401,F403  (T_xxx)

THEMES = ["dungeon", "palace", "tower"]
NUM_LEVELS = 12

# Card slots: 32 bytes each, a card (6 pixels x 16 lines) at the bits of its
# screen column: left cards of a tile start on a byte, right ones half a
# byte in.  (name, side, card, colour); "@ROLE" is the theme's own card, a
# colour name the theme's Intellivision colour.  Frames of an animated card
# follow each other.  First those that every theme has in its own colours,
# then the common ones (SLOTS from NUM_THEMED on).
L, R = 0, 1


def _both(name, card, col):
    return [(name + "_L", L, card, col), (name + "_R", R, card, col)]


SLOTS = [("BLANK", L, None, 0)]
SLOTS += _both("FLOOR", "FLOOR_M", "floor") + _both("LOOSE", "LOOSE", "floor")
SLOTS += _both("DEBRIS", "DEBRIS", "floor") + [("DEBRISLE", L, "DEBRIS_LE", "floor")]
SLOTS += _both("WALLJ", "WALL_J", "wall") + _both("WALLN", "WALL_N", "wall")
SLOTS += _both("SPKINF", "SPK_IN_F/FLOOR_M", "floor") + _both("SPKHALFF", "SPK_HALF_F/FLOOR_M", "floor")
SLOTS += _both("SPKOUTF", "SPK_OUT_F/FLOOR_M", "floor")
SLOTS += [("SLCJAWF", R, "SLC_JAW_F/FLOOR_M", "floor"), ("SLCSHUTF", R, "SLC_SHUT_F/FLOOR_M", "floor"),
          ("FLOORLE", L, "FLOOR_LE", "floor"), ("FLOORRE", L, "FLOOR_RE", "floor"),
          ("PFLOOR", R, "FLOOR_LE", "floor"),
          ("PLATELS", L, "PLATE_LS", "floor"), ("PLATELE", L, "PLATE_LE", "floor"),
          ("PLATEM", R, "PLATE_M", "floor"),
          ("PLATERS", L, "PLATE_RS", "floor"), ("PLATERE", L, "PLATE_RE", "floor"),
          ("LOOSELE", L, "LOOSE_LE", "floor"), ("LOOSEUPLS", L, "LOOSEUP_LS", "floor"),
          ("LOOSEUPLE", L, "LOOSEUP_LE", "floor"), ("LOOSEUPM", R, "LOOSEUP_M", "floor"),
          ("SIDE_E", L, "@WSIDE_E", "side"), ("SIDE_O", L, "@WSIDE_O", "side"),
          ("SIDE_B", L, "@WSIDE_B", "side"), ("SIDE_F", L, "SIDE_F", "side"),
          ("PTOP", L, "@PTOP", "pillar"), ("PSHAFT", L, "@PSHAFT", "pillar"),
          ("PBOT", L, "@PBOT", "pillar"), ("PBACK", R, "@PBACK", "pback"),
          ("DECO_A", L, "@DECO_A", "back"), ("DECO_B", R, "@DECO_B", "back"),
          ("DECO_C", L, "@DECO_C", "back"), ("DECO_D", R, "@DECO_D", "back")]
NUM_THEMED = len(SLOTS)
SLOTS += _both("SPKHALF", "SPK_HALF", 7) + _both("SPKOUT", "SPK_OUT", 7)
# hit points, the prince's and the guard's, each followed by a lost one
SLOTS += _both("HEART", "HP_FULL", 2) + _both("HLOST", "HP_LOST", 2)
SLOTS += _both("GHEART", "HP_FULL", 7) + _both("GHLOST", "HP_LOST", 7)
SLOTS += [("TBASE", L, "TBASE", "pback"),
          ("SWORDL", L, "SWORD_L", 7), ("SWORDR", R, "SWORD_R", 7),
          ("BONES", R, "BONES", 8),
          ("SLCTOP", R, "SLC_TO", 7), ("SLCJAW", R, "SLC_JAW", 7),
          ("SLCSHUT", R, "SLC_TC", 7),
          ("ARCHL", L, "ARCH_L", "wall"), ("ARCHR", R, "ARCH_R", "wall"),
          ("POST", L, "DOOR_POST", "wall"), ("STAIRSA", L, "STAIRS_A", "wall"),
          ("STAIRSB", R, "STAIRS_B", "wall"), ("STAIRSC", R, "STAIRS_C", "wall"),
          ("PANELL", L, "PANEL_L", "wall"), ("PANELR", R, "PANEL_R", "wall"),
          ("GATE", R, "GATE_F", "gate")]
# (in the order of P_HEAL, P_LIFE, P_POISON, P_FLOAT)
for _n, _card, _col in (("FLAME", "FLAME", 10), ("HEAL", "POTION_S", 2), ("LIFE", "POTION_B", 15),
                        ("POISON", "POTION_S", 5), ("FLOAT", "POTION_S", 13)):
    for _f in range(3):
        SLOTS.append((_n if _f == 0 else "%s_%d" % (_n, _f), L, (_card, _f), _col))
SLOT = {s[0]: i for i, s in enumerate(SLOTS)}
POTION_SLOT = ["HEAL", "LIFE", "POISON", "FLOAT"]


def slot_art(i, theme):
    """slot i in a theme: 16 rows x 6 colours"""
    name, side, what, col = SLOTS[i]
    if what is None:
        return [[0] * 6 for _ in range(16)]
    cocoart.set_theme(theme)
    if isinstance(what, tuple):
        return cocoart.anim_frames(what[0], col)[what[1]]
    if what.startswith("@"):
        what = gfx_bg.THEMES[THEMES.index(theme)][what[1:]]
    if isinstance(col, str):
        col = mockup.THEMES[theme][col]
    return cocoart.card(what, col)


def slot_bytes(i, theme):
    b = cocoart.card_bytes(slot_art(i, theme))
    return b[32:] if SLOTS[i][1] == R else b[:32]


def theme_cards(theme):
    """a theme's own cards"""
    return b"".join(bytes(slot_bytes(i, theme)) for i in range(NUM_THEMED))


def common_cards():
    """the cards every theme shares"""
    sets = {b"".join(bytes(slot_bytes(i, th)) for i in range(NUM_THEMED, len(SLOTS))) for th in THEMES}
    if len(sets) != 1:
        raise SystemExit("render.py: a card in the common part of SLOTS depends on the theme")
    return sets.pop()


# ---- levels ------------------------------------------------------------------
# brick patches the CoCo adds to those levels.convert sprinkles (its bricks
# are smaller): this share of the plain wall tiles still free, not beside a
# wall, a pillar or another decoration, nor under a patch
MORE_BRICKS = 0.10


def load(n):
    """level n of the game (more_bricks)"""
    return more_bricks(levels.convert(os.path.join(ROOT, "levels", "level%02d.txt" % n), n), n)


def more_bricks(lv, n):
    """a level as levels.convert gives it, with the CoCo's extra bricks (n:
    its number in the game)"""
    if lv["theme"] not in (0, 1):
        return lv
    b = DECO["b"]
    for ri, tl in enumerate(lv["tiles"]):
        rnd = random.Random(n * 7919 + ri * 131)
        old = tl[:]
        for idx in range(30):
            c = idx % 10
            if c == 0 or old[idx] not in (T_EMPTY, T_FLOOR):
                continue
            lt = old[idx - 1]
            if lt & 15 in (T_WALL, T_PILLAR) or lt >> 4 or tl[idx - 1] >> 4 == b:
                continue
            if c < 9 and old[idx + 1] >> 4:
                continue
            if (idx >= 10 and tl[idx - 10] >> 4 == b) or (idx < 20 and old[idx + 10] >> 4 == b):
                continue
            if rnd.random() < MORE_BRICKS:
                tl[idx] |= b << 4
    return lv


# ---- the rules ---------------------------------------------------------------
BAND = [0, 1, 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0]        # BANDTAB
# types whose modifier is a decoration (for the others it is an id)
DECOR = [1, 1, 0, 0, 1, 1, 0, 0, 0, 0, 1, 0, 0, 1, 1, 0]
GATE_CLOSED = 24


def below(lv, ri, idx):
    """the type of the tile under this one, in the room below for the last row"""
    if idx < 20:
        return lv["tiles"][ri][idx + 10] & 15
    rn = lv["links"][ri][3]
    return lv["tiles"][rn - 1][idx - 20] & 15 if rn else T_EMPTY


def raised(tl, idx, tanim):
    """the floor of this tile stands 2 lines higher: a plate that is up, a
    loose floor that shakes"""
    t, a = tl[idx] & 15, (tanim or {}).get(idx, 0)
    return t in (T_PLATE, T_DROP) and not a or t == T_LOOSE and a & 1 == 1


def tile_cells(lv, ri, idx, tanim=None, gates=None):
    """slot names of the tile's cells, [row * 2 + column].  tanim: tile ->
    its timer (plates, loose floors, spikes; slicers: 2 shut), gates: id ->
    position (24 closed)"""
    tanim, gates = tanim or {}, gates or {}
    tl = lv["tiles"][ri]
    r, c = divmod(idx, 10)
    t, m = tl[idx] & 15, tl[idx] >> 4
    left = tl[idx - 1] & 15 if c else T_FLOOR
    a = tanim.get(idx, 0)
    n = ["BLANK"] * 8
    up = c > 0 and raised(tl, idx - 1, tanim)           # the floor on the left
    begins = not (BAND[left] or left == T_WALL)         # no floor on the left
    if DECOR[t]:
        if m == DECO["t"]:
            n[2], n[4] = "FLAME", "TBASE"
        elif m:
            n[2:6] = ["DECO_A", "DECO_B", "DECO_C", "DECO_D"]
    if BAND[t]:                 # the floor, slanted where it starts
        n[6] = "PLATERS" if up else "FLOORLE" if begins else "FLOOR_L"
        n[7] = "FLOOR_R"
    if t == T_WALL:
        n = ["WALLJ_L", "WALLN_R", "WALLN_L", "WALLJ_R"] * 2
    elif t == T_PILLAR:
        n = ["PTOP", "PBACK", "PSHAFT", "PBACK", "PSHAFT", "PBACK", "PBOT", "PFLOOR"]
    elif t == T_LOOSE:
        if a & 1:
            n[6:] = ["LOOSEUPLE" if begins else "LOOSEUPLS", "LOOSEUPM"]
        else:
            n[6:] = ["LOOSELE" if begins else "LOOSE_L", "LOOSE_R"]
    elif t == T_SPIKES:
        if a == 0:
            n[6:] = ["SPKINF_L", "SPKINF_R"]
        else:
            k = "SPKHALF" if a >= 14 else "SPKOUT"
            n[4:] = [k + "_L", k + "_R", k + "F_L", k + "F_R"]
    elif t in (T_PLATE, T_DROP):
        if not a:
            n[6:] = ["PLATELE" if begins else "PLATELS", "PLATEM"]
    elif t == T_POTION:
        n[4] = POTION_SLOT[m & 3]
    elif t == T_SWORD:
        n[4:6] = ["SWORDL", "SWORDR"]
    elif t == T_SLICER:
        if a == 2:
            n[1] = n[3] = n[5] = "SLCSHUT"
            n[7] = "SLCSHUTF"
        else:
            n[1], n[5], n[7] = "SLCTOP", "SLCJAW", "SLCJAWF"
    elif t == T_EXIT:
        pos = gates.get(m, GATE_CLOSED)
        n[0:2] = ["ARCHL", "ARCHR"]
        n[2:4] = ["PANELL", "PANELR"] if pos >= 8 else ["POST", "STAIRSB"]
        n[4:6] = ["PANELL", "PANELR"] if pos >= 16 else ["STAIRSA", "STAIRSC"]
    elif t == T_DEBRIS:
        n[6:] = ["DEBRISLE" if begins else "DEBRIS_L", "DEBRIS_R"]
    elif t == T_BONES:
        n[5] = "BONES"
    # what the tile on the left spills into this one
    if c and t != T_WALL:
        if left == T_WALL:      # its side, in shadow: down to the ground
            for k in range(4):
                if n[k * 2] in ("BLANK", "DECO_A", "DECO_C"):
                    n[k * 2] = "SIDE_O" if k & 1 else "SIDE_E"
                    if k == 3 and below(lv, ri, idx - 1) != T_WALL:
                        n[k * 2] = "SIDE_B"
        elif BAND[left] and not BAND[t]:
            n[6] = "PLATERE" if up else "FLOORRE"
    if r == 0:                  # the status line
        n[0] = n[1] = "BLANK"
    return n


def room_cells(lv, ri, tanim=None, gates=None):
    """12 rows x 20 columns of slot names (gates: without their bars)"""
    g = [[None] * 20 for _ in range(12)]
    for idx in range(30):
        r, c = divmod(idx, 10)
        for i, s in enumerate(tile_cells(lv, ri, idx, tanim, gates)):
            g[r * 4 + i // 2][c * 2 + i % 2] = s
    return g


# a gate ends aslant, along a crossbar that lies on the floor from its front to
# its back edge.  Lines that each of the card's pixels goes on after the last
# line the gate fills
GATE_END = [10, 10, 8, 5, 3, 0]


def gate_rows(pos, floor):
    """the 58 lines of a gate's column (render.s gate_draw), the last 10 over
    the card `floor`: closed (24) it stands on the floor, open (0) it is out of
    sight.  A position is 2 lines, each of the first 10 is 3"""
    n = 2 * pos - max(0, 10 - pos)          # the lines it fills
    art = cocoart.card("GATE_F", 7)
    out = []
    for y in range(58):
        row = floor[y - 48] if y >= 48 else [0] * 6
        bars = art[(y - n) % cocoart.GATE_PERIOD]
        out.append([b if y - n < end else p for p, b, end in zip(row, bars, GATE_END)])
    return out


# ---- the side of a wall, in the tile on its right -----------------------------
COVERS = (T_WALL, T_PILLAR, T_EXIT)     # what stands in front of a wall's side


def beside_wall(lv, ri, idx):
    """the side of the wall on the left shows behind this tile's own cards"""
    tl = lv["tiles"][ri]
    return idx % 10 > 0 and tl[idx - 1] & 15 == T_WALL and tl[idx] & 15 not in COVERS


def over_wall(lv, ri, idx):
    """the floor that ends at this tile lies on a wall, and its side shows"""
    return below(lv, ri, idx - 1) == T_WALL and below(lv, ri, idx) not in COVERS


def in_front(art, side):
    """a card in front of a wall's side: its black shows the side, but for a
    pixel on each side of its own"""
    return [[p or (0 if any(row[max(0, x - 1):x + 2]) else s) for x, (p, s) in enumerate(zip(row, back))]
            for row, back in zip(art, side)]


def over_floor(name, art, what, edge):
    """what comes from the left over the floor card `name`, down to the
    slanted edge where the floor begins"""
    own = [[x >= e for x in range(6)] for e in edge]
    if name in ("SPKHALFF_L", "SPKOUTF_L"):     # spikes: in front of it, with
        spikes = [[p if p == 3 and y < 10 else 0 for p in row] for y, row in enumerate(art)]
        what = in_front(spikes, what)           # their shaded side (right)
        own = [[o or x > 0 and row[x - 1] for x, o in enumerate(orow)] for row, orow in zip(spikes, own)]
    return [[p if o else f for p, f, o in zip(row, frow, orow)] for row, frow, orow in zip(art, what, own)]


def on_floor(name, art, foot):
    """the foot of a wall's side over the floor card `name`"""
    edge = cocoart.floor_edge()
    if name in ("PLATELS", "LOOSEUPLS"):    # it stands 2 lines higher
        foot, edge = foot[2:] + foot[:2], edge[2:] + [0, 0]
    return over_floor(name, art, foot, edge)


# the left floor cards of the tiles that have their own
OWN_FLOOR = ("LOOSE_L", "LOOSEUPLS", "DEBRIS_L", "SPKINF_L", "SPKHALFF_L", "SPKOUTF_L", "PLATELS")


def on_raised(name, art, end):
    """the end of a raised floor on the left over the floor card `name`: a
    dark seam between the two (PLATERS: the same over a plain floor)"""
    edge = cocoart.floor_edge()
    edge = edge[2:4] + edge[2:]
    if name in ("PLATELS", "LOOSEUPLS"):    # raised too: one front edge
        edge[10:] = [0] * 6
    return over_floor(name, art, end, edge)


def on_side(art, side):
    """the end of a floor, with the side of the wall under it: the stone of
    the side card's last two lines, up to the floor's slanted end"""
    return [[p or (s if x >= e else 0) for x, (p, s) in enumerate(zip(row, side[14 + y % 2]))]
            for y, (row, e) in enumerate(zip(art, cocoart.side_top()))]


_ART = {}
SIDES = ["SIDE_E", "SIDE_O", "SIDE_B"]


def art(name, theme, animph=0):
    """slot `name` in a theme (animated ones: frame animph)"""
    i = SLOT[name]
    if isinstance(SLOTS[i][2], tuple):
        i += animph
    if (theme, i) not in _ART:
        _ART[theme, i] = slot_art(i, theme)
    return _ART[theme, i]


def room_pixels(lv, ri, tanim=None, gates=None, animph=0):
    """the room as the CoCo draws it: 192 lines x 128 colours, the status
    line empty.  gates: id -> position (default: as the level starts)"""
    theme = THEMES[lv["theme"]]
    if gates is None:
        gates = {gid: 0 if op else GATE_CLOSED for gid, (_, _, op, _) in lv["gates"].items()}
    scr = [[0] * 128 for _ in range(192)]

    def put(cr, cc, art):
        for y, row in enumerate(art):
            for x, p in enumerate(row):
                scr[cr * 16 + y][4 + cc * 6 + x] = p
    g = room_cells(lv, ri, tanim, gates)
    for cr in range(12):
        for cc in range(20):
            name, idx = g[cr][cc], cr // 4 * 10 + cc // 2
            card = art(name, theme, animph)
            if not cc & 1 and not (name == "BLANK" or name in SIDES) and beside_wall(lv, ri, idx):
                k = cr & 3
                if k == 3:
                    card = on_floor(name, card, art("SIDE_F", theme))
                else:
                    card = in_front(card, art(SIDES[k & 1], theme))
            elif name in ("FLOORRE", "PLATERE") and over_wall(lv, ri, idx):
                card = on_side(card, art("SIDE_O", theme))
            elif name in OWN_FLOOR and cc and raised(lv["tiles"][ri], idx - 1, tanim):
                card = on_raised(name, card, art("PLATERE", theme))
            put(cr, cc, card)
    for idx, t in enumerate(lv["tiles"][ri]):
        if t & 15 == T_GATE:
            r, c = divmod(idx, 10)
            put(r * 4, c * 2 + 1, gate_rows(gates.get(t >> 4, GATE_CLOSED), art("FLOOR_R", theme)))
            if r == 0:
                put(0, c * 2 + 1, [[0] * 6] * 16)
    return scr


def status_pixels(hp, maxhp, ghp=0, gmaxhp=0):
    """the status line with hit points: 16 lines x 128 colours.  The prince's
    from the left, the guard's from the right (ghp 0: none), lost ones last"""
    cells = {}
    for i in range(maxhp):
        cells[i] = "HEART" if i < hp else "HLOST"
    for i in range(gmaxhp if ghp else 0):
        cells[19 - i] = "GHEART" if i < ghp else "GHLOST"
    scr = [[0] * 128 for _ in range(16)]
    for c, name in cells.items():
        for y, row in enumerate(art(name + "_L", "dungeon")):
            scr[y][4 + c * 6:10 + c * 6] = row
    return scr


# ---- check -------------------------------------------------------------------
def intv_cells(lv, ri):
    """the same grid by the Intellivision's rules (mockup.room_cards)"""
    def strings(rj):
        out = []
        for r in range(3):
            s = list(lv["rooms"][rj][2][r].replace("-", "."))
            for c in range(10):
                t = lv["tiles"][rj][r * 10 + c]
                if DECOR[t & 15] and t >> 4 == DECO["b"]:
                    s[c * 2 + 1] = "b"
            out.append("".join(s))
        return out
    dn = lv["links"][ri][3]
    return mockup.room_cards(strings(ri), THEMES[lv["theme"]],
                             below=strings(dn - 1)[0] if dn else None)


def check():
    rooms = 0
    for n in range(1, NUM_LEVELS + 1):
        lv = load(n)
        th = gfx_bg.THEMES[lv["theme"]]
        for ri in range(len(lv["rooms"])):
            rooms += 1
            ours, theirs = room_cells(lv, ri), intv_cells(lv, ri)
            for cr in range(1, 12):
                for cc in range(20):
                    t = lv["tiles"][ri][cr // 4 * 10 + cc // 2] & 15
                    if t in (T_GATE, T_SPIKES, T_SLICER) and (cc & 1 or t == T_SPIKES):
                        continue        # drawn the CoCo's own way
                    s = SLOTS[SLOT[ours[cr][cc]]][2]
                    if isinstance(s, tuple):
                        s = s[0]
                    if s and s.startswith("@"):
                        s = th[s[1:]]
                    x = theirs[cr][cc]
                    x = x[0] if x else None
                    if t == T_EXIT and lv["gates"][lv["tiles"][ri][cr // 4 * 10 + cc // 2] >> 4][2] == 0:
                        x = s if x in ("DOOR_POST", "STAIRS_A", "STAIRS_B", "STAIRS_C") else x
                    if t in (T_PLATE, T_DROP, T_LOOSE, T_DEBRIS) and cr % 4 == 3 and not cc & 1:
                        # slanted at both ends, whatever is on the left
                        s = {"PLATE_LE": "FLOOR_LE", "LOOSE_LE": "LOOSE", "DEBRIS_LE": "DEBRIS"}.get(s, s)
                        if s == "PLATE_LS" and lv["tiles"][ri][cr // 4 * 10 + cc // 2 - 1] & 15 == T_WALL:
                            s = "FLOOR_LE"
                    if s == "PLATE_RE":
                        s = "FLOOR_RE"
                    if s != x:
                        raise SystemExit("level %d room %d, card %d,%d: %s, the Intellivision has %s"
                                         % (n, ri + 1, cr, cc, s, x))
    print("%d rooms: every card as on the Intellivision" % rooms)


if __name__ == "__main__":
    check()
