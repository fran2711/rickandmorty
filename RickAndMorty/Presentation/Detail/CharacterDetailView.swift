//
//  CharacterDetailView.swift
//  RickAndMorty
//

import SwiftUI

struct CharacterDetailView: View {
    private static let imageSize: CGFloat = 220

    let character: RickAndMortyCharacter

    var body: some View {
        List {
            Section {
                CharacterImage(url: character.imageURL)
                    .frame(width: Self.imageSize, height: Self.imageSize)
                    .clipShape(.rect(cornerRadius: 16))
                    .frame(maxWidth: .infinity)
                    .listRowBackground(Color.clear)
            }

            Section("Información") {
                LabeledContent("Estado") { StatusBadge(status: character.status) }
                    .accessibilityIdentifier(AccessibilityID.status)
                LabeledContent("Especie", value: character.species)
                    .accessibilityIdentifier(AccessibilityID.species)
                if !character.type.isEmpty {
                    LabeledContent("Tipo", value: character.type)
                }
                LabeledContent("Género", value: character.gender)
                    .accessibilityIdentifier(AccessibilityID.gender)
            }

            Section("Ubicación") {
                LabeledContent("Origen", value: character.originName)
                    .accessibilityIdentifier(AccessibilityID.origin)
                LabeledContent("Última ubicación", value: character.locationName)
                    .accessibilityIdentifier(AccessibilityID.location)
            }

            Section {
                LabeledContent("Episodios", value: character.episodeCount, format: .number)
                    .accessibilityIdentifier(AccessibilityID.episodes)
            }
        }
        .navigationTitle(character.name)
        .navigationBarTitleDisplayMode(.inline)
    }

    /// Identifiers used by the UI tests (kept in sync with `RickAndMortyUITests`).
    enum AccessibilityID {
        static let status = "detail.status"
        static let species = "detail.species"
        static let gender = "detail.gender"
        static let origin = "detail.origin"
        static let location = "detail.location"
        static let episodes = "detail.episodes"
    }
}

#if DEBUG
#Preview {
    NavigationStack {
        CharacterDetailView(character: PreviewData.rick)
    }
}
#endif
