#!/bin/bash
# Asks Apple to notarize dist/Claude Nod.app. Needs a Developer ID signature and an Apple account:
# NOTARY_APPLE_ID, NOTARY_TEAM_ID and NOTARY_PASSWORD (an app-specific password).
set -euo pipefail
cd "$(dirname "$0")/../dist"

upload="$(mktemp -d)/Claude-Nod.zip"
ditto -c -k --keepParent "Claude Nod.app" "$upload"
xcrun notarytool submit "$upload" --wait \
  --apple-id "$NOTARY_APPLE_ID" --team-id "$NOTARY_TEAM_ID" --password "$NOTARY_PASSWORD"
xcrun stapler staple "Claude Nod.app"
