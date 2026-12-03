//
//  CachedImageLoaderTests.swift
//  RickAndMortyTests
//

import Foundation
import Testing
import UIKit
@testable import RickAndMorty

@Suite("CachedImageLoader", .timeLimit(.minutes(1)))
struct CachedImageLoaderTests {
    private let url = URL(string: "https://rickandmortyapi.com/api/character/avatar/1.jpeg")!

    @Test("downloads and decodes an image the first time")
    func downloadsOnFirstRequest() async throws {
        let client = HTTPClientStub(body: Self.pngData)
        let loader = CachedImageLoader(client: client)

        let image = try await loader.image(for: url)

        #expect(image.size == CGSize(width: 4, height: 4))
        #expect(await client.requestedURLs == [url])
    }

    @Test("serves a downloaded image from memory without a second request")
    func servesFromMemory() async throws {
        let client = HTTPClientStub(body: Self.pngData)
        let loader = CachedImageLoader(client: client)
        #expect(loader.cachedImage(for: url) == nil)

        _ = try await loader.image(for: url)
        _ = try await loader.image(for: url)

        #expect(loader.cachedImage(for: url) != nil)
        #expect(await client.requestCount == 1)
    }

    @Test("concurrent requests for the same URL share a single download")
    func deduplicatesInFlightRequests() async throws {
        let client = GatedHTTPClient(body: Self.pngData)
        let loader = CachedImageLoader(client: client)

        async let first = loader.image(for: url)
        async let second = loader.image(for: url)
        await client.waitForRequests(1)
        await client.open()

        _ = try await (first, second)
        #expect(await client.requestCount == 1)
    }

    /// The API answers 429 to bursts; a page of 20 avatars must not hit it all at once.
    @Test("never runs more than the allowed number of downloads at the same time")
    func limitsConcurrentDownloads() async throws {
        let client = GatedHTTPClient(body: Self.pngData)
        let loader = CachedImageLoader(client: client, maxConcurrentDownloads: 2)
        let urls = (1...5).map(Self.avatarURL)

        try await withThrowingTaskGroup(of: Void.self) { group in
            for url in urls {
                group.addTask { _ = try await loader.image(for: url) }
            }
            await client.waitForRequests(2)
            for _ in 0..<100 { await Task.yield() }
            #expect(await client.requestCount == 2)

            await client.open()
            try await group.waitForAll()
        }
        #expect(await client.requestCount == 5)
    }

    /// Fast scrolling or a new search cancels rows whose avatars are still queued behind the
    /// download limit. Those downloads must leave the queue instead of delaying the visible rows.
    @Test("a queued download whose only row went away never reaches the network")
    func dropsAbandonedQueuedDownload() async throws {
        let client = GatedHTTPClient(body: Self.pngData)
        let loader = CachedImageLoader(client: client, maxConcurrentDownloads: 1)
        let visible = Self.avatarURL(1)
        let abandoned = Self.avatarURL(2)

        let visibleRow = Task { try await loader.image(for: visible) }
        await client.waitForRequests(1)
        let abandonedRow = Task { try await loader.image(for: abandoned) }
        await loader.waitUntilQueued(1)

        abandonedRow.cancel()
        await loader.waitUntilQueued(0)
        await client.open()
        _ = try await visibleRow.value
        _ = try? await abandonedRow.value

        #expect(await client.requestedURLs == [visible])
        #expect(loader.cachedImage(for: abandoned) == nil)
        // The URL is not stuck: the next row that needs it downloads it.
        _ = try await loader.image(for: abandoned)
        #expect(await client.requestedURLs == [visible, abandoned])
    }

    @Test("a queued download shared by two rows still runs when only one of them goes away")
    func keepsQueuedDownloadWhileSomeoneWaits() async throws {
        let client = GatedHTTPClient(body: Self.pngData)
        let loader = CachedImageLoader(client: client, maxConcurrentDownloads: 1)
        let visible = Self.avatarURL(1)
        let shared = Self.avatarURL(2)

        let visibleRow = Task { try await loader.image(for: visible) }
        await client.waitForRequests(1)
        let leavingRow = Task { try await loader.image(for: shared) }
        let stayingRow = Task { try await loader.image(for: shared) }
        await loader.waitUntilQueued(1)
        await loader.waitUntilConsumers(2, for: shared)

        leavingRow.cancel()
        await client.open()
        _ = try await visibleRow.value
        _ = try? await leavingRow.value

        let image = try await stayingRow.value
        #expect(image.size == CGSize(width: 4, height: 4))
        #expect(await client.requestedURLs == [visible, shared])
    }

    @Test("a failed download is not cached, so the next request retries", arguments: [404, 500])
    func doesNotCacheHTTPFailures(statusCode: Int) async throws {
        let client = HTTPClientStub(statusCode: statusCode, body: Data())
        let loader = CachedImageLoader(client: client)

        await #expect(throws: NetworkError.httpStatus(statusCode)) { try await loader.image(for: url) }
        await #expect(throws: NetworkError.httpStatus(statusCode)) { try await loader.image(for: url) }

        #expect(loader.cachedImage(for: url) == nil)
        #expect(await client.requestCount == 2)
    }

    @Test("data that is not an image fails with a decoding error")
    func rejectsUndecodableData() async {
        let loader = CachedImageLoader(client: HTTPClientStub(body: Data("not an image".utf8)))

        await #expect(throws: NetworkError.decoding) { try await loader.image(for: url) }
        #expect(loader.cachedImage(for: url) == nil)
    }

    private static func avatarURL(_ id: Int) -> URL {
        URL(string: "https://rickandmortyapi.com/api/character/avatar/\(id).jpeg")!
    }

    /// 4×4 pixels: scale 1 so the decoded size does not depend on the simulator's screen scale.
    private static let pngData: Data = {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: 4, height: 4), format: format).pngData { context in
            UIColor.green.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 4, height: 4))
        }
    }()
}

/// HTTP client whose responses stay suspended until `open()`, to observe in-flight behaviour.
private actor GatedHTTPClient: HTTPClient {
    private let body: Data
    private var isOpen = false
    private var waiters: [CheckedContinuation<Void, Never>] = []
    private(set) var requestedURLs: [URL] = []

    init(body: Data) {
        self.body = body
    }

    var requestCount: Int { requestedURLs.count }

    func data(from url: URL) async throws -> (Data, HTTPURLResponse) {
        requestedURLs.append(url)
        if !isOpen {
            await withCheckedContinuation { waiters.append($0) }
        }
        guard let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil) else {
            throw NetworkError.invalidResponse
        }
        return (body, response)
    }

    func waitForRequests(_ count: Int) async {
        while requestCount < count {
            await Task.yield()
        }
    }

    func open() {
        isOpen = true
        waiters.forEach { $0.resume() }
        waiters = []
    }
}

private extension CachedImageLoader {
    /// Suspends until exactly `count` downloads are waiting for a slot.
    func waitUntilQueued(_ count: Int) async {
        while queuedDownloadCount != count {
            await Task.yield()
        }
    }

    /// Suspends until `count` rows are waiting on the download of `url`.
    func waitUntilConsumers(_ count: Int, for url: URL) async {
        while consumerCount(for: url) != count {
            await Task.yield()
        }
    }
}
