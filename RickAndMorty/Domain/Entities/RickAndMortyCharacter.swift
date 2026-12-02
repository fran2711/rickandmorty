//
//  RickAndMortyCharacter.swift
//  RickAndMorty
//

import Foundation

/// Domain representation of a character, independent of the API's JSON shape.
struct RickAndMortyCharacter: Identifiable, Hashable, Sendable {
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

enum CharacterStatus: String, Sendable {
    case alive
    case dead
    case unknown

    /// The API sends "Alive", "Dead" or "unknown"; anything else is treated as unknown.
    init(apiValue: String) {
        self = CharacterStatus(rawValue: apiValue.lowercased()) ?? .unknown
    }
}
