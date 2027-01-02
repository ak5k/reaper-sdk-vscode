#!/usr/bin/env bash
# Gets the system libraries of Ubuntu 18.04 (glibc 2.27). A plug-in that is linked with them runs on that system and newer
# ones, also when a newer Ubuntu builds it. Needs dpkg-deb.
#
#   common/ci/get-old-linux-libs.sh <x86_64|i686|armv7l|aarch64> <folder>
#   export OLD_LINUX_LIBS=<folder>   # for cmake/old-linux.cmake
set -euo pipefail

version=2.27-3ubuntu1.6

[ $# -eq 2 ] || {
    echo "usage: get-old-linux-libs.sh <x86_64|i686|armv7l|aarch64> <folder>" >&2
    exit 1
}
case "$1" in
x86_64) package=amd64 sha256=5b813d4512491cd8fb30b2eb9192349ee75ffe3c9f21ae136cc7b2429f70c3b2 ;;
i686) package=i386 sha256=b5b72ab4176ee5f1d3e364fae9a2a502c87abd6436341ff78f3b65583d04e766 ;;
armv7l) package=armhf sha256=acb623127e4f6fda551d1497cba53540ce8740fddf95969f2d8db8f412911c49 ;;
aarch64) package=arm64 sha256=0b4348723ff763cb5d256283a362fb1f4db0658df9331c19b29c63a94cbb00dc ;;
*)
    echo "error: there is no architecture $1" >&2
    exit 1
    ;;
esac

temporary="$(mktemp -d)"
trap 'rm -rf "$temporary"' EXIT

# Launchpad keeps each version, unlike the mirrors of Ubuntu.
curl -fsSL --retry 3 -o "$temporary/libc6.deb" \
    "https://launchpad.net/ubuntu/+archive/primary/+files/libc6_${version}_$package.deb"
echo "$sha256  $temporary/libc6.deb" | sha256sum -c --quiet -
dpkg-deb -x "$temporary/libc6.deb" "$temporary/libc6"
mkdir -p "$2"
cp -L "$temporary"/libc6/lib/*/{libc.so.6,libm.so.6,libdl.so.2,libpthread.so.0,librt.so.1} "$2"
echo "$2 has the libraries of glibc $version for $1"
