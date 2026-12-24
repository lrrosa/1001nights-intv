# 1001 Nights Adventure

An original cinematic platformer for the **Mattel Intellivision**, written in
CP1610 assembly: 12 levels of dungeons and palaces, guards, swords, traps,
gates and pressure plates. It comes with a visual **level editor** (in the
browser) and an **MCP** server so AI agents can make levels too.

<p>
<img src="docs/title.png" alt="Title screen" width="400">
</p>

![Level editor](docs/editor.png)

## Download and play

The [Releases](https://github.com/lrrosa/1001nights-intv/releases/latest) page
has a ready-to-run package for **Windows**, **Linux** and **macOS** (Apple
Silicon and Intel) with the game ROM, the level editor, the jzIntv emulator,
free system ROMs and a bundled Python: unzip it and open `play` or `editor`
(see `README.txt` in the package). The ROM is there on its own too, for other
emulators and flash carts.

Controls in jzIntv: arrow keys move, Shift jumps, Ctrl or Alt is the action
button (sword; with an arrow key, a careful step), number keys pause, F9
toggles full screen, F1 quits.

## What is in this repository

| Folder | Contents |
|---|---|
| `src/` | Game source (CP1610 assembly, `main.asm`) |
| `levels/` | The game's 12 levels, as text |
| `mylevels/` | Levels made in the editor; `level-1.txt` is a **demo level** to learn from |
| `editor/` | Level editor (web + MCP); see [editor/README.md](editor/README.md) |
| `tools/` | Graphics and level generators, level checker (`check.py`), emulator test runner |
| `tests/` | Scripted emulator tests |
| `packaging/`, `.github/` | Release packages (jzIntv built from source) |

## Building from source

Needs:

- Python 3 with Pillow (`python -m pip install pillow`)
- jzIntv / SDK-1600 (`as1600`, `bin2rom`, `jzintv`), looked up in
  `../jzintv/bin/` and then on the PATH
- System ROMs: Mattel's `exec.bin` and `grom.bin` (**not included**) in
  `../`, or jzIntv's free `miniexec.bin` and `minigrom.bin` (from the jzIntv
  source, `src/emscripten/`) in `../jzintv/rom/`. The editor's **Play here**
  button runs jzIntv compiled to WebAssembly and needs neither.

```sh
python tools/levels.py   # levels -> src/levels.asm
sh build.sh              # -> build/nights.rom
jzintv -e ../jzintv/rom/miniexec.bin -g ../jzintv/rom/minigrom.bin build/nights.rom
```

## Level editor

Double-click `editor.bat` (Windows) or run `./editor.sh` (Linux, macOS); it
opens `http://127.0.0.1:8611/`. Open the level `mylevels/level-1.txt` for a
complete example: 21 rooms with plate-linked gates, traps and a sword to
find. It also draws, tests and builds levels for the
[CoCo version](coco/README.md). Details in [editor/README.md](editor/README.md).

## Making a release

Push a tag `v*` (for example `v1.1.0`). `.github/workflows/release.yml` builds
jzIntv on each system, puts the packages together with `packaging/` and makes
a draft release to check and publish.

## License

GPL v3 or later ([LICENSE](LICENSE)). The files in `editor/static/play/` are
jzIntv compiled to WebAssembly, under GPL v2 or later; see
`editor/static/play/SOURCE.txt` for the source.
