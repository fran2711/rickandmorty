//
//  DefaultCharacterRepository.swift
//  RickAndMorty
//

import Foundation

/// Cache-first repository: a valid cached result is returned without touching the network;
/// otherwise results are fetched, mapped to domain entities and cached.
struct DefaultCharacterRepository: CharacterRepository {
    private let remoteDataSource: CharacterRemoteDataSource
    private let cache: CharacterSearchCache

    init(remoteDataSource: CharacterRemoteDataSource, cache: CharacterSearchCache) {
        self.remoteDataSource = remoteDataSource
        self.cache = cache
    }

    func searchCharacters(named query: String) async throws -> [RickAndMortyCharacter] {
        if let cached = await cache.characters(for: query) {
            return cached
        }
        let characters = try await remoteDataSource.searchCharacters(named: query).map { $0.toDomain() }
        await cache.store(characters, for: query)
        return characters
    }
}
