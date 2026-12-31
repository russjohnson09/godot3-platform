#!/usr/bin/env bash
# Render characters.mse.json to one GIF per animation plus one
# scene.<name>.gif per timeline scene (collision rects + control
# points overlaid) into local/mse-gifs/.
#   ./scripts/mse-to-gifs.sh [project.json] [--out DIR] [--scale N]
set -euo pipefail
cd "$(dirname "$0")/.."

cargo run --quiet --manifest-path rust/tools/Cargo.toml --bin mse_to_gifs -- "$@"
