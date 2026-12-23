#!/bin/sh
# Build the TRS-80 Color Computer version -> coco/build/nights.bin
# Needs Python 3 with Pillow and asm6809: set ASM6809, or have it on the
# PATH, or next to the emulators in ../../../../Tandy/TRS Color/asm6809-*/
cd "$(dirname "$0")" || exit 1
mkdir -p build
python tools/mkdata.py || exit 1
ASM="${ASM6809:-asm6809}"
for d in "../../../../Tandy/TRS Color"/asm6809-*; do
    if [ -x "$d/asm6809.exe" ] || [ -x "$d/asm6809" ]; then
        ASM="$(cd "$d" && pwd)/asm6809"
    fi
done
cd src || exit 1
"$ASM" -C -o ../build/nights.bin -l ../build/nights.lst -s ../build/nights.sym main.s || exit 1
echo "build/nights.bin: $(wc -c < ../build/nights.bin) bytes"
cd .. && python tools/mkimages.py
