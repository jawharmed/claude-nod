/// A dotted version such as `2.1.357`, `v1.0.8` or `v2026.9.24`.
public struct ReleaseVersion: Comparable, Sendable, CustomStringConvertible {
    public let components: [Int]
    public let isPrerelease: Bool

    /// Finds the first version in a text, so `2.1.357 (Claude Code)` works.
    public init?(_ text: String) {
        guard let match = text.firstMatch(of: /v?(\d+(?:\.\d+)+)(-[0-9A-Za-z]\S*)?/.ignoresCase()) else { return nil }
        components = match.output.1.split(separator: ".").compactMap { Int($0) }
        isPrerelease = match.output.2 != nil
    }

    public var description: String { components.map(String.init).joined(separator: ".") }

    /// Year-based numbering can't be ordered against `1.0.8`-style numbering.
    var isCalendarBased: Bool { (components.first ?? 0) >= 1990 }

    public static func == (left: ReleaseVersion, right: ReleaseVersion) -> Bool {
        !(left < right) && !(right < left)
    }

    public static func < (left: ReleaseVersion, right: ReleaseVersion) -> Bool {
        for index in 0..<max(left.components.count, right.components.count) {
            let (a, b) = (left.component(index), right.component(index))
            if a != b { return a < b }
        }
        return left.isPrerelease && !right.isPrerelease
    }

    private func component(_ index: Int) -> Int {
        index < components.count ? components[index] : 0
    }
}
