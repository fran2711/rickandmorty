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

    /// Each failure maps to a message the user can act on. The API rate-limits bursts with
    /// HTTP 429: the user should know to wait, not that the app broke.
    @Test("shows a message that matches why the search failed", arguments: [
        (StubError() as any Error, SearchViewModel.ErrorMessage.generic),
        (NetworkError.httpStatus(500), SearchViewModel.ErrorMessage.generic),
        (NetworkError.httpStatus(429), SearchViewModel.ErrorMessage.rateLimited),
        (URLError(.notConnectedToInternet), SearchViewModel.ErrorMessage.offline)
    ])
    func failureMessage(error: any Error, expectedMessage: String) async {
        let viewModel = makeViewModel(repository: CharacterRepositoryMock(result: .failure(error)))

        await viewModel.search("rick").value

        #expect(viewModel.state == .failed(expectedMessage))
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

    /// SwiftUI's `List` needs unique identifiers; a page that repeats characters must not duplicate rows.
    @Test("appending a page skips characters that are already in the list")
    func loadNextPageSkipsDuplicates() async {
        let viewModel = makeViewModel(repository: CharacterRepositoryMock(results: [
            .success(Fixtures.page([Fixtures.rick], next: 2)),
            .success(Fixtures.page([Fixtures.rick, Fixtures.morty]))
        ]))
        await viewModel.search("smith").value

        await viewModel.loadNextPage()?.value

        #expect(viewModel.state == .loaded(characters: [Fixtures.rick, Fixtures.morty], nextPage: .none))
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
        #expect(viewModel.state == .loaded(characters: [Fixtures.rick], nextPage: .failed(SearchViewModel.ErrorMessage.generic)))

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
        #expect(!viewModel.isRefreshing)
        await repository.resolve("rick", with: Fixtures.page([Fixtures.rick]))
        await search.value
    }

    // MARK: Refreshing (typing over existing results)

    /// Swapping the list for a spinner on every keystroke made it flicker. The previous results
    /// stay on screen, flagged as refreshing, until the new search answers.
    @Test("keeps the previous results on screen while a new search is in flight", .timeLimit(.minutes(1)))
    func keepsResultsWhileRefreshing() async {
        let repository = SuspendingCharacterRepository()
        let viewModel = makeViewModel(repository: repository)
        let firstSearch = viewModel.search("rick")
        await repository.waitForPendingRequest(for: "rick")
        await repository.resolve("rick", with: Fixtures.page([Fixtures.rick], next: 2))
        await firstSearch.value

        let refresh = viewModel.search("morty")
        await repository.waitForPendingRequest(for: "morty")

        #expect(viewModel.state == .loaded(characters: [Fixtures.rick], nextPage: .none))
        #expect(viewModel.isRefreshing)

        await repository.resolve("morty", with: Fixtures.page([Fixtures.morty]))
        await refresh.value
        #expect(viewModel.state == .loaded(characters: [Fixtures.morty], nextPage: .none))
        #expect(!viewModel.isRefreshing)
    }

    /// Loading a page of the old results would cancel the search the user just started.
    @Test("does not load a next page of the previous results while refreshing", .timeLimit(.minutes(1)))
    func noNextPageWhileRefreshing() async {
        let repository = SuspendingCharacterRepository()
        let viewModel = makeViewModel(repository: repository)
        let firstSearch = viewModel.search("rick")
        await repository.waitForPendingRequest(for: "rick")
        await repository.resolve("rick", with: Fixtures.page([Fixtures.rick], next: 2))
        await firstSearch.value
        let refresh = viewModel.search("morty")
        await repository.waitForPendingRequest(for: "morty")

        #expect(viewModel.loadNextPage() == nil)

        await repository.resolve("morty", with: Fixtures.page([Fixtures.morty]))
        await refresh.value
        #expect(viewModel.state == .loaded(characters: [Fixtures.morty], nextPage: .none))
    }

    @Test("keeps the no-results state while searching again", .timeLimit(.minutes(1)))
    func keepsEmptyWhileRefreshing() async {
        let repository = SuspendingCharacterRepository()
        let viewModel = makeViewModel(repository: repository)
        let firstSearch = viewModel.search("zzz")
        await repository.waitForPendingRequest(for: "zzz")
        await repository.resolve("zzz", with: .empty)
        await firstSearch.value

        let refresh = viewModel.search("zzzz")
        await repository.waitForPendingRequest(for: "zzzz")

        #expect(viewModel.state == .empty)
        #expect(viewModel.isRefreshing)
        await repository.resolve("zzzz", with: .empty)
        await refresh.value
        #expect(!viewModel.isRefreshing)
    }

    @Test("a failed refresh replaces the previous results with the error")
    func failedRefreshShowsError() async {
        let viewModel = makeViewModel(repository: CharacterRepositoryMock(results: [
            .success(Fixtures.page([Fixtures.rick])),
            .failure(StubError())
        ]))
        await viewModel.search("rick").value

        await viewModel.search("morty").value

        #expect(viewModel.state == .failed(SearchViewModel.ErrorMessage.generic))
        #expect(!viewModel.isRefreshing)
    }

    @Test("clearing the query while refreshing goes back to idle")
    func clearingWhileRefreshing() async {
        let viewModel = makeViewModel(repository: CharacterRepositoryMock(result: .success(Fixtures.page([Fixtures.rick]))))
        await viewModel.search("rick").value

        await viewModel.search("").value

        #expect(viewModel.state == .idle)
        #expect(!viewModel.isRefreshing)
    }
}
