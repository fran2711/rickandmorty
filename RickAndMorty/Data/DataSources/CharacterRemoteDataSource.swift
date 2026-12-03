//
//  CharacterRemoteDataSource.swift
//  RickAndMorty
//

import Foundation

/// Talks to https://rickandmortyapi.com. Results come in pages of 20.
struct CharacterRemoteDataSource: Sendable {
    static let defaultBaseURL = URL(string: "https://rickandmortyapi.com/api")
    private static let notFoundStatus = 404

    private let client: HTTPClient
    private let baseURL: URL?

    init(client: HTTPClient, baseURL: URL? = Self.defaultBaseURL) {
        self.client = client
        self.baseURL = baseURL
    }

    func searchCharacters(named name: String, page: Int) async throws -> CharacterPageDTO {
        let url = try searchURL(for: name, page: page)
        let (data, response) = try await client.data(from: url)

        switch response.statusCode {
        case 200..<300:
            return try decodePage(from: data)
        case Self.notFoundStatus where APIErrorDTO.isNoMatchesAnswer(data):
            // The API answers 404 {"error": "There is nothing here"} when no character matches.
            // Any other 404 is a real failure and must not be cached as "no results".
            return .empty
        default:
            throw NetworkError.httpStatus(response.statusCode)
        }
    }

    private func searchURL(for name: String, page: Int) throws -> URL {
        guard
            let endpoint = baseURL?.appending(path: "character"),
            var components = URLComponents(url: endpoint, resolvingAgainstBaseURL: false)
        else {
            throw NetworkError.invalidURL
        }
        components.queryItems = [
            URLQueryItem(name: "name", value: name),
            URLQueryItem(name: "page", value: String(page))
        ]
        guard let url = components.url else { throw NetworkError.invalidURL }
        return url
    }

    private func decodePage(from data: Data) throws -> CharacterPageDTO {
        do {
            return try JSONDecoder().decode(CharacterPageDTO.self, from: data)
        } catch {
            throw NetworkError.decoding
        }
    }
}
