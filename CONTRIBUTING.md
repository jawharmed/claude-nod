# Contributing

Bug reports, ideas, translations and pull requests are welcome.

## Before you start

- For a bug, open an issue with the steps to see it.
- For a new feature, open an issue first. Claude Nod stays small on purpose: it must use very little memory and do nothing while idle. Chatting with Claude in the app is out of scope.
- For a vulnerability, follow [SECURITY.md](SECURITY.md).

## Make a change

1. Create a branch and make your change. [Development](docs/en/development.md) explains how to build, test and run a separate copy.
2. Add a test when you change a decision in `NodCore`.
3. Run the checks: `swift test`, `scripts/lint.sh`, `scripts/check-docs.sh` and `scripts/sync-strings.sh --check`.
4. Use [Conventional Commits](https://www.conventionalcommits.org/), such as `fix: keep the panel open after a restart`.
5. Open a pull request against `main`. GitHub Actions must pass before the merge.

## Rules of the project

- No runtime dependency, web view or telemetry.
- Never approve a folder for the user, offer `bypassPermissions`, or write in Claude Code's own files.
- Start processes with a list of arguments, never with a shell command built as text.
- No polling while the panel is closed: react to events.
- Texts of the interface are short and say what to do. Each one exists in English and French.
- English documentation is the reference. The French pages have the same names and sections.
- No personal data anywhere: use names such as `my-app` and paths such as `/Users/you`.

By contributing, you agree that your work is published under the [MIT license](LICENSE) and that you follow the [code of conduct](CODE_OF_CONDUCT.md).
