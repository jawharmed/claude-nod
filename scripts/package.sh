#!/bin/bash
# Packs dist/Claude Nod.app into a disk image and a zip, with their checksums.
set -euo pipefail
cd "$(dirname "$0")/../dist"

app="Claude Nod.app"
[ -d "$app" ] || { echo "Run scripts/build-app.sh first." >&2; exit 1; }
codesign --verify --strict --deep "$app"
rm -f Claude-Nod.dmg Claude-Nod.zip SHA256SUMS.txt

staging="$(mktemp -d)"
trap 'rm -rf "$staging"' EXIT
ditto "$app" "$staging/$app"
ln -s /Applications "$staging/Applications"
hdiutil create -quiet -volname "Claude Nod" -srcfolder "$staging" -format UDZO Claude-Nod.dmg
ditto -c -k --keepParent "$app" Claude-Nod.zip
shasum -a 256 Claude-Nod.dmg Claude-Nod.zip | tee SHA256SUMS.txt
