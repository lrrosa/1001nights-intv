# 1001 Nights Adventure — Level Editor

A visual editor to make new levels for the game, test them in the emulator and
build a full game with them. It runs in your browser, but everything stays on
your computer (the server only accepts connections from this machine). The
interface is in English and Portuguese (it follows your browser's language;
the button at the top right switches).

## Starting it

- **Release package:** double-click `editor.bat` (Windows) or
  `Editor.command` (macOS), or run `./editor.sh` (Linux). Everything it needs
  is in the package.
- **From the source:** double-click `editor.bat` in the game folder
  (Windows), run `./editor.sh` (Linux, macOS) or `python editor/server.py`.

The editor opens `http://127.0.0.1:8611/` in your browser. Close the terminal
window (or press Ctrl+C) to stop it.

From the source it needs Python 3 with Pillow (`python -m pip install pillow`)
and, to test levels and build ROMs, jzIntv (`as1600`, `bin2rom`, `jzintv`) and
system ROMs: Mattel's `exec.bin` and `grom.bin` (not distributable) or
jzIntv's free `miniexec.bin` and `minigrom.bin`. By default the editor looks
in `../jzintv/bin/`, `../` (Mattel's ROMs) and `../jzintv/rom/` (the free
ones). If yours are elsewhere, copy `editor/config.example.json` to
`editor/config.json` and set the paths (relative to the `editor/` folder).
jzIntv can be built from source (GPL v2) on Windows, Linux and macOS; see
`packaging/build-jzintv.sh`.

For the CoCo version (below) it also needs
[asm6809](https://www.6809.org.uk/asm6809/) and
[XRoar](https://www.6809.org.uk/xroar/), with the Color Computer's ROMs in a
`roms` folder next to XRoar. None of these is in the release package. The
editor looks for them in `../asm6809/` and `../xroar/` (or folders named
`asm6809-<version>`, `xroar-<version>`), then on the PATH; the environment
variables `ASM6809` and `XROAR` or `editor/config.json` can point elsewhere.
Checking levels and seeing them as on the CoCo needs neither.

## Using it

- Pick a piece on the left and click or drag on the map (the mouse pointer
  shows the piece). **Shift+drag** fills a rectangle; **Ctrl+click** (either
  Ctrl key) picks the piece from the map (again on the same tile: the
  decoration or character on it); **Esc** (or the **Pointer**) lets go of the
  piece.
- Click a **+** next to a room to add an empty room (right-click the **+**
  for a room with floor on all 3 rows). **Right-click** a room to erase a
  piece (or just its decoration or character), copy, paste or delete the
  room, **Test from here**, or **See it in the emulator** (the room as the
  game draws it).
- **Gates and plates:** put the gate down and choose under the palette
  whether it **shuts by itself** or **stays open** once a plate opens it.
  Then put the plate down and click the gate it opens (or shuts). Point at a
  plate or gate to see the link (green = opens, red = shuts); right-click a
  plate to change its gate, or a gate to switch between "shuts by itself" and
  "stays open". The editor picks the gate numbers (in the file: 0–7 shut by
  themselves, 8–F stay open) and never repeats one.
- The **Check** tab runs the game's own level checker (`tools/check.py`) on
  every change: a reachable exit, dead ends, loose floors that trap the
  player, gates that can be jumped, loose blades, items out of reach, and the
  limits (31 rooms, 32 objects, 16 gates). Click an item to see it on the map.
  **Reach** marks where the prince can stand; **Route** shows the way to the
  exit.
- **Test level** (F5) builds a cartridge with just that level, starting
  straight in it (no title), and opens it in jzIntv. **Play here** plays it
  inside the page instead, with jzIntv compiled to WebAssembly; it needs no
  system ROMs (it uses the free ones, or Mattel's if you pick yours, which
  stay in your browser).
- The **Campaign** tab orders levels into a full game (the original ones,
  yours, in any order), checks them all, builds the ROM
  (`build/editor/game-<name>/nights.rom`) and opens it to play.
- The list next to **Test level** chooses the **machine**, Intellivision or
  TRS-80 CoCo; see below.
- Keyboard: arrow keys move the cursor on the map, Space paints, Delete
  erases (again: the decoration left over), I picks the piece, Shift+F10 opens
  the menu; Ctrl+Z / Ctrl+Y, Ctrl+S, + / −.

Where things are: your levels in `mylevels/` (`mylevels/level-1.txt` is a
complete demo level to learn from), campaigns in `campaigns/`, the game's 12
levels in `levels/` (the editor asks before overwriting them). Deleted levels
and campaigns go to `.trash/`.

## Levels for the CoCo

The game also runs on the TRS-80 Color Computer 1 and 2 (see
[coco/README.md](../coco/README.md)), from the same level files. With
**TRS-80 CoCo** chosen:

- the map and the pieces look as they do on the CoCo, in the colours a
  television makes of its pixels;
- the rules and the limits are the same: a level that is valid for the
  Intellivision is valid for the CoCo. In its name the CoCo shows letters,
  digits and `! & ' ( ) , - . / : ?`;
- **Test level**, **Test from here** and **See it in the emulator** use XRoar
  (**Play here** is for the Intellivision only);
- a campaign becomes `nights.bin`, a disk (`nights.dsk`) and a tape
  (`nights.cas`) in `build/editor/game-<name>-coco/`. It holds fewer levels
  than the Intellivision's ROM, about 14 of 15 rooms; the editor tells how
  much room is left.

A level is not tied to a machine: change the list back and it is an
Intellivision level again.

## AI agents (MCP)

`editor/mcp_server.py` is an MCP server (stdio, standard library only) with
the same operations: `get_reference`, `list_levels`, `read_level`,
`create_level`, `write_level`, `edit_tiles`, `validate_level`,
`render_level` (a picture), `playtest_level` (runs the level in the emulator
with a scripted input and returns screenshots), `test_level` (opens the
emulator window for a person to play), `save_campaign`, `build_campaign`.
Those that check, draw, run or build take `machine`: `intellivision` (the
default) or `coco`.

Claude Code finds the server by itself through `.mcp.json` in the game
folder. For other clients (Claude Desktop, etc.):

```json
{
  "mcpServers": {
    "nights-levels": {
      "command": "python",
      "args": ["C:/path/to/1001nights/editor/mcp_server.py"]
    }
  }
}
```

## How it fits the game

- `editor/core.py` does everything (both servers call it): level text ⇄
  model, validation through `tools/levels.py` + `tools/check.py`, builds in
  `build/editor/<name>/` from a copy of `src/` with its own `levels.asm` and
  `opts.asm` (`TEST_MODE` = boot straight into level 1), jzIntv runs.
- Level header fields used by the ROM: `sword:` (yes / no / auto: the prince
  starts with his sword unless the level has one to find) and `sorcerer:`
  (yes: the strong guard is the final boss). They used to depend on the
  level's number (1 and 12); now any level can sit anywhere in a campaign.
- The editor draws rooms with the game's own cards, theme colours and sprites,
  read from `tools/gfx_bg.py`, `tools/sprites.py` and `src/*.asm`.
- For the CoCo, `core.py` uses the CoCo version's own tools: the levels' data
  from `coco/tools/mkdata.py`, builds in `build/editor/<name>-coco/` from a
  copy of `coco/src/` (`TEST_GAME` = begin in level 1), scripted runs through
  `coco/tools/xrtest.py`. The server draws the rooms (`coco/tools/preview.py`)
  and the page colours their pixels.
