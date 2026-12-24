#!/usr/bin/env python3
"""
1001 Nights Adventure, CoCo port -- data packer (LZ77, unpacked by
src/unpack.s).

A pack is the unpacked size (2 bytes, high first) and a stream of blocks.
Bits are taken from the stream a byte at a time, top bit first; the bytes
of literals and offsets sit between those bit bytes, where they are needed.
Numbers of 1 and more are interlaced Elias gamma codes: from n = 1, bit 1
ends it, bit 0 is followed by a bit to add below (n = 2n + bit).

  the first block is literals; after that a bit tells what comes next
    after literals:  0  the last match's offset again
                     1  a match with a new offset
    after a match:   0  literals
                     1  a match with a new offset
  literals:          gamma(count), the bytes
  same offset:       gamma(length)
  new offset:        gamma(high + 1), the low byte (offset - 1 = high * 256
                     + low), gamma(length - 1)
"""

from functools import lru_cache

MAX_LEN = 4096
MAX_CAND = 96                   # earlier places tried per position


def _gbits(n):
    return 2 * n.bit_length() - 1


GB = [0] + [_gbits(n) for n in range(1, 65536)]


@lru_cache(maxsize=256)         # (the level editor packs the same data again and again)
def pack(data):
    data = bytes(data)
    n = len(data)
    INF = 1 << 60
    # cheapest way (bits, last offset, how it got there) to have packed the
    # first i bytes, ending in literals / in a match
    lit = [(INF, 0, None)] * (n + 1)
    mat = [(INF, 0, None)] * (n + 1)
    where = {}
    mat[0] = (0, 0, None)       # (as if after a match: literals first)
    for i in range(n):
        key = data[i:i + 2]
        cands = where.get(key, [])
        lcost, loff, _ = lit[i]
        mcost, moff, _ = mat[i]
        if mcost < INF:         # literals
            base = mcost + (1 if i else 0)
            for k in range(1, min(n - i, 512) + 1):
                c = base + GB[k] + 8 * k
                if c < lit[i + k][0]:
                    lit[i + k] = (c, moff, ("L", i, k))
        if lcost < INF and loff and loff <= i:      # the same offset again
            k = 0
            while i + k < n and k < MAX_LEN and data[i + k] == data[i + k - loff]:
                k += 1
                c = lcost + 1 + GB[k]
                if c < mat[i + k][0]:
                    mat[i + k] = (c, loff, ("R", i, k))
        src, from_lit = (lcost, True) if lcost < mcost else (mcost, False)
        if i and src < INF:     # a new offset
            best = 1
            for j in reversed(cands[-MAX_CAND:]):
                off = i - j
                k = 2
                while i + k < n and k < MAX_LEN and data[i + k] == data[j + k]:
                    k += 1
                if k > best:
                    ob = src + 1 + GB[((off - 1) >> 8) + 1] + 8
                    for m in range(best + 1, k + 1):
                        c = ob + GB[m - 1]
                        if c < mat[i + m][0]:
                            mat[i + m] = (c, off, ("N", i, m, off, from_lit))
                    best = k
        if len(key) == 2:
            where.setdefault(key, []).append(i)
    # back from the end
    ops = []
    i, in_lit = n, lit[n][0] <= mat[n][0]
    while i > 0:
        how = (lit if in_lit else mat)[i][2]
        ops.append(how)
        if how[0] == "L":
            in_lit = False
        elif how[0] == "R":
            in_lit = True
        else:
            in_lit = how[4]
        i = how[1]
    ops.reverse()

    out = bytearray([n >> 8, n & 255])
    bitpos = [None, 0]          # the bit byte being filled, bits left in it

    def bit(b):
        if not bitpos[1]:
            bitpos[0] = len(out)
            bitpos[1] = 8
            out.append(0)
        bitpos[1] -= 1
        out[bitpos[0]] |= b << bitpos[1]

    def gamma(v):
        for s in range(v.bit_length() - 2, -1, -1):
            bit(0)
            bit(v >> s & 1)
        bit(1)

    for k, op in enumerate(ops):
        if op[0] == "L":
            if k:
                bit(0)
            gamma(op[2])
            out += data[op[1]:op[1] + op[2]]
        elif op[0] == "R":
            bit(0)
            gamma(op[2])
        else:
            bit(1)
            gamma(((op[3] - 1) >> 8) + 1)
            out.append((op[3] - 1) & 255)
            gamma(op[2] - 1)
    assert unpack(out) == data
    return bytes(out)


def unpack(p):
    """what src/unpack.s does"""
    size = p[0] << 8 | p[1]
    pos, bits, left = 2, 0, 0
    out = bytearray()

    def bit():
        nonlocal pos, bits, left
        if not left:
            bits, left = p[pos], 8
            pos += 1
        left -= 1
        return bits >> left & 1

    def gamma():
        v = 1
        while not bit():
            v = v * 2 + bit()
        return v

    off = 0
    while True:
        k = gamma()                             # literals
        out += p[pos:pos + k]
        pos += k
        if len(out) >= size:
            break
        new = bit()
        while True:
            if new:
                hi = gamma() - 1
                off = (hi << 8 | p[pos]) + 1
                pos += 1
                k = gamma() + 1
            else:
                k = gamma()
            for _ in range(k):
                out.append(out[-off])
            if len(out) >= size:
                return bytes(out)
            new = bit()
            if not new:
                break
    return bytes(out)


if __name__ == "__main__":
    import random
    random.seed(1)
    for t in range(300):        # self test
        d = bytes(random.choice(b"ab\0\xff\x55") if random.random() < .9 else random.randrange(256)
                  for _ in range(random.randrange(1, 400)))
        pack(d)
    print("ok")
