//
//  UITestingHTTPClient.swift
//  RickAndMorty
//

#if DEBUG
import Foundation

/// Offline stand-in for the Rick and Morty API, used when the app is launched by UI tests.
/// It mimics the real endpoint (`?name=` filter, `page` pagination with `info.next`,
/// 404 when nothing matches) using a bundled fixture, so the whole app stack runs
/// without depending on the network.
/// Lives in Preview Content (development assets) and only compiles in Debug.
struct UITestingHTTPClient: HTTPClient {
    /// Must match the argument passed by `RickAndMortyUITests`.
    static let launchArgument = "-ui-testing"

    /// Small on purpose so the fixture exercises pagination (the real API uses 20).
    private static let pageSize = 2
    private static let fixtureName = "ui-testing-characters"
    private static let notFoundBody = Data(#"{"error":"There is nothing here"}"#.utf8)

    private let bundle: Bundle

    init(bundle: Bundle = .main) {
        self.bundle = bundle
    }

    func data(from url: URL) async throws -> (Data, HTTPURLResponse) {
        let query = Self.queryValue(named: "name", in: url) ?? ""
        let page = Self.queryValue(named: "page", in: url).flatMap(Int.init) ?? 1
        let matches = try loadCharacters().filter { character in
            (character["name"] as? String)?.localizedCaseInsensitiveContains(query) == true
        }

        let start = (page - 1) * Self.pageSize
        guard page >= 1, start < matches.count else {
            return (Self.notFoundBody, try Self.response(for: url, statusCode: 404))
        }
        let end = min(start + Self.pageSize, matches.count)
        let next: Any = end < matches.count ? Self.url(url, replacingPageWith: page + 1) : NSNull()
        let body = try JSONSerialization.data(withJSONObject: [
            "info": ["next": next],
            "results": Array(matches[start..<end])
        ])
        return (body, try Self.response(for: url, statusCode: 200))
    }

    private func loadCharacters() throws -> [[String: Any]] {
        guard let url = bundle.url(forResource: Self.fixtureName, withExtension: "json") else {
            throw URLError(.fileDoesNotExist)
        }
        let object = try JSONSerialization.jsonObject(with: Data(contentsOf: url))
        guard let results = (object as? [String: Any])?["results"] as? [[String: Any]] else {
            throw NetworkError.decoding
        }
        return results
    }

    private static func queryValue(named name: String, in url: URL) -> String? {
        URLComponents(url: url, resolvingAgainstBaseURL: false)?
            .queryItems?
            .first { $0.name == name }?
            .value
    }

    private static func url(_ url: URL, replacingPageWith page: Int) -> String {
        guard var components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            return url.absoluteString
        }
        components.queryItems = (components.queryItems ?? []).filter { $0.name != "page" }
            + [URLQueryItem(name: "page", value: String(page))]
        return components.string ?? url.absoluteString
    }

    private static func response(for url: URL, statusCode: Int) throws -> HTTPURLResponse {
        guard let response = HTTPURLResponse(url: url, statusCode: statusCode, httpVersion: nil, headerFields: nil) else {
            throw NetworkError.invalidResponse
        }
        return response
    }
}
#endif
