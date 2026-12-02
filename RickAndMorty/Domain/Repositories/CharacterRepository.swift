//
//  CharacterRepository.swift
//  RickAndMorty
//

import Foundation

/// Boundary between Domain and Data. Implementations decide where results come from
/// (network, cache…); the domain only cares about getting characters for a query.
protocol CharacterRepository: Sendable {
    func searchCharacters(named query: String) async throws -> [RickAndMortyCharacter]
}
