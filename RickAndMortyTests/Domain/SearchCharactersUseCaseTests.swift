//
//  SearchCharactersUseCaseTests.swift
//  RickAndMortyTests
//

import Testing
@testable import RickAndMorty

@Suite("SearchCharactersUseCase")
struct SearchCharactersUseCaseTests {

    @Test("returns the characters provided by the repository")
    func returnsRepositoryResults() async throws {
        // Arrange
        let repository = CharacterRepositoryMock(result: .success([Fixtures.rick, Fixtures.morty]))
        let useCase = SearchCharactersUseCase(repository: repository)

        // Act
        let characters = try await useCase.execute(query: "smith")

        // Assert
        #expect(characters == [Fixtures.rick, Fixtures.morty])
        #expect(await repository.receivedQueries == ["smith"])
    }

    @Test("trims surrounding whitespace before querying the repository")
    func trimsQuery() async throws {
        let repository = CharacterRepositoryMock(result: .success([Fixtures.rick]))
        let useCase = SearchCharactersUseCase(repository: repository)

        _ = try await useCase.execute(query: "  rick \n")

        #expect(await repository.receivedQueries == ["rick"])
    }

    @Test("returns no results and skips the repository for blank queries", arguments: ["", "   ", "\n\t"])
    func blankQuerySkipsRepository(query: String) async throws {
        let repository = CharacterRepositoryMock(result: .success([Fixtures.rick]))
        let useCase = SearchCharactersUseCase(repository: repository)

        let characters = try await useCase.execute(query: query)

        #expect(characters.isEmpty)
        #expect(await repository.receivedQueries.isEmpty)
    }

    @Test("propagates repository errors")
    func propagatesErrors() async {
        let repository = CharacterRepositoryMock(result: .failure(StubError()))
        let useCase = SearchCharactersUseCase(repository: repository)

        await #expect(throws: StubError.self) {
            try await useCase.execute(query: "rick")
        }
    }
}
