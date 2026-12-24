import Foundation

/// One request from the `nod` command to the app. There is no field for a permission mode.
public struct ControlRequest: Codable, Equatable, Sendable {
    public enum Action: String, Codable, Sendable {
        case start, stop, status
    }

    public let action: Action
    public let folder: String?
    public let directory: String

    public init(action: Action, folder: String? = nil, directory: String) {
        self.action = action
        self.folder = folder
        self.directory = directory
    }
}

public struct ControlResponse: Codable, Equatable, Sendable {
    public let succeeded: Bool
    public let message: String

    public init(succeeded: Bool, message: String) {
        self.succeeded = succeeded
        self.message = message
    }
}
