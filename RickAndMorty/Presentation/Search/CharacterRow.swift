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

#if DEBUG
#Preview {
    List {
        CharacterRow(character: PreviewData.rick)
    }
}
#endif
