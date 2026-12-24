#!/usr/bin/env python3
"""
1001 Nights Adventure, TRS-80 Color Computer port -- data generator.

Builds coco/src/data.s and data_hi.s (asm6809) from the Intellivision
sources, so the levels, the character frames, the animation sequences, the
sounds and the texts stay one source (the level editor calls generate() with
levels of its own):

  * levels: levels/levelNN.txt (tools/levels.py), each one a block of tiles,
    links, gates, guards (LV_PARTS below), packed (pack.py)
  * cards: tools/render.py's slots, a set for each theme, packed.  A card is
    6 px x 16 lines of the CoCo's 128x192 4-colour (artifact) screen
  * frames: tools/sprites.py frames (16x32, body-part labels), redrawn by
    cocoart.frame as 12 px x 64 lines with an outline mask, empty lines
    trimmed
  * sequences: src/seq.asm; sound effects and the tune: src/sound.asm
  * texts: src/text.asm (the title and the help are the CoCo's own), the
    text font: font.py, the title's letters: tools/gfx_font.py

Screen geometry: the room (10 tiles of 16 px = 160 px) becomes 120 px wide,
x_screen = 4 + floor(x * 3 / 4); every Intellivision line is 2 CoCo lines.
"""
import os, re, sys

HERE = os.path.dirname(os.path.abspath(__file__))
COCO = os.path.dirname(HERE)
ROOT = os.path.dirname(COCO)
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(ROOT, "tools"))
import cocoart         # noqa: E402
import font            # noqa: E402
import gfx_font        # noqa: E402
import levels          # noqa: E402
import pack            # noqa: E402
import render          # noqa: E402
import sprites         # noqa: E402

SEQ_ROOTS = ["SEQ_STAND", "SEQ_TURN", "SEQ_BUMP", "SEQ_RUNSTART",
             "SEQ_RUNSTOP", "SEQ_RUNTURN", "SEQ_CSTEP", "SEQ_CROUCH",
             "SEQ_STANDUP", "SEQ_SJUMP", "SEQ_RJUMP", "SEQ_JUMPUP", "SEQ_HANG",
             "SEQ_CLIMBUP", "SEQ_CLIMBDN", "SEQ_FALL", "SEQ_LANDSOFT",
             "SEQ_LANDHARD", "SEQ_DIE", "SEQ_DRINK", "SEQ_PICKUP", "SEQ_EXIT",
             "SEQ_DRAW", "SEQ_GUARD", "SEQ_GTURN", "SEQ_ADV", "SEQ_RET",
             "SEQ_STRIKE", "SEQ_BLOCKED", "SEQ_PARRY", "SEQ_HIT", "SEQ_SHEATHE",
             "SEQ_GSTRIKE"]

# guard behaviour per skill (guard.asm AITAB): strike, restrike, block,
# impaired block, advance (chances out of 256, 256 = always) and refract
AITAB = [(48, 0, 0, 0, 256, 33), (66, 0, 150, 75, 154, 33),
         (48, 5, 200, 100, 154, 33), (48, 5, 200, 100, 256, 17),
         (66, 20, 200, 100, 154, 17), (31, 175, 256, 145, 256, 17),
         (38, 150, 256, 175, 66, 17), (38, 256, 256, 145, 256, 17)]
# guard colours by kind (1-4 by skill, 6 strong, 7 the sorcerer), as char.asm
# KINDCOL: the prince's colours 0-3 (black, blue clothes, orange skin, white
# trousers) become these
KINDMAP = [(0, 1, 2, 3), (0, 3, 2, 1), (0, 2, 2, 1), (0, 1, 2, 1), (0, 3, 2, 2),
           (0, 3, 2, 1), (0, 2, 2, 3), (0, 3, 2, 3)]

