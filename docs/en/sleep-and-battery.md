# Sleep and battery

A sleeping Mac can't answer your phone. Sessions wait, then go on when it wakes.

## Keep the Mac awake

Turn on **Keep this Mac awake** in the panel. While a folder is running, the Mac doesn't go to sleep by itself. The display can still turn off.

**Closing the lid still puts the Mac to sleep.** No app setting changes this. The exception is Apple's closed-display mode, with a charger and an external display.

## On battery

Choose what happens in **Settings** > **Sleep and Battery**.

| Choice | On battery |
| --- | --- |
| Change nothing | The Mac stays awake, as when plugged in |
| Let the Mac sleep | The Mac can go to sleep, and servers keep running until then |
| Stop the servers | Servers stop, then start again when you plug in |

If servers stay stopped for more than about 4 hours, their sessions don't come back.

## After sleep or a network loss

Claude Code reconnects by itself. If it gives up, after about 10 minutes, Claude Nod starts the server again when the Mac wakes up or the network returns. If the Mac is on a network without internet, Claude Nod tries every 2 minutes.
