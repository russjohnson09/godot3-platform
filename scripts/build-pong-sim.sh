#!/usr/bin/env bash
# Build the pong GDNative sim (rust/pong-sim) and stage the library
# into godot/gdnative/bin/.
#   ./scripts/build-pong-sim.sh                                # host
#   ./scripts/build-pong-sim.sh aarch64-unknown-linux-gnu      # Pi
set -euo pipefail
cd "$(dirname "$0")/.."

TRIPLE="${1:-}"
(cd rust/pong-sim && cargo build --release ${TRIPLE:+--target "$TRIPLE"})

dir="rust/pong-sim/target/${TRIPLE:+$TRIPLE/}release"
out="godot/gdnative/bin"
mkdir -p "$out"

case "$TRIPLE" in
	"") # host: dll on Windows/msys, .so elsewhere
		if [ -f "$dir/pong_sim.dll" ]; then
			cp "$dir/pong_sim.dll" "$out/pong_sim.dll"
		elif [ "$(uname -m)" = aarch64 ]; then
			# building on the Pi itself - gdnlib's arm64.64 entry name
			cp "$dir/libpong_sim.so" "$out/libpong_sim_arm64.so"
		else
			cp "$dir/libpong_sim.so" "$out/libpong_sim.so"
		fi ;;
	*windows*) cp "$dir/pong_sim.dll" "$out/pong_sim.dll" ;;
	# Android ABIs get their own names - the bionic .so differs from
	# the linux-gnu one used by FRT/Pi, and each gdnlib Android.<abi>
	# entry needs a separate file.
	aarch64-linux-android)     cp "$dir/libpong_sim.so" "$out/libpong_sim_android_arm64.so" ;;
	armv7-linux-androideabi)   cp "$dir/libpong_sim.so" "$out/libpong_sim_android_armv7.so" ;;
	*aarch64*) cp "$dir/libpong_sim.so" "$out/libpong_sim_arm64.so" ;; # FRT/Pi
	*)         cp "$dir/libpong_sim.so" "$out/libpong_sim.so" ;;
esac
echo "staged: $(ls "$out")"
