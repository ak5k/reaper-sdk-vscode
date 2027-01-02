#!/usr/bin/env bash
# Replaces common/ and the shared workflows with those of the latest https://github.com/ak5k/reaper-common. They are
# copies here, so that the template needs no other repository: change them there, and run this.
# Usage: .github/sync-common.sh [another path or address of reaper-common]
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."
source="$(mktemp -d)"
trap 'rm -rf "$source"' EXIT

git clone -q --depth 1 "${1:-https://github.com/ak5k/reaper-common}" "$source"
rm -rf common
mkdir common
git -C "$source" archive HEAD | tar -x -C common
cp "$source"/.github/workflows/{plugin,release}-*.yml .github/workflows/
echo "common/ is now at $(git -C "$source" log -1 --format='%h %s')"
