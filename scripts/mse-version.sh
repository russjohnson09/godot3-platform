#!/usr/bin/env bash
# Print the installed Modular Sprite Editor version by unpacking
# APP_VERSION from its PyInstaller bundle.
#   ./scripts/mse-version.sh [path-to-exe]
set -euo pipefail
cd "$(dirname "$0")/.."

cargo run --quiet --manifest-path rust/tools/Cargo.toml --bin mse_version -- "$@"
