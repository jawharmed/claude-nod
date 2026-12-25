import NodCore
import SwiftUI

struct HelpContent: View {
    let topic: HelpTopic

    var body: some View {
        switch topic {
        case .gettingStarted: GettingStartedHelp()
        case .panel: PanelHelp()
        case .folders: FoldersHelp()
        case .memory: MemoryHelp()
        case .openProjects: OpenProjectsHelp()
        case .server: ServerHelp()
        case .sleep: SleepHelp()
        case .service: ServiceHelp()
        case .security: SecurityHelp()
        case .troubleshooting: TroubleshootingHelp()
        }
    }
}

private struct GettingStartedHelp: View {
    var body: some View {
        Section("Work from your phone") {
            HelpStep(1, "In the panel, click **Add Folder…** and choose the folder that holds your projects.")
            HelpStep(
                2,
                "If the panel says that Claude Code doesn't trust this folder, click **Approve in Terminal…** and answer the question. When you see “Connected”, press Control-C. You do this once per folder."
            )
            HelpStep(
                3,
                "On your phone, open the Claude app, then **Code**. Your session is in the list. You can also click **QR Code** in the panel and scan it."
            )
        }
        Section("Good to know") {
            HelpText("Your phone and this Mac must use the same Claude account.")
            HelpText(
                "Your folders can keep running after you quit Claude Nod. But if one stops by itself, it only starts again once you open the app."
            )
        }
    }
}

private struct PanelHelp: View {
    var body: some View {
        Section("States of a folder") {
            HelpItem("Ready", "Waits for a message from your phone. The session starts with the first one.")
            HelpItem("Waiting for network", "Nothing to do. The folder comes back with the network.")
            HelpItem(
                "Paused on battery", "You chose to stop the servers on battery. They start again when you plug in.")
            HelpItem("Needs attention", "The panel says what is wrong, with a button to fix it.")
        }
        Section("Buttons") {
            HelpItem("Start or stop", symbol: "power", "Acts on one folder. The button at the top acts on all of them.")
            HelpItem(
                "Restart", symbol: "arrow.clockwise",
                "Restarts every running folder, for example after an update of Claude Code. Sessions come back.")
            HelpItem(
                "End Session", symbol: "xmark", "Frees its memory. A message from your phone brings the session back.")
            HelpItem(
                "More actions", symbol: "cursorarrow.click.2",
                "Control-click a folder to restart it, open it in Claude, show its log or remove it from the list.")
        }
        Section("Under the name of a session") {
            HelpText("Its folder, how long it has been open, and the memory it uses.")
        }
        Section("Other sessions on this Mac") {
            HelpText(
                "The ones you opened in a terminal or another app. Claude Nod shows them but can't end them: to do that, type `/exit` where you opened them. The total at the top of the panel doesn't count them."
            )
        }
    }
}

private struct FoldersHelp: View {
    var body: some View {
        Section("One folder or several?") {
            HelpText(
                "If your projects are all in one folder, add only that one: Claude can work in everything inside. Add a project separately when it needs its own sessions or permissions."
            )
        }
        Section("Claude asks before acting") {
            ForEach(PermissionMode.allCases, id: \.self) { HelpItem($0.title, $0.explanation) }
        }
        Section("New sessions") {
            HelpItem(
                SpawnMode.sameDirectory.title,
                "The simplest choice. Two sessions can edit the same file, so give them separate tasks.")
            HelpItem(
                SpawnMode.worktree.title,
                "Each session gets its own copy of the project, so they don't get in each other's way. The folder must be a git repository."
            )
            HelpItem(SpawnMode.singleSession.title, "The folder keeps one session, and your phone can't add others.")
        }
        Section("Good to know") {
            HelpText("Changes apply the next time the folder starts.")
        }
    }
}

private struct MemoryHelp: View {
    var body: some View {
        Section("Why does a session use so much?") {
            HelpText(
                "Each session starts its own copy of your MCP servers, such as a browser or a database connector, even if you don't use them. Together they often weigh more than Claude."
            )
        }
        Section("Turn off the MCP servers a folder doesn't need") {
            HelpStep(1, "In Terminal, go to the folder and open Claude Code.", command: "claude")
            HelpStep(2, "Type `/mcp`, choose a server, then **Disable**. It stays available in your other projects.")
            HelpStep(3, "In the panel, Control-click the folder and choose **Restart**.")
        }
        Section("Other ways") {
            HelpText(
                "Keep **Start sessions on demand** on: a folder that waits for a message then uses about 25 MB.")
            HelpText("End the sessions you no longer need with ✕ in the panel.")
        }
    }
}

private struct OpenProjectsHelp: View {
    var body: some View {
        Section("What is it for?") {
            HelpText(
                "You are away from your Mac and need a project that isn't running. In an open session, ask Claude to start it with the `nod` command."
            )
        }
        Section("Set it up") {
            HelpStep(1, "In **Settings** > **nod Command**, turn on **Allow the nod command**.")
            HelpStep(2, "Click **Allow a Folder…** and choose the folder that holds your projects.")
            HelpStep(
                3, "On your phone, write this to Claude, with the name of your project:",
                command: String(localized: "Run nod start my-app and give me the link."))
        }
        Section("Good to know") {
            HelpText("If Claude Code doesn't trust the project yet, you must approve it on this Mac first.")
            HelpText(
                "A project opened this way stops after an hour without activity. You can change this in the settings.")
        }
    }
}

