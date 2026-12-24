1001 NIGHTS ADVENTURE
=====================
An original platform game for the Mattel Intellivision, with a level editor.

https://github.com/lrrosa/1001nights-intv

This package has everything needed: the game (1001nights.rom), the jzIntv
emulator, free system ROMs and a Python for the level editor.


PLAY
----
  Windows: double-click play.bat
  Linux:   ./play.sh
  macOS:   double-click Play.command

  Arrow keys .................... move
  Shift ......................... jump
  Ctrl or Alt ................... action: sword, careful step (with an arrow)
  Number keys ................... pause
  F9 full screen, F12 reset, F1 quit

  1001nights.rom also runs in other Intellivision emulators and on flash
  carts.

  The game exists for the TRS-80 Color Computer 1 and 2 (64K) too: a disk,
  a cassette and a program file on the release page. How to load them, and
  the keys: 1001nights/coco/README.md


LEVEL EDITOR
------------
  Windows: double-click editor.bat
  Linux:   ./editor.sh
  macOS:   double-click Editor.command

  The editor opens in your web browser (http://127.0.0.1:8611/). Close the
  terminal window (or press Ctrl+C) to stop it. Open the level "LEVEL 1"
  (1001nights/mylevels/level-1.txt) for a complete demo level.
  Levels work on the Color Computer as well; to build and test them for it
  you also need asm6809 and XRoar, which are not in this package.
  Manual: 1001nights/editor/README.md


SYSTEM ROMS
-----------
  The game runs on jzIntv's free system ROMs (jzintv/rom/miniexec.bin and
  minigrom.bin). If you own Mattel's original ROMs, copy exec.bin and
  grom.bin into this folder (next to 1001nights.rom) to use them instead.


macOS
-----
  The programs are not signed by Apple. If macOS blocks them, open Terminal
  in this folder and run once:
      xattr -dr com.apple.quarantine .
  Or right-click the .command file and choose Open.


LINUX
-----
  The emulator needs a desktop session (X11 or Wayland). On minimal systems
  a sound or video library of the system may be missing.


LICENSES
--------
  1001 Nights Adventure: GPL v3 or later (1001nights/LICENSE).
  jzIntv: GPL v2 or later (jzintv/COPYING.txt, jzintv/SOURCE.txt).
  Python: PSF License (python/). Pillow: MIT-CMU License.
