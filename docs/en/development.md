# Development

## Build

You need Xcode 26 or later. There is no dependency to install.

```sh
swift build                      # compile
swift test                       # run the tests
scripts/build-app.sh --debug     # quick build of dist/Claude Nod.app
scripts/build-app.sh             # universal release build
scripts/package.sh               # .dmg, .zip and checksums in dist/
```

## Run a separate copy

Set `CLAUDE_NOD_HOME` to keep your real settings and servers out of the way. The copy uses its own data folder and its own LaunchAgent names.

```sh
CLAUDE_NOD_HOME=/tmp/nod-dev "dist/Claude Nod.app/Contents/MacOS/ClaudeNod"
```

## Tests

Tests use a fake `claude`, in `Tests/NodCoreTests/Fixtures`, so they need neither an account nor a network. One more test drives the real launchd with the fake `claude`:

```sh
NOD_LAUNCHD_TESTS=1 swift test --filter LaunchdTests
```

## Checks before a pull request

```sh
scripts/lint.sh                  # Swift and shell style, --fix to reformat
scripts/check-docs.sh            # same pages in both languages, no broken link
scripts/sync-strings.sh --check  # every text is in the catalog and in French
```

After you change a text of the interface, run `scripts/sync-strings.sh` without `--check` and add its French translation in `Resources/Localizable.xcstrings`.

## Images

Icons are drawn by code, in `scripts/draw-icons.swift`: run `scripts/make-icons.sh` after a change. Screenshots show invented data and need a debug build:

```sh
scripts/screenshot.sh panel docs/images/panel.png
```

## Release

1. Move the **Unreleased** entries of `CHANGELOG.md` under the new version.
2. Push a tag such as `v1.2.0`. GitHub Actions builds the app and creates the release.

The app gets an ad hoc signature. If the repository has these secrets, the workflow signs with a Developer ID and asks Apple to notarize the app instead: `DEVELOPER_ID_CERTIFICATE` (a `.p12` in Base64), `DEVELOPER_ID_PASSWORD`, `NOTARY_APPLE_ID`, `NOTARY_TEAM_ID` and `NOTARY_PASSWORD`.
