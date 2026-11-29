#!/bin/sh
# Build jzIntv, as1600 and bin2rom from source for the release packages.
#   sh packaging/build-jzintv.sh <jzintv-source-dir> <linux|macos|windows> <out-dir>
# (run by .github/workflows/release.yml; Windows runs it in MSYS2 MINGW64)
set -eu
SRC=$1; OS=$2; OUT=$3
mkdir -p "$OUT"
cd "$SRC/src"
mkdir -p ../bin ../lib
# the fork ships its author's local build settings (clang, Homebrew paths):
# drop them, each platform is configured on the command line below
rm -f buildcfg/*.mak
J=$(getconf _NPROCESSORS_ONLN 2>/dev/null || echo 2)
COMMON="GNU_READLINE=0 WARN= WARNXX= -j$J"

case $OS in
linux)
    # SDL2 linked statically: the binary needs only glibc and the
    # X11/Wayland/sound libraries SDL opens at run time
    make -f Makefile.linux_sdl2 $COMMON ../bin/jzintv ../bin/as1600 ../bin/bin2rom
    X=
    ;;
macos)
    # SDL2 from Homebrew, linked statically (no dylib to ship)
    P=$(brew --prefix sdl2)
    SDL_LIBS=
    for w in $("$P/bin/sdl2-config" --static-libs); do
        case $w in
            -lSDL2) SDL_LIBS="$SDL_LIBS $P/lib/libSDL2.a" ;;
            -L*) ;;
            *) SDL_LIBS="$SDL_LIBS $w" ;;
        esac
    done
    make -f Makefile.osx_sdl2 $COMMON LTO= ARCH="-arch $(uname -m)" \
        MACOS_VERSION_MIN=11.0 \
        SDL2_CFLAGS="-DUSE_SDL2 -I$P/include" \
        SDL2_LFLAGS="$SDL_LIBS -framework AppKit -framework Foundation -lobjc" \
        ../bin/jzintv ../bin/as1600 ../bin/bin2rom
    X=
    ;;
windows)
    make -f Makefile.w32_sdl2 $COMMON ../bin/jzintv.exe ../bin/as1600.exe ../bin/bin2rom.exe
    X=.exe
    ;;
*)
    echo "unknown OS $OS" >&2; exit 1 ;;
esac

for p in jzintv as1600 bin2rom; do
    cp "../bin/$p$X" "$OUT/"
done
ls -l "$OUT"
