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
            SearchContentView(viewModel: viewModel)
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
}

#if DEBUG
#Preview {
    SearchView(viewModel: PreviewData.searchViewModel)
}
#endif
