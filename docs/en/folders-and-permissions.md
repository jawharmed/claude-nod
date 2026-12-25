# Folders and permissions

## One server per folder

Claude Code runs one Remote Control server per folder. A server alone is light, but each session you use costs memory: see the measurements in the [README](../../README.md#memory-and-processor). Claude Nod warns you when you go past 4 folders.

If all your projects are in one folder, start that folder: Claude can work in its subfolders. Start a project on its own when you want its own sessions, permissions or git worktrees.

Two servers can't share a folder. If a `claude remote-control` already runs there in a terminal, Claude Nod tells you instead of starting a second one.

## Sessions on demand

Claude Code opens a session as soon as a server starts, before you need it. Claude Nod ends this session if it is idle, and the first message you send from your phone starts it again. The first answer takes a few more seconds.

To keep a session ready at all times, turn off **Start sessions on demand** in **Settings** > **General**. A session you have used stays open until you end it with ✕ or stop the folder.

## Settings for each folder

Open **Settings** > **Folders**. Changes apply the next time the folder starts.

| Setting | What it does |
| --- | --- |
| Claude asks before acting | The permission mode of new sessions |
| New sessions | They work in the same folder, get their own git worktree, or aren't allowed (one session only) |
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
