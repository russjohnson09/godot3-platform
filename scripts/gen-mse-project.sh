#!/usr/bin/env bash
# Regenerate godot/assets/characters/characters.mse.json from
# characters.json + anim_offsets.json. One-off bootstrap - the
# .mse.json is tracked and hand-edited in MSE afterward.
set -euo pipefail
cd "$(dirname "$0")/.."

cargo run --quiet --manifest-path rust/tools/Cargo.toml --bin gen_mse_project -- "$@"
