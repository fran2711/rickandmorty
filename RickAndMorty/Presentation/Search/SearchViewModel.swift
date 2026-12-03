//
//  SearchViewModel.swift
//  RickAndMorty
//

import Foundation
import Observation

@MainActor
@Observable
final class SearchViewModel {
    enum State: Equatable {
        case idle
        case loading
        case loaded(characters: [RickAndMortyCharacter], nextPage: NextPageState)
        case empty
        case failed(String)
    }

    enum NextPageState: Equatable {
        case none
        case available
        case loading
        case failed(String)
    }

    static let defaultDebounce: Duration = .milliseconds(300)

    private(set) var state: State = .idle
    /// True while a new search runs over results (or a no-results state) already on screen.
    /// The view keeps showing them, dimmed, instead of swapping the list for a spinner on
    /// every keystroke. The new response replaces them; a stale one never does (see `start`).
    private(set) var isRefreshing = false

    @ObservationIgnored private let searchCharacters: SearchCharactersUseCase
    @ObservationIgnored private let debounce: Duration
    /// Only one search or next-page request runs at a time; starting a new one cancels it.
    @ObservationIgnored private var currentTask: Task<Void, Never>?
    @ObservationIgnored private var currentQuery = ""
    @ObservationIgnored private var nextPageNumber: Int?

    init(searchCharacters: SearchCharactersUseCase, debounce: Duration = defaultDebounce) {
        self.searchCharacters = searchCharacters
        self.debounce = debounce
    }

    /// Starts a search for `query`, cancelling whatever was in flight.
    /// A cancelled task never updates `state`, so stale results are never shown.
    /// The returned task lets callers (tests) await completion.
    @discardableResult
    func search(_ query: String) -> Task<Void, Never> {
        currentQuery = query
        return start { await $0.performSearch(query) }
    }

    /// Repeats the last search, e.g. after a failure.
    @discardableResult
    func retry() -> Task<Void, Never> {
        search(currentQuery)
    }

    /// Loads and appends the next page of the current results, if there is one.
    /// Returns nil when there is nothing to load (no more pages or already loading).
    @discardableResult
    func loadNextPage() -> Task<Void, Never>? {
        guard
            case .loaded(let characters, let nextPage) = state,
            Self.canRequest(nextPage),
            let pageNumber = nextPageNumber
        else {
            return nil
        }
        state = .loaded(characters: characters, nextPage: .loading)
        let query = currentQuery
        return start { await $0.performLoadNextPage(query: query, page: pageNumber, appendingTo: characters) }
    }

    // MARK: Private

    private func start(_ operation: @escaping @MainActor (SearchViewModel) async -> Void) -> Task<Void, Never> {
        currentTask?.cancel()
        let task = Task { [weak self] in
            guard let self else { return }
            await operation(self)
        }
        currentTask = task
        return task
    }

    private func performSearch(_ query: String) async {
        guard !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            nextPageNumber = nil
            isRefreshing = false
            state = .idle
            return
        }
        showSearchInProgress()

        do {
            // Debounce: if the user keeps typing, this task is cancelled here
            // before any request is made.
            try await Task.sleep(for: debounce)
            let page = try await searchCharacters.execute(query: query)
            guard !Task.isCancelled else { return }
            apply(page, appendingTo: [])
        } catch {
            guard !Task.isCancelled else { return }
            isRefreshing = false
            state = .failed(Self.message(for: error))
        }
    }

    private func showSearchInProgress() {
        switch state {
        case .loaded(let characters, _):
            // Keep the list on screen. Its next page is hidden: loading it now would
            // cancel the search the user just started.
            state = .loaded(characters: characters, nextPage: .none)
            isRefreshing = true
        case .empty:
            isRefreshing = true
        case .idle, .loading, .failed:
            isRefreshing = false
            state = .loading
        }
    }

    private func performLoadNextPage(query: String, page: Int, appendingTo characters: [RickAndMortyCharacter]) async {
        do {
            let nextPage = try await searchCharacters.execute(query: query, page: page)
            guard !Task.isCancelled else { return }
            apply(nextPage, appendingTo: characters)
        } catch {
            guard !Task.isCancelled else { return }
            state = .loaded(characters: characters, nextPage: .failed(Self.message(for: error)))
        }
    }

    private func apply(_ page: CharacterPage, appendingTo existing: [RickAndMortyCharacter]) {
        isRefreshing = false
        nextPageNumber = page.nextPage
        // Skip characters already listed: `List` needs unique identifiers.
        let listedIDs = Set(existing.map(\.id))
        let characters = existing + page.characters.filter { !listedIDs.contains($0.id) }
        guard !characters.isEmpty else {
            state = .empty
            return
        }
        state = .loaded(characters: characters, nextPage: page.nextPage == nil ? .none : .available)
    }

    private static func canRequest(_ nextPage: NextPageState) -> Bool {
        switch nextPage {
        case .available, .failed: true
        case .none, .loading: false
        }
    }

    enum ErrorMessage {
        static let generic = String(localized: "No se ha podido completar la búsqueda. Inténtalo de nuevo.")
        static let offline = String(localized: "No hay conexión a internet.")
        static let rateLimited = String(localized: "Hay demasiadas peticiones seguidas. Espera unos segundos y vuelve a intentarlo.")
    }

    private static let tooManyRequestsStatus = 429

    private static func message(for error: Error) -> String {
        switch error {
        case let urlError as URLError where urlError.code == .notConnectedToInternet:
            ErrorMessage.offline
        case let networkError as NetworkError where networkError == .httpStatus(tooManyRequestsStatus):
            ErrorMessage.rateLimited
        default:
            ErrorMessage.generic
        }
    }
}
