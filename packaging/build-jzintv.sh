#!/bin/sh
# Build jzIntv, as1600 and bin2rom from source for the release packages.
#   sh packaging/build-jzintv.sh <jzintv-source-dir> <linux|macos|windows> <out-dir>
# (run by .github/workflows/release.yml; Windows runs it in MSYS2 MINGW64)
set -eu
SRC=$1; OS=$2; OUT=$3
SDL_VER=2.32.10
mkdir -p "$OUT"; OUT=$(cd "$OUT" && pwd)
WORK=$(pwd)/sdl2-build

# SDL2 from source, static. On Linux SDL opens X11/Wayland/ALSA/PulseAudio
# at run time, so the emulator needs nothing beyond the base system; on
# macOS it uses only system frameworks.
build_sdl2() {
    mkdir -p "$WORK"
    curl -fsSL -o "$WORK/sdl.tar.gz" \
        "https://github.com/libsdl-org/SDL/releases/download/release-$SDL_VER/SDL2-$SDL_VER.tar.gz"
    tar -xzf "$WORK/sdl.tar.gz" -C "$WORK"
    cmake -S "$WORK/SDL2-$SDL_VER" -B "$WORK/build" -DCMAKE_BUILD_TYPE=Release \
        -DSDL_SHARED=OFF -DSDL_STATIC=ON -DSDL_TEST=OFF -DSDL_STATIC_PIC=ON \
        -DCMAKE_OSX_DEPLOYMENT_TARGET=11.0 -DCMAKE_INSTALL_PREFIX="$WORK/prefix"
    cmake --build "$WORK/build" --parallel
    cmake --install "$WORK/build"
    PATH=$WORK/prefix/bin:$PATH; export PATH
}

cd "$SRC/src"
mkdir -p ../bin ../lib
# the fork ships its author's local build settings (clang, Homebrew paths):
# drop them, each platform is configured on the command line below
rm -f buildcfg/*.mak
J=$(getconf _NPROCESSORS_ONLN 2>/dev/null || echo 2)
COMMON="GNU_READLINE=0 WARN= WARNXX= -j$J"

case $OS in
linux)
    build_sdl2
    # jzIntv includes <SDL2/SDL.h>: add the include dir above SDL2/
    make -f Makefile.linux_sdl2 $COMMON \
        SDL2_CFLAGS="$(sdl2-config --cflags) -I$WORK/prefix/include -DUSE_SDL2" \
        ../bin/jzintv ../bin/as1600 ../bin/bin2rom
    X=
    ;;
macos)
    build_sdl2
    make -f Makefile.osx_sdl2 $COMMON LTO= ARCH="-arch $(uname -m)" \
        MACOS_VERSION_MIN=11.0 \
        SDL2_CFLAGS="-DUSE_SDL2 $(sdl2-config --cflags) -I$WORK/prefix/include" \
        SDL2_LFLAGS="$(sdl2-config --static-libs) -framework AppKit -framework Foundation -lobjc" \
        ../bin/jzintv ../bin/as1600 ../bin/bin2rom
    X=
    ;;
windows)
    # MSYS2's static SDL2 (mingw-w64-x86_64-SDL2); Makefile.w32_sdl2 links -static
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
case $OS in
linux) ldd "$OUT/jzintv" ;;
macos) otool -L "$OUT/jzintv" ;;
windows) ldd "$OUT/jzintv.exe" | grep -vi "/c/windows" || true ;;
esac
