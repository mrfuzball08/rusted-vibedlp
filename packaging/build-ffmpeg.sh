#!/usr/bin/env bash
set -euo pipefail

root=$(cd "$(dirname "$0")/.." && pwd)
output=$(mkdir -p "$1" && cd "$1" && pwd)
licenses=$(mkdir -p "$2" && cd "$2" && pwd)
workspace=$(mktemp -d "$root/dist/ffmpeg.XXXXXX")
trap 'rm -rf "$workspace"' EXIT
deps="$workspace/deps"
jobs=${JOBS:-4}

for name in ffmpeg lame opus; do
    mkdir "$workspace/$name"
    archive=$("${PYTHON:-python3}" "$root/packaging/package.py" verify "$name")
    if command -v cygpath >/dev/null; then
        archive=$(cygpath -u "$archive")
    fi
    tar -xf "$archive" --strip-components=1 -C "$workspace/$name"
done

# Use static codec libraries so the two tools can move together with the app.
export CFLAGS="${CFLAGS:-} -O2"
system=$(uname -s)
lame_host=()
if [[ $system == Darwin ]]; then
    export MACOSX_DEPLOYMENT_TARGET=${MACOSX_DEPLOYMENT_TARGET:-13.0}
    if [[ $(uname -m) == arm64 ]]; then
        # LAME 3.100 predates the arm64 spelling used by macOS.
        lame_host=(--build=aarch64-apple-darwin)
    fi
fi
(
    cd "$workspace/lame"
    export CFLAGS="$CFLAGS -fcommon"
    ./configure --prefix="$deps" --enable-static --disable-shared --disable-frontend --disable-decoder ${lame_host[@]+"${lame_host[@]}"}
    make -j "$jobs"
    make install
)
(
    cd "$workspace/opus"
    ./configure --prefix="$deps" --enable-static --disable-shared --disable-doc --disable-extra-programs
    make -j "$jobs"
    make install
)
(
    cd "$workspace/ffmpeg"
    # Opus is linked statically, so expose its private math-library dependency.
    sed '/^Libs:/s/$/ -lm/' "$deps/lib/pkgconfig/opus.pc" > "$deps/opus.pc"
    mv "$deps/opus.pc" "$deps/lib/pkgconfig/opus.pc"
    export PKG_CONFIG_PATH="$deps/lib/pkgconfig"
    ldflags="-L$deps/lib"
    tls=()
    case "$system" in
        MINGW*|MSYS*|UCRT*) ldflags+=" -static"; tls+=(--enable-schannel) ;;
        Darwin) tls+=(--enable-securetransport) ;;
        Linux) tls+=(--enable-openssl) ;;
    esac
    if ! ./configure --disable-autodetect --disable-doc --disable-debug --disable-ffplay \
        --disable-x86asm --enable-gpl --enable-version3 --enable-libmp3lame --enable-libopus \
        --extra-cflags="-I$deps/include" --extra-ldflags="$ldflags" "${tls[@]}"; then
        tail -100 ffbuild/config.log >&2
        exit 1
    fi
    make -j "$jobs"
    for program in ffmpeg ffprobe; do
        if [[ -f "$program.exe" ]]; then
            install -m755 "$program.exe" "$output/$program.exe"
        else
            install -m755 "$program" "$output/$program"
        fi
    done
    install -m644 COPYING.GPLv3 "$licenses/FFmpeg-GPL-3.0.txt"
)
install -m644 "$workspace/lame/COPYING" "$licenses/LAME-LGPL.txt"
install -m644 "$workspace/opus/COPYING" "$licenses/Opus.txt"
