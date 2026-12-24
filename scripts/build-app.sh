#!/bin/bash
# Builds "Claude Nod.app" in dist/.
#
#   scripts/build-app.sh            universal release build
#   scripts/build-app.sh --debug    quick build for this Mac, with demo data available
#
# VERSION       version shown by the app (default: the latest tag, or 0.0.0)
# SIGN_IDENTITY Developer ID to sign with (default: ad hoc signature)
set -euo pipefail
cd "$(dirname "$0")/.."

version="${VERSION:-$(git describe --tags --abbrev=0 --match 'v*' 2>/dev/null || echo 0.0.0)}"
version="${version#v}"
identity="${SIGN_IDENTITY:--}"
app="dist/Claude Nod.app"

if [ "${1:-}" = --debug ]; then
  build=(swift build)
else
  build=(swift build -c release --arch arm64 --arch x86_64)
fi
"${build[@]}"
products="$("${build[@]}" --show-bin-path)"

rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Helpers" "$app/Contents/Resources"
cp "$products/ClaudeNod" "$app/Contents/MacOS/"
cp "$products/nod" "$app/Contents/Helpers/"
cp Resources/Info.plist "$app/Contents/"
cp Resources/AppIcon.icns LICENSE "$app/Contents/Resources/"
for catalog in Resources/*.xcstrings; do
  xcrun xcstringstool compile "$catalog" --output-directory "$app/Contents/Resources"
done

plutil -replace CFBundleShortVersionString -string "$version" "$app/Contents/Info.plist"
plutil -replace CFBundleVersion -string "$(git rev-list --count HEAD 2>/dev/null || echo 1)" "$app/Contents/Info.plist"

if [ "${1:-}" != --debug ]; then
  strip -x "$app/Contents/MacOS/ClaudeNod" "$app/Contents/Helpers/nod"
fi

# The hardened runtime is required for notarization and harmless without it.
options=(--force --options runtime --sign "$identity")
[ "$identity" = - ] || options+=(--timestamp)
codesign "${options[@]}" --identifier io.github.jawharmed.ClaudeNod.nod "$app/Contents/Helpers/nod"
codesign "${options[@]}" "$app"
codesign --verify --strict --deep "$app"
echo "Built $app $version ($(lipo -archs "$app/Contents/MacOS/ClaudeNod"))"
