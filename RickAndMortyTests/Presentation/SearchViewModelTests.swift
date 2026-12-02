//
//  SearchViewModelTests.swift
//  RickAndMortyTests
//

import Foundation
import Testing
@testable import RickAndMorty

@MainActor
@Suite("SearchViewModel")
struct SearchViewModelTests {

    private func makeViewModel(repository: CharacterRepository) -> SearchViewModel {
        SearchViewModel(
            searchCharacters: SearchCharactersUseCase(repository: repository),
            debounce: .zero
        )
    }

    @Test("starts idle")
    func startsIdle() {
        let viewModel = makeViewModel(repository: CharacterRepositoryMock(result: .success([])))

        #expect(viewModel.state == .idle)
    }

    @Test("shows the characters returned by the search")
    func loadsResults() async {
        let viewModel = makeViewModel(repository: CharacterRepositoryMock(result: .success([Fixtures.rick])))

        await viewModel.search("rick").value

        #expect(viewModel.state == .loaded([Fixtures.rick]))
    }

    @Test("shows the empty state when nothing matches")
    func emptyResults() async {
        let viewModel = makeViewModel(repository: CharacterRepositoryMock(result: .success([])))

        await viewModel.search("zzzz").value

        #expect(viewModel.state == .empty)
    }

    @Test("shows an error message when the search fails")
    func failure() async {
        let viewModel = makeViewModel(repository: CharacterRepositoryMock(result: .failure(StubError())))

        await viewModel.search("rick").value

        guard case .failed(let message) = viewModel.state else {
            Issue.record("Expected failed state, got \(viewModel.state)")
            return
        }
        #expect(!message.isEmpty)
    }

    @Test("returns to idle without searching when the query is cleared")
    func blankQueryResetsToIdle() async {
        let repository = CharacterRepositoryMock(result: .success([Fixtures.rick]))
        let viewModel = makeViewModel(repository: repository)
        await viewModel.search("rick").value

        await viewModel.search("   ").value

        #expect(viewModel.state == .idle)
        #expect(await repository.receivedQueries == ["rick"])
    }

    @Test("ignores the results of a search superseded by a newer one", .timeLimit(.minutes(1)))
    func newerSearchWins() async {
        // Arrange: first search is in flight and does not react to cancellation.
        let repository = SuspendingCharacterRepository()
        let viewModel = makeViewModel(repository: repository)
        let firstSearch = viewModel.search("rick")
        await repository.waitForPendingRequest(for: "rick")

        // Act: a second search starts and finishes before the first one responds.
        let secondSearch = viewModel.search("morty")
        await repository.waitForPendingRequest(for: "morty")
        await repository.resolve("morty", with: [Fixtures.morty])
        await secondSearch.value
        await repository.resolve("rick", with: [Fixtures.rick])
        await firstSearch.value

        // Assert: the stale response never reaches the UI.
        #expect(firstSearch.isCancelled)
        #expect(viewModel.state == .loaded([Fixtures.morty]))
    }

    @Test("shows loading while a search is in flight", .timeLimit(.minutes(1)))
    func loadingWhileInFlight() async {
        let repository = SuspendingCharacterRepository()
        let viewModel = makeViewModel(repository: repository)

        let search = viewModel.search("rick")
        await repository.waitForPendingRequest(for: "rick")

        #expect(viewModel.state == .loading)
        await repository.resolve("rick", with: [Fixtures.rick])
        await search.value
    }
}
