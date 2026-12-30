#!/usr/bin/env bash
# Report WAV loudness (peak/RMS dB) so pack audio stays balanced.
# Flags "quiet" (below --min-peak-db, default -12) and "hot"
# (above --max-peak-db, default -0.3); exit 1 when flagged.
#   ./scripts/audio-levels.sh [dir-or-file ...] [--min-peak-db N] [--max-peak-db N] [--quiet]
# Default target: godot/audio/sfx
set -euo pipefail
cd "$(dirname "$0")/.."

cargo run --quiet --manifest-path rust/tools/Cargo.toml --bin audio_levels -- "$@"
