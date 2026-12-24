"""
1001 Nights Adventure - level editor core.

Everything the visual editor (server.py) and the MCP server (mcp_server.py)
do goes through here, so both behave the same:

    * level files  <->  editor model (header, notes, tile grid)
    * validation   = tools/levels.py (conversion rules) + tools/check.py
                     (reachability, soft-locks, traps...)
    * builds       = a copy of src/ with its own levels.asm and opts.asm,
                     assembled with as1600 into build/editor/<name>/
    * running      = jzIntv, in a window or headless with a scripted input

The game also runs on the TRS-80 Color Computer 1/2 (coco/), from the same
level files.  What depends on the machine takes a `machine` (MACHINES): the
pictures, the builds (coco/tools and asm6809, into
build/editor/<name>-coco/) and the emulator (XRoar).

Level ids are paths relative to the project: "levels/level03.txt" (the
game's own levels) or "mylevels/<name>.txt" (levels made in the editor).
Campaigns (the list of levels of a full game) live in campaigns/<name>.json.
"""
import base64, glob, io, json, os, re, shutil, subprocess, sys, threading, time
from types import SimpleNamespace

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
TOOLS = os.path.join(ROOT, "tools")
sys.path.insert(0, TOOLS)
import levels as LV          # noqa: E402
import check as CK           # noqa: E402

BUILD = os.path.join(ROOT, "build", "editor")
OFFICIAL_DIR, USER_DIR, CAMPAIGN_DIR = "levels", "mylevels", "campaigns"
LEVEL_ID = re.compile(r"^(levels|mylevels)/[A-Za-z0-9_\-]{1,64}\.txt$")
CAMPAIGN_ID = re.compile(r"^campaigns/[A-Za-z0-9_\-]{1,64}\.json$")
OFFICIAL_CAMPAIGN = "official"

MAX_ROOMS, MAX_OBJS, MAX_GATES = 31, 32, 16
HEADER_ORDER = ["name", "theme", "guard", "sword", "sorcerer", "seed", "format"]
INTV, COCO = "intellivision", "coco"
MACHINES = [INTV, COCO]
_lock = threading.Lock()      # one build / emulator run at a time
_coco_lock = threading.RLock()  # coco/tools keep the theme being drawn in globals


class EditorError(Exception):
    """a problem to show to the user (bad id, missing tool, ...)"""


# ---------------------------------------------------------------------------
# tile reference (shared with the editor's palette and the MCP docs)
# ---------------------------------------------------------------------------
TILES = [
    # code, group, English name, Portuguese name, note
    (".", "terrain", "Empty (gap)", "Vazio (buraco)", "Nothing to stand on: the prince falls through."),
    ("_", "terrain", "Floor", "Piso", "Plain floor."),
    ("#", "terrain", "Wall", "Parede", "Solid block; blocks walking and falling."),
    ("|", "terrain", "Pillar", "Pilar", "Floor with a pillar; the prince passes in front/behind."),
    ("~", "terrain", "Loose floor", "Piso solto", "Crumbles and falls when stepped on."),
    ("r", "terrain", "Debris", "Entulho", "Floor covered with rubble."),
    ("k", "terrain", "Bones", "Ossos", "Floor with a skeleton's bones; only a torch fits as decoration."),
    ("^", "traps", "Spikes", "Espinhos", "Kill on landing; careful steps (hold A) pass safely."),
    ("C", "traps", "Blade (slicer)", "Lâmina", "Needs a wall above it. Modifier = phase 0-F."),
    ("G", "gates", "Gate (closed)", "Portão (fechado)", "Modifier = gate id 0-F. Ids 8-F stay open once raised."),
    ("g", "gates", "Gate (open)", "Portão (aberto)", "Starts open. Modifier = gate id 0-F."),
    ("P", "gates", "Raise plate", "Placa que abre", "Opens the gate/exit with the same id (modifier)."),
    ("D", "gates", "Drop plate", "Placa que fecha", "Slams the gate with the same id (modifier)."),
    ("E", "gates", "Exit door", "Porta de saída", "Modifier = id; a raise plate with this id opens it."),
    ("h", "items", "Healing potion", "Poção de cura", "Restores one hit point."),
    ("L", "items", "Life potion", "Poção de vida", "One more hit point for good."),
    ("x", "items", "Poison", "Veneno", "Takes one hit point."),
    ("f", "items", "Feather potion", "Poção da pena", "Slow, safe falls for a while."),
    ("s", "items", "Sword", "Espada", "The prince picks it up (level 1 style)."),
]
MODS = [
    (".", "deco", "No decoration", "Sem decoração", "Takes the decoration or character off a tile."),
    ("t", "deco", "Torch", "Tocha", "On floor-like tiles."),
    ("b", "deco", "Wall patch", "Tijolos à mostra", "Dungeon and palace only."),
    ("w", "deco", "Window", "Janela", "Tower only."),
    ("@", "actor", "Prince start (facing right)", "Início do príncipe (direita)", "Exactly one per level."),
    ("a", "actor", "Prince start (facing left)", "Início do príncipe (esquerda)", "Exactly one per level."),
    (">", "actor", "Guard facing right", "Guarda virado à direita", "At most one guard per room."),
    ("<", "actor", "Guard facing left", "Guarda virado à esquerda", "At most one guard per room."),
    ("}", "actor", "Strong guard facing right", "Guarda forte (direita)", "+2 hit points."),
    ("{", "actor", "Strong guard facing left", "Guarda forte (esquerda)", "+2 hit points."),
]
THEMES = ["dungeon", "palace", "tower"]

