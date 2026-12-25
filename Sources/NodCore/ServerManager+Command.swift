import Foundation

/// Answers the `nod` command. Replies are in English: Claude reads them.
extension ServerManager {
    private static let startTimeout = 40.0

    public func handle(_ request: ControlRequest) async -> ControlResponse {
        let policy = FolderPolicy(config: config.command)
        do throws(FolderPolicy.Violation) {
            guard config.command.isEnabled else { throw .disabled }
            switch request.action {
            case .status:
                return ControlResponse(succeeded: true, message: statusReport(policy: policy))
            case .start:
                return await startFromCommand(try policy.resolve(request.folder ?? "", from: request.directory))
            case .stop:
                return await stopFromCommand(try policy.resolve(request.folder ?? "", from: request.directory))
            }
        } catch {
            return ControlResponse(succeeded: false, message: Self.describe(error))
        }
    }

    private func startFromCommand(_ path: String) async -> ControlResponse {
        let folder: FolderConfig
        if let existing = config.folders.first(where: { $0.path == path }) {
            folder = existing
        } else {
            folder = FolderConfig(path: path, isTemporary: true)
            updateConfig { $0.folders.append(folder) }
        }
        if !state(of: folder.id).phase.isEngaged {
            updateConfig { config in
                guard let index = config.folders.firstIndex(where: { $0.id == folder.id }) else { return }
                config.folders[index].stopsWhenIdle = true
            }
            await start(folder.id)
        }
        return await reportStart(of: folder)
    }

    private func reportStart(of folder: FolderConfig) async -> ControlResponse {
        let deadline = Date.now.addingTimeInterval(Self.startTimeout)
        // A server that fails at once passes through "stopping" before the reason is known.
        while [.starting, .stopping].contains(state(of: folder.id).phase), Date.now < deadline {
            try? await Task.sleep(for: .milliseconds(200))
        }
        let state = state(of: folder.id)
        if state.phase == .running {
            refresh(folder.id)
            let link = self.state(of: folder.id).link.map { " Open it here: \($0.absoluteString)" } ?? ""
            let memory =
                engagedFolders.count > AppConfig.manyFoldersThreshold
                ? " Note: \(engagedFolders.count) folders are open, which uses a lot of memory." : ""
            return ControlResponse(
                succeeded: true,
                message: "Remote Control is running in \(folder.name).\(link)\(memory)")
        }
        return ControlResponse(succeeded: false, message: "\(folder.name): \(Self.describe(state.phase)).")
    }

    private func stopFromCommand(_ path: String) async -> ControlResponse {
        guard let folder = config.folders.first(where: { $0.path == path }), state(of: folder.id).phase != .stopped
        else { return ControlResponse(succeeded: false, message: "Remote Control isn't running in \(path).") }
        await refreshAll()
        // The app asks a person first. Here nobody can answer.
        guard !state(of: folder.id).sessions.contains(where: { $0.isIdle == false }) else {
            return ControlResponse(
                succeeded: false,
                message: "Claude is working in \(folder.name). Try again later, or stop it in Claude Nod, on the Mac.")
        }
        await stop(folder.id)
        return ControlResponse(
            succeeded: true,
            message: "Stopped \(folder.name). Start it again within about 4 hours to get its sessions back.")
    }

    /// Lists only folders the command could reach.
    private func statusReport(policy: FolderPolicy) -> String {
        let lines = config.folders.filter { (try? policy.resolve($0.path, from: "/")) != nil }.map { folder in
            let state = state(of: folder.id)
            let sessions = state.phase.isUp ? ", sessions: \(state.sessions.count)" : ""
            return "\(folder.name): \(Self.describe(state.phase))\(sessions)"
        }
        return lines.isEmpty ? "No folder is open inside the allowed folders." : lines.joined(separator: "\n")
    }

    private static func describe(_ violation: FolderPolicy.Violation) -> String {
        switch violation {
        case .disabled: "The nod command is off. Turn it on in Claude Nod's settings, on the Mac."
        case .noSuchFolder(let path): "No folder found at \(path)."
        case .outsideRoots(let path):
            "\(path) is outside the folders nod can open. Change them in Claude Nod's settings, on the Mac."
        }
    }

    private static func describe(_ phase: ServerPhase) -> String {
        switch phase {
        case .stopped: "stopped"
        case .starting: "still starting"
        case .running: "running"
        case .reconnecting: "reconnecting"
        case .stopping: "stopping"
        case .waitingForNetwork: "waiting for the network"
        case .pausedOnBattery: "paused on battery"
        case .retrying: "stopped unexpectedly, retrying soon"
        case .failed(let problem): describe(problem)
        }
    }

    private static func describe(_ problem: ServerProblem) -> String {
        switch problem {
        case .folderNotTrusted:
            "Claude Code doesn't trust this folder yet. Someone must approve it on the Mac, in Claude Nod"
        case .confirmationNeeded: "Remote Control must be confirmed once on the Mac, in Claude Nod"
        case .claudeNotFound: "claude wasn't found on the Mac"
        case .claudeTooSlow: "Claude Code took too long to answer on the Mac"
        case .claudeOutdated(let found, let required): "Claude Code \(found) is too old, \(required) is required"
        case .notSignedIn: "Claude Code is signed out on the Mac"
        case .wrongCredential(let name): "\(name) is set, but Remote Control needs a claude.ai sign-in"
        case .folderMissing: "the folder no longer exists"
        case .homeFolderNotSupported: "Claude Code can't serve the home folder"
        case .alreadyRunning: "another Remote Control server already runs in this folder"
        case .servedByClaudeApp: "the Claude desktop app already serves this folder"
        case .blockedByOrganization: "the organization's policy blocks Remote Control"
        case .thirdPartyProvider:
            "Claude Code uses a third-party provider, but Remote Control needs a claude.ai sign-in"
        case .unsupportedConfiguration(let detail), .other(let detail): detail
        case .noConnection: "Claude can't be reached"
        case .repeatedFailures(let message): "stopped several times in a row\(message.map { " (\($0))" } ?? "")"
        }
    }
}
