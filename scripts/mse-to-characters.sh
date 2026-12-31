#!/usr/bin/env bash
# Regenerate godot/assets/characters/characters.json art fields
# (anims, axes, boxes, events, shot_offset) from
# characters.mse.json; gameplay constants pass through untouched.
#   ./scripts/mse-to-characters.sh [project.json] [--chars F] [--out F]
set -euo pipefail
cd "$(dirname "$0")/.."

cargo run --quiet --manifest-path rust/tools/Cargo.toml --bin mse_to_characters -- "$@"
