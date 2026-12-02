//
//  SearchView.swift
//  RickAndMorty
//

import SwiftUI

struct SearchView: View {
    let viewModel: SearchViewModel
    @State private var query = ""

    var body: some View {
        NavigationStack {
            content
                .navigationTitle("Personajes")
                .searchable(text: $query, prompt: "Busca un personaje")
                .autocorrectionDisabled()
                .onChange(of: query) { _, newQuery in
                    viewModel.search(newQuery)
                }
                .navigationDestination(for: RickAndMortyCharacter.self) { character in
                    CharacterDetailView(character: character)
                }
        }
    }

    @ViewBuilder
    private var content: some View {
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
            ContentUnavailableView.search(text: query)
        case .failed(let message):
            ContentUnavailableView("Algo ha fallado", systemImage: "exclamationmark.triangle", description: Text(message))
        case .loaded(let characters):
            List(characters) { character in
                NavigationLink(value: character) {
                    CharacterRow(character: character)
                }
            }
            .listStyle(.plain)
        }
    }
}

#Preview {
    SearchView(viewModel: PreviewData.searchViewModel)
}
