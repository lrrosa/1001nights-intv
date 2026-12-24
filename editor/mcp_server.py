#!/usr/bin/env python3
"""
1001 Nights Adventure - level editor MCP server (for AI agents).

    python editor/mcp_server.py          (stdio; see editor/README.md)

The same operations as the visual editor (editor/server.py), through the
same code (editor/core.py): read and write levels, edit tiles, run the
game's level checker, render the map, build ROMs, run a level headless in
jzIntv with a scripted input and get screenshots, or open it in a window
for the person at the computer.  The same for the CoCo version, in XRoar,
with machine: "coco".  Only the standard library is needed.
"""
import io, json, os, sys, traceback

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import core  # noqa: E402

PROTOCOLS = ["2025-06-18", "2025-03-26", "2024-11-05"]
OUT = sys.stdout                 # protocol messages only; prints go to stderr
sys.stdout = sys.stderr

INSTRUCTIONS = """\
Tools to make and test levels for 1001 Nights Adventure, an Intellivision
platformer. Call get_reference first: it explains the level text format
(rooms of 10x3 two-character tiles), the tile codes and the rules.
Typical loop: create_level or read_level -> write_level / edit_tiles ->
validate_level (the game's own checker: the exit must be reachable, no
soft-locks...) -> render_level to look at it -> playtest_level to run it in
the emulator with scripted input and see screenshots -> test_level with
open_window=true to let the person play it. Levels made here live in
mylevels/; the 12 levels of the game (levels/) are read-only unless the
person asks to change them (overwrite_official). A campaign is the ordered
list of levels of a full game (save_campaign, build_campaign).
The game also runs on the TRS-80 Color Computer (CoCo) from the same level
files: pass machine: "coco" to check, draw, run or build for it."""

LEVEL_ARG = {"type": "string", "description": "level id, e.g. 'mylevels/desert.txt' or 'levels/level03.txt' (see list_levels)"}
MACHINE_ARG = {"type": "string", "enum": core.MACHINES, "default": core.INTV,
               "description": "the version of the game: Intellivision (jzIntv) or TRS-80 Color Computer 1/2 (XRoar)"}
TEXT_ARG = {"type": "string", "description": "a whole level as text (instead of a saved level)"}
START_ARG = {
    "type": "object", "description": "optional: where the prince starts (for testing a spot)",
    "properties": {"room": {"type": "integer"}, "row": {"type": "integer", "minimum": 0, "maximum": 2},
                   "col": {"type": "integer", "minimum": 0, "maximum": 9},
                   "facing": {"type": "string", "enum": ["right", "left"]}},
    "required": ["room", "row", "col"]}

