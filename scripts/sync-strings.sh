#!/bin/bash
# Updates the String Catalog from the source code.
# With --check, changes nothing and fails if a text is missing or has no French translation.
set -euo pipefail
cd "$(dirname "$0")/.."

catalog=Resources/Localizable.xcstrings
extracted=.build/strings
# Swift writes extraction files only for what it compiles, so compile the app target again.
rm -rf "$extracted" .build/extract/debug/ClaudeNod.build/*.o
mkdir -p "$extracted"
# A separate build folder, so that every file is compiled with these options.
log=.build/extract.log
swift build --scratch-path .build/extract --target ClaudeNod \
  -Xswiftc -emit-localized-strings \
  -Xswiftc -emit-localized-strings-path -Xswiftc "$PWD/$extracted" >"$log" 2>&1 || { cat "$log"; exit 1; }

target="$catalog"
if [ "${1:-}" = --check ]; then
  target=.build/Localizable.xcstrings
  cp "$catalog" "$target"
fi
xcrun xcstringstool sync "$target" --stringsdata "$extracted"/*.stringsdata

if [ "${1:-}" = --check ]; then
  python3 - "$catalog" "$target" <<'PYTHON'
import json, sys

committed, current = (json.load(open(path))["strings"] for path in sys.argv[1:3])
problems = [f"Not in the catalog: {key!r}" for key in current if key not in committed]
problems += [f"No longer used: {key!r}" for key in committed if key not in current
             or current[key].get("extractionState") == "stale"]
problems += [f"No French translation: {key!r}" for key, entry in committed.items()
             if entry.get("shouldTranslate", True) and "fr" not in entry.get("localizations", {})]
print("\n".join(problems) or "Every text is in the catalog and translated.")
sys.exit(bool(problems))
PYTHON
fi
