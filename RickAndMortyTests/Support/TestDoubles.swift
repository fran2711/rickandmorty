//
//  TestDoubles.swift
//  RickAndMortyTests
//

import Foundation
import os
@testable import RickAndMorty

// MARK: - Domain doubles

/// Repository that returns a fixed result and records the queries it receives.
actor CharacterRepositoryMock: CharacterRepository {
    private let result: Result<[RickAndMortyCharacter], Error>
    private(set) var receivedQueries: [String] = []

    init(result: Result<[RickAndMortyCharacter], Error>) {
        self.result = result
    }

    func searchCharacters(named query: String) async throws -> [RickAndMortyCharacter] {
        receivedQueries.append(query)
        return try result.get()
    }
}

/// Repository whose requests stay in flight until the test resolves them.
/// It deliberately ignores task cancellation, simulating the worst case of a
/// response arriving after the caller has moved on.
actor SuspendingCharacterRepository: CharacterRepository {
    private var pendingRequests: [String: CheckedContinuation<[RickAndMortyCharacter], Error>] = [:]

    func searchCharacters(named query: String) async throws -> [RickAndMortyCharacter] {
        try await withCheckedThrowingContinuation { continuation in
            pendingRequests[query] = continuation
        }
    }

    func resolve(_ query: String, with characters: [RickAndMortyCharacter]) {
        pendingRequests.removeValue(forKey: query)?.resume(returning: characters)
    }

    /// Suspends until a request for `query` has reached the repository.
    func waitForPendingRequest(for query: String) async {
        while pendingRequests[query] == nil {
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

    init(statusCode: Int = 200, body: Data = Fixtures.charactersPage) {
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