TOOLS = [
    dict(name="get_reference", description="The level format, tile codes, rules and limits. Read this first.",
         inputSchema={"type": "object", "properties": {}}),
    dict(name="list_levels", description="All levels (the game's own and the ones made in the editor) and campaigns.",
         inputSchema={"type": "object", "properties": {}}),
    dict(name="read_level", description="A level's text (header + world map) and a sketch of where each numbered room is.",
         inputSchema={"type": "object", "properties": {"level": LEVEL_ARG}, "required": ["level"]}),
    dict(name="create_level",
         description="Make a new level in mylevels/ from a starting template (floors, a prince start, an exit door and its plate). Returns its id and text.",
         inputSchema={"type": "object", "properties": {
             "name": {"type": "string", "description": "up to 20 characters"},
             "theme": {"type": "string", "enum": core.THEMES},
             "rooms_wide": {"type": "integer", "minimum": 1, "maximum": 8, "default": 3},
             "rooms_high": {"type": "integer", "minimum": 1, "maximum": 6, "default": 1}},
             "required": ["name"]}),
    dict(name="write_level",
         description="Save a whole level from its text (the format of get_reference). Without 'level' a new file is made in mylevels/. Returns the id and the checker's report.",
         inputSchema={"type": "object", "properties": {
             "level": LEVEL_ARG, "text": {"type": "string", "description": "the whole level text"},
             "machine": MACHINE_ARG,
             "overwrite_official": {"type": "boolean", "description": "allow replacing one of the game's levels (only when the person asked)"}},
             "required": ["text"]}),
    dict(name="edit_tiles",
         description="Change single tiles of a saved level and save it. Each edit names a room (number, as in read_level), row 0-2 (top to bottom), col 0-9 and the new two-character tile. Returns the checker's report.",
         inputSchema={"type": "object", "properties": {
             "level": LEVEL_ARG,
             "edits": {"type": "array", "items": {"type": "object", "properties": {
                 "room": {"type": "integer"}, "row": {"type": "integer"}, "col": {"type": "integer"},
                 "tile": {"type": "string", "minLength": 2, "maxLength": 2}}, "required": ["room", "row", "col", "tile"]}},
             "machine": MACHINE_ARG,
             "overwrite_official": {"type": "boolean"}},
             "required": ["level", "edits"]}),
    dict(name="validate_level",
         description="Run the game's level checker: is the exit reachable, soft-locks, loose floors that strand the player, gates that can be jumped, blades in the air, unreachable items, limits. 'valid' must be true for a good level.",
         inputSchema={"type": "object", "properties": {"level": LEVEL_ARG, "text": TEXT_ARG, "machine": MACHINE_ARG}}),
    dict(name="render_level", description="A picture of the whole level (all rooms, numbered) drawn with the game's graphics.",
         inputSchema={"type": "object", "properties": {"level": LEVEL_ARG, "text": TEXT_ARG, "machine": MACHINE_ARG,
                                                         "scale": {"type": "integer", "minimum": 1, "maximum": 3, "default": 2}}}),
    dict(name="playtest_level",
         description=("Build a game with only this level and run it headless in the emulator with a scripted input; returns the screenshots. "
                      "The script starts with the prince standing at his start. Lines: 'press <input> <ticks>' (hold, then release), "
                      "'hold <input> <ticks>', 'wait <ticks>', 'shot' (screenshot), 'dump <SYMBOL> <n>' (memory). "
                      "Inputs: right left up down jump action, combined with '+' (e.g. right+action = careful step). 20 ticks = 1 second. "
                      "Example: 'shot\\npress right 20\\nshot\\npress up 12\\nwait 10\\nshot'."),
         inputSchema={"type": "object", "properties": {"level": LEVEL_ARG, "text": TEXT_ARG, "script": {"type": "string"},
                                                         "start": START_ARG, "machine": MACHINE_ARG}, "required": ["script"]}),
    dict(name="test_level",
         description="Build a game with only this level (it boots straight into it). With open_window=true the emulator opens on the person's screen so they can play it.",
         inputSchema={"type": "object", "properties": {"level": LEVEL_ARG, "text": TEXT_ARG, "start": START_ARG,
                                                         "machine": MACHINE_ARG,
                                                         "open_window": {"type": "boolean", "default": False}}}),
    dict(name="save_campaign",
         description="Save a campaign: the ordered list of level ids of a full game. Without 'campaign' a new one is made.",
         inputSchema={"type": "object", "properties": {
             "campaign": {"type": "string", "description": "campaign id, e.g. 'campaigns/my-adventure.json'"},
             "name": {"type": "string"}, "levels": {"type": "array", "items": {"type": "string"}}},
             "required": ["name", "levels"]}),
    dict(name="build_campaign",
         description="Check every level of a campaign and build the full game's ROM ('official' = the original 12 levels); for the CoCo a .bin, a disk and a tape image. With open_window=true it opens in the emulator.",
         inputSchema={"type": "object", "properties": {"campaign": {"type": "string"}, "machine": MACHINE_ARG,
                                                         "open_window": {"type": "boolean", "default": False}},
                      "required": ["campaign"]}),
]


def text(s):
    return {"type": "text", "text": s}


def image(png):
    return {"type": "image", "data": core.b64(png), "mimeType": "image/png"}


