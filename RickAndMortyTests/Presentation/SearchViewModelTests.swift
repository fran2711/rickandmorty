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

    // MARK: Search

    @Test("starts idle")
    func startsIdle() {
        let viewModel = makeViewModel(repository: CharacterRepositoryMock(result: .success(.empty)))

        #expect(viewModel.state == .idle)
    }

    @Test("shows the characters returned by the search")
    func loadsResults() async {
        let viewModel = makeViewModel(repository: CharacterRepositoryMock(result: .success(Fixtures.page([Fixtures.rick]))))

        await viewModel.search("rick").value

        #expect(viewModel.state == .loaded(characters: [Fixtures.rick], nextPage: .none))
    }

    @Test("offers a next page when the API has more results")
    func exposesNextPage() async {
        let viewModel = makeViewModel(repository: CharacterRepositoryMock(result: .success(Fixtures.page([Fixtures.rick], next: 2))))

        await viewModel.search("rick").value

        #expect(viewModel.state == .loaded(characters: [Fixtures.rick], nextPage: .available))
    }

    @Test("shows the empty state when nothing matches")
    func emptyResults() async {
        let viewModel = makeViewModel(repository: CharacterRepositoryMock(result: .success(.empty)))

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
        #expect(message == SearchViewModel.ErrorMessage.generic)
    }

    /// The API rate-limits bursts with HTTP 429; the user should know to wait, not that the app broke.
    @Test("explains that the API is rate limiting when it answers 429")
    func rateLimitedSearch() async {
        let viewModel = makeViewModel(repository: CharacterRepositoryMock(result: .failure(NetworkError.httpStatus(429))))

        await viewModel.search("rick").value

        #expect(viewModel.state == .failed(SearchViewModel.ErrorMessage.rateLimited))
    }

    @Test("a rate-limited next page keeps the results and explains why it failed")
    func rateLimitedNextPage() async throws {
        let viewModel = makeViewModel(repository: CharacterRepositoryMock(results: [
            .success(Fixtures.page([Fixtures.rick], next: 2)),
            .failure(NetworkError.httpStatus(429))
        ]))
        await viewModel.search("rick").value

        await viewModel.loadNextPage()?.value

        #expect(viewModel.state == .loaded(characters: [Fixtures.rick], nextPage: .failed(SearchViewModel.ErrorMessage.rateLimited)))
    }

    @Test("returns to idle without searching when the query is cleared")
    func blankQueryResetsToIdle() async {
        let repository = CharacterRepositoryMock(result: .success(Fixtures.page([Fixtures.rick])))
        let viewModel = makeViewModel(repository: repository)
        await viewModel.search("rick").value

        await viewModel.search("   ").value

        #expect(viewModel.state == .idle)
        #expect(await repository.receivedQueries == ["rick"])
    }

    // MARK: Retry

    @Test("retrying after a failure repeats the last search")
    func retryRepeatsLastSearch() async {
        let repository = CharacterRepositoryMock(results: [
            .failure(StubError()),
            .success(Fixtures.page([Fixtures.rick]))
        ])
        let viewModel = makeViewModel(repository: repository)
        await viewModel.search("rick").value

        await viewModel.retry().value

        #expect(viewModel.state == .loaded(characters: [Fixtures.rick], nextPage: .none))
        #expect(await repository.receivedQueries == ["rick", "rick"])
    }

    // MARK: Pagination

    @Test("loading the next page appends its characters")
    func loadNextPageAppends() async {
        let repository = CharacterRepositoryMock(results: [
            .success(Fixtures.page([Fixtures.rick], next: 2)),
            .success(Fixtures.page([Fixtures.morty]))
        ])
        let viewModel = makeViewModel(repository: repository)
        await viewModel.search("smith").value

        await viewModel.loadNextPage()?.value

        #expect(viewModel.state == .loaded(characters: [Fixtures.rick, Fixtures.morty], nextPage: .none))
        #expect(await repository.requests == [
            SearchRequest(query: "smith", page: 1),
            SearchRequest(query: "smith", page: 2)
        ])
    }

    @Test("a failed next page keeps the results and can be retried")
    func loadNextPageFailureIsRecoverable() async {
        let repository = CharacterRepositoryMock(results: [
            .success(Fixtures.page([Fixtures.rick], next: 2)),
            .failure(StubError()),
            .success(Fixtures.page([Fixtures.morty]))
        ])
        let viewModel = makeViewModel(repository: repository)
        await viewModel.search("smith").value

        await viewModel.loadNextPage()?.value
        guard case .loaded(let characters, .failed) = viewModel.state else {
            Issue.record("Expected loaded state with failed next page, got \(viewModel.state)")
            return
        }
        #expect(characters == [Fixtures.rick])

        await viewModel.loadNextPage()?.value
        #expect(viewModel.state == .loaded(characters: [Fixtures.rick, Fixtures.morty], nextPage: .none))
    }

    @Test("does nothing when there is no next page")
    func loadNextPageWithoutMorePages() async {
        let repository = CharacterRepositoryMock(result: .success(Fixtures.page([Fixtures.rick])))
        let viewModel = makeViewModel(repository: repository)
        await viewModel.search("rick").value

        let task = viewModel.loadNextPage()

        #expect(task == nil)
        #expect(await repository.requests.count == 1)
    }

    // MARK: Cancellation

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
        await repository.resolve("morty", with: Fixtures.page([Fixtures.morty]))
        await secondSearch.value
        await repository.resolve("rick", with: Fixtures.page([Fixtures.rick]))
        await firstSearch.value

        // Assert: the stale response never reaches the UI.
        #expect(firstSearch.isCancelled)
        #expect(viewModel.state == .loaded(characters: [Fixtures.morty], nextPage: .none))
    }

    @Test("a new search discards a next page that was still loading", .timeLimit(.minutes(1)))
    func newSearchCancelsNextPage() async {
        let repository = SuspendingCharacterRepository()
        let viewModel = makeViewModel(repository: repository)
        let search = viewModel.search("rick")
        await repository.waitForPendingRequest(for: "rick")
        await repository.resolve("rick", with: Fixtures.page([Fixtures.rick], next: 2))
        await search.value

        let nextPage = viewModel.loadNextPage()
        await repository.waitForPendingRequest(for: "rick", page: 2)
        let newSearch = viewModel.search("morty")
        await repository.waitForPendingRequest(for: "morty")
        await repository.resolve("morty", with: Fixtures.page([Fixtures.morty]))
        await newSearch.value
        await repository.resolve("rick", page: 2, with: Fixtures.page([Fixtures.rick]))
        await nextPage?.value

        #expect(viewModel.state == .loaded(characters: [Fixtures.morty], nextPage: .none))
    }

    @Test("shows loading while a search is in flight", .timeLimit(.minutes(1)))
    func loadingWhileInFlight() async {
        let repository = SuspendingCharacterRepository()
        let viewModel = makeViewModel(repository: repository)

        let search = viewModel.search("rick")
        await repository.waitForPendingRequest(for: "rick")

        #expect(viewModel.state == .loading)
        await repository.resolve("rick", with: Fixtures.page([Fixtures.rick]))
        await search.value
    }
}
