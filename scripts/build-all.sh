#!/usr/bin/env bash
# Builds every export preset and verifies each artifact is the right
# binary type/architecture. Exits non-zero if anything fails.
#
#   ./scripts/build-all.sh
#
# Notes:
# - Android builds DEBUG unless ANDROID_EXPORT_MODE=--export - release
#   needs keystores/release.keystore + the preset's keystore/release* fields.
# - Windows/Linux/Pi produce <name> + <name>.pck - ship both.
set -uo pipefail

cd "$(dirname "$0")/../godot"
GODOT=("${GODOT:-godot}")
FAILED=0

# The official editor binary needs X even for --no-window exports;
# on display-less systems (e.g. Pi OS Lite) go through Xvfb if available.
if [ -z "${DISPLAY:-}" ] && command -v xvfb-run >/dev/null; then
    GODOT=(xvfb-run -a "${GODOT[@]}")
fi

build() {
    local preset="$1" out="$2" expect="$3" mode="${4:---export}"
    echo "== $preset -> $out"
    mkdir -p "$(dirname "$out")"
    if ! "${GODOT[@]}" --no-window --path "$PWD" "$mode" "$preset" "$out" >"$out.log" 2>&1; then
        echo "   FAIL export (see $out.log)"
        FAILED=1
        return
    fi
    if [ ! -s "$out" ]; then
        echo "   FAIL no output"
        FAILED=1
        return
    fi
    local desc
    desc="$(file -b "$out")"
    if ! echo "$desc" | grep -qE "$expect"; then
        echo "   FAIL unexpected type: $desc"
        FAILED=1
        return
    fi
    echo "   OK: $desc"
}

build "Windows Desktop" builds/windows/godot3-platform.exe "PE32\+.*x86-64"
build "Linux/X11"       builds/linux/godot3-platform.x86_64 "ELF 64-bit.*x86-64"
build "Raspberry Pi"    builds/rpi/godot3-platform.arm64    "ELF 64-bit.*aarch64"
build "Android"         builds/android/godot3-platform.apk  "Zip archive" "${ANDROID_EXPORT_MODE:---export-debug}"

# Sidecar .pck files must ship with their binaries
for pck in builds/windows/godot3-platform.pck builds/linux/godot3-platform.pck builds/rpi/godot3-platform.pck; do
    if [ ! -s "$pck" ]; then
        echo "== FAIL missing $pck"
        FAILED=1
    fi
done

[ "$FAILED" -eq 0 ] && echo "== all builds verified" || echo "== BUILD FAILURES"
exit "$FAILED"
