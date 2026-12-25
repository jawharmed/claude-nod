# The nod command

From a session on your phone, you can ask Claude to open another project on your Mac. Claude runs `nod start`, and the project appears in the Claude app.

## Turn it on

The command is off by default.

1. Open **Settings** > **nod Command** and turn on **Allow the nod command**. This adds a link at `~/.local/bin/nod`.
2. Click **Allow a Folder…** and choose the folder that holds your projects.

If your terminal can't find `nod`, add `~/.local/bin` to your `PATH`.

## Use it

```sh
nod start my-app    # a name inside an allowed folder, or a path
nod stop my-app
nod status
```

On your phone, you can simply write: "Run `nod start my-app` and give me the link."

To let Claude know about it everywhere, add this to your own `~/.claude/CLAUDE.md`:

```markdown
To open Remote Control in another project on this Mac, run `nod start <folder>`.
`nod status` shows the folders already in Claude Nod. `nod stop <folder>` stops one.
```

## Limits

- `nod` only opens folders **inside** the allowed ones, never an allowed folder itself. Links and `..` are resolved first, so they can't lead outside.
- `nod` can't approve a folder. Claude Code asks for your approval on the Mac the first time, except in a subfolder of a folder you approved, when it isn't a git repository of its own. Claude Code then trusts it already, including the commands in its `.claude` settings.
- `nod stop` never interrupts Claude while it works.
- `nod` can't change a permission mode. A new project uses manual approval, and a project from your list keeps its settings.
- A folder opened by `nod` stops after one hour without activity. You can change this in the settings. The delay is approximate: Claude Nod checks every 5 minutes.
- A folder that isn't in your list leaves the panel once stopped.

## Exit codes

| Code | Meaning |
| --- | --- |
| 0 | Done |
| 1 | Refused or failed: the message says why |
| 64 | Wrong arguments |
| 69 | Claude Nod isn't answering, or the command is off |