private struct ServerHelp: View {
    var body: some View {
        Section("What is it for?") {
            HelpText(
                "The panel can list the Claude Code sessions of another computer, such as a server you reach with SSH. You can see them, not end them."
            )
        }
        Section("Set it up") {
            HelpStep(
                1, "In Terminal, connect once, with the name of your server. Accept its identity if you're asked to.",
                command: "ssh my-server")
            HelpStep(
                2,
                "If your SSH key has a passphrase, load it. macOS then remembers the passphrase. Use the file name of your own key.",
                command: "ssh-add --apple-use-keychain ~/.ssh/id_ed25519")
            HelpStep(
                3,
                "In **Settings** > **Sessions on a Server**, turn on **Show the sessions of a server**, type the name you use after `ssh`, then click **Check Now**."
            )
        }
        Section("After you restart this Mac") {
            HelpText("Load your key again. You don't need to type its passphrase.")
            HelpCommand("ssh-add --apple-load-keychain")
        }
        Section("If it doesn't work") {
            HelpItem(
                "The server refused the connection",
                "Your key isn't loaded, or the server doesn't know it. Do step 2 again, then click **Check Now**.")
            HelpItem("The server can't be reached", "Check its name, your network or your VPN.")
            HelpItem(
                "The claude command wasn't found",
                "Install Claude Code on the server, for the user you connect with.")
        }
    }
}

private struct SleepHelp: View {
    var body: some View {
        Section("Keep the Mac reachable") {
            HelpText(
                "A sleeping Mac can't answer your phone. Turn on **Keep this Mac awake** in the panel: it works while a folder is running, and the display can still turn off."
            )
            HelpText(
                "With the lid closed, the Mac sleeps anyway, unless it's connected to power and an external display.")
        }
        Section("On battery") {
            HelpItem("Change nothing", "The Mac stays awake, as when it's plugged in.")
            HelpItem("Let the Mac sleep", "The servers run until the Mac sleeps, and go on when it wakes.")
            HelpItem(
                "Stop the servers",
                "Uses the least power. Sessions come back if you plug in within about 4 hours.")
        }
    }
}

private struct ServiceHelp: View {
    var body: some View {
        Section("What is it for?") {
            HelpText(
                "If you host a web service, the panel can show whether it answers and whether GitHub has a newer version. If you don't, leave this off."
            )
        }
        Section("What to enter") {
            HelpItem("Address", "A page of your service that answers without signing in. It often ends with /health.")
            HelpItem(
                "Version field",
                "Where the version is in the JSON answer. For the example below, enter build.version.")
            HelpCommand(#"{ "build": { "version": "1.0.7" } }"#)
            HelpItem(
                "GitHub repository",
                "The end of its address on GitHub: owner/name for github.com/owner/name.")
            HelpText("Only the address is required. Without the other two, the panel only says whether it answers.")
        }
    }
}

private struct SecurityHelp: View {
    var body: some View {
        Section("Protect your account") {
            HelpText(
                "Anyone who can use your Claude account can act on this Mac through Remote Control. Turn on “Require trusted devices” in your Claude account."
            )
            Link("Open Claude Account Settings", destination: Links.trustedDevices)
        }
        Section("Get notifications on your phone") {
            HelpStep(1, "In Terminal, open Claude Code.", command: "claude")
            HelpStep(2, "Type `/config` and turn on “Push when actions required”.")
            HelpStep(3, "On your phone, allow notifications for the Claude app.")
        }
    }
}

private struct TroubleshootingHelp: View {
    var body: some View {
        Section("My phone gets no answer") {
            HelpStep(1, "Check that the Mac is awake, with its lid open.")
            HelpStep(
                2, "If the panel says **Reconnecting…**, wait a moment, or click the round arrow at the top to restart."
            )
            HelpStep(3, "Check that this Mac uses the same account as your phone.", command: "claude auth status")
        }
        Section("Messages in the panel") {
            HelpItem(
                "Remote Control already runs in this folder",
                "Stop it in the terminal where you started it, then click **Try Again**.")
            HelpItem(
                "The Claude desktop app already offers this folder",
                "Only one app can serve a folder. In the settings of the Claude app, under Code, set Remote Control to “Only continue existing sessions”, then click **Try Again**."
            )
            HelpItem(
                "The server stopped several times in a row",
                "Click **Show Log** and read the last lines: they usually say why.")
        }
        Section("A session doesn't come back") {
            HelpText(
                "Sessions come back when the folder starts again within about 4 hours. After that, start a new one. You can still read the old conversation in the Claude app."
            )
        }
        Section("Still stuck?") {
            HelpText(
                "Describe the problem on GitHub. The page is public: remove links and names from a log before you share it."
            )
            Link("Report a Problem", destination: Links.issues)
        }
    }
}
