#!/usr/bin/env bash
# Converts an LDtk level to a playable .tscn (see docs/tooling/ldtk.md).
# Usage: ./scripts/ldtk-to-level.sh [level.ldtk] [level_name] [out.tscn]
set -euo pipefail
cd "$(dirname "$0")/.."

LDTK="${1:-res://levels/level_1.ldtk}"
LEVEL="${2:-Level_0}"
OUT="${3:-res://scenes/ldtk_generated/_level_1.tscn}"

godot --no-window --path godot -s tools/ldtk_to_level.gd -- \
  "$LDTK" "$LEVEL" "$OUT"
