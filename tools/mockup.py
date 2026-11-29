#!/usr/bin/env python3
"""Render an Intellivision-accurate mock-up of a room (160x96, 20x12 cards)
using the real card art and sprite frames.  Used for design previews."""
import os, sys
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gfx_bg
import sprites

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PAL = [(0, 0, 0), (0, 45, 255), (255, 61, 16), (201, 207, 171), (56, 107, 63),
       (0, 167, 86), (250, 234, 80), (255, 252, 255), (189, 172, 200), (36, 184, 255),
       (255, 180, 31), (84, 110, 0), (255, 78, 87), (164, 150, 255), (117, 204, 128),
       (181, 26, 88)]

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

THEMES = {
    "dungeon": dict(bg=0, wall=3, floor=9, side=4, pillar=3, pback=11, back=4, gate=8),
    "palace":  dict(bg=1, wall=7, floor=6, side=13, pillar=7, pback=13, back=13, gate=8),
}

BAND = set("_|~^GgPDhLxfsCErk")


def render_room(room, theme="dungeon", status=None):
    """room: 3 strings of 10 tiles, 2 chars each (type char + modifier)."""
    th = THEMES[theme]
    tc = gfx_bg.THEMES[THEME_IDX[theme]]     # slot -> bitmap name
    grid = [[None] * 20 for _ in range(12)]

    def put(cr, cc, name, color):
        if 0 <= cr < 12 and 0 <= cc < 20:
            grid[cr][cc] = (name, color)

    def T(r, c):
        if 0 <= c < 10:
            return room[r][c * 2]
        return '_'

    for r in range(3):
        for c in range(10):
            t = T(r, c); m = room[r][c * 2 + 1]
            R = r * 4; C = c * 2
            if m == 'b':
                put(R + 1, C, "BW_J", th["back"]); put(R + 2, C + 1, "BW_N", th["back"])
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
                for k, slot in enumerate(("PTOP", "PSHAFT", "PSHAFT", "PBOT")):
                    put(R + k, C, tc[slot], th["pillar"])
                for k in range(3):
                    put(R + k, C + 1, tc["PBACK"], th["pback"])
                put(R + 3, C + 1, "FLOOR_LE", th["floor"])
            elif t == '^':
                put(R + 2, C, "SPIKE_HI", 7); put(R + 2, C + 1, "SPIKE_HI", 7)
            elif t in 'Gg':
                put(R, C + 1, "GATE_F", th["gate"]); put(R + 1, C + 1, "GATE_F", th["gate"])
                put(R + 2, C + 1, "GATE_4", th["gate"])
            elif t == 'h':
                put(R + 2, C, "POTION_S", 2)
            elif t == 'L':
                put(R + 2, C, "POTION_B", 15)
            elif t == 's':
                put(R + 2, C, "SWORD_L", 7); put(R + 2, C + 1, "SWORD_R", 7)
            elif t == 'k':
                put(R + 2, C + 1, "BONES", 8)
            elif t == 'C':
                put(R, C + 1, "SLC_TO", 7); put(R + 2, C + 1, "SLC_BO", 7)
            elif t == 'E':
                put(R, C, "ARCH_L", th["wall"]); put(R, C + 1, "ARCH_R", th["wall"])
                put(R + 1, C, "DOOR_POST", th["wall"]); put(R + 1, C + 1, "STAIRS_B", th["wall"])
                put(R + 2, C, "STAIRS_A", th["wall"])
            if m == 't':
                put(R + 1, C, "FLAME", 10); put(R + 2, C, "TBASE", 11)
            if m == 'w':
                put(R + 1, C, "WIN_TL", 13); put(R + 1, C + 1, "WIN_TR", 13)
                put(R + 2, C, "WIN_BL", 13); put(R + 2, C + 1, "WIN_BR", 13)
    # spills: floor band right ends and wall side faces
    for r in range(3):
        for c in range(9):
            t = T(r, c); n = T(r, c + 1)
            R = r * 4; C = (c + 1) * 2
            if t in BAND and n not in BAND and n != '#':
                if grid[R + 3][C] is None or grid[R + 3][C][0].startswith("BW"):
                    put(R + 3, C, "FLOOR_RE", th["floor"])
            if t == '#' and n != '#':
                for k in range(4):
                    if grid[R + k][C] is None or grid[R + k][C][0].startswith("BW"):
                        put(R + k, C, "SIDE_B" if k == 3 else ("SIDE_E", "SIDE_O")[k % 2], th["side"])

    for cc in range(20):
        grid[0][cc] = None
    if status:
        hp, maxhp, text = status
        for i in range(maxhp):
            grid[0][i] = ("HP_FULL", 2 if i < hp else 0)   # lost: black
        col = 20 - len(text)
        for i, ch in enumerate(text):
            grid[0][col + i] = ("@" + ch, 7)

    img = Image.new("RGB", (160, 96), PAL[th["bg"]])
    px = img.load()
    for cr in range(12):
        for cc in range(20):
            cell = grid[cr][cc]
            if not cell:
                continue
            name, color = cell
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
    room = [
        "#.#.__|.__..____t__#.",
        "#.#.__..~.__G._._.#.",
        "__h.__|.__^.__..s.__",
    ]
    room = [
        "#.#._.t_.._.|._.t_.b._.b",
        "#.#.__..~.__G.__..__#.",
        "__h.__|.__^.__.bs.__..",
    ]
    rooms = {
        "dungeon": [
            "____|.__t.__..##__..",
            "##..__|.__G.____.b##",
            "____h.~.__^.__..s.__",
        ],
        "palace": [
            "__..|.__w.______|.__",
            "##..__C.__P.__w.__##",
            "__L.__|.__..E.______",
        ],
    }
    imgs = []
    for theme, rm in rooms.items():
        im = render_room(rm, theme, status=(3, 4, "60 MIN"))
        draw_sprite(im, "STAND", 2 * 16 + 8, FY(0), 10, 7)
        draw_sprite(im, "RUN3", 6 * 16 + 4, FY(1), 10, 7)
        draw_sprite(im, "GUARD", 3 * 16 + 4, FY(2), 10, 7)
        draw_sprite(im, "GUARD", 5 * 16 + 2, FY(2), 2, 6, left=True)
        draw_sprite(im, "HANG", 8 * 16 + 4, FY(1) - 9, 10, 7)
        imgs.append(frame_on_tv(im, 4))
    W = max(i.width for i in imgs)
    out = Image.new("RGB", (W, sum(i.height for i in imgs) + 20), (40, 40, 40))
    y = 0
    for i in imgs:
        out.paste(i, (0, y)); y += i.height + 20
    out.save(os.path.join(ROOT, "build", "mockup.png"))
    print("ok")