# ---- memory ------------------------------------------------------------------
# the .bin carries the high data at $0E00 (in the screen buffers, free at
# load time): the frames with their pixels only, then the packs.  At start
# the game works out the outline masks and puts the frames from $8000 up
# (FRAME_TAB at $BF00, the CPU vectors at $BFF2: the frames go on at $C000),
# then the packs from PACKS_AT up; the current theme's cards end right below
# the tables at $FB00
HI_ROOM = 0x4C00 - 0x0E00
FRAME_TAB_AT = 0xBF00
CARDS_AT = 0xFB00 - 32 * len(render.SLOTS)
# the level being played (level_block): its parts and their sizes, enough for
# the biggest level that tools/levels.py takes
LV_AT = 0xC280
MAX_ROOMS, MAX_LOOSE = 31, 32
LV_PARTS = [("lv_rooms", 1), ("lv_start", 1), ("lv_sidx", 1), ("lv_sdir", 1), ("lv_skill", 1),
            ("lv_flags", 1), ("lv_theme", 1), ("lv_name", 1 + 20 + 1),
            ("LANDS", MAX_LOOSE * 4 + 1), ("GATE_INFO", 16 * 3), ("ROOM_LINKS", MAX_ROOMS * 4),
            ("GUARD_ROOMS", MAX_ROOMS), ("ROOM_TILES", MAX_ROOMS * 30)]     # (this order packs best)
# after it: what the game keeps for the room (render.s), noise bytes
# (sound.s), the screens' data (screen_data), the packs
CELLS_AT = LV_AT + sum(size for _, size in LV_PARTS)    # 240: the card in each cell
ROOMRAM_AT = CELLS_AT + 240     # 321: lists of the room's tiles, SLAB_PAT the last
RNDBUF_AT = ROOMRAM_AT + 321    # 2K
SCRDATA_AT = RNDBUF_AT + 0x800


class DataError(Exception):
    """something the CoCo has no room for, or that it cannot do"""


def outline_mask(pix):
    """the opaque mask main.s expand_frames works out from a frame's pixel
    lines (3 bytes each): every non-black artifact pixel, one more left and
    right, and one line above and below"""
    def nz(b):
        t = (b | (b >> 1)) & 0x55
        return t | (t << 1)
    n = [0] + [(nz(a) << 16) | (nz(b) << 8) | nz(c) for a, b, c in pix] + [0]
    out = []
    for k in range(1, len(n) - 1):
        m = n[k] | ((n[k] << 2) & 0xFFFFFF) | (n[k] >> 2) | n[k - 1] | n[k + 1]
        out.append([(m >> 16) & 255, (m >> 8) & 255, m & 255])
    return out


def bandtab():
    """room.asm's BANDTAB: which tile types have a floor band"""
    for ln in open(os.path.join(ROOT, "src", "room.asm")):
        if ln.startswith("BANDTAB:"):
            return [int(v) for v in ln.split("DECLE")[1].split(";")[0].split(",")]
    raise SystemExit("room.asm: no BANDTAB")


# ---- levels ------------------------------------------------------------------
MAX_LEVELS = 64                 # game.s load_level: LPACKS by a signed byte


def missing_letters(name):
    """what a level's name has and the CoCo's font does not: it shows blank"""
    return "".join(sorted(set(name) - set(font.glyphs())))


