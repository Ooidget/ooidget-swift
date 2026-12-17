#!/usr/bin/env bash
# What a window on the graphics card's path shows, against what it shows on the CPU's: the HeldWindowTests window run on each
# (OOIDGET_UI_GPU=0, then 1) in the desktop's own Hyprland, the compositor's picture of just that window taken by grim, and
# the median difference of each channel between the two. The GPU's frames drawn but not presented (NVIDIA once left a
# window black, its draws going to no buffer) pass every test that reads the canvas back, and fail here.
# Skipped, with a line saying why, where there is no Hyprland session, grim, python3 with PIL and numpy, or OpenGL ES
# (a headless compositor will not do: NVIDIA's frames are not captured there).
# It puts two windows on the desktop for a few seconds each, so test.sh runs it only when asked: OOIDGET_GPU_PRESENT=1.
# gpu_present.sh [max median difference, default 2 of 255]
set -euo pipefail
cd "$(dirname "$0")/.."
limit="${1:-2}"
skip() { echo "gpu_present.sh: skipped: $1" >&2; exit 0; }
[ "${OOIDGET_GPU_PRESENT:-}" = 1 ] || skip "it opens windows on the desktop: set OOIDGET_GPU_PRESENT=1 to run it"
[ -n "${WAYLAND_DISPLAY:-}" ] && command -v hyprctl >/dev/null && hyprctl version >/dev/null 2>&1 || skip "no Hyprland session"
command -v grim >/dev/null || skip "no grim"
python3 -I -c 'import PIL, numpy' 2>/dev/null || skip "no python3 with PIL and numpy"
. tools/with_timeout.sh
# (as build.sh finds Swift: from swiftly when it is installed that way)
if [ -f "$HOME/.local/share/swiftly/env.sh" ]; then . "$HOME/.local/share/swiftly/env.sh"; fi
# The window of HeldWindowTests, the glass test's view kept up by OOIDGET_UI_HOLD_MS for the picture. A drawn UI draws its
# frames in parts, which leaves a framebuffer of its own bound at the swap, and that is what NVIDIA lost.
test_app=(./build.sh --name OoidgetSwift --id ooidget-swift --driver swift test --no-parallel --filter HeldWindowTests)
with_build_timeout ./build.sh --name OoidgetSwift --id ooidget-swift --driver swift build --build-tests </dev/null >/dev/null 2>&1
out="$(mktemp -d)"
runner=""
# (the runner is in a session of its own (setsid): a failure or a timeout here must end it, or its window stays up)
trap '[ -z "$runner" ] || kill "$runner" 2>/dev/null || true; rm -rf "$out"' EXIT
# the window titled held of a process under $1: "x,y WxH" in the compositor layout, once it has one
window_under() {
    hyprctl clients -j | python3 -I -c "
import json, subprocess, sys
parent = {}
rows = subprocess.run(['ps', '-eo', 'pid=,ppid='], capture_output=True, text=True).stdout.split('\n')
for row in rows:
    if row.split(): parent[int(row.split()[0])] = int(row.split()[1])
def under(pid):
    while pid > 1:
        if pid == $1: return True
        pid = parent.get(pid, 0)
    return False
for c in json.load(sys.stdin):
    if c['title'] == 'held' and c['mapped'] and under(c['pid']): print('%d,%d %dx%d' % (c['at'][0], c['at'][1], c['size'][0], c['size'][1]))
"
}
for gpu in 0 1; do
    # (not through the desktop session bus: nothing here reaches the person keyring or settings)
    env OOIDGET_UI_GPU=$gpu OOIDGET_UI_GPU_LOG=1 OOIDGET_UI_HOLD_MS=12000 \
        DBUS_SESSION_BUS_ADDRESS=unix:path=/nonexistent setsid timeout -k 5 120 "${test_app[@]}" </dev/null >"$out/log$gpu" 2>&1 &
    runner=$!
    geometry=""
    for _ in $(seq 240); do
        sleep 0.5
        geometry="$(window_under "$runner")"
        [ -z "$geometry" ] || break
    done
    [ -n "$geometry" ] || { kill "$runner" 2>/dev/null || true; cat "$out/log$gpu" >&2; echo "gpu_present.sh: no window (GPU=$gpu)" >&2; exit 1; }
    sleep 5   # (its first frames)
    grim -g "$geometry" "$out/shot$gpu.png"
    wait "$runner" || { cat "$out/log$gpu" >&2; echo "gpu_present.sh: the window test failed (GPU=$gpu)" >&2; exit 1; }   # (it ends itself when the hold is over)
done
grep -q "frames on the GPU" "$out/log1" || skip "no OpenGL ES here ($(grep -m1 'ooidget-ui' "$out/log1" || echo 'no reason given'))"
compare='
import sys
import numpy as np
from PIL import Image

cpu, gpu = (np.asarray(Image.open(p).convert("RGB")).astype(int) for p in sys.argv[1:3])
limit = float(sys.argv[3])
if cpu.shape != gpu.shape:
    sys.exit(f"gpu_present.sh: the windows differ in size: {cpu.shape} on the CPU, {gpu.shape} on the GPU")
median = np.median(np.abs(cpu - gpu).reshape(-1, 3), axis=0)
print(f"gpu_present.sh: median difference per channel {median.tolist()} of 255 (CPU mean {cpu.mean(axis=(0, 1)).round(1).tolist()}, GPU {gpu.mean(axis=(0, 1)).round(1).tolist()})")
if median.max() > limit:
    sys.exit(f"gpu_present.sh: the window on the GPU differs from the one on the CPU by more than {limit}")

'
python3 -I -c "$compare" "$out/shot0.png" "$out/shot1.png" "$limit"
echo "gpu_present.sh: passed"
