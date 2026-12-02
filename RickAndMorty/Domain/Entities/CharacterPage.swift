//
//  CharacterPage.swift
//  RickAndMorty
//

import Foundation

/// One page of search results. `nextPage` is nil when there are no more results.
struct CharacterPage: Equatable, Codable, Sendable {
    static let first = 1
    static let empty = CharacterPage(characters: [], nextPage: nil)

    let characters: [RickAndMortyCharacter]
    let nextPage: Int?
}
