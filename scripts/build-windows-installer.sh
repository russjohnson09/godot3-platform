#!/usr/bin/env bash
# Package the Windows export into an NSIS installer.
# Requires makensis on PATH (Debian/Ubuntu: apt-get install nsis;
# Windows: https://nsis.sourceforge.io — also available via chocolatey).
set -euo pipefail
cd "$(dirname "$0")/.."

SRC_DIR="godot/builds/windows"
OUT_FILE="$SRC_DIR/godot3-platform-setup.exe"
VERSION="${INSTALLER_VERSION:-dev}"

if ! command -v makensis >/dev/null 2>&1; then
    echo "== FAIL makensis not found — install NSIS (apt-get install nsis / https://nsis.sourceforge.io)"
    exit 1
fi

for f in "$SRC_DIR/godot3-platform.exe" "$SRC_DIR/godot3-platform.pck" godot/CREDITS.txt; do
    if [ ! -s "$f" ]; then
        echo "== FAIL missing $f — run ./scripts/build-all.sh first"
        exit 1
    fi
done

# Windows makensis rejects forward slashes in -D paths; cygpath fixes that
# under Git Bash/MSYS. On Linux the POSIX path is already native.
native() {
    if command -v cygpath >/dev/null 2>&1; then cygpath -w "$1"; else echo "$1"; fi
}

makensis -NOCD \
    -DSRC_DIR="$(native "$PWD/$SRC_DIR")" \
    -DCREDITS_FILE="$(native "$PWD/godot/CREDITS.txt")" \
    -DOUT_FILE="$(native "$PWD/$OUT_FILE")" \
    -DVERSION="$VERSION" \
    installer/godot3-platform.nsi

if [ ! -s "$OUT_FILE" ]; then
    echo "== FAIL no installer output"
    exit 1
fi
echo "== installer OK: $(file -b "$OUT_FILE")"
