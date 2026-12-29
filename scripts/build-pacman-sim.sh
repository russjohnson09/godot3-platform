#!/usr/bin/env bash
# Build the pacman GDNative sim (rust/pacman-sim) and stage the library
# into godot/gdnative/bin/.
#   ./scripts/build-pacman-sim.sh                                # host
#   ./scripts/build-pacman-sim.sh aarch64-unknown-linux-gnu      # Pi
#   ./scripts/build-pacman-sim.sh wasm32-unknown-emscripten      # Web
# The web build needs emsdk (3.1.39, matching the official 3.6
# HTML5 templates) sourced first, and an LLVM-era-matched rustc:
#   source /d/emsdk/emsdk_env.sh
#   ./scripts/build-pacman-sim.sh wasm32-unknown-emscripten
set -euo pipefail
cd "$(dirname "$0")/.."

TRIPLE="${1:-}"

if [ "$TRIPLE" = "wasm32-unknown-emscripten" ]; then
	# SIDE_MODULE is what lets Godot dlopen() the lib in the browser.
	# Rust 1.75 is the LLVM-17 era matching emsdk 3.1.39's wasm-opt.
	RUSTFLAGS="-Clink-arg=-sSIDE_MODULE=2 -Cpanic=abort" \
		cargo +1.75.0 build --release --target "$TRIPLE" \
		--manifest-path rust/pacman-sim/Cargo.toml
	mkdir -p godot/gdnative/bin
	cp rust/pacman-sim/target/$TRIPLE/release/pacman_sim.wasm \
		godot/gdnative/bin/libpacman_sim_web.so
	echo "staged: $(ls godot/gdnative/bin)"
	exit 0
fi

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
