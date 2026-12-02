//
//  CachedImageLoader.swift
//  RickAndMorty
//

import Foundation
import os
import UIKit

/// Loads remote images once and keeps the decoded result in memory.
///
/// - Memory: decoded images in an `NSCache`, so a row that is recreated (scrolling, a new
///   search, coming back from the detail) shows its image synchronously, with no placeholder flash.
/// - In flight: concurrent requests for the same URL share one download.
/// - Throttling: at most `maxConcurrentDownloads` at a time; the API answers HTTP 429 to bursts
///   (a page brings 20 avatars from the same host as the search endpoint).
/// - Disk: handled by the `URLCache` of the injected client's session (`URLSession.images`).
/// - Decoding happens off the main thread (`byPreparingForDisplay`), so scrolling never pays for it.
actor CachedImageLoader {
    static let defaultMaxConcurrentDownloads = 4

    private static let logger = Logger(subsystem: "com.franlucena.RickAndMorty", category: "Images")

    private let client: HTTPClient
    private let memoryCache: DecodedImageCache
    private let maxConcurrentDownloads: Int
    private var inFlight: [URL: Task<UIImage, Error>] = [:]
    private var activeDownloads = 0
    private var downloadSlotWaiters: [CheckedContinuation<Void, Never>] = []

    init(
        client: HTTPClient,
        memoryCountLimit: Int = DecodedImageCache.defaultCountLimit,
        maxConcurrentDownloads: Int = defaultMaxConcurrentDownloads
    ) {
        self.client = client
        self.memoryCache = DecodedImageCache(countLimit: memoryCountLimit)
        self.maxConcurrentDownloads = max(1, maxConcurrentDownloads)
    }

    /// Synchronous memory lookup, so views can render a cached image on their first frame.
    nonisolated func cachedImage(for url: URL) -> UIImage? {
        memoryCache.image(for: url)
    }

    func image(for url: URL) async throws -> UIImage {
        if let cached = memoryCache.image(for: url) {
            return cached
        }
        if let pending = inFlight[url] {
            return try await pending.value
        }

        // Unstructured on purpose: if the view that asked goes away (fast scrolling),
        // the download still finishes and lands in the cache for the next time.
        let client = client
        let download = Task {
            await self.acquireDownloadSlot()
            defer { self.releaseDownloadSlot() }
            return try await Self.download(url, using: client)
        }
        inFlight[url] = download
        defer { inFlight[url] = nil }

        do {
            let image = try await download.value
            memoryCache.insert(image, for: url)
            return image
        } catch {
            Self.logger.error("Image download failed for \(url.absoluteString, privacy: .public): \(String(describing: error), privacy: .public)")
            throw error
        }
    }

    // MARK: Throttling

    private func acquireDownloadSlot() async {
        guard activeDownloads >= maxConcurrentDownloads else {
            activeDownloads += 1
            return
        }
        // The slot is handed over by `releaseDownloadSlot`, so `activeDownloads` stays the same.
        await withCheckedContinuation { downloadSlotWaiters.append($0) }
    }

    private func releaseDownloadSlot() {
        guard downloadSlotWaiters.isEmpty else {
            downloadSlotWaiters.removeFirst().resume()
            return
        }
        activeDownloads -= 1
    }

    /// `@concurrent` keeps network and JPEG decoding off this actor (and off the main actor)
    /// even if `NonisolatedNonsendingByDefault` is enabled for the project later on.
    @concurrent
    private static func download(_ url: URL, using client: HTTPClient) async throws -> UIImage {
        let (data, response) = try await client.data(from: url)
        guard (200..<300).contains(response.statusCode) else {
            throw NetworkError.httpStatus(response.statusCode)
        }
        guard let image = UIImage(data: data) else {
            throw NetworkError.decoding
        }
        return await image.byPreparingForDisplay() ?? image
    }
}

/// Thin wrapper over `NSCache`, which evicts under memory pressure.
///
/// `@unchecked Sendable` safety invariant: the only stored state is a `private let NSCache`,
/// which Apple documents as thread-safe (it can be accessed from several threads without locking).
/// The class must not gain any other mutable state; if it does, protect it with `Mutex` or drop
/// `@unchecked`. Kept synchronous (not an actor) so views can read cached images on their first frame.
final class DecodedImageCache: @unchecked Sendable {
    static let defaultCountLimit = 300

    private let cache = NSCache<NSURL, UIImage>()

    init(countLimit: Int = defaultCountLimit) {
        cache.countLimit = countLimit
    }

    func image(for url: URL) -> UIImage? {
        cache.object(forKey: url as NSURL)
    }

    func insert(_ image: UIImage, for url: URL) {
        cache.setObject(image, forKey: url as NSURL)
    }
}
