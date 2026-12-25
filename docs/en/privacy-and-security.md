# Privacy and security

## What Remote Control allows

A session on your phone acts on your Mac, with your user's rights. **Anyone who can use your Claude account can do the same.** Three habits help:

1. Turn on [Require trusted devices](https://code.claude.com/docs/en/remote-control#trusted-devices) in your Claude account.
2. Keep the **Every time** permission mode, the default, so that you approve each action.
3. Stop the folders you don't use.

## What Claude Nod refuses to do

- Approve a folder for you, or edit Claude Code's own files.
- Offer `bypassPermissions`.
- Run a command built as text: every process gets a list of arguments, so a strange folder name can't become a command.
- Stop a process it didn't start.

## What it stores

| Where | What |
| --- | --- |
| `~/Library/Application Support/ClaudeNod` | Your settings and the history of the [dashboard](dashboard.md) |
| `~/Library/Logs/ClaudeNod` | Server logs, 1 MB each with 3 older copies |
| `~/Library/LaunchAgents` | One file per folder that is on, removed when you stop it |
| `~/Library/Preferences/io.github.jawharmed.ClaudeNod.plist` | The size and position of the windows |

Only your user can read these files. Claude Nod stores no password, token or API key. If your shell sets a proxy address, it goes into the LaunchAgent, because the server needs it: avoid putting a password in it.

## What goes over the network

Claude Nod has no telemetry, no account and no update check. It only uses the network for two options, both off by default: the [monitored service](monitored-service.md), and the [sessions of a server](other-sessions.md), over SSH. QR codes are drawn on your Mac.

Claude Code itself talks to Anthropic. See its [data usage page](https://code.claude.com/docs/en/data-usage).

## Report a vulnerability

See [SECURITY.md](../../SECURITY.md). It also explains why the app doesn't use the App Sandbox.
