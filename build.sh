#!/bin/sh
# Assemble 1001 Nights Adventure -> build/nights.bin (+ .cfg) and nights.rom
cd "$(dirname "$0")/src" || exit 1
mkdir -p ../build
"../../jzintv/bin/as1600.exe" -o ../build/nights.bin -l ../build/nights.lst -s ../build/nights.sym main.asm > ../build/asm.log 2>&1
grep -B2 -A1 "ERROR -" ../build/nights.lst
head -1 ../build/asm.log
# one-file .rom (what ..\1001nights.bat runs)
(cd ../build && "../../jzintv/bin/bin2rom.exe" nights.bin > /dev/null)
