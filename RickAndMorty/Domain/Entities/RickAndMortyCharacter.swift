//
//  RickAndMortyCharacter.swift
//  RickAndMorty
//

import Foundation

/// Domain representation of a character, independent of the API's JSON shape.
/// `Codable` only so the search cache can persist it to disk.
struct RickAndMortyCharacter: Identifiable, Hashable, Codable, Sendable {
    let id: Int
    let name: String
    let status: CharacterStatus
    let species: String
    let type: String
    let gender: String
    let originName: String
    let locationName: String
    let imageURL: URL?
    let episodeCount: Int
}

enum CharacterStatus: String, Codable, Sendable {
    case alive
    case dead
    case unknown

    /// The API sends "Alive", "Dead" or "unknown"; anything else is treated as unknown.
    init(apiValue: String) {
        self = CharacterStatus(rawValue: apiValue.lowercased()) ?? .unknown
    }
}
