#!/usr/bin/env bash
# Builds only the "Raspberry Pi" export preset and verifies the
# artifact is an arm64 ELF. Exits non-zero on failure.
#
#   ./scripts/build-pi.sh
set -uo pipefail

cd "$(dirname "$0")/.."

# The GDNative sims must be staged before the export packs them.
# Needs cargo on the Pi; not fatal - pong_phys works without it.
if command -v cargo >/dev/null; then
	echo "== pong GDNative (cargo)"
	./scripts/build-pong-sim.sh || echo "   WARN: pong-sim build failed - pong_ext won't run"
	echo "== pacman GDNative (cargo)"
	./scripts/build-pacman-sim.sh || echo "   WARN: pacman-sim build failed - pacman_ext won't run"
else
	echo "== skipping GDNative builds (no cargo) - pong_ext/pacman_ext need *_arm64.so"
fi

cd godot
GODOT=("${GODOT:-godot}")

# The official editor binary needs X even for --no-window exports;
# on display-less systems (e.g. Pi OS Lite) go through Xvfb if available.
if [ -z "${DISPLAY:-}" ] && command -v xvfb-run >/dev/null; then
    GODOT=(xvfb-run -a "${GODOT[@]}")
fi

out="builds/rpi/godot3-platform.arm64"
echo "== Raspberry Pi -> $out"
echo "   (runs --verbose; full output goes to $out.log)"
mkdir -p "$(dirname "$out")"
if ! "${GODOT[@]}" --no-window --verbose --path "$PWD" --export "Raspberry Pi" "$out" >"$out.log" 2>&1; then
    echo "   FAIL export (see $out.log)"
    exit 1
fi
if [ ! -s "$out" ] || ! file -b "$out" | grep -qE "ELF 64-bit.*aarch64"; then
    echo "   FAIL unexpected type: $(file -b "$out" 2>/dev/null)"
    exit 1
fi
if [ ! -s "builds/rpi/godot3-platform.pck" ]; then
    echo "   FAIL missing builds/rpi/godot3-platform.pck"
    exit 1
fi
echo "   OK: $(file -b "$out")"
