#!/bin/sh
# Build jzIntv + as1600 as WebAssembly for the editor's in-page player.
#
#   sh editor/wasm/build.sh [path/to/jzintv-src]
#
# Needs Emscripten (emsdk: `source ~/emsdk/emsdk_env.sh` first) and make.
# Linux / macOS / WSL.  The jzIntv source defaults to ../jzintv-src next to
# the game folder (git clone https://github.com/moqucu/jzintv jzintv-src).
# Results are copied to editor/static/play/.
set -e
HERE=$(cd "$(dirname "$0")" && pwd)
GAME=$(cd "$HERE/../.." && pwd)
SRC=${1:-$GAME/../jzintv-src}
SRC=$(cd "$SRC" && pwd)
OUT=$GAME/editor/static/play

command -v emcc >/dev/null || { echo "emcc not found: run 'source ~/emsdk/emsdk_env.sh' first"; exit 1; }
[ -f "$SRC/src/jzintv_em.c" ] || { echo "no jzIntv source at $SRC"; exit 1; }

cp "$HERE/jzintv_web.c" "$HERE/Makefile.web" "$SRC/src/"
mkdir -p "$SRC/bin" "$SRC/lib" "$SRC/rom"
cd "$SRC/src"
make -f Makefile.web -j"$(nproc 2>/dev/null || echo 4)" build

mkdir -p "$OUT"
cp ../bin/jzintv_web.js ../bin/jzintv_web.wasm ../bin/as1600.js ../bin/as1600.wasm "$OUT/"
# record exactly which jzIntv source the .wasm files were built from (GPL)
( cd "$SRC" && echo "jzIntv source: https://github.com/moqucu/jzintv commit $(git rev-parse HEAD 2>/dev/null || echo unknown)"
  echo "plus editor/wasm/jzintv_web.c and editor/wasm/Makefile.web from this repository"
  echo "built $(date -u +%Y-%m-%dT%H:%MZ) with $(emcc --version | head -1)" ) > "$OUT/BUILD-INFO.txt"
ls -l "$OUT"
