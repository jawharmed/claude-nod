#!/bin/bash
# Checks the style of Swift and shell code. With --fix, reformats Swift code.
set -euo pipefail
cd "$(dirname "$0")/.."

swift_code=(Package.swift Sources Tests scripts/draw-icons.swift)
if [ "${1:-}" = --fix ]; then
  swift format --in-place --recursive "${swift_code[@]}"
fi
swift format lint --strict --recursive "${swift_code[@]}"
if command -v shellcheck >/dev/null; then
  shellcheck scripts/*.sh Tests/NodCoreTests/Fixtures/claude
else
  echo "shellcheck isn't installed: shell scripts were not checked."
fi
echo "Style is fine."
