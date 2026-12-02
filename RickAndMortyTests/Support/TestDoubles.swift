//
//  TestDoubles.swift
//  RickAndMortyTests
//

import Foundation
import os
@testable import RickAndMorty

// MARK: - Domain doubles

struct SearchRequest: Hashable, Sendable {
    let query: String
    let page: Int
}

/// Repository that answers with queued results (the last one repeats) and records every request.
actor CharacterRepositoryMock: CharacterRepository {
    private var results: [Result<CharacterPage, Error>]
    private(set) var requests: [SearchRequest] = []

    init(results: [Result<CharacterPage, Error>]) {
        precondition(!results.isEmpty, "Provide at least one result")
        self.results = results
    }

    init(result: Result<CharacterPage, Error>) {
        self.init(results: [result])
    }

    var receivedQueries: [String] { requests.map(\.query) }

    func searchCharacters(named query: String, page: Int) async throws -> CharacterPage {
        requests.append(SearchRequest(query: query, page: page))
        let next = results.count > 1 ? results.removeFirst() : results[0]
        return try next.get()
    }
}

/// Repository whose requests stay in flight until the test resolves them.
/// It deliberately ignores task cancellation, simulating the worst case of a
/// response arriving after the caller has moved on.
actor SuspendingCharacterRepository: CharacterRepository {
    private var pendingRequests: [SearchRequest: CheckedContinuation<CharacterPage, Error>] = [:]

    func searchCharacters(named query: String, page: Int) async throws -> CharacterPage {
        try await withCheckedThrowingContinuation { continuation in
            pendingRequests[SearchRequest(query: query, page: page)] = continuation
        }
    }

    func resolve(_ query: String, page: Int = CharacterPage.first, with result: CharacterPage) {
        pendingRequests.removeValue(forKey: SearchRequest(query: query, page: page))?.resume(returning: result)
    }

    /// Suspends until a request for `query`/`page` has reached the repository.
    func waitForPendingRequest(for query: String, page: Int = CharacterPage.first) async {
        while pendingRequests[SearchRequest(query: query, page: page)] == nil {
            await Task.yield()
        }
    }
}

struct StubError: Error, Equatable {}

// MARK: - Data doubles

/// HTTP client that answers every request with the same status and body.
actor HTTPClientStub: HTTPClient {
    private let statusCode: Int
    private let body: Data
    private(set) var requestedURLs: [URL] = []

    init(statusCode: Int = 200, body: Data = Fixtures.firstPageJSON) {
        self.statusCode = statusCode
        self.body = body
    }

    var requestCount: Int { requestedURLs.count }

    func data(from url: URL) async throws -> (Data, HTTPURLResponse) {
        requestedURLs.append(url)
        guard let response = HTTPURLResponse(url: url, statusCode: statusCode, httpVersion: nil, headerFields: nil) else {
            throw NetworkError.invalidResponse
        }
        return (body, response)
    }
}

/// Cache store kept in memory so persistence can be tested without touching the disk.
final class InMemoryCacheStore: CacheStore {
    private let storage: OSAllocatedUnfairLock<Data?>

    init(data: Data? = nil) {
        storage = OSAllocatedUnfairLock(initialState: data)
    }

    var savedData: Data? { storage.withLock { $0 } }

    func load() throws -> Data? {
        storage.withLock { $0 }
    }

    func save(_ data: Data) throws {
        storage.withLock { $0 = data }
    }
}

/// Manually advanced clock so cache expiry can be tested without waiting.
final class TestClock: Sendable {
    private let current: OSAllocatedUnfairLock<Date>

    init(start: Date = Date(timeIntervalSince1970: 0)) {
        current = OSAllocatedUnfairLock(initialState: start)
    }

    func now() -> Date {
        current.withLock { $0 }
    }

    func advance(by interval: TimeInterval) {
        current.withLock { $0 = $0.addingTimeInterval(interval) }
    }
}
