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
            ContentUnavailableView {
                Label("Algo ha fallado", systemImage: "exclamationmark.triangle")
            } description: {
                Text(message)
            } actions: {
                Button("Reintentar") { viewModel.retry() }
                    .buttonStyle(.borderedProminent)
            }
        case .loaded(let characters, let nextPage):
            List {
                ForEach(characters) { character in
                    NavigationLink(value: character) {
                        CharacterRow(character: character)
                    }
                }
                NextPageFooter(state: nextPage) { viewModel.loadNextPage() }
            }
            .listStyle(.plain)
            .scrollDismissesKeyboard(.immediately)
        }
    }
}

/// Last row of the list: loads the next page as soon as it becomes visible.
private struct NextPageFooter: View {
    let state: SearchViewModel.NextPageState
    let loadNextPage: () -> Void

    var body: some View {
        Group {
            switch state {
            case .none:
                EmptyView()
            case .available:
                ProgressView().onAppear(perform: loadNextPage)
            case .loading:
                ProgressView()
            case .failed(let message):
                VStack(spacing: 8) {
                    Text(message)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Button("Reintentar", action: loadNextPage)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .listRowSeparator(.hidden)
    }
}

#Preview {
    SearchView(viewModel: PreviewData.searchViewModel)
}
