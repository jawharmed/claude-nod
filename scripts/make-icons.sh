#!/bin/bash
# Draws the app icon and the repository preview image from code.
set -euo pipefail
cd "$(dirname "$0")/.."

work=.build/icons
rm -rf "$work"
mkdir -p "$work" docs/images
swift scripts/draw-icons.swift "$work"
iconutil --convert icns --output Resources/AppIcon.icns "$work/AppIcon.iconset"
cp "$work/social-preview.png" docs/images/social-preview.png
cp "$work/AppIcon.iconset/icon_256x256.png" docs/images/icon.png
