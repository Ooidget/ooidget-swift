#!/usr/bin/env bash
# ooidget-swift's own tests, headless: the pack tool's (node), the package's (swift test, its input test through the host's
# driver), and the Hello example built and its screens drawn offscreen. The host is built from ooidget-core's and
# ooidget-native's committed HEAD with host/patches; OOIDGET_CORE_DIR, OOIDGET_NATIVE_DIR: other checkouts of them.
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
# (over the host with this package's patches, which the adapters' live windows need; a host built from other sources
#  is configured again, or their tests would be skipped)
host/patched.sh .build/ooidget-src
export OOIDGET_CORE_DIR="$PWD/.build/ooidget-src/ooidget-core" OOIDGET_NATIVE_DIR="$PWD/.build/ooidget-src/ooidget-native"
# (what the host folder was configured from, kept beside it: CMake's own record writes paths its way)
if [ "$(cat .build/ooidget-host.from 2>/dev/null)" != "$OOIDGET_NATIVE_DIR" ]; then
    rm -rf .build/ooidget-host
    printf '%s\n' "$OOIDGET_NATIVE_DIR" >.build/ooidget-host.from
fi
./build.sh --name OoidgetSwift --id ooidget-swift --driver test
# (the draw list's engine is a package graph of its own: Package.swift)
if [ "$(uname)" = Darwin ]; then
    echo "test.sh: the draw list's engine is not tried beside Apple's frameworks" >&2
else
    OOIDGET_ADAPTERS=drawn with_timeout ./build.sh --name OoidgetSwift --id ooidget-swift swift test --no-parallel \
        --filter OoidgetDrawnUITests </dev/null
fi
with_timeout Examples/Hello/build.sh snapshot "$shots" </dev/null
[ "$(find "$shots" -name "*.png" | wc -l)" -eq 4 ] || { echo "test.sh: Hello drew not its 4 pictures" >&2; exit 1; }
