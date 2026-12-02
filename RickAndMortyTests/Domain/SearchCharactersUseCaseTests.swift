//
//  SearchCharactersUseCaseTests.swift
//  RickAndMortyTests
//

import Testing
@testable import RickAndMorty

@Suite("SearchCharactersUseCase")
struct SearchCharactersUseCaseTests {

    @Test("returns the page provided by the repository")
    func returnsRepositoryResults() async throws {
        // Arrange
        let expected = Fixtures.page([Fixtures.rick, Fixtures.morty], next: 2)
        let repository = CharacterRepositoryMock(result: .success(expected))
        let useCase = SearchCharactersUseCase(repository: repository)

        // Act
        let page = try await useCase.execute(query: "smith")

        // Assert
        #expect(page == expected)
        #expect(await repository.requests == [SearchRequest(query: "smith", page: 1)])
    }

    @Test("forwards the requested page to the repository")
    func forwardsPage() async throws {
        let repository = CharacterRepositoryMock(result: .success(.empty))
        let useCase = SearchCharactersUseCase(repository: repository)

        _ = try await useCase.execute(query: "rick", page: 3)

        #expect(await repository.requests == [SearchRequest(query: "rick", page: 3)])
    }

    @Test("trims surrounding whitespace before querying the repository")
    func trimsQuery() async throws {
        let repository = CharacterRepositoryMock(result: .success(Fixtures.page([Fixtures.rick])))
        let useCase = SearchCharactersUseCase(repository: repository)

        _ = try await useCase.execute(query: "  rick \n")

        #expect(await repository.receivedQueries == ["rick"])
    }

    @Test("returns an empty page and skips the repository for blank queries", arguments: ["", "   ", "\n\t"])
    func blankQuerySkipsRepository(query: String) async throws {
        let repository = CharacterRepositoryMock(result: .success(Fixtures.page([Fixtures.rick])))
        let useCase = SearchCharactersUseCase(repository: repository)

        let page = try await useCase.execute(query: query)

        #expect(page == .empty)
        #expect(await repository.requests.isEmpty)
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
