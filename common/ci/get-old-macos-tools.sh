#!/bin/bash
# Gets what a build for Intel Macs from macOS 10.6 on needs, besides a current Xcode and CMake: the headers of the macOS
# 10.14 SDK, which is the last for i386, the libraries of the macOS 10.6 SDK, the linker ld64, since Xcode 27 can't link
# for i386 or macOS 10.6, and LLVM's C++ library to link into the plug-in, since
# macOS has it only since 10.7. Runs on a Mac, and does nothing when the folder has all of them already.
#
#   common/ci/get-old-macos-tools.sh <folder>
#   export OLD_MACOS_TOOLS=<folder>   # for cmake/macos-intel.cmake
set -euo pipefail

sdk_url=https://github.com/phracker/MacOSX-SDKs/releases/download/11.3
sdk_sha256s=(
    "123dcd2e02051bed8e189581f6eea1b04eddd55a80f98960214421404aa64b72  MacOSX10.14.sdk.tar.xz"
    "ad93f3e25c1ee71e457ced1a9c106c2e6741afb96252f259a5b7c625d1156fe8  MacOSX10.6.sdk.tar.xz"
)
linker_url=https://github.com/tpoechtrager/cctools-port # Apple's own source, made to build outside Apple
linker_commit=0c93f85c942c8fa8ca52c41fbdd96a04634036af
linker="ld-lto-$linker_commit"
library_url=https://github.com/llvm/llvm-project
library_commit=3623fe661ae35c6c80ac221f14d85be76aa870f1 # 21.1.0

[ $# -eq 1 ] || {
    echo "usage: get-old-macos-tools.sh <folder>" >&2
    exit 1
}
missing_functions="$(cd "$(dirname "$0")/../src" && pwd)/old_macos.cpp"
library="c++-$library_commit-$(cat "$0" "$missing_functions" | shasum | cut -c 1-8)"
mkdir -p "$1"
cd "$1"
temporary="$(mktemp -d)"
trap 'rm -rf "$temporary"' EXIT

# Each part gets its final name only when it is complete.
for sha256 in "${sdk_sha256s[@]}"; do
    archive="${sha256##* }"
    sdk="${archive%.tar.xz}"
    if [ ! -d "$sdk" ]; then
        curl -fsSL -o "$temporary/$archive" "$sdk_url/$archive"
        (cd "$temporary" && shasum -a 256 -c - <<<"$sha256" && tar -xf "$archive")
        mv "$temporary/$sdk" .
    fi
done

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
            "-DCMAKE_OSX_ARCHITECTURES=$architecture" -DCMAKE_OSX_DEPLOYMENT_TARGET=10.6
            "-DCMAKE_OSX_SYSROOT=$PWD/MacOSX10.14.sdk"
            -DCMAKE_TRY_COMPILE_TARGET_TYPE=STATIC_LIBRARY # Xcode can't link for 10.6.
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
                cmake --install "$temporary/$architecture" &&
                clang++ -c -O2 -arch "$architecture" -mmacosx-version-min=10.6 -isysroot "$PWD/MacOSX10.14.sdk" \
                    -o "$temporary/old_macos.o" "$missing_functions" &&
                ar -rcs "$temporary/c++/$architecture/lib/libold_macos.a" "$temporary/old_macos.o"
        } >"$temporary/log.txt" 2>&1 || {
            grep -A 5 -E 'CMake Error|error:' "$temporary/log.txt" | head -40 >&2
            exit 1
        }
    done
    mv "$temporary/c++" "$library"
fi
ln -sfn "$library" c++
echo "$PWD has the macOS SDKs, LLVM's C++ library and $(./ld -v 2>&1 | head -1 | sed 's/.*PROJECT://')"
