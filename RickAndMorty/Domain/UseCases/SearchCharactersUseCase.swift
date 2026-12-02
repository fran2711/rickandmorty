//
//  SearchCharactersUseCase.swift
//  RickAndMorty
//

import Foundation

/// Searches characters by name. Blank queries never reach the repository.
struct SearchCharactersUseCase: Sendable {
    private let repository: CharacterRepository

    init(repository: CharacterRepository) {
        self.repository = repository
    }

    func execute(query: String) async throws -> [RickAndMortyCharacter] {
        let trimmedQuery = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedQuery.isEmpty else { return [] }
        return try await repository.searchCharacters(named: trimmedQuery)
    }
}
