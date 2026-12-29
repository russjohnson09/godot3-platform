#!/usr/bin/env bash
# Build every GDNative sim crate and stage its library into
# godot/gdnative/bin/. Always builds the host target; each extra arg
# is another cargo target triple (cross toolchains must be installed).
#
#   ./scripts/build-sims.sh                    # host libs only
#   ./scripts/build-sims.sh x86_64-pc-windows-gnu aarch64-unknown-linux-gnu
#
# CI uses the second form before exports so every .gdnlib platform
# entry exists (missing entries fail savepack).
set -euo pipefail
cd "$(dirname "$0")/.."

for sim in pong pacman; do
	bash "scripts/build-${sim}-sim.sh"
	for triple in "$@"; do
		bash "scripts/build-${sim}-sim.sh" "$triple"
	done
done
