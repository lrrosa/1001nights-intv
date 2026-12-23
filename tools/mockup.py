#!/usr/bin/env python3
"""Render an Intellivision-accurate mock-up of a room (160x96, 20x12 cards)
using the real card art, theme colours and sprite frames.  Used for design
previews.  Draws rooms the way the editor does (editor/static/render.js)."""
import os, re, sys
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gfx_bg
import sprites

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
# jzIntv's palette (same as the editor)
PAL = [(0, 0, 0), (20, 56, 247), (227, 91, 14), (203, 241, 104), (0, 148, 40), (7, 194, 0),
       (255, 255, 1), (255, 255, 255), (200, 200, 200), (35, 206, 195), (253, 153, 24),
       (58, 138, 0), (240, 70, 60), (211, 131, 255), (72, 246, 1), (184, 30, 120)]

CARD = {n: gfx_bg.parse(a) for n, a in gfx_bg.CARDS}
CARD.update({n: gfx_bg.parse(a) for n, a in gfx_bg.TART.items()})   # per-theme bitmaps
THEME_IDX = {"dungeon": 0, "palace": 1, "tower": 2}


def _grom():
    """Mattel's grom.bin, else jzIntv's free minigrom.bin (release packages)"""
    for p in (os.path.join(ROOT, "..", "grom.bin"),
              os.path.join(ROOT, "..", "jzintv", "rom", "minigrom.bin")):
        if os.path.exists(p):
            return open(p, "rb").read()
    return bytes(2048)                  # no font: text shows as blanks


GROM = _grom()


