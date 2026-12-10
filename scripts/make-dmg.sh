#!/bin/sh
# Packs the already-built app into a disk image with an Applications shortcut,
# so installing is the familiar drag-to-Applications. Usage: make-dmg.sh <version>
set -eu
cd "$(dirname "$0")/.."
VERSION="$1"
APP="build/Key Editor.app"
DMG="build/Key-Editor-$VERSION.dmg"
STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT
ditto "$APP" "$STAGE/Key Editor.app"
ln -s /Applications "$STAGE/Applications"
rm -f "$DMG"
hdiutil create -quiet -volname "Key Editor" -srcfolder "$STAGE" -format UDZO "$DMG"
echo "Created $DMG"
shasum -a 256 "$DMG"
