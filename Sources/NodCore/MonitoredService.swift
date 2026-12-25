import Foundation

public struct ServiceStatus: Equatable, Sendable {
    public enum Freshness: Equatable, Sendable {
        case upToDate
        case updateAvailable(String)
        /// The service answers, but its version can't be compared with the releases.
        case unknown
    }

    public let version: String?
    public let isReachable: Bool
    public let freshness: Freshness
    public let checkedAt: Date

    public init(version: String?, isReachable: Bool, freshness: Freshness, checkedAt: Date) {
        self.version = version
        self.isReachable = isReachable
        self.freshness = freshness
        self.checkedAt = checkedAt
    }
}

public struct Release: Decodable, Equatable, Sendable {
    public let tag: String
    public let publishedAt: Date?
    public let isDraft: Bool
    public let isPrerelease: Bool

    enum CodingKeys: String, CodingKey {
        case tag = "tag_name"
        case publishedAt = "published_at"
        case isDraft = "draft"
        case isPrerelease = "prerelease"
    }

    public init(tag: String, publishedAt: Date?, isDraft: Bool = false, isPrerelease: Bool = false) {
        self.tag = tag
        self.publishedAt = publishedAt
        self.isDraft = isDraft
        self.isPrerelease = isPrerelease
    }
}

public enum ReleaseComparison {
    /// Publication dates come first: a project that moves from `v2026.9.24` to `v1.0.8`
    /// still ships a newer release, although the number went down.
    public static func freshness(installed: String, releases: [Release]) -> ServiceStatus.Freshness {
        let stable = releases.filter { !$0.isDraft && !$0.isPrerelease }
        guard let latest = stable.max(by: { ($0.publishedAt ?? .distantPast) < ($1.publishedAt ?? .distantPast) })
        else { return .unknown }
        if normalized(installed) == normalized(latest.tag) { return .upToDate }

        if let current = releases.first(where: { normalized($0.tag) == normalized(installed) }),
            let currentDate = current.publishedAt, let latestDate = latest.publishedAt
        {
            return currentDate < latestDate ? .updateAvailable(latest.tag) : .upToDate
        }
        // The installed version was never published: compare numbers, if they follow the same scheme.
        guard let current = ReleaseVersion(installed), let newest = ReleaseVersion(latest.tag),
            current.isCalendarBased == newest.isCalendarBased
        else { return .unknown }
        return current < newest ? .updateAvailable(latest.tag) : .upToDate
    }

    private static func normalized(_ version: String) -> String {
        let trimmed = version.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return String(trimmed.trimmingPrefix("v"))
    }
}

public protocol HTTPFetching: Sendable {
    func data(from url: URL) async throws -> Data
}

public struct HTTPFetcher: HTTPFetching {
    /// A version number needs far less.
    private static let maximumSize = 1024 * 1024

    public init() {}

    public func data(from url: URL) async throws -> Data {
        // An ephemeral session leaves no cookies or cache behind.
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 15
        configuration.timeoutIntervalForResource = 30
        let session = URLSession(configuration: configuration)
        defer { session.finishTasksAndInvalidate() }
        var request = URLRequest(url: url)
        request.setValue("ClaudeNod", forHTTPHeaderField: "User-Agent")
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
        guard data.count <= Self.maximumSize else { throw URLError(.dataLengthExceedsMaximum) }
        return data
    }
}

public struct ServiceChecker: Sendable {
    private let fetcher: any HTTPFetching

    public init(fetcher: any HTTPFetching = HTTPFetcher()) {
        self.fetcher = fetcher
    }

    public func check(_ config: MonitoredServiceConfig) async -> ServiceStatus {
        guard let url = Self.serviceURL(config.url), let data = try? await fetcher.data(from: url) else {
            return ServiceStatus(version: nil, isReachable: false, freshness: .unknown, checkedAt: .now)
        }
        guard let version = Self.version(in: data, field: config.versionField),
            let releasesURL = Self.releasesURL(config.repository),
            let releaseData = try? await fetcher.data(from: releasesURL),
            let releases = try? Self.decoder.decode([Release].self, from: releaseData)
        else {
            return ServiceStatus(
                version: Self.version(in: data, field: config.versionField),
                isReachable: true, freshness: .unknown, checkedAt: .now)
        }
        return ServiceStatus(
            version: version, isReachable: true,
            freshness: ReleaseComparison.freshness(installed: version, releases: releases), checkedAt: .now)
    }

    private static var decoder: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }

    public static func serviceURL(_ text: String) -> URL? {
        guard let url = URL(string: text), let scheme = url.scheme?.lowercased(),
            ["http", "https"].contains(scheme), url.host() != nil
        else { return nil }
        return url
    }

    public static func releasesURL(_ repository: String) -> URL? {
        guard repository.wholeMatch(of: /[A-Za-z0-9-]+\/[A-Za-z0-9._-]+/) != nil else { return nil }
        return URL(string: "https://api.github.com/repos/\(repository)/releases?per_page=50")
    }

    static func version(in data: Data, field: String) -> String? {
        var value: Any? = try? JSONSerialization.jsonObject(with: data)
        for key in field.split(separator: ".") {
            value = (value as? [String: Any])?[String(key)]
        }
        return (value as? String).flatMap { $0.isEmpty ? nil : $0 }
    }
}
