#!/bin/bash
# Gets what a build for Intel Macs from macOS 10.9 on needs, besides a current Xcode: the macOS 10.9 SDK, and the linker
# ld64, since Xcode 27 can't link i386 any more. Runs on a Mac, and does nothing when the folder has both already.
#
#   common/ci/get-old-macos-tools.sh <folder>
#   export OLD_MACOS_TOOLS=<folder>   # for cmake/macos-intel.cmake
set -euo pipefail

sdk_url=https://github.com/phracker/MacOSX-SDKs/releases/download/11.3/MacOSX10.9.sdk.tar.xz
sdk_sha256=fcf88ce8ff0dd3248b97f4eb81c7909f2cc786725de277f4d05a2b935cc49de0
linker_url=https://github.com/tpoechtrager/cctools-port # Apple's own source, made to build outside Apple
linker_commit=0c93f85c942c8fa8ca52c41fbdd96a04634036af
linker="ld-lto-$linker_commit"

[ $# -eq 1 ] || {
    echo "usage: get-old-macos-tools.sh <folder>" >&2
    exit 1
}
mkdir -p "$1"
cd "$1"
temporary="$(mktemp -d)"
trap 'rm -rf "$temporary"' EXIT

# Each part gets its final name only when it is complete.
if [ ! -d MacOSX10.9.sdk ]; then
    curl -fsSL -o "$temporary/sdk.tar.xz" "$sdk_url"
    echo "$sdk_sha256  $temporary/sdk.tar.xz" | shasum -a 256 -c -
    tar -xf "$temporary/sdk.tar.xz" -C "$temporary"
    mv "$temporary/MacOSX10.9.sdk" .
fi

if [ ! -x "$linker" ]; then
    git init -q "$temporary/source"
    git -C "$temporary/source" fetch -q --depth 1 "$linker_url" "$linker_commit"
    git -C "$temporary/source" checkout -q FETCH_HEAD
    mkdir "$temporary/build"
    (
        cd "$temporary/build"
        "$temporary/source/cctools/configure" --target=i386-apple-darwin13 CC=clang CXX=clang++
        # Link-time optimization, for which Apple's compiler names the libLTO of Xcode to the linker.
        make LTO_DEF=-DLTO_SUPPORT -j "$(sysctl -n hw.ncpu)"
    ) >"$temporary/log.txt" 2>&1 || {
        tail -30 "$temporary/log.txt" >&2
        exit 1
    }
    mv "$temporary/build/ld64/src/ld/ld" "$linker"
fi
ln -sf "$linker" ld
echo "$PWD has the macOS 10.9 SDK and $(./ld -v 2>&1 | head -1 | sed 's/.*PROJECT://')"
