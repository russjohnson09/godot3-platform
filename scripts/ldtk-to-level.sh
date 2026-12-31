#!/usr/bin/env bash
# Converts LDtk levels to playable .tscn scenes (docs/tooling/ldtk.md).
#   ./scripts/ldtk-to-level.sh            -> converts every
#     levels/*.ldtk (level "Level_0") to scenes/ldtk_generated/_<name>.tscn
#   ./scripts/ldtk-to-level.sh <ldtk> <level_name> <out.tscn>
#     -> single-level conversion
set -euo pipefail
cd "$(dirname "$0")/.."

if [ $# -eq 0 ]; then
  for f in godot/levels/*.ldtk; do
    base="$(basename "$f" .ldtk)"
    godot --no-window --path godot -s tools/ldtk_to_level.gd -- \
      "res://levels/$base.ldtk" "Level_0" \
      "res://scenes/ldtk_generated/_$base.tscn"
  done
elif [ $# -eq 3 ]; then
  godot --no-window --path godot -s tools/ldtk_to_level.gd -- \
    "$1" "$2" "$3"
else
  echo "usage: $0 [<ldtk> <level_name> <out.tscn>]" >&2
  exit 1
fi
