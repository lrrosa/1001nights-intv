#!/bin/sh
# Assemble 1001 Nights Adventure -> build/nights.bin (+ .cfg) and nights.rom
cd "$(dirname "$0")/src" || exit 1
mkdir -p ../build
# jzIntv's tools next to the game folder (../jzintv/bin), else on the PATH
BIN="$(cd ../.. && pwd)/jzintv/bin"
AS=as1600; B2R=bin2rom
[ -x "$BIN/as1600.exe" ] && AS="$BIN/as1600.exe" && B2R="$BIN/bin2rom.exe"
[ -x "$BIN/as1600" ] && AS="$BIN/as1600" && B2R="$BIN/bin2rom"
"$AS" -o ../build/nights.bin -l ../build/nights.lst -s ../build/nights.sym main.asm > ../build/asm.log 2>&1
grep -B2 -A1 "ERROR -" ../build/nights.lst
head -1 ../build/asm.log
# one-file .rom (what ..\1001nights.bat runs)
(cd ../build && "$B2R" nights.bin > /dev/null)
