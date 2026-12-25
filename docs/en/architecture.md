# Architecture

## Overview

```mermaid
flowchart LR
    phone["Claude app<br/>on the phone"] <--> api["Anthropic API"]
    api <--> server
    subgraph mac["Your Mac"]
        app["Claude Nod<br/>(menu bar)"] -- "writes and starts<br/>a LaunchAgent" --> launchd
        launchd --> server["claude remote-control<br/>(one per folder)"]
        server --> sessions["Claude Code sessions"]
        server -- output --> log["Log file"]
        log -- "file events" --> app
        nod["nod command"] -- "private socket" --> app
    end
```

Claude Nod doesn't talk to Claude. It starts Claude Code's own server and watches it.

## Why launchd

Each server is a LaunchAgent, so launchd is its parent and not the app. If the app crashes or quits, sessions go on. When it opens again, the app finds the servers and takes them back.

`RunAtLoad` and `KeepAlive` are off on purpose. The app decides when to start again, because it has to check that no other server uses the folder, wait longer after each crash, and stop when the user must act.

## Modules

| Module | Role |
| --- | --- |
| `NodCore` | All decisions, without interface: servers, output parsing, relaunch policy, limits of `nod`, history, version comparison |
| `ClaudeNod` | The app: menu bar, panel, windows, and what macOS provides (network, sleep, battery, notifications) |
| `nod` | A small command that sends one request to the app and prints the answer |

`ServerManager` is the center. It gets launchd, the process table, Claude Code and the clock through protocols, so tests can replace them.

## Life of a server

1. Checks: the folder exists, `claude` is recent enough and signed in, no other server uses this folder.
2. The app writes the LaunchAgent, loads it and starts it.
3. It reads the log as it grows. "Connected" means running. Known errors become a message with one action.
4. After an unexpected exit, it waits 5 s, 15 s, 1 min, then 3 min. At the fifth failure in a row it stops and sends a notification. A run of 10 minutes resets the count.
5. If Claude can't be reached, it isn't a failure: the server waits for the network.

## Staying light

Nothing polls while the panel is closed. The app reacts to events: a log that grows, a process that starts or ends, the network, wake, the power source. One timer runs every 5 minutes, only while a server is up, to record memory and trim logs. Windows and the panel are created when they open and released when they close.

## Sessions

Each session is a child process of the server, with its identifier in its arguments. That gives a reliable list, duration and memory. Names and activity come from `claude agents --json`, the interface Claude Code documents for scripts.

## The nod socket

`nod` and the app talk through a Unix socket that only your user can open. The app also checks the user of each connection. A request holds an action, a folder and the directory it comes from, nothing else: there is no way to ask for a permission mode.
