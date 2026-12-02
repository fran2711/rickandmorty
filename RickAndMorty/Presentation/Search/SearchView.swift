//
//  SearchView.swift
//  RickAndMorty
//

import SwiftUI

struct SearchView: View {
    private static let refreshingOpacity = 0.4
    private static let refreshAnimationDuration = 0.2

    let viewModel: SearchViewModel
    @State private var query = ""

    var body: some View {
        NavigationStack {
            // While refreshing, the previous content stays (no flicker) but dimmed and inert,
            // so it is clear it does not belong to the new query yet.
            SearchContentView(viewModel: viewModel)
                .opacity(viewModel.isRefreshing ? Self.refreshingOpacity : 1)
                .disabled(viewModel.isRefreshing)
                .overlay {
                    if viewModel.isRefreshing {
                        ProgressView()
                    }
                }
                .animation(.easeInOut(duration: Self.refreshAnimationDuration), value: viewModel.isRefreshing)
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
