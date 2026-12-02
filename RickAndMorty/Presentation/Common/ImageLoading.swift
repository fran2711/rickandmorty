//
//  ImageLoading.swift
//  RickAndMorty
//

import SwiftUI
import UIKit

/// What the views need to show remote images. The concrete loader (with its caches) lives in
/// Data and is injected by the composition root through the environment.
protocol ImageLoading: Sendable {
    /// Synchronous memory lookup, used to render already-loaded images on the first frame.
    func cachedImage(for url: URL) -> UIImage?
    func image(for url: URL) async throws -> UIImage
}

/// Default when nothing is injected (e.g. previews): views keep showing their placeholder.
struct PlaceholderImageLoader: ImageLoading {
    func cachedImage(for url: URL) -> UIImage? { nil }

    func image(for url: URL) async throws -> UIImage {
        throw URLError(.resourceUnavailable)
    }
}

extension EnvironmentValues {
    @Entry var imageLoader: any ImageLoading = PlaceholderImageLoader()
}
