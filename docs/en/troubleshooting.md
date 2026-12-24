# Troubleshooting

When something is wrong, the panel says what and offers one action. This page gives more detail.

## Messages in the panel

| Message | What to do |
| --- | --- |
| Claude Code isn't installed, or Claude Nod can't find it | [Install it](https://code.claude.com/docs/en/setup), or choose its location in **Settings** > **General** |
| Claude Code is too old | Run `claude update` in a terminal |
| Claude Code is signed out | Click **Sign In…** and follow the steps in the terminal |
| Claude Code uses `ANTHROPIC_API_KEY` | Remote Control needs a claude.ai account. Remove the key from Claude Code's settings, then sign in |
| Claude Code doesn't trust this folder yet | Click **Approve in Terminal…** and answer the question |
| Remote Control already runs in this folder | Stop the `claude remote-control` that runs in a terminal, then click **Try Again** |
| Your organization doesn't allow Remote Control | On Team and Enterprise plans, an owner turns it on |
| The server stopped several times in a row | Click **Show Log** and read the last lines |
| Waiting for network | Nothing: the server starts again when Claude can be reached |

## The Mac doesn't answer the phone

1. Is the Mac asleep, or its lid closed? See [Sleep and battery](sleep-and-battery.md).
2. Does the panel say **Reconnecting…**? Wait a moment, or click the round arrow to restart.
3. Is your phone signed in with the same account as `claude auth status` on the Mac?

## A session doesn't come back

Sessions come back when the same folder starts again within about 4 hours. After that, start a new one: the old conversation stays readable in the Claude app.

## A session uses a lot of memory

The figure in the panel includes everything the session started. Often most of it comes from local MCP servers, such as a browser or a database connector: each session starts its own copy, even if you don't use them.

To turn some off for one folder only, run `claude` in that folder, type `/mcp`, choose a server, then **Disable**. Restart the folder in Claude Nod to apply the change. The servers stay available in your other projects.

## No notification on the phone

Claude Code sends them, not Claude Nod. Run `/config` in Claude Code and check **Push when actions required**, then check the notification settings of your phone.

## The nod command isn't found

Add this line to `~/.zshrc`, then open a new terminal:

```sh
export PATH="$HOME/.local/bin:$PATH"
```

## Logs

Control-click a folder and choose **Show Log**. Logs are in `~/Library/Logs/ClaudeNod`. They contain folder paths and session links, but not your conversations. Remove the links before you share a log.

## Look at the servers yourself

```sh
launchctl list | grep claude-nod
```

If you deleted the app while servers were running, stop each one with `launchctl bootout gui/$(id -u)/<name>`, then delete its file in `~/Library/LaunchAgents`.
