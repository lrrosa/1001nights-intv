# jzIntv in the browser ("Play here")

The editor can play a test ROM inside the page instead of opening a jzIntv
window. The emulator is jzIntv by Joe Zbiciak, compiled to WebAssembly with
Emscripten. This folder holds what is needed to rebuild it. The built files
go to `editor/static/play/`.

| file | what |
|---|---|
| `jzintv_web.c` | web front end, derived from jzIntv's own `src/jzintv_em.c` |
| `Makefile.web` | Emscripten build of the emulator and of `as1600` |
| `build.sh` | copies the two files above into a jzIntv checkout and builds |
| `test_as1600.js` | assembles the game with `as1600.wasm` in Node and compares it with a native build |

## Building

Linux, macOS or WSL, with [emsdk](https://emscripten.org/docs/getting_started/downloads.html):

```sh
git clone https://github.com/moqucu/jzintv ../jzintv-src      # next to the game folder
source ~/emsdk/emsdk_env.sh
sh editor/wasm/build.sh ../jzintv-src
node editor/wasm/test_as1600.js editor/static/play/as1600.js src build   # optional check
```

`build.sh` writes `jzintv_web.js/.wasm`, `as1600.js/.wasm` and
`BUILD-INFO.txt` (the jzIntv commit and the Emscripten version) into
`editor/static/play/`. The editor shows the **Play here** buttons only when
`static/play/jzintv_web.wasm` exists, so without a build nothing changes.

## How it works

* The server builds the ROM exactly as for **Test level** (`/api/test` with
  `run: false`) and serves it at `/api/rom?build=test&ext=rom`.
* `static/playhere.js` opens a dialog with an `<iframe>` (`static/play/player.html`).
  The frame is reloaded for every run, so each test starts with a fresh emulator
  and closing the dialog stops it and its sound.
* `static/play/player.js` writes the ROM (and optional EXEC/GROM) into the
  Emscripten file system and starts jzIntv with arguments
  (`-z640x480x32 -s0 -r0 --kbdhackfile=/nights.kbd -e … -g … /nights.rom`).
* Keys (the `KEYMAP` in `player.js`): arrows/WASD = disc, Z/Space/Shift = top
  button (jump), X/C/Ctrl = lower buttons (action), P = keypad (pause), Esc = close.
* The emulation is paced by the clock (`jzintv_web.c`), not one frame per
  `requestAnimationFrame`, so it runs at the right speed on 120/144 Hz screens.
* Sound: jzIntv's `snd/snd_sdl.c` converts formats itself with `SDL_AudioCVT`,
  which its Emscripten build leaves out, and Web Audio only takes float
  samples, so as is the game would be silent. `Makefile.web` compiles that
  file with `SDL_OpenAudio` renamed to `web_SDL_OpenAudio()` (in
  `jzintv_web.c`), which lets SDL do the conversion. The jzIntv checkout
  itself is not changed.
* While the browser tab is hidden it slows `requestAnimationFrame` down, so
  the game crawls (and goes quiet) until you come back.

## EXEC and GROM

jzIntv's source contains small free replacements, a **mini EXEC** and **mini
GROM** (`src/emscripten/web_files.c`, used by Joe Zbiciak's own web build). They
are built into `jzintv_web.wasm` and are the default. 1001 Nights only uses the
EXEC to start, so it plays the same; only the GROM font letters look a little
different.

Players who own Mattel's `exec.bin` and `grom.bin` can choose them in the dialog
(System ROMs). They are kept in that browser only (IndexedDB) and never sent to
the server. Mattel's files are never bundled or served.

## License

jzIntv is GPL v2 (or later). Whoever hands out the `.wasm` files must also
offer the corresponding source: the jzIntv commit in `BUILD-INFO.txt` plus the
files in this folder. `static/play/SOURCE.txt` says so next to the binaries,
and the dialog links to it. The editor's own code runs jzIntv as a separate
program (its own frame, talking through files and `postMessage`), much like it
runs `jzintv.exe` today, so it should count as "mere aggregation" under the GPL.
That is a practical reading, not legal advice.
