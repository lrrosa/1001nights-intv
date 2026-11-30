#!/bin/sh
# 1001 Nights Adventure - play the game in jzIntv (F1 quits)
cd "$(dirname "$0")" || exit 1
EXEC=jzintv/rom/miniexec.bin; GROM=jzintv/rom/minigrom.bin
[ -f exec.bin ] && EXEC=exec.bin
[ -f grom.bin ] && GROM=grom.bin
exec jzintv/bin/jzintv -e "$EXEC" -g "$GROM" -z3 1001nights.rom
