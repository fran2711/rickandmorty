//
//  CharacterImage.swift
//  RickAndMorty
//

import SwiftUI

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
