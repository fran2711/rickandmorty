//
//  SearchCharactersUseCase.swift
//  RickAndMorty
//

import Foundation

/// Searches characters by name, one page at a time. Blank queries never reach the repository.
struct SearchCharactersUseCase: Sendable {
    private let repository: CharacterRepository

    init(repository: CharacterRepository) {
        self.repository = repository
    }

    func execute(query: String, page: Int = CharacterPage.first) async throws -> CharacterPage {
        let trimmedQuery = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedQuery.isEmpty else { return .empty }
        return try await repository.searchCharacters(named: trimmedQuery, page: page)
    }
}