def _themecol():
    """theme colours as the game sets them (THEMECOL in src/room.asm)"""
    consts = {}
    for ln in open(os.path.join(ROOT, "src", "consts.asm")):
        m = re.match(r"^(C[A-Z]+)\s+EQU\s+(\d+)", ln)
        if m:
            consts[m.group(1)] = int(m.group(2))
    lines = open(os.path.join(ROOT, "src", "room.asm")).read().split("\n")
    i = next(k for k, l in enumerate(lines) if l.startswith("THEMECOL:"))
    vals = []
    for l in lines[i + 1:]:
        m = re.search(r"DECLE\s+([^;]+)", l)
        if not m:
            break
        vals += [consts[v.strip()] for v in m.group(1).split(",")]
    keys = ["floor", "wall", "side", "pillar", "pback", "back", "gate", "bg"]
    return [dict(zip(keys, vals[k * 8:k * 8 + 8])) for k in range(len(vals) // 8)]


THEMES = dict(zip(THEME_IDX, _themecol()))

BAND = set("_|~^GgPDhLxfsCErk")
POTION = {"h": ("POTION_S", 2), "L": ("POTION_B", 15), "x": ("POTION_S", 5), "f": ("POTION_S", 13)}


def room_cards(room, theme="dungeon", status=None, below=None):
    """the room's 20x12 card grid: each cell is None or (card name, colour,
    deco).  room: 3 strings of 10 tiles, 2 chars each (type char + modifier).
    below: the top row of the room below, if any (a wall that goes on into
    it keeps its shadow down to the bottom edge).
    Also used by the CoCo port (coco/tools/render.py)."""
    th = THEMES[theme]
    sl = gfx_bg.THEMES[THEME_IDX[theme]]     # role -> bitmap name
    grid = [[None] * 20 for _ in range(12)]

    def put(cr, cc, name, color, deco=False):
        if 0 <= cr < 12 and 0 <= cc < 20:
            grid[cr][cc] = (name, color, deco)

    def free(cr, cc):
        g = grid[cr][cc]
        return g is None or g[2]

    def T(r, c):
        if 0 <= c < 10:
            t = room[r][c * 2]
            return '.' if t == '-' else t
        return '_'

    for r in range(3):
        for c in range(10):
            t = T(r, c); m = room[r][c * 2 + 1]
            R = r * 4; C = c * 2
            if m in "bw" and t not in "#|":
                # bare bricks (dungeon, palace) / window (tower): same 2x2 layout
                for (a, b), role in zip(((R + 1, C), (R + 1, C + 1), (R + 2, C), (R + 2, C + 1)),
                                        ("DECO_A", "DECO_B", "DECO_C", "DECO_D")):
                    put(a, b, sl[role], th["back"], deco=True)
            if t in BAND and t != '|':
                lt = T(r, c - 1)
                # as room.asm: a raised plate has a seam only after a floor,
                # and the floor right of a plate starts with its other seam
                left = "PLATE_RS" if lt in "PD" else "FLOOR_M" if (lt in BAND or lt == '#') else "FLOOR_LE"
                if t == '~':
                    put(R + 3, C, "LOOSE", th["floor"]); put(R + 3, C + 1, "LOOSE", th["floor"])
                elif t == 'P' or t == 'D':
                    put(R + 3, C, "PLATE_LS" if lt in BAND else "FLOOR_LE", th["floor"])
                    put(R + 3, C + 1, "PLATE_M", th["floor"])
                elif t == 'r':
                    put(R + 3, C, "DEBRIS", th["floor"]); put(R + 3, C + 1, "DEBRIS", th["floor"])
                else:
                    put(R + 3, C, left, th["floor"]); put(R + 3, C + 1, "FLOOR_M", th["floor"])
            if t == '#':
                for k in range(4):
                    a, b = ("WALL_J", "WALL_N") if k % 2 == 0 else ("WALL_N", "WALL_J")
                    put(R + k, C, a, th["wall"]); put(R + k, C + 1, b, th["wall"])
            elif t == '|':
                for k, role in enumerate(("PTOP", "PSHAFT", "PSHAFT", "PBOT")):
                    put(R + k, C, sl[role], th["pillar"])
                for k in range(3):
                    put(R + k, C + 1, sl["PBACK"], th["pback"])
                put(R + 3, C + 1, "FLOOR_LE", th["floor"])
            elif t == '^':
                put(R + 2, C, "SPIKE_HI", 7); put(R + 2, C + 1, "SPIKE_HI", 7)
            elif t == 'G':
                put(R, C + 1, "GATE_F", th["gate"]); put(R + 1, C + 1, "GATE_F", th["gate"])
                put(R + 2, C + 1, "GATE_4", th["gate"])
            elif t == 'g':
                put(R, C + 1, "GATE_6", th["gate"])
            elif t in POTION:
                put(R + 2, C, *POTION[t])
            elif t == 's':
                put(R + 2, C, "SWORD_L", 7); put(R + 2, C + 1, "SWORD_R", 7)
            elif t == 'k':
                put(R + 2, C + 1, "BONES", 8)
            elif t == 'C':
                put(R, C + 1, "SLC_TO", 7); put(R + 2, C + 1, "SLC_BO", 7)
            elif t == 'E':
                put(R, C, "ARCH_L", th["wall"]); put(R, C + 1, "ARCH_R", th["wall"])
                put(R + 1, C, "DOOR_POST", th["wall"]); put(R + 1, C + 1, "STAIRS_B", th["wall"])
                put(R + 2, C, "STAIRS_A", th["wall"]); put(R + 2, C + 1, "STAIRS_C", th["wall"])
            if m == 't' and t not in "#|":
                put(R + 1, C, "FLAME", 10); put(R + 2, C, "TBASE", th["pback"])
    # spills: floor band right ends and wall side faces
    for r in range(3):
        for c in range(9):
            t = T(r, c); n = T(r, c + 1)
            R = r * 4; C = (c + 1) * 2
            if t in BAND and n not in BAND and n != '#' and free(R + 3, C):
                put(R + 3, C, "FLOOR_RE", th["floor"])
            if t == '#' and n != '#':
                # as room.asm: when the wall goes on below, so does its
                # shadow; otherwise the bottom card has the diagonal edge
                down = T(r + 1, c) if r < 2 else (below[c * 2] if below else '.')
                for k in range(4):
                    if free(R + k, C):
                        role = "WSIDE_B" if k == 3 and down != '#' else ("WSIDE_E", "WSIDE_O")[k % 2]
                        put(R + k, C, sl[role], th["side"])

    for cc in range(20):
        grid[0][cc] = None
    if status:
        hp, maxhp, text = status
        for i in range(maxhp):
            grid[0][i] = ("HP_FULL", 2 if i < hp else 0, False)   # lost: black
        col = 20 - len(text)
        for i, ch in enumerate(text):
            grid[0][col + i] = ("@" + ch, 7, False)
    return grid


def render_room(room, theme="dungeon", status=None, below=None):
    """room: 3 strings of 10 tiles, 2 chars each (type char + modifier);
    below: top row of the room below (see room_cards)."""
    th = THEMES[theme]
    grid = room_cards(room, theme, status, below)
    img = Image.new("RGB", (160, 96), PAL[th["bg"]])
    px = img.load()
    for cr in range(12):
        for cc in range(20):
            cell = grid[cr][cc]
            if not cell:
                continue
            name, color = cell[0], cell[1]
            if name.startswith("@"):
                g = ord(name[1]) - 32
                rows = list(GROM[g * 8:g * 8 + 8])
            else:
                rows = CARD[name]
            for y in range(8):
                for x in range(8):
                    if rows[y] & (0x80 >> x):
                        px[cc * 8 + x, cr * 8 + y] = PAL[color]
    return img


def draw_sprite(img, frame_name, x, feet_y, top_col, bot_col, left=False):
    fr = {n: (cv, a) for n, cv, a in sprites.F}[frame_name]
    cv, a = fr
    px = img.load()
    box_x = x - (15 - a) if left else x - a
    box_y = feet_y - sprites.FEET_ROW
    for y in range(32):
        for xx in range(16):
            if cv.px[y][xx]:
                sx = box_x + (15 - xx if left else xx)
                sy = box_y + y
                if 0 <= sx < 160 and 0 <= sy < 96:
                    px[sx, sy] = PAL[top_col if y < 16 else bot_col]


def frame_on_tv(img, scale=4):
    """Scale and add a border like the real display."""
    big = img.resize((160 * scale, 96 * scale), Image.NEAREST)
    out = Image.new("RGB", (big.width + 16 * scale, big.height + 16 * scale), (0, 0, 0))
    out.paste(big, (8 * scale, 8 * scale))
    return out


if __name__ == "__main__":
    FY = lambda r: 32 * r + 28
    # tiles as in the level files: type + modifier (t torch, b bricks, w window)
    rooms = {
        "dungeon": [
            "## ## __ _t __ __ |. __ .. __",
            "## ## __ ~. __ G. __ _b __ __",
            "__ h. __ |. __ ^. __ s. __ E.",
        ],
        "palace": [
            "__ .. |. __ _w __ __ __ |. __",
            "## .. __ C. __ P. __ _w __ ##",
            "__ L. __ |. __ .. E. __ __ __",
        ],
        "tower": [
            "## __ _t __ |. __ __ _w __ ##",
            "## .. .. __ __ g. __ __ .. ##",
            "## __ k. __ __ r. __ E. __ ##",
        ],
    }
    imgs = []
    for theme, rm in rooms.items():
        im = render_room([r.replace(" ", "") for r in rm], theme, status=(3, 4, "60 MIN"))
        draw_sprite(im, "STAND", 2 * 16 + 8, FY(0), 10, 7)
        draw_sprite(im, "GUARD", 5 * 16 + 2, FY(2), 2, 6, left=True)
        imgs.append(frame_on_tv(im, 4))
    W = max(i.width for i in imgs)
    out = Image.new("RGB", (W, sum(i.height for i in imgs) + 20 * (len(imgs) - 1)), (40, 40, 40))
    y = 0
    for i in imgs:
        out.paste(i, (0, y)); y += i.height + 20
    out.save(os.path.join(ROOT, "build", "mockup.png"))
    print("ok")
