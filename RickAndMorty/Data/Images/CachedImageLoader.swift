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
/// - Abandoned work: a download still queued for a slot is dropped when every row waiting for
///   it is cancelled (fast scrolling, a new search), so it never delays the visible rows.
///   A download that already started finishes and lands in the cache for the next time.
/// - Disk: handled by the `URLCache` of the injected client's session (`URLSession.images`).
/// - Decoding happens off the main thread (`byPreparingForDisplay`), so scrolling never pays for it.
actor CachedImageLoader {
    static let defaultMaxConcurrentDownloads = 4

    private static let logger = Logger(subsystem: "com.franlucena.RickAndMorty", category: "Images")

    private struct PendingDownload {
        let id: Int
        let task: Task<UIImage, Error>
        let consumers: Int

        func with(consumers: Int) -> PendingDownload {
            PendingDownload(id: id, task: task, consumers: consumers)
        }
    }

    private struct SlotWaiter {
        let downloadID: Int
        /// Resumed with `true` when the slot is handed over, `false` when the download is dropped.
        let continuation: CheckedContinuation<Bool, Never>
    }

    private let client: HTTPClient
    private let memoryCache: DecodedImageCache
    private let maxConcurrentDownloads: Int
    private var inFlight: [URL: PendingDownload] = [:]
    private var nextDownloadID = 0
    private var activeDownloads = 0
    private var slotWaiters: [SlotWaiter] = []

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
        let download = joinDownload(for: url)
        return try await withTaskCancellationHandler {
            try await download.task.value
        } onCancel: {
            Task { await self.consumerCancelled(url: url, downloadID: download.id) }
        }
    }

    /// Downloads waiting for a slot. Internal so tests can observe the queue.
    var queuedDownloadCount: Int { slotWaiters.count }

    /// Callers waiting on the download of `url`. Internal so tests can observe it.
    func consumerCount(for url: URL) -> Int {
        inFlight[url]?.consumers ?? 0
    }

    // MARK: In flight

    private func joinDownload(for url: URL) -> PendingDownload {
        if let pending = inFlight[url] {
            let joined = pending.with(consumers: pending.consumers + 1)
            inFlight[url] = joined
            return joined
        }
        let id = nextDownloadID
        nextDownloadID += 1
        let download = PendingDownload(id: id, task: startDownload(url, id: id), consumers: 1)
        inFlight[url] = download
        return download
    }

    /// Unstructured on purpose: once started, the download outlives the row that asked for it,
    /// so the image still reaches the cache. Only a download that is still queued can be dropped.
    private func startDownload(_ url: URL, id: Int) -> Task<UIImage, Error> {
        let client = client
        return Task {
            defer { self.removeInFlight(url, downloadID: id) }
            guard await self.acquireDownloadSlot(for: id) else {
                throw CancellationError()
            }
            defer { self.releaseDownloadSlot() }
            do {
                let image = try await Self.download(url, using: client)
                self.memoryCache.insert(image, for: url)
                return image
            } catch {
                Self.logger.error("Image download failed for \(url.absoluteString, privacy: .public): \(String(describing: error), privacy: .public)")
                throw error
            }
        }
    }

    private func consumerCancelled(url: URL, downloadID: Int) {
        guard let pending = inFlight[url], pending.id == downloadID else { return }
        let remaining = pending.consumers - 1
        guard remaining == 0, let index = slotWaiters.firstIndex(where: { $0.downloadID == downloadID }) else {
            inFlight[url] = pending.with(consumers: remaining)
            return
        }
        // Nobody wants it any more and it has not started: leave the queue without using a slot.
        inFlight[url] = nil
        slotWaiters.remove(at: index).continuation.resume(returning: false)
    }

    private func removeInFlight(_ url: URL, downloadID: Int) {
        guard inFlight[url]?.id == downloadID else { return }
        inFlight[url] = nil
    }

    // MARK: Throttling

    /// Returns false if the download was dropped while waiting for a slot.
    private func acquireDownloadSlot(for downloadID: Int) async -> Bool {
        guard activeDownloads >= maxConcurrentDownloads else {
            activeDownloads += 1
            return true
        }
        // The slot is handed over by `releaseDownloadSlot`, so `activeDownloads` stays the same.
        return await withCheckedContinuation {
            slotWaiters.append(SlotWaiter(downloadID: downloadID, continuation: $0))
        }
    }

    private func releaseDownloadSlot() {
        guard slotWaiters.isEmpty else {
            slotWaiters.removeFirst().continuation.resume(returning: true)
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
