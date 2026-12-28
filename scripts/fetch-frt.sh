#!/usr/bin/env bash
# Downloads the FRT (KMS/DRM) export templates used by the "Raspberry Pi"
# preset into templates/frt/ (gitignored — binaries are not committed).
#
#   ./scripts/fetch-frt.sh
#
# FRT release: https://github.com/efornara/frt/releases
# The "-trixie" builds match this project's target OS (Debian 13, glibc 2.41).
set -euo pipefail

VERSION="3.6.3-1-trixie"
DEST="$(dirname "$0")/../templates/frt"
BASE="https://github.com/efornara/frt/releases/download/${VERSION}"

mkdir -p "$DEST"
for mode in release debug; do
    name="frt_${VERSION}_arm64_${mode}"
    if [ -x "$DEST/$name" ]; then
        echo "== $name already present, skipping"
        continue
    fi
    echo "== fetching $name"
    curl -fSL "$BASE/${name}.xz" | xz -d > "$DEST/$name"
    chmod +x "$DEST/$name"
done

echo "== done: $DEST"
