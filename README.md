<p align="center"><img src="docs/images/icon.png" width="128" alt=""></p>

<h1 align="center">Claude Nod</h1>

<p align="center">Start and drive Claude Code on your Mac from your phone, without keeping a terminal open.</p>

<p align="center"><b>English</b> · <a href="README.fr.md">Français</a></p>

Claude Nod is a native menu bar app for people who use [Claude Code](https://code.claude.com/docs) on a Mac and want to reach it from the Claude mobile app. It runs `claude remote-control` in the background, starts it again after a crash or a network loss, and tells you when something needs you.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/images/panel-dark.png">
    <img src="docs/images/panel.png" width="406" alt="The Claude Nod panel: Remote Control is on, with three folders, three sessions and their memory.">
  </picture>
</p>

> [!NOTE]
> An independent project, not affiliated with or endorsed by Anthropic. Claude is a trademark of Anthropic.

## Install

You need macOS 14 or later, and [Claude Code](https://code.claude.com/docs/en/setup) 2.1.284 or later signed in with a claude.ai account.

1. Download `Claude-Nod.dmg` from the [latest release](https://github.com/jawharmed/claude-nod/releases/latest) and drag the app to **Applications**.
2. Open it. macOS blocks the first opening, because Apple hasn't notarized the app. Go to **System Settings** > **Privacy & Security** and click **Open Anyway**.

[Installation](docs/en/installation.md) explains each step, how to check your download and how to uninstall.

## Quick start

1. Choose the folder that holds your projects and click **Start**.
2. If Claude Code asks whether you trust this folder, click **Approve in Terminal…** and answer. This happens once per folder.
3. On your phone, open the Claude app, then **Code**. Your session is there. You can also scan the QR code in the panel.

Then turn on [Require trusted devices](https://code.claude.com/docs/en/remote-control#trusted-devices) in your Claude account: anyone who can use your account can act on your Mac.

## Features

- **No terminal.** Servers run through launchd. If the app quits or crashes, your sessions go on.
- **Comes back by itself** after a crash, a network loss or sleep, with a growing delay. It stops trying after repeated failures and tells you.
- **One server per folder**, each with its own permission mode, session limit and names. A warning appears above 4 folders.
- **Clear problems.** Claude Code missing or too old, signed out, folder not trusted: one sentence and one button.
- **Open another project from your phone** with the optional [`nod` command](docs/en/nod-command.md), limited to the folders you allow.
- **Sessions on demand.** A folder that waits uses about 25 MB. Its session starts when you write to it.
- **Sessions at a glance**: project, duration, memory, and a button to end each one.
- **Your other sessions too**: those you started in a terminal, and optionally [those of a server](docs/en/other-sessions.md), over SSH. View only.
- **[Dashboard](docs/en/dashboard.md)** with activity, sessions and memory. The history stays on your Mac.
- **[Sleep and battery](docs/en/sleep-and-battery.md)** options to keep the Mac awake, or to stop servers on battery.
- **[Monitored service](docs/en/monitored-service.md)**: see whether a web service of yours answers and is up to date. Optional.
- **Built-in help**: what each part of the panel means, and each option set up step by step.
- **English and French**, light and dark, VoiceOver and keyboard.

## Memory and processor

Measured at rest over one minute, on an Intel Mac with macOS 15.8 and Claude Code 2.1.357:

| | Memory | Processor |
| --- | --- | --- |
| Claude Nod, panel closed | 24 MB | 0.00 % |
| Claude Nod, after opening and closing every window | 31 MB | 0.00 % |
| One `claude remote-control` server | 25 MB | 0.08 % |
| One idle session, without its MCP servers | 62 MB | 0.18 % |

A folder that waits for a message only needs its server. The session starts with your first message.

**Each session also starts its own copy of your local MCP servers**, which can weigh much more than Claude: five of them took 607 MB in one of our measurements. [You can turn off the ones a folder doesn't need](docs/en/troubleshooting.md#a-session-uses-a-lot-of-memory). "Memory" is the figure shown by Activity Monitor. You can repeat the test with `scripts/measure.sh <process id>`.

## Security

- Claude asks before it acts: manual approval is the default, and `bypassPermissions` isn't offered.
- Claude Nod never approves a folder for you and never edits Claude Code's files.
- It has no telemetry and stores no password or key. It only uses the network for the monitored service and the sessions of a server, if you turn them on.

Read [Privacy and security](docs/en/privacy-and-security.md) and [SECURITY.md](SECURITY.md).

## Limits

- With the lid closed, the Mac sleeps and can't answer, whatever the settings.
- Sessions come back only if the same folder starts again within about 4 hours. This limit comes from Claude Code.
- Servers run without the app, but nothing starts them again after a crash until you open it.
- Claude Nod can't tell whether notifications are on for your phone: Claude Code keeps this in your account.
- You can't chat with Claude in the app. Use your phone, a browser or a terminal.

## Documentation

- [Installation](docs/en/installation.md)
- [Getting started](docs/en/getting-started.md)
- [Folders and permissions](docs/en/folders-and-permissions.md)
- [The nod command](docs/en/nod-command.md)
- [Sleep and battery](docs/en/sleep-and-battery.md)
- [Dashboard](docs/en/dashboard.md)
- [Monitored service](docs/en/monitored-service.md)
- [Other sessions](docs/en/other-sessions.md)
- [Troubleshooting](docs/en/troubleshooting.md)
- [Architecture](docs/en/architecture.md)
- [Privacy and security](docs/en/privacy-and-security.md)
- [Development](docs/en/development.md)

To help, read [CONTRIBUTING.md](CONTRIBUTING.md). Changes are listed in the [changelog](CHANGELOG.md).

## License

[MIT](LICENSE)
