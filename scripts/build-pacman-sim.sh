#!/usr/bin/env bash
# Build the pacman GDNative sim (rust/pacman-sim) and stage the library
# into godot/gdnative/bin/.
#   ./scripts/build-pacman-sim.sh                                # host
#   ./scripts/build-pacman-sim.sh aarch64-unknown-linux-gnu      # Pi
set -euo pipefail
cd "$(dirname "$0")/.."

TRIPLE="${1:-}"
(cd rust/pacman-sim && cargo build --release ${TRIPLE:+--target "$TRIPLE"})

dir="rust/pacman-sim/target/${TRIPLE:+$TRIPLE/}release"
out="godot/gdnative/bin"
mkdir -p "$out"

case "$TRIPLE" in
	"") # host: dll on Windows/msys, .so elsewhere
		if [ -f "$dir/pacman_sim.dll" ]; then
			cp "$dir/pacman_sim.dll" "$out/pacman_sim.dll"
		elif [ "$(uname -m)" = aarch64 ]; then
			# building on the Pi itself - gdnlib's arm64.64 entry name
			cp "$dir/libpacman_sim.so" "$out/libpacman_sim_arm64.so"
		else
			cp "$dir/libpacman_sim.so" "$out/libpacman_sim.so"
		fi ;;
	*windows*) cp "$dir/pacman_sim.dll" "$out/pacman_sim.dll" ;;
	# Android ABIs get their own names - the bionic .so differs from
	# the linux-gnu one used by FRT/Pi, and each gdnlib Android.<abi>
	# entry needs a separate file.
	aarch64-linux-android)     cp "$dir/libpacman_sim.so" "$out/libpacman_sim_android_arm64.so" ;;
	armv7-linux-androideabi)   cp "$dir/libpacman_sim.so" "$out/libpacman_sim_android_armv7.so" ;;
	*aarch64*) cp "$dir/libpacman_sim.so" "$out/libpacman_sim_arm64.so" ;; # FRT/Pi
	*)         cp "$dir/libpacman_sim.so" "$out/libpacman_sim.so" ;;
esac
echo "staged: $(ls "$out")"
