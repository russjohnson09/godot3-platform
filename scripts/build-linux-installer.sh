#!/usr/bin/env bash
# Package the Linux export into a self-extracting .run installer
# (shell header in installer/ + tar.gz payload; no external tools needed
# beyond tar). Output: builds/linux/godot3-platform-installer.run
set -euo pipefail
cd "$(dirname "$0")/.."

SRC_DIR="godot/builds/linux"
OUT_FILE="$SRC_DIR/godot3-platform-installer.run"
HEADER="installer/godot3-platform-linux-installer.sh"

for f in "$SRC_DIR/godot3-platform.x86_64" "$SRC_DIR/godot3-platform.pck" godot/CREDITS.txt "$HEADER"; do
    if [ ! -s "$f" ]; then
        echo "== FAIL missing $f - run ./scripts/build-all.sh first"
        exit 1
    fi
done

PAYLOAD="$(mktemp)"
trap 'rm -f "$PAYLOAD"' EXIT
tar czf "$PAYLOAD" -C "$SRC_DIR" godot3-platform.x86_64 godot3-platform.pck -C "$PWD/godot" CREDITS.txt

cat "$HEADER" "$PAYLOAD" > "$OUT_FILE"
chmod +x "$OUT_FILE"

if [ ! -s "$OUT_FILE" ]; then
    echo "== FAIL no installer output"
    exit 1
fi
echo "== installer OK: $(file -b "$OUT_FILE" | cut -c1-60)"
