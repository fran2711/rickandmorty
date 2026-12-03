//
//  APIErrorDTO.swift
//  RickAndMorty
//

import Foundation

/// Error body of the API, e.g. `{"error": "There is nothing here"}`.
struct APIErrorDTO: Decodable, Sendable {
    /// Message the API sends, with status 404, when no character matches the search.
    static let noMatchesMessage = "There is nothing here"

    let error: String

    /// True only for the API's own "no matches" answer, not for any other 404 body
    /// (a moved route, a proxy's HTML page…).
    static func isNoMatchesAnswer(_ data: Data) -> Bool {
        (try? JSONDecoder().decode(APIErrorDTO.self, from: data))?.error == noMatchesMessage
    }
}
