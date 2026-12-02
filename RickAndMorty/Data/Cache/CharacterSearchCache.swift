//
//  CharacterSearchCache.swift
//  RickAndMorty
//

import Foundation

/// In-memory cache of search results keyed by query, with a fixed time to live.
/// It is an actor so concurrent searches can read and write it safely.
actor CharacterSearchCache {
    static let defaultTimeToLive: TimeInterval = 3 * 60

    private struct Entry {
        let characters: [RickAndMortyCharacter]
        let expiresAt: Date
    }

    private let timeToLive: TimeInterval
    private let now: @Sendable () -> Date
    private var entries: [String: Entry] = [:]

    /// - Parameter now: injectable clock so expiry can be tested deterministically.
    init(timeToLive: TimeInterval = defaultTimeToLive, now: @escaping @Sendable () -> Date = { Date() }) {
        self.timeToLive = timeToLive
        self.now = now
    }

    /// Returns the cached characters for `query`, or nil if there is no entry or it has expired.
    func characters(for query: String) -> [RickAndMortyCharacter]? {
        let key = Self.key(for: query)
        guard let entry = entries[key] else { return nil }
        guard entry.expiresAt > now() else {
            entries[key] = nil
            return nil
        }
        return entry.characters
    }

    func store(_ characters: [RickAndMortyCharacter], for query: String) {
        entries[Self.key(for: query)] = Entry(characters: characters, expiresAt: now().addingTimeInterval(timeToLive))
    }

    private static func key(for query: String) -> String {
        query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }
}
