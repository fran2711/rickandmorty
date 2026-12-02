//
//  CharacterSearchCacheTests.swift
//  RickAndMortyTests
//

import Foundation
import Testing
@testable import RickAndMorty

@Suite("CharacterSearchCache")
struct CharacterSearchCacheTests {
    private static let timeToLive: TimeInterval = 120

    private let clock = TestClock()
    private let rickPage = Fixtures.page([Fixtures.rick], next: 2)
    private let mortyPage = Fixtures.page([Fixtures.morty])

    private func makeCache(store: CacheStore? = nil) -> CharacterSearchCache {
        let clock = clock
        return CharacterSearchCache(timeToLive: Self.timeToLive, now: { clock.now() }, store: store)
    }

    // MARK: In memory

    @Test("returns nil when nothing has been stored for the query")
    func missWhenEmpty() async {
        let cache = makeCache()

        #expect(await cache.page(for: "rick", page: 1) == nil)
    }

    @Test("returns the stored page while it is still valid")
    func hitBeforeExpiry() async {
        let cache = makeCache()
        await cache.store(rickPage, for: "rick", page: 1)

        clock.advance(by: Self.timeToLive - 1)

        #expect(await cache.page(for: "rick", page: 1) == rickPage)
    }

    @Test("returns nil once the time to live has elapsed")
    func missAfterExpiry() async {
        let cache = makeCache()
        await cache.store(rickPage, for: "rick", page: 1)

        clock.advance(by: Self.timeToLive)

        #expect(await cache.page(for: "rick", page: 1) == nil)
    }

    @Test("treats queries that differ only in case or surrounding spaces as the same key")
    func normalizesKeys() async {
        let cache = makeCache()
        await cache.store(rickPage, for: "Rick", page: 1)

        #expect(await cache.page(for: "  rICK ", page: 1) == rickPage)
    }

    @Test("keeps different queries and pages apart")
    func separatesQueriesAndPages() async {
        let cache = makeCache()
        await cache.store(rickPage, for: "rick", page: 1)
        await cache.store(mortyPage, for: "morty", page: 1)

        #expect(await cache.page(for: "rick", page: 1) == rickPage)
        #expect(await cache.page(for: "morty", page: 1) == mortyPage)
        #expect(await cache.page(for: "rick", page: 2) == nil)
    }

    @Test("drops expired entries when storing new ones, so it does not grow forever")
    func prunesExpiredEntries() async {
        let cache = makeCache()
        await cache.store(rickPage, for: "rick", page: 1)
        clock.advance(by: Self.timeToLive)

        await cache.store(mortyPage, for: "morty", page: 1)

        #expect(await cache.count == 1)
    }

    // MARK: Persistence

    @Test("restores still-valid entries saved by a previous instance")
    func restoresFromStore() async {
        let store = InMemoryCacheStore()
        await makeCache(store: store).store(rickPage, for: "rick", page: 1)

        clock.advance(by: Self.timeToLive - 1)
        let relaunchedCache = makeCache(store: store)

        #expect(await relaunchedCache.page(for: "rick", page: 1) == rickPage)
    }

    @Test("does not restore entries that expired while the app was closed")
    func ignoresExpiredStoredEntries() async {
        let store = InMemoryCacheStore()
        await makeCache(store: store).store(rickPage, for: "rick", page: 1)

        clock.advance(by: Self.timeToLive)
        let relaunchedCache = makeCache(store: store)

        #expect(await relaunchedCache.page(for: "rick", page: 1) == nil)
    }

    @Test("starts empty instead of failing when the stored data is unreadable")
    func ignoresCorruptStore() async {
        let cache = makeCache(store: InMemoryCacheStore(data: Data("corrupt".utf8)))

        #expect(await cache.page(for: "rick", page: 1) == nil)
        await cache.store(rickPage, for: "rick", page: 1)
        #expect(await cache.page(for: "rick", page: 1) == rickPage)
    }
}
