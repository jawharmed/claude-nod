import Foundation
import NodCore

private let usage = """
    Opens Remote Control in another folder of this Mac, through Claude Nod.

    Usage:
      nod start <folder>   Start Remote Control in a folder
      nod stop <folder>    Stop it
      nod status           List the folders nod can reach

    A folder can be a path, or the name of a folder inside the ones allowed in
    Claude Nod's settings. nod can't approve a folder or change a permission mode.
    """

private func fail(_ message: String, status: Int32) -> Never {
    FileHandle.standardError.write(Data((message + "\n").utf8))
    exit(status)
}

private func parseRequest(_ arguments: [String]) -> ControlRequest? {
    let directory = FileManager.default.currentDirectoryPath
    switch (arguments.first, arguments.count) {
    case ("status", 1): return ControlRequest(action: .status, directory: directory)
    case ("start", 2): return ControlRequest(action: .start, folder: arguments[1], directory: directory)
    case ("stop", 2): return ControlRequest(action: .stop, folder: arguments[1], directory: directory)
    default: return nil
    }
}

/// Opens the app in the background if it isn't there to answer.
private func send(_ request: ControlRequest) -> ControlResponse? {
    let socket = AppPaths.standard().controlSocket
    if let response = try? ControlClient.send(request, to: socket) { return response }

    let opener = Process()
    opener.executableURL = URL(filePath: "/usr/bin/open")
    opener.arguments = ["-g", "-b", AppPaths.bundleIdentifier]
    opener.standardError = FileHandle.nullDevice
    guard (try? opener.run()) != nil else { return nil }
    opener.waitUntilExit()
    guard opener.terminationStatus == 0 else { return nil }

    for _ in 0..<20 where !FileManager.default.fileExists(atPath: socket.path) {
        Thread.sleep(forTimeInterval: 0.5)
    }
    return try? ControlClient.send(request, to: socket)
}

let arguments = Array(CommandLine.arguments.dropFirst())
if ["-h", "--help", "help"].contains(arguments.first) {
    print(usage)
    exit(0)
}
guard let request = parseRequest(arguments) else { fail(usage, status: EX_USAGE) }
guard let response = send(request) else {
    fail("Claude Nod isn't answering. Open it on the Mac and check that the nod command is on.", status: EX_UNAVAILABLE)
}
guard response.succeeded else { fail(response.message, status: 1) }
print(response.message)
