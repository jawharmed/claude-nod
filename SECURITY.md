# Security

## Report a vulnerability

Please don't open a public issue. Use [private vulnerability reporting](https://github.com/jawharmed/claude-nod/security/advisories/new) on GitHub. Describe the steps and what an attacker could do. You should get an answer within a week.

Only the latest release gets security fixes.

For a vulnerability in Claude Code or in Remote Control, contact [Anthropic](https://www.anthropic.com/responsible-disclosure-policy).

## What Claude Nod protects

Anyone who can use your Claude account can act on your Mac through Remote Control. Claude Nod can't change that, so it recommends **Require trusted devices** and uses manual approval by default. It also makes sure it adds no new way in:

- `bypassPermissions` is never offered, and is ignored if it appears in the settings file.
- Only the user can approve a folder, in a terminal, by answering Claude Code.
- `nod` is off by default. It only reaches subfolders of the folders you allow, after links and `..` are resolved. It can't change a permission mode, approve a folder, or stop a session that is working.
- `nod` talks to the app through a socket that only the current user can open. Nothing listens on the network.
- Processes start with a list of arguments, never through a shell command built as text.
- The sessions of a server are off by default. The app runs `ssh` with your own configuration, one fixed command that only lists sessions, and no agent or port forwarding. It never asks for a password.
- Settings, history and logs are readable by the current user only. No secret is stored.

Claude Code trusts the subfolders of a folder you approved, unless they are git repositories of their own. A session that can write there can also add settings, such as hooks, that run commands when a session starts. Approve your projects one by one if this matters to you.

Software that already runs with your user's rights is outside this scope: it could use `claude` directly.

## Why there is no App Sandbox

The App Sandbox would stop the app from doing its job: run the `claude` you installed, in folders you choose, as a LaunchAgent that outlives the app, with access to your developer tools. Claude Code needs the same access when you run it in a terminal.

Instead, Claude Nod uses the hardened runtime, has no dependency, and keeps its code small enough to read.

## Signature of the releases

Releases have an ad hoc signature and aren't notarized by Apple, so macOS asks you to confirm the first opening. Each release includes SHA-256 checksums and is built by GitHub Actions from the tagged source. See [Installation](docs/en/installation.md).
