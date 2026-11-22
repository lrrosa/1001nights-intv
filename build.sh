#!/bin/sh
# Assemble 1001 Nights Adventure -> build/nights.bin (+ .cfg)
cd "$(dirname "$0")/src" || exit 1
"../../jzintv/bin/as1600.exe" -o ../build/nights.bin -l ../build/nights.lst -s ../build/nights.sym main.asm > ../build/asm.log 2>&1
grep -B2 -A1 "ERROR -" ../build/nights.lst
head -1 ../build/asm.log
