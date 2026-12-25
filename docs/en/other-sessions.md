# Other sessions

The panel also shows the Claude Code sessions that Claude Nod didn't start. You can see them, not end them: a click can't interrupt your work in a terminal.

## On this Mac

**Other sessions on this Mac** lists the sessions you opened in a terminal or in another app, with their folder, duration, memory and activity. It needs no setting, and it disappears when there is nothing to show. The total at the top of the panel doesn't include them.

The list comes from `claude agents --json`. Claude Nod runs it only while the panel is open.

## On a server

Claude Nod can also list the sessions of another computer, over SSH:

1. Check that this works in a terminal without asking for a password: `ssh my-server claude --version`. The `claude` command may not be found here even when Claude Nod finds it, because Claude Nod also looks in the usual places.
2. Open **Settings** > **Sessions on a Server** and turn on **Show the sessions of a server**.
3. Enter the server as you would type it after `ssh`, then click **Check Now**.

Claude Nod connects when you open the panel, at most every 30 seconds, and when you click the round arrow. It uses your SSH configuration and your key, and stores neither.

### If your key has a passphrase

Claude Nod can't type it. Load the key once, and let macOS keep the passphrase in your keychain:

```sh
ssh-add --apple-use-keychain ~/.ssh/id_ed25519
```

After you restart the Mac, load it again with `ssh-add --apple-load-keychain`.

### Messages

| Message | What to do |
| --- | --- |
| The server refused the connection | Load your key as above, then click the round arrow. Claude Nod doesn't try again by itself, because some servers block an address after several failures |
| This server isn't approved yet | Connect once with `ssh` in Terminal and check its fingerprint. If you already approved it, its identity changed: find out why before you accept |
| The server can't be reached | Check its address, your network or your VPN |
| The claude command wasn't found on the server | Install Claude Code there, for the user you connect as |
| Claude Code couldn't list its sessions | Run `claude update` on the server |
