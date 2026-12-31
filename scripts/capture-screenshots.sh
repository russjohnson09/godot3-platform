#!/bin/sh
# Recapture the deterministic Game HAT screenshots for the platformer.
# This is THE script agents run after any UI/scene change; it runs
# inside Dockerfile.visual in CI (visual.yml) and via
# scripts/capture-screenshots-docker.sh on a dev machine.
#
#   ./capture-screenshots.sh         baseline dir: screenshots/gamehat/
#                                    (committed; only meaningful
#                                    inside the pinned image)
#   ./capture-screenshots.sh --local disposable previews under
#                                    screenshots/local/ (gitignored)
#                                    - for eyeballing a layout or
#                                    letting an AI read the PNGs.
#                                    A native host's GPU/FreeType
#                                    output is NOT byte-stable, so
#                                    never commit local output.
#
# The only captured target is the Waveshare Game HAT panel
# (480x320, 3:2 - docs/platforms/game-hat.md): the 240x160 canvas
# at x2, exactly what the Pi 3B + FRT renders to the handheld.
set -eu
cd "$(dirname "$0")/../godot"

LOCAL=0
if [ "${1:-}" = "--local" ]; then
    LOCAL=1
fi
BASE=res://screenshots
[ "$LOCAL" = "1" ] && BASE=res://screenshots/local

# xvfb only exists where it's needed (Linux/container); on Windows
# the window presents natively. Godot 3 never exits the editor scan
# on its own - timeout kills it, exit 124 is OK.
HAS_XVFB=0
command -v xvfb-run >/dev/null 2>&1 && HAS_XVFB=1

# llvmpipe tiles rasterization across threads and a few edge pixels
# can land differently run-to-run; single-threaded rendering is
# byte-stable, which is what the baseline diff requires.
export LP_NUM_THREADS=1

run_capture() {
    screen="$1"; shift
    if [ "$HAS_XVFB" = "1" ]; then
        xvfb-run -a -s "-screen 0 $screen" env "$@"
    else
        env "$@"
    fi
}

# The editor scan regenerates the .import/ cache - needed on a cold
# checkout or after adding assets, minutes on a slow host. Skip it
# when the cache is already populated (CAPTURE_RESCAN=1 forces it,
# e.g. after adding a new asset that imports wrong).
if [ -z "$(ls -A .import 2>/dev/null)" ] || [ "${CAPTURE_RESCAN:-}" = "1" ]; then
    if [ "$HAS_XVFB" = "1" ]; then
        xvfb-run -a timeout -k 10 240 godot -e --no-window --path . || [ $? -eq 124 ]
    else
        timeout -k 10 240 godot -e --no-window --path . || [ $? -eq 124 ]
    fi
    [ -n "$(ls -A .import)" ]
fi

# Do NOT pass --rendering-driver: the Windows build is GLES2-only and
# a mismatched driver flag silently demotes the positional scene arg
# to a plain run (the main scene opens and the capture never runs).
# project.godot pins GLES2 anyway.

# Game HAT: real 480x320 panel (2x the 240x160 canvas). WinSnap
# quantizes to integer multiples of 240x160, so the window survives
# the autoload; the xvfb screen just has to be larger than 480x320.
run_capture "800x600x24" \
    GAMEHAT_SCREENSHOT_SIZE=480x320 \
    GAMEHAT_SCREENSHOT_DIR=$BASE/gamehat \
    godot --audio-driver Dummy --path . \
    tools/capture_screenshots.tscn

echo "captured under $(echo "$BASE" | sed 's|res://|godot/|')/gamehat/"
