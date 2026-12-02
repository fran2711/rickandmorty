//
//  FileCacheStoreTests.swift
//  RickAndMortyTests
//

import Foundation
import Testing
@testable import RickAndMorty

@Suite("FileCacheStore")
struct FileCacheStoreTests {
    private let fileURL = FileManager.default.temporaryDirectory
        .appending(path: "FileCacheStoreTests-\(UUID().uuidString)")
        .appending(path: "cache.json")

    @Test("returns nil when nothing has been saved yet")
    func loadWithoutFile() throws {
        let store = FileCacheStore(fileURL: fileURL)

        #expect(try store.load() == nil)
    }

    @Test("reads back what it saved, creating the folder if needed")
    func roundTrip() throws {
        let store = FileCacheStore(fileURL: fileURL)
        let data = Data("cached".utf8)

        try store.save(data)

        #expect(try store.load() == data)
        try FileManager.default.removeItem(at: fileURL.deletingLastPathComponent())
    }
}