def level_block(lv):
    """a level (render.load) as the game plays it, LV_PARTS: rooms, start
    (room, tile, facing left), guard skill, flags (1 keeps the sword, 2 the
    sorcerer), theme; the name (text column, letters, 0); per loose floor:
    room, tile, and where it lands: room (0 nowhere), tile; 0 ends; per gate
    id: room (0 none), tile, 1 exit door | $80 open; per room its left,
    right, upper, lower neighbour (0 none); per room its guard (0 none, tile
    + 1, $80 facing left, $40 strong); per room 30 tiles (type | modifier <<
    4), only the rooms there are"""
    name = lv["name"].encode("ascii")
    gates = [0] * 48
    for gid, (rn, idx, op, ch) in lv["gates"].items():
        gates[gid * 3:gid * 3 + 3] = [rn, idx, (1 if ch == "E" else 0) | (0x80 if op else 0)]
    parts = dict(
        lv_rooms=[len(lv["rooms"])], lv_start=[lv["start"][0]], lv_sidx=[lv["start"][1]], lv_sdir=[lv["start"][2]],
        lv_skill=[lv["guard"]], lv_flags=[lv["flags"]], lv_theme=[lv["theme"]],
        lv_name=bytes([(20 - len(name)) // 2]) + name,
        LANDS=[v for src, land in lv["objs"] if lv["tiles"][(src >> 8) - 1][src & 255] & 15 == levels.T_LOOSE
               for v in (src >> 8, src & 255, land >> 8, land & 255)],
        GATE_INFO=gates, ROOM_LINKS=[v for ln in lv["links"] for v in ln], GUARD_ROOMS=lv["guards"],
        ROOM_TILES=[v for tl in lv["tiles"] for v in tl])
    b = b""
    for part, size in LV_PARTS:
        p = bytes(parts[part])
        assert len(p) <= size, part
        b += p if part == "ROOM_TILES" else p.ljust(size, b"\0")
    return b


# ---- texts, font, title, tune -------------------------------------------------
# text colours: a mask for each line of a letter (screens.s TEXT_COL)
WHITE, GOLD, BLUE, ORANGE, TITLE_GOLD = range(5)
TEXT_COLS = [[0xFF] * 8,
             [0xFF, 0xFF, 0xEE, 0xBB, 0xAA, 0xAA, 0xAA, 0xAA],
             [0xFF, 0xFF, 0xDD, 0x77, 0x55, 0x55, 0x55, 0x55],
             [0xAA] * 8,
             [0xEE, 0xBB, 0xAA, 0xAA, 0xAA, 0xAA, 0xAA, 0xAA]]
INTV_TEXT_COL = {7: WHITE, 6: GOLD, 5: BLUE, 3: ORANGE, 2: ORANGE}
# what differs from the Intellivision's: its buttons are keys here
OWN_TEXTS = {
    "TXT_TITLE": [(6, "A tale of Baghdad", GOLD), (8, "PRESS ANY KEY", BLUE),
                  (10, font.COPYRIGHT + " L.R. da Rosa '26", ORANGE)],
    "TXT_HELP": [(0, "HOW TO PLAY", GOLD), (2, "ARROWS: run, turn", WHITE),
                 (3, "UP: jump up, climb", WHITE), (4, "DOWN: crouch/descend", WHITE),
                 (5, "SHIFT: jump", WHITE), (6, "SPACE: step, grab,", WHITE),
                 (7, "take, strike", WHITE), (8, "SWORD UP: parry", WHITE),
                 (10, "P: pause", BLUE), (11, "C: swap colors", BLUE)],
    "MSG_CONT": "Press SPACE",
}


def texts():
    """src/text.asm: name -> [(row * 20 + column, colour, text)] for the
    screens, (column, text) for the messages"""
    out, name = {}, None
    for ln in open(os.path.join(ROOT, "src", "text.asm")):
        m = re.match(r"^([A-Z_0-9]+):(.*)$", ln)
        if m:
            name, ln = m.group(1), m.group(2)
            out[name] = []
        m = re.search(r"DECLE\s+(-?\d+)(?:,\s*(\d+))?", ln)
        if m:
            at = (int(m.group(1)), m.group(2) and int(m.group(2)))
        m = re.search(r'STRING\s+"([^"]*)"', ln)
        if m:
            if name.startswith("MSG_"):
                out[name] = (at[0], m.group(1))
            else:
                out[name].append((at[0], INTV_TEXT_COL[at[1]], m.group(1)))
    for k, v in OWN_TEXTS.items():
        if isinstance(v, str):
            out[k] = ((20 - len(v)) // 2, v)
        else:
            out[k] = [(r * 20 + (20 - len(t)) // 2, c, t) for r, t, c in v]
    return out


# a pass of the music loop (sound.s mus_wait) takes 80 cycles, MUS_PASS with
# its share of the work done every field (tools/checktune.py measures it); a
# voice's phase (16 bits) goes round once per period.  PSG: f = 1789772 /
# (16 * period)
MUS_PASS = 82.73


def tune():
    """src/sound.asm TUNE_TITLE -> the notes' phase steps, and the tune:
    melody note, bass note (0 none), fields; 0 fields: again"""
    src = open(os.path.join(ROOT, "src", "sound.asm")).read()
    per = {m.group(1): int(m.group(2)) for m in re.finditer(r"^(N_\w+)\s+EQU\s+(\d+)", src, re.M)}
    body = re.search(r"^TUNE_TITLE:(.*)\Z", src, re.M | re.S).group(1)
    vals = []
    for ln in body.split("\n"):
        m = re.search(r"DECLE\s+([^;]*)", ln)
        if m:
            vals += [v.strip() for v in m.group(1).split(",")]
    notes, steps = [], []
    for a, b, n in zip(vals[0::3], vals[1::3], vals[2::3]):
        for v in (a, b):
            if v != "0" and v not in notes:
                notes.append(v)
        steps += [notes.index(a) + 1 if a != "0" else 0, notes.index(b) + 1 if b != "0" else 0, int(n)]
    inc = []
    for v in notes:
        i = round(65536 * 1789772.5 / 16 / per[v] * MUS_PASS / 894886.25)
        inc += [i >> 8, i & 255]
    return inc, steps


def screen_data():
    """font, texts, the title's letters and the tune as one block (packed in
    the .bin, at SCRDATA_AT from the start on) and its symbols"""
    b, sym = bytearray(), {}

    def put(name, data):
        sym[name] = SCRDATA_AT + len(b)
        b.extend(bytes(data))
    g = font.glyphs()
    put("FONT", [v for c in range(32, 128) for v in g.get(chr(c), [0] * 8)])
    put("TEXT_COL", [v for c in TEXT_COLS for v in c])
    put("TEXT_COL_END", [])
    used = set()
    for name, t in texts().items():
        if name.startswith("MSG_"):
            put(name, bytes([t[0]]) + t[1].encode("latin-1") + b"\0")
            used |= set(t[1])
        else:
            put(name, b"".join(bytes([at, c]) + s.encode("latin-1") + b"\0" for at, c, s in t) + b"\xFF")
            used |= {ch for _, _, s in t for ch in s}
    if used - set(g):
        raise SystemExit("font.py has no %r" % sorted(used - set(g)))
    # the title: letters of 8 x 8 dots (a dot is a pixel wide, 2 lines
    # high); per line: screen offset, colour, letters ($FE a space), $FF
    order = []
    lines = bytearray()
    for pos, col, text in gfx_font.TITLE:
        row, width = pos // 20, 2 * len(text)
        ofs = row * 512 + (32 - width + 1) // 2
        lines += bytes([ofs >> 8, ofs & 255, TITLE_GOLD if col == 6 else WHITE])
        for ch in text:
            if ch != " " and ch not in order:
                order.append(ch)
            lines.append(0xFE if ch == " " else order.index(ch))
        lines.append(0xFF)
    put("TTL_LINES", lines + b"\xFF\xFF")
    put("TTL_FONT", [v for ch in order for v in gfx_font.glyph_rows(ch)])
    inc, steps = tune()
    put("NOTES", inc)
    put("TUNE_TITLE", steps)
    return bytes(b), sym


# ---- sound ------------------------------------------------------------------
# The sound loop (sound.s idle_wait) changes the DAC every H passes: a pass
# is SND_PASS cycles, a pass that flips a tone SND_TONE more, one that draws
# a noise level about SND_NOISE more.  The PSG (1.79 MHz) flips a tone every
# 8 * period of its cycles (4 * period at the CoCo's 0.895 MHz) and moves its
# noise every 16 * period (8 * period here).
SND_PASS, SND_TONE, SND_NOISE = 19, 33, 54
# PSG volume steps (AY-3-8910 levels) as DAC swings (6 bits), a little
# louder at the low end: the sound plays only in part of each tick
AY_LEVEL = [0, .0106, .0150, .0222, .0320, .0466, .0665, .1039, .1237,
            .1986, .2803, .3548, .4702, .5996, .7618, 1.0]


def sound_data():
    """src/sound.asm SFXTAB -> SFXTAB, the effects' steps and VOLTAB"""
    src = open(os.path.join(ROOT, "src", "sound.asm")).read()
    names = re.findall(r"SFX_[A-Z]+", re.search(r"^SFXTAB:(.*?)\n\s*\n", src,
                                                re.M | re.S).group(1))

    def num(v):
        v = v.strip()
        if v.startswith("NZ+"):
            return 0x8000 + num(v[3:])
        return int(v[1:], 16) if v.startswith("$") else int(v)

    out = ["; sound effects (sound.asm SFXTAB): steps of passes of the sound",
           "; loop between two changes of the output, noise << 7 | volume,",
           "; fields (60 Hz); 0 ends"]
    out.append("SFXTAB")
    out.append("        fdb     " + ",".join(names))
    for n in names:
        m = re.search(r"^%s:\s*DECLE\s+([^;\n]*)" % n, src, re.M)
        vals = [num(v) for v in m.group(1).split(",")]
        if vals[-1] != 0 or len(vals) % 2 != 1:
            raise SystemExit("%s: odd sound table" % n)
        steps = []
        for per, vf in zip(vals[0::2], vals[1::2]):
            if per & 0x8000:
                h = round((8 * (per & 31) - SND_NOISE) / SND_PASS)
                nz = 0x80
            else:
                h = round((4 * per - SND_TONE) / SND_PASS)
                nz = 0
            h = max(1, min(255, h))
            steps += [h, nz | (vf & 15), (vf >> 8) + 1]
        out.append(n)
        out += fcb(steps + [0], 15)
    out.append("; per PSG volume: the low DAC level, low ^ high")
    out.append("VOLTAB")
    vt = []
    for v in range(16):
        amp = round(62 * AY_LEVEL[v] ** 0.75)
        lo = 32 - amp // 2
        vt += [lo << 2, (lo << 2) ^ ((lo + amp) << 2)]
    out += fcb(vt)
    out.append("")
    return out


def asm_symbols():
    sym = {}
    for f in ("consts.asm",):
        for ln in open(os.path.join(ROOT, "src", f)):
            m = re.match(r"^([A-Z_][A-Z_0-9]*)\s+EQU\s+(\$?[0-9A-Fa-f]+)", ln)
            if m:
                v = m.group(2)
                sym[m.group(1)] = int(v[1:], 16) if v.startswith("$") else int(v)
    for i, n in enumerate(sprites.NAMES):
        sym["FR_" + n] = i
    return sym


def parse_seq(sym):
    """src/seq.asm (+ seq_climb.asm) -> list of (labels, op, args)"""
    items = []
    pending = []

    def read(fname):
        in_macro = False
        for ln in open(os.path.join(ROOT, "src", fname)):
            code = ln.split(";")[0].rstrip()
            if not code.strip():
                continue
            if re.match(r"^MACRO\b", code.strip()):
                in_macro = True
                continue
            if in_macro:
                if code.strip() == "ENDM":
                    in_macro = False
                continue
            m = re.match(r"^([A-Za-z_][A-Za-z_0-9]*):\s*(.*)$", code)
            if m:
                pending.append(m.group(1))
                code = " " + m.group(2)
                if not code.strip():
                    continue
            parts = code.split(None, 1)
            op = parts[0]
            args = [a.strip() for a in parts[1].split(",")] if len(parts) > 1 else []
            if op == "INCLUDE":
                read(args[0].strip('"'))
                continue
            items.append((pending[:], op, args))
            pending.clear()
    read("seq.asm")

    def ev(a):
        return eval(a, {"__builtins__": {}}, sym)
    out = []
    for labels, op, args in items:
        if op == "SF":
            v = [ev(args[0]), ev(args[1]), ev(args[2])]
        elif op == "SGOTO":
            v = [args[0]]
        elif op in ("SACT", "SSND", "SEVT", "SDY", "SDX"):
            v = [ev(args[0])]
        elif op == "SFLIP":
            v = []
        else:
            raise SystemExit("seq.asm: unknown op %s" % op)
        out.append((labels, op, v))
    return out


def seq_subset(items, roots):
    where = {}
    for i, (labels, op, v) in enumerate(items):
        for l in labels:
            where[l] = i
    keep = set()
    todo = [where[r] for r in roots]
    while todo:
        i = todo.pop()
        while i < len(items) and i not in keep:
            keep.add(i)
            labels, op, v = items[i]
            if op == "SGOTO":
                todo.append(where[v[0]])
                break
            i += 1
    return [items[i] for i in sorted(keep)]


SEQ_CODE = {"SGOTO": 0x80, "SACT": 0x81, "SSND": 0x82, "SEVT": 0x83,
            "SFLIP": 0x84, "SDY": 0x85, "SDX": 0x86}


def fcb(vals, per=16):
    return ["        fcb     " + ",".join("$%02X" % (v & 0xFF) for v in vals[i:i + per])
            for i in range(0, len(vals), per)]


def generate(blocks, src):
    """write data.s and data_hi.s, for a game of these levels (level_block),
    into the folder src; returns how much room they take"""
    if not 1 <= len(blocks) <= MAX_LEVELS:
        raise DataError("%d levels, the CoCo has room for %d" % (len(blocks), MAX_LEVELS))
    out = [";; Generated by coco/tools/mkdata.py -- DO NOT EDIT", ""]
    sym = asm_symbols()
    for k in sorted(sym):
        if re.match(r"^(A|T|EV|P|G|GS|GATE|S|D)_", k) or k == "FLOOR_OFS":
            out.append("%-12s equ     %d" % (k, sym[k]))
    out.append("SPR_FEET_ROW equ     %d" % sprites.FEET_ROW)
    out.append("LOOSE_DELAY  equ     15      ; ticks a loose floor shakes")
    out.append("GATE_PERIOD  equ     %d      ; lines of the gate's pattern" % cocoart.GATE_PERIOD)
    out.append("NUM_LEVELS   equ     %d" % len(blocks))
    out.append("")
    out.append("MAX_ROOMS    equ     %d      ; in a level" % MAX_ROOMS)
    out.append("; the level being played (level_block)")
    at = LV_AT
    for n, size in LV_PARTS:
        out.append("%-12s equ     $%04X" % (n, at))
        at += size
    out.append("CELLS        equ     $%04X" % CELLS_AT)
    out.append("ROOMRAM      equ     $%04X" % ROOMRAM_AT)
    out.append("RNDBUF       equ     $%04X" % RNDBUF_AT)
    out.append("CARDS        equ     $%04X" % CARDS_AT)
    out.append("; card slots (render.py)")
    for n, i in render.SLOT.items():
        out.append("C_%-10s equ     %d" % (n, i))
    out.append("NUM_THEMED   equ     %d      ; the slots after these are common to all themes" % render.NUM_THEMED)
    out.append("NUM_SLOTS    equ     %d" % len(render.SLOTS))
    # the falling slab: a loose floor's cards, lines SLAB_Y0 on
    lc = cocoart.card("LOOSE", "b")
    used = [y for y in range(16) if any(lc[y])]
    out.append("SLAB_Y0      equ     %d" % used[0])
    out.append("SLAB_N       equ     %d" % (used[-1] + 1 - used[0]))

    # ---- sequences ---------------------------------------------------------
    items = seq_subset(parse_seq(sym), SEQ_ROOTS)
    used_frames = set()
    out.append("")
    out.append("; sequences: frame step = frame, dx << 4 | dy (signed nibbles);")
    out.append("; $80 goto, $81 act, $82 snd, $83 evt, $84 flip, $85 dy, $86 dx")
    for labels, op, v in items:
        for l in labels:
            out.append(l)
        if op == "SF":
            used_frames.add(v[0])
            out.append("        fcb     %d,$%02X" % (v[0], ((v[1] & 15) << 4) | (v[2] & 15)))
        elif op == "SGOTO":
            out.append("        fcb     $80")
            out.append("        fdb     %s" % v[0])
        elif op == "SFLIP":
            out.append("        fcb     $84")
        else:
            out.append("        fcb     $%02X,%d" % (SEQ_CODE[op], v[0] & 0xFF))

    out.append("")
    band = bandtab()
    if band != render.BAND:
        raise SystemExit("room.asm's BANDTAB changed: update render.py")
    out.append("; BANDTAB (room.asm): tile types with a floor band; DECOTAB: those")
    out.append("; whose modifier is a decoration")
    out.append("BANDTAB")
    out += fcb(band)
    out.append("DECOTAB")
    out += fcb(render.DECOR)
    out.append("; guard behaviour per skill: strike, restrike, block, impaired")
    out.append("; block, advance ($FF always), refract")
    out.append("AITAB")
    for row in AITAB:
        out += fcb([min(v, 255) for v in row])
    out.append("; guard colours by kind: what black, blue, orange, white become")
    out.append("KINDMAP")
    out += fcb([c for m in KINDMAP for c in m])
    out += sound_data()

    # ---- packs ---------------------------------------------------------------
    sdata, ssym = screen_data()
    out.append("; the screens' data (screen_data)")
    out.append("SCRDATA      equ     $%04X" % SCRDATA_AT)
    for k, v in ssym.items():
        out.append("%-12s equ     $%04X" % (k, v))
    packs_at = SCRDATA_AT + len(sdata)
    packs = [("TPACK%d" % i, "the cards of the %s" % th, render.theme_cards(th))
             for i, th in enumerate(render.THEMES)]
    packs += [("LPACK%d" % n, "level %d" % n, b) for n, b in enumerate(blocks, 1)]
    out.append("")
    out.append("; packs, by theme and by level")
    out.append("TPACKS  fdb     " + ",".join(n for n, _, _ in packs if n[0] == "T"))
    out.append("LPACKS  fdb     " + ",".join(n for n, _, _ in packs if n[0] == "L"))
    with open(os.path.join(src, "data.s"), "w") as f:
        f.write("\n".join(out) + "\n")

    # ---- the high data ---------------------------------------------------------
    out = [";; Generated by coco/tools/mkdata.py -- DO NOT EDIT",
           ";; Carried at HI_LOAD, put up at start (main.s)", ""]
    out.append("NUM_FRAMES   equ     %d" % len(sprites.NAMES))
    out.append("; frames: number, first line, lines, feet column (anchor); then")
    out.append("; 3 bytes of pixels a line (the opaque mask is worked out); $FF ends")
    out.append("FRAMES_Z")
    total, at = 0, 0x8000
    for i, (n, cv, a) in enumerate(sprites.F):
        if i not in used_frames:
            continue
        data, opaque = cocoart.frame(cv)
        lines = [y for y in range(64) if any(opaque[y])]
        top, bot = lines[0], lines[-1]
        pix = [cocoart.pack_bits(data[y]) for y in range(top, bot + 1)]
        if outline_mask(pix) != [cocoart.pack_bits(opaque[y]) for y in range(top, bot + 1)]:
            raise SystemExit("frame %s: its mask is not the outline of its pixels" % n)
        out.append("; %s" % n)
        out.append("        fcb     %d,%d,%d,%d" % (i, top, bot - top + 1, a))
        out += fcb([b for row in pix for b in row], 12)
        total += 4 + 3 * len(pix)
        size = 3 + 6 * len(pix)        # where expand_frames puts it
        if at < 0xC000 and at + size > FRAME_TAB_AT:
            at = 0xC000
        at += size
    out.append("        fcb     $FF")
    total += 1
    out.append("")
    p = pack.pack(sdata)
    out.append("; the screens' data, unpacked to SCRDATA at start (%d -> %d bytes)" % (len(sdata), len(p)))
    out.append("SCRPACK")
    out += fcb(p, 20)
    scr_size = len(p)
    p = pack.pack(render.common_cards())
    out.append("; the cards all themes share, unpacked at start (%d -> %d bytes)"
               % (32 * (len(render.SLOTS) - render.NUM_THEMED), len(p)))
    out.append("CPACK")
    out += fcb(p, 20)
    scr_size += len(p)
    out.append("; the packs, copied up at start")
    out.append("PACKS_LOAD")
    out.append("        phase   $%04X" % packs_at)
    out.append("PACKS_HI")
    psize = lsize = 0
    for n, desc, data in packs:
        p = pack.pack(data)
        psize += len(p)
        lsize += len(p) if n[0] == "L" else 0
        out.append("%s  ; %s (%d -> %d bytes)" % (n, desc, len(data), len(p)))
        out += fcb(p, 20)
    out.append("PACKS_HI_END")
    out.append("        dephase")
    hi_size = total + scr_size + psize
    free = min(HI_ROOM - hi_size, CARDS_AT - packs_at - psize)
    if free < 0:
        raise DataError("the levels take %d bytes, the CoCo has room for %d" % (lsize, lsize + free))
    if at > LV_AT:
        raise SystemExit("the frames end at $%04X, past the level at $%04X" % (at, LV_AT))
    if 2 * len(sprites.NAMES) > 0xBFF2 - FRAME_TAB_AT:
        raise SystemExit("FRAME_TAB too long")
    with open(os.path.join(src, "data_hi.s"), "w") as f:
        f.write("\n".join(out) + "\n")
    return dict(levels=lsize, free=free,
                text="%d levels, %d card slots, %d frames; high data %d of %d bytes: frames %d (up to $%04X), "
                     "screens and common cards %d, packs %d (up to $%04X, the cards at $%04X)"
                     % (len(blocks), len(render.SLOTS), len(used_frames), hi_size, HI_ROOM, total, at,
                        scr_size, psize, packs_at + psize, CARDS_AT))


def main():
    try:
        blocks = [level_block(render.load(n)) for n in range(1, render.NUM_LEVELS + 1)]
        print(generate(blocks, os.path.join(COCO, "src"))["text"])
    except DataError as e:
        raise SystemExit(str(e))


if __name__ == "__main__":
    main()
