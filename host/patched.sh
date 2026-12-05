#!/usr/bin/env bash
# The host's sources with this package's patches (host/patches), until they land upstream: ooidget-core's and
# ooidget-native's committed HEAD exported into <folder>, the patches applied to that copy. The checkouts are only read.
#   host/patched.sh <folder>
# Then configure the host with -DOOIDGET_CORE_DIR=<folder>/ooidget-core -DOOIDGET_NATIVE_DIR=<folder>/ooidget-native.
# OOIDGET_CORE_DIR, OOIDGET_NATIVE_DIR: other checkouts of the two (default: beside ooidget-swift).
set -euo pipefail
kit="$(cd "$(dirname "$0")/.." && pwd)"
[ $# -eq 1 ] && [ -n "$1" ] || { echo "usage: host/patched.sh <folder>" >&2; exit 2; }
mkdir -p "$1"
out="$(cd "$1" && pwd)"
core="${OOIDGET_CORE_DIR:-$kit/../ooidget-core}"
native="${OOIDGET_NATIVE_DIR:-$kit/../ooidget-native}"
patches=("$kit"/host/patches/*.patch)

# (exported again only when a HEAD or a patch moved, so an unchanged host is not compiled again)
stamp="$(git -C "$core" rev-parse HEAD; git -C "$native" rev-parse HEAD; git hash-object "${patches[@]}")"
[ "$(cat "$out/stamp" 2>/dev/null || true)" != "$stamp" ] || exit 0
rm -rf "$out/stamp" "$out/ooidget-core" "$out/ooidget-native"
export_head() {
    mkdir "$out/$2"
    git -C "$1" archive HEAD | tar -x -C "$out/$2"
}
export_head "$core" ooidget-core
export_head "$native" ooidget-native
for patch in "${patches[@]}"; do patch -s -d "$out" -p1 <"$patch"; done
# (exported files carry their commit's time, older than objects built from what stood here before: all made new, so
#  nothing stale is linked)
find "$out/ooidget-core" "$out/ooidget-native" -type f -exec touch {} +
printf '%s\n' "$stamp" >"$out/stamp"
