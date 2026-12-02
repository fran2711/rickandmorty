//
//  DefaultCharacterRepository.swift
//  RickAndMorty
//

import Foundation

/// Cache-first repository: a valid cached page is returned without touching the network;
/// otherwise the page is fetched, mapped to domain entities and cached.
struct DefaultCharacterRepository: CharacterRepository {
    private let remoteDataSource: CharacterRemoteDataSource
    private let cache: CharacterSearchCache

    init(remoteDataSource: CharacterRemoteDataSource, cache: CharacterSearchCache) {
        self.remoteDataSource = remoteDataSource
        self.cache = cache
    }

    func searchCharacters(named query: String, page: Int) async throws -> CharacterPage {
        if let cached = await cache.page(for: query, page: page) {
            return cached
        }
        let result = try await remoteDataSource.searchCharacters(named: query, page: page).toDomain()
        await cache.store(result, for: query, page: page)
        return result
    }
}