REFERENCE = """\
1001 NIGHTS ADVENTURE - LEVEL FORMAT

A level is a grid of rooms. Each room is 10 tiles wide and 3 rows high
(rows are the three floor levels of the screen). Every tile is written as
TWO characters: a type character followed by a modifier character.
In the world grid every line holds the tiles of a whole row of rooms
(" | " separates rooms, only for readability); every 3 lines form a row
of rooms. A room written only with "--" tiles does not exist.

Header lines (before "map:"):
  name: THE DUNGEON      up to 20 characters (shown on the level's title)
  theme: dungeon         dungeon | palace | tower
  guard: 0               guard skill 0..7
  sword: auto            yes | no | auto (auto: the prince starts with his
                         sword unless the level contains one to pick up)
  sorcerer: no           yes: the strong guard is the sorcerer (final boss)
  format: world
Lines starting with ';' right after "map:" are the level's notes.

TILE TYPES (first character)
{tiles}
MODIFIERS (second character)
  For G g P D E: a hex digit 0-F = gate id. For C: hex digit = blade phase.
  For potions: always '.'.
  For every other type:
{mods}
RULES AND LIMITS
  * at most {rooms} rooms, {objs} dynamic objects (loose floors, potions,
    swords), 16 gate ids (0-F, each gate/exit id used once)
  * exactly one prince start; at most one guard per room; actors need a
    floor-like tile (not empty, not wall)
  * every plate must open an existing gate/exit id
  * the exit door opens with a raise plate of the same id
  * gates 0-7 close again ~11 s after their plate is released (timed run);
    gates 8-F stay open once raised; a drop plate shuts its gate
  * moves: walk/run, standing jump over 1 gap, running jump over 2 gaps
    (from the prince's own tile: no run-up needed), climb up onto a ledge (the tile above must be
    empty; a loose floor there can be knocked down first, but not one of the
    room above), hang and drop, fall 1 row safely, 2 rows hurt, 3 or more
    kill (hanging first saves a row); a shut blade kills in a jump too
  * the checker reports: exit unreachable, soft-locks (places from where
    the exit can no longer be reached), loose floors that strand the
    player, gates that can be jumped over (put a wall above them), blades
    hanging in the air, empty tiles above walls, unreachable items...
{coco}"""
REFERENCE_COCO = """\

ON THE COCO (TRS-80 Color Computer 1/2, machine: coco)
  The same level files, moves and limits. What differs:
  * a game holds fewer levels: about 14 of 15 rooms (the build tells how much
    memory is left)
  * a level's name can have A-Z 0-9 and {marks}
"""


def reference_text():
    t = "\n".join("  %s.  %-16s %s" % (c, en, note) for c, g, en, pt, note in TILES)
    m = "\n".join("  %s   %-28s %s" % (c, en, note) for c, g, en, pt, note in MODS)
    coco = ""
    if has_coco():
        other = "".join(chr(c) for c in range(33, 96) if not chr(c).isalnum())
        no = coco_tools().mkdata.missing_letters(other)
        coco = REFERENCE_COCO.format(marks=" ".join(c for c in other if c not in no))
    return REFERENCE.format(tiles=t, mods=m, rooms=MAX_ROOMS, objs=MAX_OBJS, coco=coco)


# ---------------------------------------------------------------------------
# the CoCo version's own tools (coco/tools), loaded when first needed
# ---------------------------------------------------------------------------
_coco = None


def is_coco(machine):
    if machine not in MACHINES:
        raise EditorError("unknown machine %r (%s)" % (machine, " or ".join(MACHINES)))
    return machine == COCO


def coco_tools():
    global _coco
    with _coco_lock:
        if _coco is None:
            folder = os.path.join(ROOT, "coco", "tools")
            if not os.path.isfile(os.path.join(folder, "mkdata.py")):
                raise EditorError("the CoCo version is not here (%s)" % folder)
            sys.path.append(folder)
            import mkdata, mkimages, pack, preview, render, xrtest
            _coco = SimpleNamespace(mkdata=mkdata, mkimages=mkimages, pack=pack, preview=preview,
                                    render=render, xrtest=xrtest)
        return _coco


def has_coco():
    """is the CoCo version here?"""
    try:
        return bool(coco_tools())
    except EditorError:
        return False


# ---------------------------------------------------------------------------
# configuration: where the assemblers, the emulators and the system ROMs are
# ---------------------------------------------------------------------------
def _coco_program(name):
    """asm6809 or xroar: the environment (ASM6809, XROAR), a folder of its own
    next to the game's, where coco/build.sh looks, the PATH"""
    exe = name + (".exe" if os.name == "nt" else "")
    parent = os.path.dirname(ROOT)
    if os.environ.get(name.upper()):
        return os.environ[name.upper()]
    for place in (parent, os.path.normpath(os.path.join(ROOT, "..", "..", "..", "Tandy", "TRS Color"))):
        for sub in (name, name + "-*"):
            found = [p for p in glob.glob(os.path.join(glob.escape(place), sub, exe)) if os.path.isfile(p)]
            if found:
                return sorted(found)[-1]
    return shutil.which(name) or os.path.join(parent, name, exe)


def config():
    exe = ".exe" if os.name == "nt" else ""
    parent = os.path.dirname(ROOT)
    cfg = dict(
        as1600=os.path.join(parent, "jzintv", "bin", "as1600" + exe),
        jzintv=os.path.join(parent, "jzintv", "bin", "jzintv" + exe),
        exec=os.path.join(parent, "exec.bin"),
        grom=os.path.join(parent, "grom.bin"),
        jzintv_args=["-z3"],
        asm6809=None, xroar=None,
        xroar_machine="cocous", xroar_args=[],
        port=8611,
    )
    p = os.path.join(HERE, "config.json")
    if os.path.exists(p):
        with open(p) as f:
            user = json.load(f)
        for k, v in user.items():
            if k in ("as1600", "jzintv", "exec", "grom", "asm6809", "xroar") and v:
                v = os.path.normpath(os.path.join(HERE, v))
            cfg[k] = v
    for k in ("as1600", "jzintv"):
        if not os.path.exists(cfg[k]):
            found = shutil.which(os.path.basename(cfg[k]))
            if found:
                cfg[k] = found
    # no Mattel EXEC/GROM: use jzIntv's free replacements (shipped in the
    # release packages as jzintv/rom/miniexec.bin and minigrom.bin)
    for k in ("exec", "grom"):
        mini = os.path.join(parent, "jzintv", "rom", "mini%s.bin" % k)
        if not os.path.exists(cfg[k]) and os.path.exists(mini):
            cfg[k] = mini
    for k in ("asm6809", "xroar"):
        if not cfg[k] or not os.path.exists(cfg[k]):
            cfg[k] = _coco_program(k)
    return cfg


def tools_status():
    c = config()
    return {k: dict(path=c[k], found=os.path.exists(c[k]), machine=m)
            for m, ks in ((INTV, ("as1600", "jzintv", "exec", "grom")), (COCO, ("asm6809", "xroar"))) for k in ks}


def _need(cfg, *names):
    for k in names:
        if not os.path.exists(cfg[k]):
            raise EditorError("%s not found at %s (set it in editor/config.json)" % (k, cfg[k]))


