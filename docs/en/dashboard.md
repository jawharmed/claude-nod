# Dashboard

<img src="../images/dashboard.png" width="760" alt="The dashboard: active time, sessions and peak memory, then one chart for each">

Click **Dashboard** in the panel. It shows the last 7, 30 or 90 days:

- **Active time**: hours with at least one server running. Two servers at the same time count once.
- **Sessions**: how many started, per day and per project. A session that comes back after a restart counts once.
- **Memory**: total of the servers and their sessions, measured every 5 minutes.

## Good to know

- Claude Code opens a session as soon as a server starts. It counts, even if you never write in it.
- Nothing is recorded while Claude Nod is closed, even if servers keep running.
- Memory is what Activity Monitor calls "Memory". Other tools can show a higher number because they also count memory shared between processes.

## Your data

The history stays on this Mac, in `~/Library/Application Support/ClaudeNod/history.jsonl`. It holds dates, folder names, session identifiers and memory. It holds no message, no file name and no full path.

Events older than 90 days are deleted. To erase everything, click the trash in the dashboard or **Erase History…** in **Settings** > **Security and Privacy**.
