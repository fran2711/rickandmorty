//
//  CacheStore.swift
//  RickAndMorty
//

import Foundation

/// Raw storage for the search cache, so it can survive app relaunches.
protocol CacheStore: Sendable {
    func load() throws -> Data?
    func save(_ data: Data) throws
}

/// Stores the cache as a single file, by default in the system Caches directory
/// (which iOS may purge, and that is fine for a cache).
struct FileCacheStore: CacheStore {
    static let defaultFileURL = URL.cachesDirectory.appending(path: "character-search-cache.json")

    let fileURL: URL

    init(fileURL: URL = defaultFileURL) {
        self.fileURL = fileURL
    }

    func load() throws -> Data? {
        guard FileManager.default.fileExists(atPath: fileURL.path()) else { return nil }
        return try Data(contentsOf: fileURL)
    }

    func save(_ data: Data) throws {
        try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: fileURL, options: .atomic)
    }
}
