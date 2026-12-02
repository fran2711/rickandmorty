//
//  SearchContentView.swift
//  RickAndMorty
//

import SwiftUI

/// Renders each `SearchViewModel.State`: idle prompt, loading, results, no results and error.
struct SearchContentView: View {
    let viewModel: SearchViewModel

    var body: some View {
        switch viewModel.state {
        case .idle:
            ContentUnavailableView(
                "Busca personajes",
                systemImage: "magnifyingglass",
                description: Text("Escribe un nombre, por ejemplo «Rick».")
            )
        case .loading:
            ProgressView()
        case .empty:
            // Picks up the current `searchable` text automatically.
            ContentUnavailableView.search
        case .failed(let message):
            ContentUnavailableView {
                Label("Algo ha fallado", systemImage: "exclamationmark.triangle")
            } description: {
                Text(message)
            } actions: {
                Button("Reintentar", action: retry)
                    .buttonStyle(.borderedProminent)
            }
        case .loaded(let characters, let nextPage):
            List {
                ForEach(characters) { character in
                    NavigationLink(value: character) {
                        CharacterRow(character: character)
                    }
                }
                NextPageFooter(state: nextPage, loadNextPage: loadNextPage)
            }
            .listStyle(.plain)
            .scrollDismissesKeyboard(.immediately)
        }
    }

    private func retry() {
        viewModel.retry()
    }

    private func loadNextPage() {
        viewModel.loadNextPage()
    }
}
