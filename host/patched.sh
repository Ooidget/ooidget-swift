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
# (applied in the order of their names, numbered: 02 reads what 01 adds. The glob is sorted by the shell in the C locale)
export LC_ALL=C
patches=("$kit"/host/patches/[0-9][0-9]-*.patch)
[ -e "${patches[0]}" ] || { echo "host/patched.sh: no patches in $kit/host/patches" >&2; exit 1; }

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
# (no fuzz: a patch that no longer fits its sources must fail, not land somewhere near; no .orig copies left in the export)
for patch in "${patches[@]}"; do patch -s --fuzz=0 --no-backup-if-mismatch -d "$out" -p1 <"$patch"; done
# (exported files carry their commit's time, older than objects built from what stood here before: all made new, so
#  nothing stale is linked)
find "$out/ooidget-core" "$out/ooidget-native" -type f -exec touch {} +
printf '%s\n' "$stamp" >"$out/stamp"
