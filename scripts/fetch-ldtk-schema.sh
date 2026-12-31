#!/usr/bin/env bash
# Fetches the pinned LDtk JSON schema - the authoritative reference for
# .ldtk field names (the https://ldtk.io/json docs are generated from
# this file). Rerun when bumping the LDtk pin in docs/development/toolchain.md.
set -euo pipefail
cd "$(dirname "$0")/.."

VER="${1:-1.5.3}"
OUT="docs/reference/ldtk-${VER}.schema.json"
URL="https://ldtk.io/files/JSON_SCHEMA.json"

mkdir -p docs/reference
curl -fsSL "$URL" -o "$OUT"

GOT=$(grep -o '"version"[[:space:]]*:[[:space:]]*"[^"]*"' "$OUT" | head -1 \
    | sed 's/.*"\([^"]*\)"$/\1/')
if [ "$GOT" != "$VER" ]; then
    echo "schema version mismatch: wanted $VER, got '$GOT'" >&2
    exit 1
fi
echo "pinned schema $GOT -> $OUT"
