//
//  UITestingHTTPClientTests.swift
//  RickAndMortyTests
//

import Foundation
import Testing
@testable import RickAndMorty

/// Guards the offline fixture the UI tests rely on, through the real data source and repository.
@Suite("UITestingHTTPClient")
struct UITestingHTTPClientTests {
    private let repository = DefaultCharacterRepository(
        remoteDataSource: CharacterRemoteDataSource(client: UITestingHTTPClient()),
        cache: CharacterSearchCache()
    )

    @Test("returns only the fixture characters whose name matches, ignoring case")
    func filtersByName() async throws {
        let characters = try await repository.searchCharacters(named: "smith")

        #expect(characters.map(\.name) == ["Morty Smith", "Summer Smith"])
    }

    @Test("answers like the real API's 404 when nothing matches")
    func noMatchesIsEmpty() async throws {
        let characters = try await repository.searchCharacters(named: "zzzz")

        #expect(characters.isEmpty)
    }
}
