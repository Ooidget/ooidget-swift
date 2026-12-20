#!/usr/bin/env bash
# ooidget-swift's own tests, headless: the pack tool's (node), the package's (swift test, its input test through the host's
# driver), and the Hello example built and its screens drawn offscreen. The host is built from ooidget-core's and
# ooidget-native's committed HEAD with host/patches; OOIDGET_CORE_DIR, OOIDGET_NATIVE_DIR: other checkouts of them.
set -euo pipefail
cd "$(dirname "$0")"
# (as build.sh finds Swift: from swiftly when it is installed that way)
if [ -f "$HOME/.local/share/swiftly/env.sh" ]; then . "$HOME/.local/share/swiftly/env.sh"; fi
# (no test reaches the person's session: its keyring, a prompt to unlock it. What needs a bus makes its own)
export DBUS_SESSION_BUS_ADDRESS=unix:path=/nonexistent
. tools/with_timeout.sh
with_timeout node --test tools/*.test.mjs </dev/null
# (the formatter's own check, with the rules of .swift-format: the sources, the tests and the example)
with_timeout swift format lint --strict -r Sources Tests Examples Package.swift </dev/null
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
# libsecret itself, on a bus of the test's own with a stand-in for the secret service
if command -v dbus-run-session >/dev/null && python3 -c 'from gi.repository import Gio' </dev/null 2>/dev/null; then
    with_timeout tools/with_private_bus.sh ./build.sh --name OoidgetSwift --id ooidget-swift swift test --no-parallel \
        --filter DesktopStoreTests </dev/null
else
    echo "test.sh: libsecret is not tried: it needs dbus-run-session and python3's gi" >&2
fi
# that a window is painted while the main queue always has work (LiveWindowTests), under a headless compositor
if command -v cage >/dev/null; then
    with_timeout env -u DISPLAY -u WAYLAND_DISPLAY OOIDGET_UI_FRAME_DUMP="$shots/live-frame" OOIDGET_UI_GPU=0 WLR_BACKENDS=headless \
        WLR_LIBINPUT_NO_DEVICES=1 WLR_RENDERER=pixman cage -- ./build.sh --name OoidgetSwift \
        --id ooidget-swift --driver swift test --no-parallel --filter LiveWindowTests </dev/null
else
    echo "test.sh: painting under a busy main queue is not tried: it needs cage" >&2
fi
# glass in a real window, on the CPU and by OpenGL ES, under a headless compositor
if command -v cage >/dev/null; then
    with_timeout tools/gl_glass.sh
    # views turned in space, on the CPU and on the card (a projected picture; host/patches/13)
    with_timeout tools/gl_rotation3d.sh
    # blends, masks and the paints that go with them, the same way (host/patches/21)
    with_timeout tools/gl_rotation3d.sh BlendWindowTests
    # text set to the Mac's widths, on the CPU and on the card (host/patches/20)
    with_timeout tools/gl_text.sh
else
    echo "test.sh: glass in a window (on the graphics card's path too) is not tried: it needs cage" >&2
fi
# what reaches the screen on the graphics card's path, against the CPU's, on a desktop where it can be seen (skipped
# unless OOIDGET_GPU_PRESENT=1: it opens windows there)
with_timeout tools/gpu_present.sh
with_timeout Examples/Hello/build.sh snapshot "$shots" </dev/null
[ "$(find "$shots" -name "*.png" | wc -l)" -eq 4 ] || { echo "test.sh: Hello drew not its 4 pictures" >&2; exit 1; }
