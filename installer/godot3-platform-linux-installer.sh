#!/bin/sh
# godot3-platform self-extracting installer for Linux.
#
# Usage:
#   ./godot3-platform-installer.run              install to ~/.local/share/godot3-platform
#   ./godot3-platform-installer.run --dir PATH   install to a custom dir
#   ./godot3-platform-installer.run --uninstall  remove the installed files
#
# The installer file itself can be deleted after it runs. Update by
# running a newer installer over the same install dir. Save data lives
# under ~/.local/share/godot/app_userdata/ and is not touched.
set -e

APP=godot3-platform
DEST="$HOME/.local/share/$APP"
BIN_DIR="$HOME/.local/bin"
DESKTOP_DIR="$HOME/.local/share/applications"
UNINSTALL=0

while [ $# -gt 0 ]; do
    case "$1" in
        --uninstall) UNINSTALL=1 ;;
        --dir) DEST="$2"; shift ;;
    esac
    shift
done

if [ "$UNINSTALL" = "1" ]; then
    rm -rf "$DEST"
    rm -f "$BIN_DIR/$APP" "$DESKTOP_DIR/$APP.desktop"
    echo "uninstalled $APP"
    exit 0
fi

echo "Installing $APP to $DEST"
mkdir -p "$DEST" "$BIN_DIR" "$DESKTOP_DIR"

ARCHIVE_LINE=$(awk '/^__ARCHIVE_BELOW__/ {print NR + 1; exit 0; }' "$0")
tail -n +"$ARCHIVE_LINE" "$0" | tar xz -C "$DEST"

chmod +x "$DEST/$APP.x86_64"
ln -sf "$DEST/$APP.x86_64" "$BIN_DIR/$APP"

cat > "$DESKTOP_DIR/$APP.desktop" <<EOF
[Desktop Entry]
Type=Application
Name=godot3-platform
Exec=$BIN_DIR/$APP
Terminal=false
Categories=Game;
EOF

echo
echo "Installed. Run '$APP' (ensure $BIN_DIR is in PATH) or use your app menu."
echo "Update: run a newer installer. Uninstall: $0 --uninstall"
exit 0
__ARCHIVE_BELOW__