# ---------------------------------------------------------------------------
# level files <-> model
#   model = {"header": {key: value}, "notes": [lines], "rows": [[tile]]}
#   rows: H lines (a multiple of 3) of W tiles (a multiple of 10); "--"
#   tiles mark rooms that do not exist.
# ---------------------------------------------------------------------------
def parse_text(text, path="level"):
    hdr, order, notes, body = {}, [], [], []
    lines = text.replace("\r\n", "\n").split("\n")
    i = 0
    while i < len(lines):
        ln = lines[i].rstrip()
        i += 1
        if ln.strip() == "map:":
            break
        if ":" in ln:
            k, v = ln.split(":", 1)
            hdr[k.strip()] = v.strip()
            order.append(k.strip())
    else:
        raise LV.LevelError("%s: no 'map:' line" % path)
    for ln in lines[i:]:
        if ln.lstrip().startswith(";"):
            notes.append(ln.lstrip()[1:].strip())
        else:
            body.append(ln)
    if hdr.get("format") == "world":
        rows = []
        for l in body:
            if not l.strip():
                continue
            rows.append([t for t in l.split() if t != "|"])
        grid = LV.parse_world(path, body)            # same checks as the game
        w = len(rows[0])
    else:
        _, grid = LV.parse_level(path, text)
        w = max(len(r) for r in grid) * 10
        rows = [["--"] * w for _ in range(len(grid) * 3)]
        for gy, row in enumerate(grid):
            for gx, rm in enumerate(row):
                if rm is None:
                    continue
                for j in range(3):
                    for c in range(10):
                        rows[gy * 3 + j][gx * 10 + c] = rm[j][c * 2:c * 2 + 2]
    hdr["format"] = "world"
    return dict(header=hdr, order=order, notes=notes, rows=rows)


