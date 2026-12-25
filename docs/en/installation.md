# Installation

## What you need

- macOS 14 Sonoma or later, on an Intel or Apple silicon Mac.
- [Claude Code](https://code.claude.com/docs/en/setup) 2.1.284 or later, signed in with a claude.ai account. Remote Control doesn't work with an API key.
- The Claude app on your phone, signed in with the same account.

## Install the app

1. Download `Claude-Nod.dmg` from the [latest release](https://github.com/jawharmed/claude-nod/releases/latest).
2. Open it and drag **Claude Nod** to **Applications**.
3. Open **Claude Nod**. macOS blocks it the first time: see below.

## Allow the first opening

Claude Nod isn't notarized by Apple, because that requires a paid developer account. macOS asks you to confirm once:

1. Open Claude Nod. macOS says it can't check the app. Click **Done**, not **Move to Trash**.
2. Open **System Settings** > **Privacy & Security** and scroll down to **Security**.
3. Next to the message about Claude Nod, click **Open Anyway**, then confirm. The button stays there for about an hour after your attempt.

Apple describes these steps in [Open a Mac app from an unknown developer](https://support.apple.com/guide/mac-help/mh40616/mac). Nothing here asks you to turn off Gatekeeper, and you shouldn't.

## Check your download

Each release has a `SHA256SUMS.txt` file. In the folder that holds both files, run:

```sh
shasum -a 256 --check --ignore-missing SHA256SUMS.txt
```

## Update

Quit Claude Nod and choose **Keep Running**, replace the app in **Applications**, then open it again. Your sessions go on, and the new version takes them back. macOS asks you to confirm the first opening again.

## Uninstall

1. In the panel, click **Stop**.
2. If you installed the `nod` command, open **Settings** > **nod Command** and click **Remove Command**.
3. If you turned on **Open at login**, turn it off.
4. Quit Claude Nod and move it to the Trash.
5. To erase its data too, delete `~/Library/Application Support/ClaudeNod`, `~/Library/Logs/ClaudeNod` and `~/Library/Preferences/io.github.jawharmed.ClaudeNod.plist`.
