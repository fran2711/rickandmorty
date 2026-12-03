//
//  DefaultCharacterRepository.swift
//  RickAndMorty
//

import Foundation

/// Cache-first repository: a valid cached page is returned without touching the network;
/// otherwise the page is fetched, mapped to domain entities and cached.
/// A page whose `next` link does not move forward is rejected before it reaches the cache,
/// so pagination can never loop over the same page.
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
        guard Self.isAdvancing(result.nextPage, from: page) else {
            throw NetworkError.invalidResponse
        }
        await cache.store(result, for: query, page: page)
        return result
    }

    private static func isAdvancing(_ nextPage: Int?, from page: Int) -> Bool {
        guard let nextPage else { return true }
        return nextPage > page
    }
}
