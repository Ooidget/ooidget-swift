#!/usr/bin/env bash
# ooidget-swift's own tests, headless: the pack tool's (node), the package's (swift test, its input test through the host's
# driver), and the Hello example built and its screens drawn offscreen. OOIDGET_CORE_DIR, OOIDGET_NATIVE_DIR: build.sh's.
set -euo pipefail
cd "$(dirname "$0")"
. tools/with_timeout.sh
with_timeout node --test tools/*.test.mjs </dev/null
generated="$(mktemp)"
shots="$(mktemp -d)"
trap 'rm -rf "$generated" "$shots"' EXIT
# (the tests compile this file: it is what the generator writes now)
with_timeout node tools/swift-types.mjs Tests/types "$generated" kit_sample </dev/null >/dev/null
diff -u Tests/OoidgetKitTests/KitSampleTypes.swift "$generated"
./build.sh --name OoidgetSwift --id ooidget-swift --driver test
with_timeout Examples/Hello/build.sh snapshot "$shots" </dev/null
[ "$(find "$shots" -name "*.png" | wc -l)" -eq 4 ] || { echo "test.sh: Hello drew not its 4 pictures" >&2; exit 1; }
