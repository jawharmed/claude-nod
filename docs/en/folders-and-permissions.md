# Folders and permissions

## One server per folder

Claude Code runs one Remote Control server per folder. Each server opens at least one session, so each active folder costs memory: see the measurements in the [README](../../README.md#memory-and-processor). Claude Nod warns you when you go past 4 folders.

If all your projects are in one folder, start that folder: Claude can work in its subfolders. Start a project on its own when you want its own sessions, permissions or git worktrees.

Two servers can't share a folder. If a `claude remote-control` already runs there in a terminal, Claude Nod tells you instead of starting a second one.

## Settings for each folder

Open **Settings** > **Folders**. Changes apply the next time the folder starts.

| Setting | What it does |
| --- | --- |
| Claude asks before acting | The permission mode of new sessions |
| New sessions work in | The folder itself, a separate git worktree each, or a single session |
| Sessions at most | From 1 to 32 at the same time |
| Session name prefix | Start of the names on your phone. Default: the folder name |

## Permission modes

| In Claude Nod | In Claude Code | Behavior |
| --- | --- | --- |
| Every time (recommended) | `default` | You approve commands and file edits |
| Except for file edits | `acceptEdits` | Claude edits files without asking |
| Plan only | `plan` | Claude proposes a plan and changes nothing until you agree |
| Automatic review | `auto` | Claude Code checks actions itself and blocks the risky ones |
| Never, refuse instead | `dontAsk` | Claude only does what your rules already allow |

Claude Nod always sends the mode you chose, because Claude Code may start in another one by default. `bypassPermissions` isn't offered, and Claude Nod ignores it if someone writes it in its settings file.

## Trusting a folder

Claude Code asks whether you trust a folder before it works there. Only you can answer, in a terminal that Claude Nod opens for you. Claude Nod never writes in Claude Code's own files.

Claude Code can't work in your home folder itself. Choose a folder inside it.
