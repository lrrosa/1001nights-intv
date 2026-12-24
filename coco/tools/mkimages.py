#!/usr/bin/env python3
"""
Make a disk and a tape image from the build, for emulators and for real
machines (CoCo SDC, FujiNet, a cassette player...):

    python coco/tools/mkimages.py       (build.sh runs it)

coco/build/nights.dsk   Disk BASIC, 35 tracks:  LOADM"NIGHTS":EXEC
coco/build/nights.cas   cassette:               CLOADM:EXEC
"""
import os

HERE = os.path.dirname(os.path.abspath(__file__))
BUILD = os.path.join(os.path.dirname(HERE), "build")
NAME = b"NIGHTS  "
SECTOR, GRANULE = 256, 9 * 256


def blocks(b):
    """a LOADM binary: ([(address, data)], start address)"""
    out, i = [], 0
    while True:
        n, a = b[i + 1] << 8 | b[i + 2], b[i + 3] << 8 | b[i + 4]
        if b[i] == 0xFF:
            return out, a
        out.append((a, b[i + 5:i + 5 + n]))
        i += 5 + n


def disk(b):
    """an empty disk with the file on it.  Track 17 is the directory: sector
    2 the granule table, sectors 3-11 the entries"""
    d = bytearray(b"\xFF" * (35 * 18 * SECTOR))
    n = -(-len(b) // GRANULE)
    fat = [0xFF] * 68
    # the granules nearest to the directory first, as Disk BASIC does
    order = sorted(range(68), key=lambda g: (abs(g // 2 - 16.5), g))[:n]
    for k, g in enumerate(order):
        part = b[k * GRANULE:(k + 1) * GRANULE]
        track = g // 2 + (g >= 34)
        at = (track * 18 + g % 2 * 9) * SECTOR
        d[at:at + len(part)] = part
        fat[g] = order[k + 1] if k + 1 < n else 0xC0 | -(-len(part) // SECTOR)
    track17 = 17 * 18 * SECTOR
    d[track17 + SECTOR:track17 + 2 * SECTOR] = bytes(fat) + bytes(SECTOR - 68)
    last = len(b) % SECTOR or SECTOR
    d[track17 + 2 * SECTOR:track17 + 2 * SECTOR + 32] = \
        NAME + b"BIN" + bytes([2, 0, order[0], last >> 8, last & 255]) + bytes(16)
    return bytes(d)


def tape(b):
    """a cassette file: one piece of memory (the gap between the blocks is
    filled up), as CLOADM reads it"""
    parts, start = blocks(b)
    lo = min(a for a, _ in parts)
    mem = bytearray(max(a + len(p) for a, p in parts) - lo)
    for a, p in parts:
        mem[a - lo:a - lo + len(p)] = p

    def block(kind, data):
        s = bytes([kind, len(data)]) + data
        return b"\x55\x3C" + s + bytes([sum(s) & 255]) + b"\x55"
    leader = b"\x55" * 128
    head = NAME + bytes([2, 0, 0, start >> 8, start & 255, lo >> 8, lo & 255])
    out = leader + block(0, head) + leader
    for i in range(0, len(mem), 255):
        out += block(1, bytes(mem[i:i + 255]))
    return out + block(0xFF, b"")


def make(folder):
    """nights.dsk and nights.cas next to the nights.bin in this folder"""
    with open(os.path.join(folder, "nights.bin"), "rb") as f:
        b = f.read()
    for name, data in (("nights.dsk", disk(b)), ("nights.cas", tape(b))):
        with open(os.path.join(folder, name), "wb") as f:
            f.write(data)


def main():
    make(BUILD)
    print("build/nights.dsk, build/nights.cas")


if __name__ == "__main__":
    main()
