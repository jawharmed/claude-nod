#!/bin/bash
# Saves a picture of one window, filled with invented data. Needs a debug build.
#   scripts/screenshot.sh <panel|dashboard|settings|help|welcome|about> <output.png> [en|fr] [Light|Dark]
# Add a page to choose it, as in help:server or settings:remote.
set -euo pipefail
cd "$(dirname "$0")/.."

screen="$1" output="$2" language="${3:-en}" style="${4:-Light}"
data="$(mktemp -d)"
trap 'rm -rf "$data"' EXIT
options=(-AppleLanguages "($language)" -AppleLocale "$([ "$language" = fr ] && echo fr_FR || echo en_US)")

CLAUDE_NOD_APPEARANCE="$style" CLAUDE_NOD_DEMO="$screen" CLAUDE_NOD_SCREENSHOT="$output" CLAUDE_NOD_HOME="$data" \
  "dist/Claude Nod.app/Contents/MacOS/ClaudeNod" "${options[@]}"
