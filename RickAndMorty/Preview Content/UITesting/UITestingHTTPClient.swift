//
//  UITestingHTTPClient.swift
//  RickAndMorty
//

#if DEBUG
import Foundation

/// Offline stand-in for the Rick and Morty API, used when the app is launched by UI tests.
/// It mimics the real endpoint (`?name=` filter, 404 when nothing matches) using a bundled
/// fixture, so the whole app stack runs without depending on the network.
/// Lives in Preview Content (development assets) and only compiles in Debug.
struct UITestingHTTPClient: HTTPClient {
    /// Must match the argument passed by `RickAndMortyUITests`.
    static let launchArgument = "-ui-testing"

    private static let fixtureName = "ui-testing-characters"
    private static let notFoundBody = Data(#"{"error":"There is nothing here"}"#.utf8)

    private let bundle: Bundle

    init(bundle: Bundle = .main) {
        self.bundle = bundle
    }

    func data(from url: URL) async throws -> (Data, HTTPURLResponse) {
        let query = Self.nameFilter(in: url)
        let matches = try loadCharacters().filter { character in
            (character["name"] as? String)?.localizedCaseInsensitiveContains(query) == true
        }

        guard !matches.isEmpty else {
            return (Self.notFoundBody, try Self.response(for: url, statusCode: 404))
        }
        let body = try JSONSerialization.data(withJSONObject: ["results": matches])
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

    private static func nameFilter(in url: URL) -> String {
        URLComponents(url: url, resolvingAgainstBaseURL: false)?
            .queryItems?
            .first { $0.name == "name" }?
            .value ?? ""
    }

    private static func response(for url: URL, statusCode: Int) throws -> HTTPURLResponse {
        guard let response = HTTPURLResponse(url: url, statusCode: statusCode, httpVersion: nil, headerFields: nil) else {
            throw NetworkError.invalidResponse
        }
        return response
    }
}
#endif
