#!/usr/bin/env python3
"""
Art preview for the CoCo port, without the emulator: a level's rooms drawn
with the CoCo cards (coco/tools/cocoart.py, render.py) and a few prince
frames in them, plus a strip of character frames.  Writes
coco/build/artsheet.png and coco/build/artframes.png.

    python coco/tools/artsheet.py [--level=N] [room ...]
"""
import os, sys
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
COCO = os.path.dirname(HERE)
ROOT = os.path.dirname(COCO)
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(ROOT, "tools"))
import cocoart          # noqa: E402
import render           # noqa: E402
import sprites          # noqa: E402

FR = {n: (cv, a) for n, cv, a in sprites.F}


def put(scr, name, x, feet_y, left=False):
    """frame `name` with its feet at Intellivision (x, feet_y), as the
    engine draws it"""
    cv, a = FR[name]
    data, opq = cocoart.frame(cv)
    bx = x - (15 - a) if left else x - a
    sx = 4 + (3 * bx) // 4
    top = 2 * (feet_y - sprites.FEET_ROW)
    for y in range(64):
        d = cocoart.bits_to_pairs(data[y])
        m = cocoart.bits_to_pairs(opq[y])
        if left:
            d, m = d[::-1], m[::-1]
        for p in range(12):
            if m[p] and 0 <= top + y < 192 and 0 <= sx + p < 128:
                scr[top + y][sx + p] = d[p]


def to_image(scr, scale=2):
    img = Image.new("RGB", (256, 192))
    px = img.load()
    for y in range(len(scr)):
        for x in range(len(scr[0])):
            px[2 * x, y] = px[2 * x + 1, y] = cocoart.RGB[scr[y][x]]
    return img.resize((256 * scale, 192 * scale), Image.NEAREST)


def main():
    lv = 1
    for a in sys.argv[1:]:
        if a.startswith("--level="):
            lv = int(a.split("=")[1])
    rooms = [int(a) for a in sys.argv[1:] if not a.startswith("--")] or [1, 2, 4, 10]
    level = render.load(lv)
    W, H = 512, 384
    cols = 2
    nrow = (len(rooms) + cols - 1) // cols
    sheet = Image.new("RGB", (cols * (W + 10) + 10, nrow * (H + 26) + 10), (50, 50, 50))
    d = ImageDraw.Draw(sheet)
    for i, rn in enumerate(rooms):
        scr = render.room_pixels(level, rn - 1)
        put(scr, "STAND", 40, 92)
        put(scr, "RUN3", 100, 92, left=True)
        put(scr, "RUN6", 120, 28)
        x, y = 10 + (i % cols) * (W + 10), 10 + (i // cols) * (H + 26)
        d.text((x, y), "room %d" % rn, fill=(255, 255, 255))
        sheet.paste(to_image(scr), (x, y + 14))
    out = os.path.join(COCO, "build", "artsheet.png")
    os.makedirs(os.path.dirname(out), exist_ok=True)
    sheet.save(out)

    names = ["STAND", "TURN", "BUMP", "RS1", "RS3", "RS5", "RUN1", "RUN2", "RUN3",
             "RUN4", "RUN5", "RUN6", "STOP1", "STOP3", "STOP5", "CROUCH2", "JUMPAIR", "GUARD"]
    S = 3
    fimg = Image.new("RGB", (len(names) * 28 * S, 64 * S), (60, 60, 60))
    for i, n in enumerate(names):
        scr = [[0] * 128 for _ in range(192)]
        put(scr, n, 8, 28)
        im = to_image(scr, 1).crop((0, 0, 28, 64))
        fimg.paste(im.resize((28 * S, 64 * S), Image.NEAREST), (i * 28 * S, 0))
    fimg.save(os.path.join(COCO, "build", "artframes.png"))
    print(out)


if __name__ == "__main__":
    main()
