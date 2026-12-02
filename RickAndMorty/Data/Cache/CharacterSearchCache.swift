//
//  CharacterSearchCache.swift
//  RickAndMorty
//

import Foundation
import os

/// Cache of search result pages keyed by query and page number, with a fixed time to live.
/// Lives in memory and, when a `CacheStore` is given, is also persisted so valid entries
/// survive relaunches. It is an actor so concurrent searches can use it safely.
/// Persistence is best effort: storage errors are logged and never break a search.
actor CharacterSearchCache {
    static let defaultTimeToLive: TimeInterval = 3 * 60

    private struct Entry: Codable {
        let page: CharacterPage
        let expiresAt: Date
    }

    private static let logger = Logger(subsystem: "com.franlucena.RickAndMorty", category: "SearchCache")

    private let timeToLive: TimeInterval
    private let now: @Sendable () -> Date
    private let store: CacheStore?
    private var entries: [String: Entry] = [:]
    private var hasRestoredFromStore = false

    /// - Parameters:
    ///   - now: injectable clock so expiry can be tested deterministically.
    ///   - store: optional persistent storage; nil keeps the cache in memory only.
    init(
        timeToLive: TimeInterval = defaultTimeToLive,
        now: @escaping @Sendable () -> Date = { Date() },
        store: CacheStore? = nil
    ) {
        self.timeToLive = timeToLive
        self.now = now
        self.store = store
    }

    /// Number of entries currently held, including ones not yet read since expiring.
    var count: Int { entries.count }

    /// Returns the cached page, or nil if there is no entry or it has expired.
    func page(for query: String, page number: Int) -> CharacterPage? {
        restoreFromStoreIfNeeded()
        guard let entry = entries[Self.key(for: query, page: number)], entry.expiresAt > now() else {
            return nil
        }
        return entry.page
    }

    func store(_ page: CharacterPage, for query: String, page number: Int) {
        restoreFromStoreIfNeeded()
        let currentDate = now()
        let newEntry = Entry(page: page, expiresAt: currentDate.addingTimeInterval(timeToLive))
        entries = entries
            .filter { $0.value.expiresAt > currentDate }
            .merging([Self.key(for: query, page: number): newEntry]) { _, new in new }
        persist()
    }

    // MARK: Persistence

    private func restoreFromStoreIfNeeded() {
        guard !hasRestoredFromStore else { return }
        hasRestoredFromStore = true
        guard let store else { return }

        do {
            guard let data = try store.load() else { return }
            let currentDate = now()
            entries = try JSONDecoder().decode([String: Entry].self, from: data)
                .filter { $0.value.expiresAt > currentDate }
        } catch {
            Self.logger.error("Could not restore search cache: \(error.localizedDescription, privacy: .public)")
        }
    }

    private func persist() {
        guard let store else { return }
        do {
            try store.save(JSONEncoder().encode(entries))
        } catch {
            Self.logger.error("Could not persist search cache: \(error.localizedDescription, privacy: .public)")
        }
    }

    private static func key(for query: String, page: Int) -> String {
        "\(query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased())#\(page)"
    }
}
