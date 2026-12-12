#!/bin/sh
# Regenerates Support/AppIcon.icns and Support/icon.png (the README picture) from scripts/make-icon.swift.
set -eu
cd "$(dirname "$0")/.."
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
SET="$TMP/AppIcon.iconset"
swift scripts/make-icon.swift "$SET"
iconutil -c icns "$SET" -o Support/AppIcon.icns
cp "$SET/icon_256x256.png" Support/icon.png
echo "Wrote Support/AppIcon.icns and Support/icon.png"
