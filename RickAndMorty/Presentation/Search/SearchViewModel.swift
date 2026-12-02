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
        case loaded([RickAndMortyCharacter])
        case empty
        case failed(String)
    }

    static let defaultDebounce: Duration = .milliseconds(300)

    private(set) var state: State = .idle

    @ObservationIgnored private let searchCharacters: SearchCharactersUseCase
    @ObservationIgnored private let debounce: Duration
    @ObservationIgnored private var currentSearch: Task<Void, Never>?

    init(searchCharacters: SearchCharactersUseCase, debounce: Duration = defaultDebounce) {
        self.searchCharacters = searchCharacters
        self.debounce = debounce
    }

    /// Starts a search for `query`, cancelling the one in flight (if any).
    /// A cancelled search never updates `state`, so stale results are never shown.
    /// The returned task lets callers (tests) await completion.
    @discardableResult
    func search(_ query: String) -> Task<Void, Never> {
        currentSearch?.cancel()
        let search = Task { [weak self] in
            guard let self else { return }
            await self.performSearch(query)
        }
        currentSearch = search
        return search
    }

    private func performSearch(_ query: String) async {
        guard !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            state = .idle
            return
        }
        state = .loading

        do {
            // Debounce: if the user keeps typing, this task is cancelled here
            // before any request is made.
            try await Task.sleep(for: debounce)
            let characters = try await searchCharacters.execute(query: query)
            guard !Task.isCancelled else { return }
            state = characters.isEmpty ? .empty : .loaded(characters)
        } catch {
            guard !Task.isCancelled else { return }
            state = .failed(Self.message(for: error))
        }
    }

    private static func message(for error: Error) -> String {
        if let urlError = error as? URLError, urlError.code == .notConnectedToInternet {
            return String(localized: "No hay conexión a internet.")
        }
        return String(localized: "No se ha podido completar la búsqueda. Inténtalo de nuevo.")
    }
}
