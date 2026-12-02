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
/// Images already in memory render on the first frame; otherwise they are loaded once
/// through the injected `ImageLoading` and cached (AsyncImage has no cache of its own).
struct CharacterImage: View {
    private struct LoadedImage {
        let url: URL
        let image: UIImage
    }

    let url: URL?

    @Environment(\.imageLoader) private var imageLoader
    @State private var loaded: LoadedImage?

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                Rectangle().fill(.quaternary)
            }
        }
        .accessibilityHidden(true)
        .task(id: url) { await load() }
    }

    private var image: UIImage? {
        guard let url else { return nil }
        if let loaded, loaded.url == url {
            return loaded.image
        }
        return imageLoader.cachedImage(for: url)
    }

    private func load() async {
        guard let url, image == nil else { return }
        // Failures are logged by the loader; the placeholder stays and the next appearance retries.
        guard let image = try? await imageLoader.image(for: url) else { return }
        loaded = LoadedImage(url: url, image: image)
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
