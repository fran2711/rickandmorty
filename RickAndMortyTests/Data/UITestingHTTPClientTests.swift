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
        let page = try await repository.searchCharacters(named: "smith", page: 1)

        #expect(page.characters.map(\.name) == ["Morty Smith", "Summer Smith"])
        #expect(page.nextPage == nil)
    }

    @Test("splits matches into pages like the real API")
    func paginates() async throws {
        let firstPage = try await repository.searchCharacters(named: "i", page: 1)
        let secondPage = try await repository.searchCharacters(named: "i", page: 2)

        #expect(firstPage.characters.map(\.name) == ["Rick Sanchez", "Morty Smith"])
        #expect(firstPage.nextPage == 2)
        #expect(secondPage.characters.map(\.name) == ["Summer Smith", "Adjudicator Rick"])
        #expect(secondPage.nextPage == nil)
    }

    @Test("answers like the real API's 404 when nothing matches")
    func noMatchesIsEmpty() async throws {
        let page = try await repository.searchCharacters(named: "zzzz", page: 1)

        #expect(page == .empty)
    }
}
