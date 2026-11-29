#!/bin/sh
# Put together a ready-to-run release package:
#   sh packaging/make-package.sh <version> <linux|macos|windows> <arch> \
#        <jzintv-bin-dir> <jzintv-source-dir> <python-install_only.tar.gz> <out-dir>
# Layout of the package (the same as a development checkout):
#   1001nights-<version>/
#     1001nights.rom          the game, ready to play
#     jogar / editor          launchers (.bat, .sh or .command)
#     LEIA-ME.txt             how to use it (Portuguese and English)
#     1001nights/             game source, levels and the level editor
#     jzintv/bin/             jzIntv, as1600 and bin2rom built from source
#     jzintv/rom/             jzIntv's free EXEC and GROM replacements
#     python/                 Python 3 with Pillow, for the editor
set -eu
VER=$1; OS=$2; ARCH=$3; JZBIN=$4; JZSRC=$5; PYTGZ=$6; OUT=$7
HERE=$(cd "$(dirname "$0")" && pwd)
REPO=$(cd "$HERE/.." && pwd)
JZSRC=$(cd "$JZSRC" && pwd); JZBIN=$(cd "$JZBIN" && pwd)
mkdir -p "$OUT"; OUT=$(cd "$OUT" && pwd)
NAME=1001nights-$VER
STAGE=$OUT/stage/$NAME
rm -rf "$OUT/stage"; mkdir -p "$STAGE"
X=; [ "$OS" = windows ] && X=.exe

# game + editor: the committed tree, nothing local
(cd "$REPO" && git archive --format=tar --prefix=1001nights/ HEAD) | tar -xf - -C "$STAGE"
rm -rf "$STAGE/1001nights/.github" "$STAGE/1001nights/packaging"

# emulator and assembler, free system ROMs, licence and source
mkdir -p "$STAGE/jzintv/bin" "$STAGE/jzintv/rom"
for p in jzintv as1600 bin2rom; do cp "$JZBIN/$p$X" "$STAGE/jzintv/bin/"; done
cp "$JZSRC/src/emscripten/miniexec.bin" "$JZSRC/src/emscripten/minigrom.bin" "$STAGE/jzintv/rom/"
cp "$JZSRC/LICENSE" "$STAGE/jzintv/COPYING.txt"
JZCOMMIT=$(git -C "$JZSRC" rev-parse HEAD)
sed "s/@COMMIT@/$JZCOMMIT/g; s/@VERSION@/$VER/g" "$HERE/jzintv-SOURCE.txt" > "$STAGE/jzintv/SOURCE.txt"

# Python for the editor (python-build-standalone) + Pillow
tar -xzf "$PYTGZ" -C "$STAGE"
if [ "$OS" = windows ]; then PY=$STAGE/python/python.exe; else PY=$STAGE/python/bin/python3; fi
"$PY" -m pip install --disable-pip-version-check --no-warn-script-location --only-binary=:all: pillow
"$PY" -c "import PIL; print('Pillow', PIL.__version__)"

# build the ROM with the packaged tools (also proves they work)
(cd "$STAGE/1001nights" && "$PY" tools/levels.py > /dev/null && sh build.sh)
cp "$STAGE/1001nights/build/nights.rom" "$STAGE/1001nights.rom"
rm -rf "$STAGE/1001nights/build"
find "$STAGE" -name __pycache__ -type d -prune -exec rm -rf {} +

# smoke test: boot the game with the free ROMs, no window, one screenshot
T=$OUT/smoke-$OS-$ARCH; rm -rf "$T"; mkdir -p "$T"
printf 'r 300000\nvs\nq\n' > "$T/dbg.scr"
# relative names: the Windows build takes "D:/..." for a relative path
cp "$STAGE/jzintv/rom/miniexec.bin" "$STAGE/jzintv/rom/minigrom.bin" "$STAGE/1001nights.rom" "$T/"
(cd "$T" && SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy \
    "$STAGE/jzintv/bin/jzintv$X" -a0 -r0 -d --script=dbg.scr \
    -e miniexec.bin -g minigrom.bin 1001nights.rom > log.txt 2>&1) || true
rm -f "$T"/*.bin "$T"/*.rom
ls "$T"/shot*.gif > /dev/null || { echo "smoke test: no screenshot"; cat "$T/log.txt"; exit 1; }

# launchers and instructions
cp "$HERE/LEIA-ME.txt" "$STAGE/"
case $OS in
windows) cp "$HERE/launchers/jogar.bat" "$HERE/launchers/editor.bat" "$STAGE/" ;;
linux)   cp "$HERE/launchers/jogar.sh" "$HERE/launchers/editor.sh" "$STAGE/"
         chmod +x "$STAGE/jogar.sh" "$STAGE/editor.sh" ;;
macos)   cp "$HERE/launchers/jogar.sh" "$STAGE/Jogar.command"
         cp "$HERE/launchers/editor.sh" "$STAGE/Editor.command"
         chmod +x "$STAGE/Jogar.command" "$STAGE/Editor.command" ;;
esac
chmod +x "$STAGE/1001nights/editor.sh" "$STAGE/1001nights/build.sh" 2>/dev/null || true

# archive
cd "$OUT/stage"
case $OS in
windows) 7z a -tzip -mx=9 "$OUT/$NAME-windows-$ARCH.zip" "$NAME" > /dev/null ;;
macos)   ditto -c -k --keepParent "$NAME" "$OUT/$NAME-macos-$ARCH.zip" ;;
linux)   tar -czf "$OUT/$NAME-linux-$ARCH.tar.gz" "$NAME" ;;
esac
cp "$STAGE/1001nights.rom" "$OUT/1001nights-$VER.rom"
ls -l "$OUT"
