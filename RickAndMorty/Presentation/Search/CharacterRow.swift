//
//  CharacterRow.swift
//  RickAndMorty
//

import SwiftUI

struct CharacterRow: View {
    private static let imageSize: CGFloat = 56

    let character: RickAndMortyCharacter

    var body: some View {
        HStack(spacing: 12) {
            CharacterImage(url: character.imageURL)
                .frame(width: Self.imageSize, height: Self.imageSize)
                .clipShape(.circle)

            VStack(alignment: .leading, spacing: 4) {
                Text(character.name)
                    .font(.headline)
                Text(character.species)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            StatusBadge(status: character.status)
        }
        .padding(.vertical, 4)
    }
}

/// Remote image with a neutral placeholder, shared by the list and the detail screen.
struct CharacterImage: View {
    let url: URL?

    var body: some View {
        AsyncImage(url: url) { image in
            image.resizable().scaledToFill()
        } placeholder: {
            Rectangle().fill(.quaternary)
        }
    }
}

struct StatusBadge: View {
    let status: CharacterStatus

    var body: some View {
        Label(status.title, systemImage: "circle.fill")
            .font(.caption)
            .labelStyle(.titleAndIcon)
            .foregroundStyle(status.color)
    }
}

extension CharacterStatus {
    var title: LocalizedStringKey {
        switch self {
        case .alive: "Vivo"
        case .dead: "Muerto"
        case .unknown: "Desconocido"
        }
    }

    var color: Color {
        switch self {
        case .alive: .green
        case .dead: .red
        case .unknown: .gray
        }
    }
}

#Preview {
    List {
        CharacterRow(character: PreviewData.rick)
    }
}
