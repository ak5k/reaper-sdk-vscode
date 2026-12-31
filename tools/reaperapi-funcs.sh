#!/usr/bin/env bash
# Lists the REAPER API functions that the sources use but src/main.cpp doesn't
# import, as entries for its list. Fails when there are any: calling them would
# crash REAPER.
# Usage: reaperapi-funcs.sh <path to reaper_plugin_functions.h> <source directory>
set -euo pipefail

header="$1"
sources="$2"

temporary="$(mktemp -d)"
trap 'rm -rf "$temporary"' EXIT

grep -oE 'REAPERAPI_WANT_[A-Za-z0-9_]+' "$header" | sed 's/^REAPERAPI_WANT_//' |
    LC_ALL=C sort -u >"$temporary/api"

# Any mention counts, since a function can also be passed on as a pointer.
find "$sources" \( -name '*.cpp' -o -name '*.h' \) ! -name '*_test.cpp' ! -path '*/testing/*' -exec cat {} + |
    grep -vE '(REQUIRED|OPTIONAL)_API\(' | grep -oE '\b[A-Za-z_][A-Za-z0-9_]*\b' |
    LC_ALL=C sort -u >"$temporary/used"

grep -oE '(REQUIRED|OPTIONAL)_API\([A-Za-z0-9_]+\),' "$sources/main.cpp" | sed -E 's/.*\((.*)\),/\1/' |
    LC_ALL=C sort -u >"$temporary/imported"

LC_ALL=C comm -12 "$temporary/api" "$temporary/used" |
    LC_ALL=C comm -23 - "$temporary/imported" >"$temporary/missing"

sed 's/.*/    REQUIRED_API(&),/' "$temporary/missing"
[ ! -s "$temporary/missing" ]
