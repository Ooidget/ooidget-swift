#!/usr/bin/env bash
# The glass tests that need a window (GlassWindowTests), under a headless compositor: frames on the CPU, then by OpenGL
# ES on whatever the compositor offers (llvmpipe will do), compared with the CPU's. Nothing appears on a desktop.
# Needs cage.
set -euo pipefail
cd "$(dirname "$0")/.."
# (nothing here reaches the person's session: not its bus either, whose settings a window would follow)
export DBUS_SESSION_BUS_ADDRESS=unix:path=/nonexistent
out="$(mktemp -d)"
trap 'rm -rf "$out"' EXIT
reference=""
for gpu in 0 1; do
    env -u DISPLAY -u WAYLAND_DISPLAY OOIDGET_UI_FRAME_DUMP="$out/frame" OOIDGET_UI_GPU=$gpu OOIDGET_UI_GPU_LOG=1 \
        ${reference:+OOIDGET_UI_FRAME_REFERENCE="$reference"} \
        WLR_BACKENDS=headless WLR_LIBINPUT_NO_DEVICES=1 WLR_RENDERER=pixman \
        cage -- ./build.sh --name OoidgetSwift --id ooidget-swift --driver swift test --no-parallel \
        --filter GlassWindowTests </dev/null >"$out/log" 2>&1 || { cat "$out/log" >&2; exit 1; }
    grep -q "Test run with 1 test .* passed" "$out/log" || { cat "$out/log" >&2; echo "gl_glass.sh: the test did not run" >&2; exit 1; }
    if [ "$gpu" = 1 ] && ! grep -q "frames on the GPU" "$out/log"; then
        echo "gl_glass.sh: no OpenGL ES here, so glass on the graphics card's path was not tried" >&2
    elif [ "$gpu" = 1 ] && ! grep -q "effects on the card" "$out/log"; then
        echo "gl_glass.sh: the frames are on the card but blur and glass are not" >&2
        exit 1
    fi
    mv "$out/frame" "$out/cpu"
    reference="$out/cpu"
    echo "gl_glass.sh: passed with OOIDGET_UI_GPU=$gpu"
done