def room_sketch(rows):
    """where each numbered room is, e.g.  [ 1][ 2][ 3]\n[  ][ 4][  ]"""
    pos = core.room_numbers(rows)
    out = []
    for gy in range(len(rows) // 3):
        out.append("".join("[%2s]" % pos.get((gx, gy), "") for gx in range(len(rows[0]) // 10)))
    return "\n".join(out)


def to_rc(rows, room, row, col):
    pos = {n: xy for xy, n in core.room_numbers(rows).items()}
    if room not in pos:
        raise core.EditorError("no room %s (rooms are 1..%d)" % (room, len(pos)))
    if not (0 <= row <= 2 and 0 <= col <= 9):
        raise core.EditorError("row must be 0-2 and col 0-9")
    gx, gy = pos[room]
    return gy * 3 + row, gx * 10 + col


def where(rows, cell):
    R, C = cell
    n = core.room_numbers(rows).get((C // 10, R // 3))
    return {"room": n, "row": R % 3, "col": C % 10}


def level_source(a):
    lid = a.get("level")
    txt = a.get("text")
    if txt is None and not lid:
        raise core.EditorError("give 'level' (an id) or 'text'")
    name, txt = core.level_text(lid if txt is None else (lid or "level"), None, txt)
    return name, txt


def report(name, txt, machine=core.INTV, num=1):
    res = core.validate(level=name, text=txt, num=num, machine=machine)
    rows = None
    try:
        rows = core.parse_text(txt, name)["rows"]
    except Exception:
        pass
    items = []
    for it in res["items"]:
        d = {"severity": it["sev"], "message": it["text"].lstrip("! ")}
        if rows and it["cells"] and it["sev"] != "info":
            d["at"] = [where(rows, c) for c in it["cells"][:12]]
        if it.get("sub"):
            d["details"] = it["sub"]
        items.append(d)
    summary = {"valid": res["valid"], "exit_reachable": res.get("ok", False), "items": items}
    if res.get("stats"):
        summary["stats"] = res["stats"]
        summary["route_rooms"] = res.get("route")
        summary["reachable_places"] = res.get("reach")
    return summary, core.validate_text_report(res)


def _start(rows, s):
    if not s:
        return None
    R, C = to_rc(rows, int(s["room"]), int(s["row"]), int(s["col"]))
    return (R, C, 1 if s.get("facing") == "left" else 0)


def call(name, a):
    machine = a.get("machine", core.INTV)
    emulator = "XRoar" if core.is_coco(machine) else "jzIntv"
    if name == "get_reference":
        return [text(core.reference_text())]
    if name == "list_levels":
        lv = core.list_levels()
        cs = core.list_campaigns()
        return [text(json.dumps({"levels": lv, "campaigns": cs}, indent=1))]
    if name == "read_level":
        m = core.load_level(a["level"])
        txt = core.to_text(m)
        return [text("%s%s\n\nRooms (numbers used by the checker and edit_tiles):\n%s"
                     % ("(one of the game's own levels)\n" if m["official"] else "", txt, room_sketch(m["rows"])))]
    if name == "create_level":
        m = core.blank_model(a["name"], a.get("theme", "dungeon"), int(a.get("rooms_wide", 3)), int(a.get("rooms_high", 1)))
        lid = core.new_level_id(m["header"]["name"])
        core.save_level(lid, m)
        return [text("created %s\n\n%s\nRooms:\n%s" % (lid, core.to_text(m), room_sketch(m["rows"])))]
    if name == "write_level":
        lid = a.get("level")
        txt = a["text"]
        if lid and lid.startswith(core.OFFICIAL_DIR + "/") and not a.get("overwrite_official"):
            raise core.EditorError("%s is one of the game's levels: save under mylevels/ (or pass overwrite_official "
                                   "if the person asked to change it)" % lid)
        m = core.parse_text(txt, lid or "level")
        lid = lid or core.new_level_id(m["header"].get("name", "level"))
        core.save_level(lid, m)
        summary, rep = report(lid, core.to_text(m), machine)
        return [text("saved %s\n\n%s\n%s" % (lid, rep, json.dumps(summary, indent=1)))]
    if name == "edit_tiles":
        lid = a["level"]
        if lid.startswith(core.OFFICIAL_DIR + "/") and not a.get("overwrite_official"):
            raise core.EditorError("%s is one of the game's levels: copy it to mylevels/ with write_level first" % lid)
        m = core.load_level(lid)
        for e in a["edits"]:
            t = e["tile"]
            if len(t) != 2 or " " in t or t == "--":
                raise core.EditorError("bad tile %r" % t)
            R, C = to_rc(m["rows"], int(e["room"]), int(e["row"]), int(e["col"]))
            m["rows"][R][C] = t
        core.save_level(lid, m)
        summary, rep = report(lid, core.to_text(m), machine)
        return [text("saved %s (%d tiles)\n\n%s\n%s" % (lid, len(a["edits"]), rep, json.dumps(summary, indent=1)))]
    if name == "validate_level":
        nm, txt = level_source(a)
        summary, rep = report(nm, txt, machine)
        return [text(rep + "\n" + json.dumps(summary, indent=1))]
    if name == "render_level":
        nm, txt = level_source(a)
        png = core.render_png(text=txt, level=nm, scale=int(a.get("scale", 2)), machine=machine)
        return [image(png), text("Rooms are numbered in yellow; gates/plates/exits show their id; " + (
            "the prince and the guards stand where they start." if core.is_coco(machine) else
            "the orange marker is the prince's start, red ones are guards."))]
    if name in ("test_level", "playtest_level"):
        nm, txt = level_source(a)
        rows = core.parse_text(txt, nm)["rows"]
        r = core.build([dict(id=nm, text=txt)], name="agent-test", test=True, start=_start(rows, a.get("start")),
                       machine=machine)
        if not r["ok"]:
            return [text("build failed:\n" + "\n".join(r["errors"]))], True
        if name == "test_level":
            msg = "%s built: %s" % ("game" if core.is_coco(machine) else "ROM", r["rom"])
            if a.get("open_window"):
                core.run_rom(r["rom"], machine)
                msg += "\n%s is open on the person's screen." % emulator
            return [text(msg)]
        p = core.playtest(r["dir"], a["script"], machine=machine)
        out = [text("%d screenshot(s)%s" % (len(p["shots"]), ("\nmemory:\n" + "\n".join(p["dumps"])) if p["dumps"] else ""))]
        out += [image(s) for s in p["shots"]]
        return out
    if name == "save_campaign":
        cid = core.save_campaign(a.get("campaign"), a["name"], a["levels"])
        return [text("saved %s" % cid)]
    if name == "build_campaign":
        c = core.get_campaign(a["campaign"])
        lines, ok = [], True
        for i, lid in enumerate(c["levels"]):
            res = core.validate(level=lid, num=i + 1, machine=machine)
            ok &= res["valid"]
            lines.append("%2d %-26s %s" % (i + 1, lid, "valid" if res["valid"] else "NOT VALID: " +
                                           "; ".join(it["text"] for it in res["items"] if it["sev"] == "error")))
        r = core.build_campaign(a["campaign"], machine)
        if not r["ok"]:
            return [text("\n".join(lines) + "\n\nbuild failed:\n" + "\n".join(r["errors"]))], True
        u = r["usage"]
        if core.is_coco(machine):
            msg = "%s\n\nprogram: %s (with nights.dsk and nights.cas)\nlevels take %d bytes; %d bytes free" % (
                "\n".join(lines), r["rom"], u["levels_bytes"], u["data_free"])
        else:
            msg = "%s\n\nROM: %s\nlevels take %d words; %d words free in the data segment" % (
                "\n".join(lines), r["rom"], u["levels_words"], u["data_free"])
        if not ok:
            msg += "\nWARNING: some levels did not pass the checker."
        if a.get("open_window"):
            core.run_rom(r["rom"], machine)
            msg += "\n%s is open on the person's screen." % emulator
        return [text(msg)]
    raise core.EditorError("unknown tool %s" % name)


def handle(msg):
    mid, method, params = msg.get("id"), msg.get("method"), msg.get("params") or {}
    if method == "initialize":
        v = params.get("protocolVersion")
        return {"protocolVersion": v if v in PROTOCOLS else PROTOCOLS[0],
                "capabilities": {"tools": {"listChanged": False}},
                "serverInfo": {"name": "nights-levels", "version": "1.0.0"},
                "instructions": INSTRUCTIONS}
    if method == "ping":
        return {}
    if method == "tools/list":
        return {"tools": TOOLS}
    if method == "tools/call":
        try:
            r = call(params.get("name"), params.get("arguments") or {})
            content, err = (r if isinstance(r, tuple) else (r, False))
            return {"content": content, "isError": err}
        except (core.EditorError, core.LV.LevelError, KeyError, ValueError, TypeError) as e:
            return {"content": [text("error: %s" % e)], "isError": True}
        except Exception as e:
            traceback.print_exc()
            return {"content": [text("internal error: %s: %s" % (type(e).__name__, e))], "isError": True}
    if mid is None:                    # notifications (initialized, cancelled...)
        return None
    raise LookupError(method)


def main():
    for line in sys.stdin:
        line = line.strip()
        if not line:
            continue
        try:
            msg = json.loads(line)
        except ValueError:
            OUT.write(json.dumps({"jsonrpc": "2.0", "id": None,
                                  "error": {"code": -32700, "message": "parse error"}}) + "\n")
            OUT.flush()
            continue
        try:
            res = handle(msg)
            if msg.get("id") is None:
                continue
            reply = {"jsonrpc": "2.0", "id": msg["id"], "result": res}
        except LookupError as e:
            reply = {"jsonrpc": "2.0", "id": msg.get("id"), "error": {"code": -32601, "message": "unknown method %s" % e}}
        OUT.write(json.dumps(reply) + "\n")
        OUT.flush()


if __name__ == "__main__":
    main()
