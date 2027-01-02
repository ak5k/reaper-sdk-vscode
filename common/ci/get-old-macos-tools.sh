#!/bin/bash
# Gets what a build for Intel Macs from macOS 10.5 on needs, besides a current Xcode and CMake: the macOS 10.5 SDK, the
# linker ld64, since Xcode 27 can't link for i386 or macOS 10.5, and LLVM's C++ library to link into the plug-in, since
# macOS has it only since 10.7. Runs on a Mac, and does nothing when the folder has all of them already.
#
#   common/ci/get-old-macos-tools.sh <folder>
#   export OLD_MACOS_TOOLS=<folder>   # for cmake/macos-intel.cmake
set -euo pipefail

sdk_url=https://github.com/phracker/MacOSX-SDKs/releases/download/11.3/MacOSX10.5.sdk.tar.xz
sdk_sha256=3970800422a5e22122b92e7ce2f30513714272e4cd9096e551b8bd27466e3c2b
linker_url=https://github.com/tpoechtrager/cctools-port # Apple's own source, made to build outside Apple
linker_commit=0c93f85c942c8fa8ca52c41fbdd96a04634036af
linker="ld-lto-$linker_commit"
library_url=https://github.com/llvm/llvm-project
library_commit=3623fe661ae35c6c80ac221f14d85be76aa870f1 # 21.1.0

[ $# -eq 1 ] || {
    echo "usage: get-old-macos-tools.sh <folder>" >&2
    exit 1
}
header="$(cd "$(dirname "$0")/../src" && pwd)/old_macos.h"
library="c++-$library_commit-$(shasum "$header" | cut -c 1-8)"
mkdir -p "$1"
cd "$1"
temporary="$(mktemp -d)"
trap 'rm -rf "$temporary"' EXIT

# Each part gets its final name only when it is complete.
if [ ! -d MacOSX10.5.sdk ]; then
    curl -fsSL -o "$temporary/sdk.tar.xz" "$sdk_url"
    echo "$sdk_sha256  $temporary/sdk.tar.xz" | shasum -a 256 -c -
    tar -xf "$temporary/sdk.tar.xz" -C "$temporary"
    # Today's Clang rejects a macro in this header, which swaps the bytes of a number.
    keychain="$temporary/MacOSX10.5.sdk/System/Library/Frameworks/Security.framework/Headers/SecKeychain.h"
    chmod u+w "$(dirname "$keychain")" "$keychain"
    LC_ALL=C sed -i '' 's/((x >> 24) .* << 24)/__builtin_bswap32(x)/' "$keychain" # which isn't UTF-8
    LC_ALL=C grep -q '__builtin_bswap32(x)' "$keychain"
    mv "$temporary/MacOSX10.5.sdk" .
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

if [ ! -d "$library" ]; then
    git clone -q --depth 1 --filter=blob:none --no-checkout "$library_url" "$temporary/llvm"
    git -C "$temporary/llvm" sparse-checkout set libc libcxx libcxxabi runtimes cmake llvm/cmake llvm/utils/llvm-lit third-party
    git -C "$temporary/llvm" fetch -q --depth 1 --filter=blob:none origin "$library_commit"
    git -C "$temporary/llvm" checkout -q FETCH_HEAD
    for architecture in i386 x86_64; do
        options=(
            -DCMAKE_BUILD_TYPE=Release "-DCMAKE_INSTALL_PREFIX=$temporary/c++/$architecture"
            "-DCMAKE_OSX_ARCHITECTURES=$architecture" -DCMAKE_OSX_DEPLOYMENT_TARGET=10.5
            "-DCMAKE_OSX_SYSROOT=$PWD/MacOSX10.5.sdk" "-DCMAKE_CXX_FLAGS=-include $header"
            -DCMAKE_TRY_COMPILE_TARGET_TYPE=STATIC_LIBRARY # Xcode can't link for 10.5.
            "-DLLVM_ENABLE_RUNTIMES=libcxx;libcxxabi" -DLIBCXXABI_USE_LLVM_UNWINDER=OFF
            # Only static, and hidden, so that it can't mix with the one of another plug-in or the system.
            -DLIBCXX_ENABLE_SHARED=OFF -DLIBCXXABI_ENABLE_SHARED=OFF
            -DLIBCXX_HERMETIC_STATIC_LIBRARY=ON -DLIBCXXABI_HERMETIC_STATIC_LIBRARY=ON
            -DLIBCXX_ENABLE_FILESYSTEM=OFF -DLIBCXX_ENABLE_TIME_ZONE_DATABASE=OFF
            -DLIBCXX_INCLUDE_TESTS=OFF -DLIBCXX_INCLUDE_BENCHMARKS=OFF -DLIBCXXABI_INCLUDE_TESTS=OFF
        )
        {
            cmake -S "$temporary/llvm/runtimes" -B "$temporary/$architecture" "${options[@]}" &&
            cmake --build "$temporary/$architecture" -j "$(sysctl -n hw.ncpu)" &&
            cmake --install "$temporary/$architecture"
        } >"$temporary/log.txt" 2>&1 || {
            grep -A 5 -E 'CMake Error|error:' "$temporary/log.txt" | head -40 >&2
            exit 1
        }
    done
    mv "$temporary/c++" "$library"
fi
ln -sfn "$library" c++
echo "$PWD has the macOS 10.5 SDK, LLVM's C++ library and $(./ld -v 2>&1 | head -1 | sed 's/.*PROJECT://')"
