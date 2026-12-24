import Foundation
import Testing

@testable import NodCore

private struct StubFetcher: HTTPFetching {
    var answers: [String: String]

    func data(from url: URL) async throws -> Data {
        guard let answer = answers[url.absoluteString] else { throw URLError(.cannotConnectToHost) }
        return Data(answer.utf8)
    }
}

@Suite struct ReleaseTests {
    private func release(_ tag: String, day: Int, isPrerelease: Bool = false) -> Release {
        Release(tag: tag, publishedAt: Date(timeIntervalSince1970: Double(day) * 86400), isPrerelease: isPrerelease)
    }

    @Test(arguments: [("2.1.9", "2.1.10"), ("v1.0", "1.0.1"), ("1.0.0-beta.1", "1.0.0"), ("2.1.357", "2.2")])
    func ordersVersionsByNumber(older: String, newer: String) throws {
        #expect(try #require(ReleaseVersion(older)) < #require(ReleaseVersion(newer)))
    }

    @Test func aNewNumberingSchemeStillCountsAsNewer() {
        let releases = [release("v2026.9.24", day: 10), release("v1.0.8", day: 20)]
        #expect(
            ReleaseComparison.freshness(installed: "2026.9.24", releases: releases) == .updateAvailable("v1.0.8"))
        #expect(ReleaseComparison.freshness(installed: "1.0.8", releases: releases) == .upToDate)
    }

    @Test func anUnpublishedVersionFromAnotherSchemeIsUnknown() {
        let releases = [release("v1.0.8", day: 20)]
        #expect(ReleaseComparison.freshness(installed: "2026.9.1", releases: releases) == .unknown)
        #expect(ReleaseComparison.freshness(installed: "1.0.7", releases: releases) == .updateAvailable("v1.0.8"))
    }

    @Test func ignoresPrereleases() {
        let releases = [release("v1.0.0", day: 1), release("v2.0.0-rc.1", day: 5, isPrerelease: true)]
        #expect(ReleaseComparison.freshness(installed: "v1.0.0", releases: releases) == .upToDate)
    }

    private var service: MonitoredServiceConfig {
        var config = MonitoredServiceConfig()
        config.url = "http://service.example/health"
        config.versionField = "build.version"
        config.repository = "example/service"
        return config
    }

    @Test func comparesTheServiceWithItsLatestRelease() async {
        let checker = ServiceChecker(
            fetcher: StubFetcher(answers: [
                "http://service.example/health": #"{"build": {"version": "1.0.7"}}"#,
                "https://api.github.com/repos/example/service/releases?per_page=50": """
                [{"tag_name": "v1.0.8", "published_at": "2026-01-02T00:00:00Z", "draft": false, "prerelease": false},
                 {"tag_name": "v1.0.7", "published_at": "2026-01-01T00:00:00Z", "draft": false, "prerelease": false}]
                """,
            ]))
        let status = await checker.check(service)
        #expect(status.isReachable)
        #expect(status.version == "1.0.7")
        #expect(status.freshness == .updateAvailable("v1.0.8"))
    }

    @Test func tellsAnUnreachableServiceFromAnUnreachableGitHub() async {
        let down = await ServiceChecker(fetcher: StubFetcher(answers: [:])).check(service)
        #expect(!down.isReachable)

        let answers = ["http://service.example/health": #"{"build": {"version": "1.0.7"}}"#]
        let noReleases = await ServiceChecker(fetcher: StubFetcher(answers: answers)).check(service)
        #expect(noReleases.isReachable)
        #expect(noReleases.freshness == .unknown)
    }

    @Test(arguments: ["owner", "owner/name/extra", "owner/na me", "../x"])
    func rejectsMalformedRepositories(name: String) {
        #expect(ServiceChecker.releasesURL(name) == nil)
    }

    @Test(arguments: ["file:///etc/passwd", "service.example", "ftp://service.example"])
    func onlyContactsWebAddresses(address: String) {
        #expect(ServiceChecker.serviceURL(address) == nil)
    }
}
