# Changelog

This project follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and [Semantic Versioning](https://semver.org/).

## [Unreleased]

## [1.0.0] - 2026-12-24

First release.

### Added

- Menu bar app that runs `claude remote-control` in the background, one server per folder, without a terminal.
- Servers that outlive the app, start again after a crash with a growing delay, and come back with the network or after sleep.
- Checks before each start, with one corrective action per problem. The folder starts by itself once you approve it in the terminal.
- Sessions on demand: a folder that waits for a message only uses the memory of its server.
- Settings for each folder: permission mode, new sessions, session limit and name prefix.
- `nod` command, off by default, to open another project from a session.
- Sessions started outside the app, on this Mac and optionally on a server over SSH, in a view-only list.
- Session list with duration and memory, QR code, dashboard, and private logs with rotation.
- Options to keep the Mac awake and to choose what happens on battery.
- Optional monitored service, compared with its latest GitHub release.
- Built-in help that explains the panel and sets up each option step by step.
- English and French interface and documentation.

[Unreleased]: https://github.com/jawharmed/claude-nod/compare/v1.0.0...main
[1.0.0]: https://github.com/jawharmed/claude-nod/releases/tag/v1.0.0