def to_text(model):
    hdr = dict(model.get("header", {}))
    hdr["format"] = "world"
    keys = [k for k in model.get("order", []) if k in hdr]
    keys += [k for k in HEADER_ORDER if k in hdr and k not in keys]
    keys += [k for k in hdr if k not in keys]
    keys.remove("format")
    keys.append("format")
    out = ["%s: %s" % (k, hdr[k]) for k in keys if str(hdr[k]).strip() != "" or k == "name"]
    out.append("map:")
    for n in model.get("notes", []):
        out.append(("; " + n) if n else ";")
    rows = trim_rows(model["rows"])
    W = len(rows[0])
    for gy in range(len(rows) // 3):
        if gy:
            out.append("")
        for j in range(3):
            r = rows[gy * 3 + j]
            out.append(" | ".join(" ".join(r[gx * 10:gx * 10 + 10]) for gx in range(W // 10)))
    return "\n".join(out) + "\n"


def check_rows(rows):
    if not rows or len(rows) % 3 or not rows[0] or len(rows[0]) % 10:
        raise EditorError("the map must be whole rooms (rows: multiple of 3, columns: multiple of 10)")
    if any(len(r) != len(rows[0]) for r in rows):
        raise EditorError("every map row needs the same number of tiles")
    for r in rows:
        for t in r:
            if not isinstance(t, str) or len(t) != 2 or not t.isprintable() or " " in t:
                raise EditorError("bad tile %r" % (t,))


def trim_rows(rows):
    """drop rows / columns of rooms that do not exist around the map"""
    check_rows(rows)
    rows = [list(r) for r in rows]

    def room_empty(gx, gy):
        return all(rows[gy * 3 + j][gx * 10 + c] == "--" for j in range(3) for c in range(10))
    while len(rows) > 3 and all(room_empty(gx, len(rows) // 3 - 1) for gx in range(len(rows[0]) // 10)):
        rows = rows[:-3]
    while len(rows) > 3 and all(room_empty(gx, 0) for gx in range(len(rows[0]) // 10)):
        rows = rows[3:]
    while len(rows[0]) > 10 and all(room_empty(len(rows[0]) // 10 - 1, gy) for gy in range(len(rows) // 3)):
        rows = [r[:-10] for r in rows]
    while len(rows[0]) > 10 and all(room_empty(0, gy) for gy in range(len(rows) // 3)):
        rows = [r[10:] for r in rows]
    return rows


def room_numbers(rows):
    """{(gx, gy): room number} in the game's order (row by row)"""
    pos = {}
    for gy in range(len(rows) // 3):
        for gx in range(len(rows[0]) // 10):
            if any(rows[gy * 3 + j][gx * 10 + c] != "--" for j in range(3) for c in range(10)):
                pos[(gx, gy)] = len(pos) + 1
    return pos


def blank_model(name="MY LEVEL", theme="dungeon", rooms_wide=2, rooms_high=1):
    """a small level to start from: floors, the prince on the left, the
    exit door and its plate on the right"""
    W, H = rooms_wide * 10, rooms_high * 3
    rows = [["__"] * W for _ in range(H)]
    for R in range(H):
        rows[R][0] = "##"
        rows[R][W - 1] = "##"
    rows[H - 1][1] = "_@"
    rows[H - 1][W - 2] = "E0"
    rows[H - 1][W - 4] = "P0"
    return dict(header=dict(name=name.upper()[:20], theme=theme, guard="0", sword="auto",
                            format="world"),
                order=["name", "theme", "guard", "sword", "format"],
                notes=["Made with the 1001 Nights level editor."], rows=rows)


# ---------------------------------------------------------------------------
# level storage
# ---------------------------------------------------------------------------
def _path(level_id):
    level_id = level_id.replace("\\", "/")
    if not LEVEL_ID.match(level_id):
        raise EditorError("bad level id %r (use levels/NAME.txt or mylevels/NAME.txt)" % level_id)
    return os.path.join(ROOT, *level_id.split("/"))


def slug(name):
    s = re.sub(r"[^A-Za-z0-9]+", "-", name.strip().lower()).strip("-")
    return (s or "level")[:48]


def list_levels():
    out = []
    for d in (OFFICIAL_DIR, USER_DIR):
        for p in sorted(glob.glob(os.path.join(ROOT, d, "*.txt"))):
            lid = d + "/" + os.path.basename(p)
            if not LEVEL_ID.match(lid):
                continue
            item = dict(id=lid, official=(d == OFFICIAL_DIR), name=os.path.basename(p))
            try:
                m = parse_text(open(p, encoding="utf-8").read(), lid)
                item.update(name=m["header"].get("name", item["name"]),
                            theme=m["header"].get("theme", "dungeon"),
                            rooms=len(room_numbers(m["rows"])))
            except Exception as e:          # still list it, so it can be fixed
                item["error"] = str(e)
            out.append(item)
    return out


def load_level(level_id):
    p = _path(level_id)
    if not os.path.exists(p):
        raise EditorError("no level %s" % level_id)
    text = open(p, encoding="utf-8").read()
    m = parse_text(text, level_id)
    m["id"] = level_id
    m["official"] = level_id.startswith(OFFICIAL_DIR + "/")
    return m


def save_level(level_id, model=None, text=None):
    """write a level (model or raw text); returns its id"""
    p = _path(level_id)
    if text is None:
        text = to_text(model)
    else:
        text = to_text(parse_text(text, level_id))   # normalise / reject garbage
    os.makedirs(os.path.dirname(p), exist_ok=True)
    tmp = p + ".tmp"
    with open(tmp, "w", encoding="utf-8", newline="\n") as f:
        f.write(text)
    os.replace(tmp, p)
    return level_id


def new_level_id(name):
    base = slug(name)
    lid = "%s/%s.txt" % (USER_DIR, base)
    n = 2
    while os.path.exists(_path(lid)):
        lid = "%s/%s-%d.txt" % (USER_DIR, base, n)
        n += 1
    return lid


def delete_level(level_id):
    """user levels only; the file goes to mylevels/.trash (not erased)"""
    if not level_id.startswith(USER_DIR + "/"):
        raise EditorError("only levels in mylevels/ can be deleted from the editor")
    p = _path(level_id)
    if not os.path.exists(p):
        raise EditorError("no level %s" % level_id)
    trash = os.path.join(ROOT, USER_DIR, ".trash")
    os.makedirs(trash, exist_ok=True)
    os.replace(p, os.path.join(trash, time.strftime("%Y%m%d-%H%M%S-") + os.path.basename(p)))


# ---------------------------------------------------------------------------
# validation
# ---------------------------------------------------------------------------
def level_text(level=None, model=None, text=None):
    """resolve the three ways of naming a level to (id-or-name, text)"""
    if text is not None:
        return level or "level", text
    if model is not None:
        return model.get("id") or level or "level", to_text(model)
    if level:
        return level, open(_path(level), encoding="utf-8").read()
    raise EditorError("no level given")


def cells_from_message(msg, rows):
    """world cells named in a levels.py error ("room 3 r1 c4", "room 3 tile 14")"""
    pos = {n: xy for xy, n in room_numbers(rows).items()}
    cells = []
    for m in re.finditer(r"room (\d+)(?: \(\d+,\d+\))? r(\d) c(\d)", msg):
        xy = pos.get(int(m.group(1)))
        if xy:
            cells.append((xy[1] * 3 + int(m.group(2)), xy[0] * 10 + int(m.group(3))))
    for m in re.finditer(r"room (\d+) tile (\d+)", msg):
        xy = pos.get(int(m.group(1)))
        if xy:
            i = int(m.group(2))
            cells.append((xy[1] * 3 + i // 10, xy[0] * 10 + i % 10))
    return cells


def rom_words(L):
    """ROM words the level takes (see levels.emit)"""
    n = len(L["rooms"])
    return 1 + 13 + len(L["name"]) + 1 + n * 15 + n * 2 + n + len(L["objs"]) * 2 + 16


def _coco_check(L, num, res):
    """what differs on the CoCo: letters its font does not have, and how much
    room the level takes"""
    with _coco_lock:
        t = coco_tools()
        blank = t.mkdata.missing_letters(L["name"])
        if blank:
            text = "the CoCo has no letter for %s: blank in the name" % " ".join(blank)
            res["items"].insert(0, dict(sev="warning", text=text, cells=[], sub=[]))
        del res["stats"]["rom_words"]
        res["stats"]["pack_bytes"] = len(t.pack.pack(t.mkdata.level_block(t.render.more_bricks(L, num))))


def validate(level=None, model=None, text=None, num=1, machine=INTV):
    """everything the editor shows in its 'Check' panel"""
    coco = is_coco(machine)
    name, text = level_text(level, model, text)
    try:
        rows = parse_text(text, name)["rows"]
    except (LV.LevelError, EditorError) as e:
        return dict(valid=False, ok=False, error=str(e), items=[dict(sev="error", text=str(e), cells=[], sub=[])])
    try:
        L = LV.convert(name, num, text)
    except LV.LevelError as e:
        msg = str(e).replace(name + ": ", "").replace(name + " ", "")
        return dict(valid=False, ok=False, error=msg,
                    items=[dict(sev="error", text=msg, cells=cells_from_message(str(e), rows), sub=[])])
    res = CK.analyze(L, num)
    res["stats"] = dict(rooms=len(L["rooms"]), max_rooms=MAX_ROOMS, objects=len(L["objs"]),
                        max_objects=MAX_OBJS, gates=len(L["gates"]), max_gates=MAX_GATES,
                        guards=len(res["guards_in"]), rom_words=rom_words(L),
                        starts_with_sword=bool(L["flags"] & 1), sorcerer=bool(L["flags"] & 2))
    if coco:
        _coco_check(L, num, res)
    res["machine"] = machine
    res["error"] = None
    return res


def validate_text_report(res):
    """the check.py style report of validate()"""
    if res.get("error"):
        return "ERROR: " + res["error"]
    buf = io.StringIO()
    CK.report(res, buf)
    s = res["stats"]
    size = "ROM %d words" % s["rom_words"] if "rom_words" in s else "CoCo %d bytes" % s["pack_bytes"]
    buf.write("   rooms %d/%d, objects %d/%d, gates %d/%d, %s; %s\n" % (
        s["rooms"], s["max_rooms"], s["objects"], s["max_objects"], s["gates"], s["max_gates"],
        size, "VALID" if res["valid"] else "NOT VALID"))
    return buf.getvalue()


# ---------------------------------------------------------------------------
# campaigns
# ---------------------------------------------------------------------------
def official_levels():
    return [OFFICIAL_DIR + "/" + os.path.basename(p)
            for p in sorted(glob.glob(os.path.join(ROOT, OFFICIAL_DIR, "level*.txt")))]


def list_campaigns():
    out = [dict(id=OFFICIAL_CAMPAIGN, name="1001 Nights (original)", levels=official_levels(),
                official=True)]
    for p in sorted(glob.glob(os.path.join(ROOT, CAMPAIGN_DIR, "*.json"))):
        cid = CAMPAIGN_DIR + "/" + os.path.basename(p)
        try:
            c = json.load(open(p, encoding="utf-8"))
            out.append(dict(id=cid, name=c.get("name", cid), levels=list(c.get("levels", [])),
                            official=False))
        except Exception as e:
            out.append(dict(id=cid, name=cid, levels=[], error=str(e), official=False))
    return out


def get_campaign(cid):
    for c in list_campaigns():
        if c["id"] == cid:
            return c
    raise EditorError("no campaign %s" % cid)


def save_campaign(cid, name, levels):
    if cid in (None, "", "new"):
        cid = "%s/%s.json" % (CAMPAIGN_DIR, slug(name))
    if not CAMPAIGN_ID.match(cid):
        raise EditorError("bad campaign id %r" % cid)
    if not levels:
        raise EditorError("a campaign needs at least one level")
    if len(levels) > 99:
        raise EditorError("at most 99 levels")
    for lid in levels:
        if not os.path.exists(_path(lid)):
            raise EditorError("no level %s" % lid)
    p = os.path.join(ROOT, *cid.split("/"))
    os.makedirs(os.path.dirname(p), exist_ok=True)
    with open(p, "w", encoding="utf-8", newline="\n") as f:
        json.dump(dict(name=name, levels=levels), f, indent=2)
        f.write("\n")
    return cid


def delete_campaign(cid):
    if not CAMPAIGN_ID.match(cid or ""):
        raise EditorError("bad campaign id %r" % cid)
    p = os.path.join(ROOT, *cid.split("/"))
    if os.path.exists(p):
        trash = os.path.join(ROOT, CAMPAIGN_DIR, ".trash")
        os.makedirs(trash, exist_ok=True)
        os.replace(p, os.path.join(trash, time.strftime("%Y%m%d-%H%M%S-") + os.path.basename(p)))


# ---------------------------------------------------------------------------
# building the game: a ROM, or a CoCo program with its disk and tape
# ---------------------------------------------------------------------------
SEGMENTS = [(0x5000, 0x7000), (0xA000, 0xC000), (0xC040, 0x10000)]


def _rom_usage(outdir):
    """words used in each ROM segment (from the .cfg map) and the levels' share"""
    used = {s: 0 for s in SEGMENTS}
    for ln in open(os.path.join(outdir, "nights.cfg")):
        m = re.match(r"\$([0-9A-F]+) - \$([0-9A-F]+) = \$([0-9A-F]+)", ln.strip())
        if m:
            a, b, addr = (int(x, 16) for x in m.groups())
            for s in SEGMENTS:
                if s[0] <= addr < s[1]:
                    used[s] += b - a + 1
    syms = {}
    for ln in open(os.path.join(outdir, "nights.sym")):
        p = ln.split()
        if len(p) == 2:
            syms[p[1]] = int(p[0], 16)
    data = SEGMENTS[2]
    lv = data[0] + used[data] - syms.get("LEVEL_TABLE", data[0])
    return dict(segments=[dict(start="$%04X" % s[0], end="$%04X" % (s[1] - 1), used=used[s],
                               size=s[1] - s[0]) for s in SEGMENTS],
                levels_words=lv, data_free=(data[1] - data[0]) - used[data],
                total_used=sum(used.values()), total_size=sum(b - a for a, b in SEGMENTS))


def _assemble(outdir):
    cfg = config()
    _need(cfg, "as1600")
    src = os.path.join(outdir, "src")
    r = subprocess.run([cfg["as1600"], "-o", "../nights.bin", "-l", "../nights.lst",
                        "-s", "../nights.sym", "main.asm"], cwd=src, capture_output=True, text=True,
                       timeout=120)
    log = (r.stdout + r.stderr).strip()
    errors = []
    lst = os.path.join(outdir, "nights.lst")
    if os.path.exists(lst):
        lines = open(lst, errors="replace").read().split("\n")
        for i, l in enumerate(lines):
            if "ERROR -" in l:
                errors.append("\n".join(lines[max(0, i - 2):i + 1]).strip())
    ok = r.returncode == 0 and not errors and os.path.exists(os.path.join(outdir, "nights.bin"))
    if not ok and not errors:
        errors.append(log or "as1600 failed (exit %d)" % r.returncode)
    if ok:
        # one-file .rom as well (other emulators, flash carts)
        b2r = os.path.join(os.path.dirname(cfg["as1600"]), "bin2rom" + (".exe" if os.name == "nt" else ""))
        if os.path.exists(b2r):
            subprocess.run([b2r, "nights.bin"], cwd=outdir, capture_output=True, timeout=60)
    return ok, log, errors


def _sources(folder, pattern, outdir, made):
    """a copy of the game's source in outdir/src, but for the files that are
    made anew; what an older build left in outdir goes"""
    # overwrite rather than delete: on Windows a folder in use (a shell,
    # an emulator) cannot be removed
    src = os.path.join(outdir, "src")
    os.makedirs(src, exist_ok=True)
    for f in glob.glob(os.path.join(outdir, "nights.*")):
        try:
            os.remove(f)
        except OSError:
            pass
    for f in glob.glob(os.path.join(folder, pattern)):
        if os.path.basename(f) not in made:
            shutil.copy(f, src)
    return src


def _build_coco(conv, info, name, test):
    """build() for the CoCo: nights.bin, .dsk and .cas"""
    cfg = config()
    with _lock, _coco_lock:
        t = coco_tools()
        _need(cfg, "asm6809")
        outdir = os.path.join(BUILD, name + "-coco")
        src = _sources(os.path.join(ROOT, "coco", "src"), "*.s", outdir, ("data.s", "data_hi.s"))
        blocks = [t.mkdata.level_block(t.render.more_bricks(L, n)) for n, L in enumerate(conv, 1)]
        try:
            u = t.mkdata.generate(blocks, src)
        except t.mkdata.DataError as e:
            return dict(ok=False, errors=["The levels do not fit in the CoCo's memory: remove levels or rooms.",
                                          str(e)], rom=None, usage=None, levels=info)
        cmd = [cfg["asm6809"], "-C", "-o", "../nights.bin", "-l", "../nights.lst", "-s", "../nights.sym"]
        r = subprocess.run(cmd + (["-d", "TEST_GAME=1"] if test else []) + ["main.s"], cwd=src,
                           capture_output=True, text=True, timeout=120)
        log = (r.stdout + r.stderr).strip()
        rom = os.path.join(outdir, "nights.bin")
        ok = r.returncode == 0 and os.path.exists(rom)
        if ok:
            t.mkimages.make(outdir)
    return dict(ok=ok, rom=rom if ok else None, bin=rom if ok else None, dir=outdir, log=log,
                errors=[] if ok else [log or "asm6809 failed (exit %d)" % r.returncode], levels=info,
                usage=dict(levels_bytes=u["levels"], data_free=u["free"]) if ok else None)


def build(levels, name="game", test=False, start=None, machine=INTV):
    """Assemble a game with these levels, in this order: a ROM, or for the
    CoCo a program (`rom`: the .bin; a disk and a tape image next to it).
    levels: list of level ids, or of {"id"/"model"/"text"} dicts
    test:   boot straight into the first level (no title, no story)
    start:  optional (R, C, facing) world cell where the prince starts in the
            first level (for testing from any spot); facing 0 = right
    Returns {ok, rom, errors, usage, levels:[{id, name, valid}]}."""
    coco = is_coco(machine)
    if not re.match(r"^[A-Za-z0-9_\-]{1,64}$", name):
        raise EditorError("bad build name %r" % name)
    if not levels:
        raise EditorError("no levels to build")
    if len(levels) > 99:
        raise EditorError("at most 99 levels in a game")
    conv, info, errors = [], [], []
    for n, lv in enumerate(levels):
        if isinstance(lv, str):
            lv = dict(id=lv)
        lid, text = level_text(lv.get("id"), lv.get("model"), lv.get("text"))
        try:
            L = LV.convert(lid, n + 1, text)
        except LV.LevelError as e:
            errors.append("level %d (%s): %s" % (n + 1, lid, e))
            continue
        if n == 0 and start is not None:
            R, C, facing = start
            rows = parse_text(text, lid)["rows"]
            rn = room_numbers(rows).get((C // 10, R // 3))
            if not rn:
                raise EditorError("the test start is outside the rooms")
            t = rows[R][C][0]
            if t in ".#-":
                raise EditorError("the prince needs a floor to start on")
            L["start"] = (rn, (R % 3) * 10 + C % 10, 1 if facing else 0)
        conv.append(L)
        info.append(dict(id=lid, name=L["name"]))
    if errors:
        return dict(ok=False, errors=errors, rom=None, usage=None, levels=info)
    if coco:
        return _build_coco(conv, info, name, test)
    outdir = os.path.join(BUILD, name)
    with _lock:
        src = _sources(os.path.join(ROOT, "src"), "*.asm", outdir, ("levels.asm", "opts.asm"))
        with open(os.path.join(src, "opts.asm"), "w", newline="\n") as f:
            f.write(";; generated by the level editor\nTEST_MODE   EQU     %d\n" % (1 if test else 0))
        LV.emit(conv, os.path.join(src, "levels.asm"))
        ok, log, errors = _assemble(outdir)
    usage = _rom_usage(outdir) if ok else None
    if not ok and any("overflow" in e for e in errors):
        errors.insert(0, "The levels do not fit in the cartridge: remove levels or rooms.")
    rom = None
    if ok:
        rom = os.path.join(outdir, "nights.rom")
        if not os.path.exists(rom):
            rom = os.path.join(outdir, "nights.bin")
    return dict(ok=ok, rom=rom, bin=os.path.join(outdir, "nights.bin") if ok else None, dir=outdir,
                errors=errors, log=log, usage=usage, levels=info)


def build_campaign(cid, machine=INTV):
    c = get_campaign(cid)
    name = "game-" + (OFFICIAL_CAMPAIGN if cid == OFFICIAL_CAMPAIGN else slug(os.path.basename(cid)[:-5]))
    return build(c["levels"], name=name, machine=machine)


# ---------------------------------------------------------------------------
# running jzIntv and XRoar
# ---------------------------------------------------------------------------
_procs = []


def run_rom(rom, machine=INTV):
    """open the game in a window of jzIntv or XRoar (returns at once)"""
    cfg = config()
    coco = is_coco(machine)
    _need(cfg, *(("xroar",) if coco else ("jzintv", "exec", "grom")))
    # run a copy, so the build folder stays free for the next build while
    # the emulator window is open
    rundir = os.path.join(BUILD, "run")
    os.makedirs(rundir, exist_ok=True)
    for f in glob.glob(os.path.join(rundir, "*")):
        if time.time() - os.path.getmtime(f) > 3600:
            try:
                os.remove(f)
            except OSError:
                pass
    stem = time.strftime("%H%M%S-") + os.path.basename(os.path.dirname(rom))
    base, ext = os.path.splitext(rom)
    copy = os.path.join(rundir, stem + ext)
    shutil.copy(rom, copy)
    if ext == ".bin" and os.path.exists(base + ".cfg"):
        shutil.copy(base + ".cfg", os.path.join(rundir, stem + ".cfg"))
    if coco:
        cmd = coco_tools().xrtest.command(cfg["xroar"], cfg["xroar_machine"]) + list(cfg["xroar_args"]) + ["-run", copy]
        rundir = os.path.dirname(cfg["xroar"]) or rundir
    else:
        cmd = [cfg["jzintv"], "-e", cfg["exec"], "-g", cfg["grom"]] + list(cfg["jzintv_args"]) + [copy]
    p = subprocess.Popen(cmd, cwd=rundir, stdin=subprocess.DEVNULL,
                         stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    _procs.append(p)
    return dict(pid=p.pid, cmd=" ".join(cmd))


TICK = 4800          # CPU instructions per game tick (see tools/mkscript.py)
# test ROMs boot straight into the level's title card; press A to skip it
TEST_PREFIX = "r 1500000\ne {DBG_IN} 20\nr 60000\ne {DBG_IN} 0\nr 120000"
INPUT_BITS = dict(right=0x01, left=0x02, up=0x04, down=0x08, jump=0x10, action=0x20)


def parse_dsl(dsl):
    """the test DSL of tools/mkscript.py (press/hold/wait/shot/dump/poke/
    raw), plus input names: 'press right+action 6' -> [(command, ...)], the
    inputs as INPUT_BITS"""
    out = []
    for line in dsl.splitlines():
        p = line.split("#")[0].split()
        if not p:
            continue
        c = p[0]

        def bits(s):
            if re.match(r"^[0-9A-Fa-f]+$", s):
                return int(s, 16)
            v = 0
            for k in s.lower().split("+"):
                if k not in INPUT_BITS:
                    raise EditorError("unknown input %r (right left up down jump action or hex)" % k)
                v |= INPUT_BITS[k]
            return v

        def num(s):
            if not s.isdigit() or int(s) > 20000:
                raise EditorError("bad tick count %r" % s)
            return int(s)
        if c in ("press", "hold") and len(p) == 3:
            out.append((c, bits(p[1]), num(p[2])))
        elif c == "wait" and len(p) == 2:
            out.append((c, num(p[1])))
        elif c == "shot":
            out.append((c,))
        elif c == "dump" and len(p) == 3 and re.match(r"^\w+$", p[1]) and p[2].isdigit():
            out.append((c, p[1], int(p[2])))
        elif c == "poke" and len(p) == 3 and re.match(r"^\w+(\+\d+)?$", p[1]) and re.match(r"^[0-9A-Fa-f]+$", p[2]):
            out.append((c, p[1], int(p[2], 16)))
        elif c == "raw" and len(p) >= 2 and p[1] in ("r", "m", "e", "vs", "s"):
            out.append((c, " ".join(p[1:])))
        else:
            raise EditorError("bad script line: %r" % line)
    return out


def dsl_to_script(dsl):
    """the test DSL as a script for jzIntv's debugger"""
    out = []
    for c, *p in parse_dsl(dsl):
        if c in ("press", "hold"):
            out += ["e {DBG_IN} %X" % p[0], "r %d" % (TICK * p[1])]
            if c == "press":
                out.append("e {DBG_IN} 0")
        elif c == "wait":
            out.append("r %d" % (TICK * p[0]))
        elif c == "shot":
            out.append("vs")
        elif c == "dump":
            out.append("m {%s} %d" % tuple(p))
        elif c == "poke":
            out.append("e {%s} %X" % tuple(p))
        else:
            out.append(p[0])
    return "\n".join(out)


def _png(im):
    b = io.BytesIO()
    im.save(b, "PNG")
    return b.getvalue()


def _playtest_coco(rom_dir, dsl, max_shots):
    """playtest() in XRoar, tick by tick (coco/tools/xrtest.py)"""
    from PIL import Image
    cfg = config()
    _need(cfg, "xroar")
    ops = parse_dsl(dsl)
    if sum(op[0] == "shot" for op in ops) > max_shots:
        raise EditorError("at most %d screenshots" % max_shots)
    if any(op[0] == "raw" for op in ops):
        raise EditorError("'raw' lines are for jzIntv's debugger: not on the CoCo")
    t = coco_tools()
    # the CoCo's own bits (coco/src/main.s K_...)
    keys = [(INPUT_BITS[n], t.xrtest.KEYS[k]) for n, k in
            (("right", "R"), ("left", "L"), ("up", "U"), ("down", "D"), ("jump", "J"), ("action", "A"))]
    shots, dumps, gm = [], [], None
    with _lock:
        try:
            gm = t.xrtest.Game(1, cfg["xroar_machine"], build=rom_dir, xroar=cfg["xroar"])
            for c, *p in ops:
                if c in ("press", "hold"):
                    gm.poke("dbg_in", sum(k for b, k in keys if p[0] & b))
                    gm.wait(p[1])
                    if c == "press":
                        gm.poke("dbg_in", 0)
                elif c == "wait":
                    gm.wait(p[0])
                elif c == "shot":
                    im = Image.frombytes("RGB", (256, 192), t.preview.tv_rgb(gm.visible(), 256, 1))
                    shots.append(_png(im.resize((512, 384), Image.NEAREST)))
                elif c == "dump":
                    a = gm.addr(p[0])
                    d = gm.read(p[0], p[1])
                    dumps += ["%04X:  %s" % (a + i, d[i:i + 16].hex(" ").upper()) for i in range(0, len(d), 16)]
                elif c == "poke":
                    gm.poke(p[0], p[1])
        except (t.xrtest.Failed, OSError) as e:
            raise EditorError("XRoar: %s" % e)
        finally:
            if gm:
                gm.close()
    return dict(shots=shots, dumps=dumps)


def playtest(rom_dir, dsl, max_shots=12, machine=INTV):
    """run a built test game headless with a scripted input; returns
    {shots: [png bytes], dumps}.  The script starts once the level is on
    screen (the prince standing at his start)."""
    if is_coco(machine):
        return _playtest_coco(rom_dir, dsl, max_shots)
    from PIL import Image
    cfg = config()
    _need(cfg, "jzintv", "exec", "grom")
    syms = {}
    for ln in open(os.path.join(rom_dir, "nights.sym")):
        p = ln.split()
        if len(p) == 2:
            syms[p[1]] = p[0]

    def sub(m):
        if m.group(1) not in syms:
            raise EditorError("unknown symbol %s" % m.group(1))
        return "%X" % (int(syms[m.group(1)], 16) + int(m.group(2) or 0))
    script = re.sub(r"\{(\w+)(?:\+(\d+))?\}", sub, TEST_PREFIX + "\n" + dsl_to_script(dsl))
    if script.count("\nvs") > max_shots:
        raise EditorError("at most %d screenshots" % max_shots)
    work = os.path.join(rom_dir, "playtest")
    with _lock:
        shutil.rmtree(work, ignore_errors=True)
        os.makedirs(work)
        with open(os.path.join(work, "dbg.scr"), "w") as f:
            f.write(script + "\nq\n")
        cmd = [cfg["jzintv"], "-a0", "-r0", "-d", "--script=dbg.scr", "-e", cfg["exec"],
               "-g", cfg["grom"], os.path.join(rom_dir, "nights.bin")]
        r = subprocess.run(cmd, cwd=work, capture_output=True, text=True, timeout=300)
        shots = []
        for g in sorted(glob.glob(os.path.join(work, "shot*.gif"))):
            im = Image.open(g).convert("RGB")
            shots.append(_png(im.resize((im.width * 2, im.height * 2), Image.NEAREST)))
    log = r.stdout + r.stderr
    # keep the memory dumps, drop the per-instruction noise
    dumps = [l for l in log.splitlines() if re.match(r"^[0-9A-F]{4}:\s", l)]
    return dict(shots=shots, dumps=dumps)


# ---------------------------------------------------------------------------
# graphics for the editor (the game's own cards, colours and sprites)
# ---------------------------------------------------------------------------
_gfx = None
# the colours jzIntv's screenshots show (its classic default palette), so
# the editor looks like the emulator window
JZ_PALETTE = [(0, 0, 0), (20, 56, 247), (227, 91, 14), (203, 241, 104), (0, 148, 40), (7, 194, 0),
              (255, 255, 1), (255, 255, 255), (200, 200, 200), (35, 206, 195), (253, 153, 24),
              (58, 138, 0), (240, 70, 60), (211, 131, 255), (72, 246, 1), (184, 30, 120)]


def gfx():
    global _gfx
    if _gfx is not None:
        return _gfx
    import gfx_bg, sprites
    cards = {n: gfx_bg.parse(a) for n, a in gfx_bg.CARDS}
    cards.update({n: gfx_bg.parse(a) for n, a in gfx_bg.TART.items()})
    consts = {}
    for ln in open(os.path.join(ROOT, "src", "consts.asm")):
        m = re.match(r"^(C[A-Z]+)\s+EQU\s+(\d+)", ln)
        if m:
            consts[m.group(1)] = int(m.group(2))

    def table(fname, label, count):
        lines = open(os.path.join(ROOT, "src", fname)).read().split("\n")
        i = next(k for k, l in enumerate(lines) if l.startswith(label + ":"))
        vals = []
        for l in lines[i:]:
            m = re.search(r"DECLE\s+([^;]+)", l)
            if m:
                vals += [consts[v.strip()] for v in m.group(1).split(",")]
            if len(vals) >= count:
                break
        return vals[:count]
    tc = table("room.asm", "THEMECOL", 24)
    themecol = [dict(zip(["floor", "wall", "side", "pillar", "pback", "back", "gate", "bg"], tc[i * 8:i * 8 + 8]))
                for i in range(3)]
    frames = {n: (cv, a) for n, cv, a in sprites.F}
    spr = {}
    for n in ("STAND", "GUARD"):
        cv, a = frames[n]
        spr[n] = dict(anchor=a, px=["".join(str(v) for v in row) for row in cv.px])
    _gfx = dict(palette=JZ_PALETTE, cards=cards, themes=gfx_bg.THEMES, themecol=themecol,
                plcol=table("char.asm", "PLCOL", 4), kindcol=table("char.asm", "KINDCOL", 16),
                feet_row=sprites.FEET_ROW)
    _gfx["sprites"] = spr
    if has_coco():
        _gfx["coco"] = dict(tv=coco_tools().preview.TV)
    return _gfx


def coco_rooms(rooms):
    """pictures of rooms on the CoCo (preview.room): a list of {tiles: its
    30, below: the top 10 of the room below or None, theme, skill, sorcerer}
    -> 240 x 192 pixels each, 8 in a byte"""
    for r in rooms:
        tiles, below = r["tiles"], r.get("below")
        if len(tiles) != 30 or below is not None and len(below) != 10 or \
                any(not isinstance(k, str) or len(k) != 2 for k in tiles + (below or [])) or \
                r["theme"] not in range(len(THEMES)) or r["skill"] not in range(8):
            raise EditorError("bad room request")
    with _coco_lock:
        pv = coco_tools().preview
        return [pv.room_bits(pv.room(r["tiles"], r.get("below"), r["theme"], r["skill"], bool(r.get("sorcerer"))))
                for r in rooms]


def render_png(level=None, model=None, text=None, scale=2, machine=INTV):
    """the whole level as a picture, for agents: tools/mockup.py's look, or
    the CoCo's own"""
    from PIL import Image, ImageDraw
    import mockup
    coco = is_coco(machine)
    name, text = level_text(level, model, text)
    m = parse_text(text, name)
    rows = m["rows"]
    theme = m["header"].get("theme", "dungeon")
    th = {"dungeon": "dungeon", "palace": "palace"}.get(theme, "dungeon")
    pos = room_numbers(rows)
    gw, gh = len(rows[0]) // 10, len(rows) // 3
    # a room in units of `scale` pixels, and a tile's width
    rw, tw = (120, 12) if coco else (160, 16)
    img = Image.new("RGB", (gw * (rw + 4) * scale, gh * 100 * scale), (40, 40, 40))
    if coco:
        look = dict(theme=THEMES.index(theme) if theme in THEMES else 0, skill=int(m["header"].get("guard", "0")) & 7,
                    sorcerer=m["header"].get("sorcerer", "no").lower() == "yes")
        bits = coco_rooms([dict(look, tiles=sum((rows[gy * 3 + j][gx * 10:gx * 10 + 10] for j in range(3)), []),
                                below=rows[gy * 3 + 3][gx * 10:gx * 10 + 10] if (gx, gy + 1) in pos else None)
                           for gx, gy in pos])
        for (gx, gy), b in zip(pos, bits):
            im = Image.frombytes("RGB", (240, 192), coco_tools().preview.tv_rgb(b, 240))
            im = im.resize((rw * scale, 96 * scale), Image.NEAREST if scale % 2 == 0 else Image.LANCZOS)
            d = ImageDraw.Draw(im)
            for r in range(3):
                for c in range(10):
                    t = rows[gy * 3 + r][gx * 10 + c]
                    if t[0] in "GgPDEC":
                        d.text((c * tw * scale + 2, (r * 32 + 6) * scale), t, fill=(255, 255, 255))
            d.text((4, 0), str(pos[(gx, gy)]), fill=(255, 255, 0))
            img.paste(im, (gx * (rw + 4) * scale, gy * 100 * scale))
        return _png(img)
    for (gx, gy), rn in pos.items():
        rm = ["".join(rows[gy * 3 + j][gx * 10:gx * 10 + 10]).replace("-", ".") for j in range(3)]
        safe = ["".join(t + (m_ if m_ not in "b" else ".") for t, m_ in zip(r[0::2], r[1::2])) for r in rm]
        below = None
        if (gx, gy + 1) in pos:
            below = "".join(rows[gy * 3 + 3][gx * 10:gx * 10 + 10]).replace("-", ".")
        im = mockup.render_room(safe, th, below=below)
        d = ImageDraw.Draw(im)
        for r in range(3):
            for c in range(10):
                t, mo = rm[r][c * 2], rm[r][c * 2 + 1]
                x, y = c * 16 + 8, r * 32 + 28
                if mo in "@a<>{}":
                    col = (255, 180, 31) if mo in "@a" else (255, 61, 16)
                    d.rectangle([x - 3, y - 22, x + 3, y], fill=col)
                if t in "GgPDEC":
                    d.text((c * 16 + 1, r * 32 + 6), t + mo, fill=(255, 255, 255))
        d.text((2, 0), str(rn), fill=(255, 255, 0))
        img.paste(im.resize((160 * scale, 96 * scale), Image.NEAREST), (gx * 164 * scale, gy * 100 * scale))
    return _png(img)


def b64(data):
    return base64.b64encode(data).decode("ascii")
