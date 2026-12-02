//
//  CharacterSearchCacheTests.swift
//  RickAndMortyTests
//

import Testing
@testable import RickAndMorty

@Suite("CharacterSearchCache")
struct CharacterSearchCacheTests {
    private let clock = TestClock()
    private let cache: CharacterSearchCache

    init() {
        let clock = clock
        cache = CharacterSearchCache(timeToLive: 120, now: { clock.now() })
    }

    @Test("returns nil when nothing has been stored for the query")
    func missWhenEmpty() async {
        #expect(await cache.characters(for: "rick") == nil)
    }

    @Test("returns the stored value while it is still valid")
    func hitBeforeExpiry() async {
        await cache.store([Fixtures.rick], for: "rick")

        clock.advance(by: 119)

        #expect(await cache.characters(for: "rick") == [Fixtures.rick])
    }

    @Test("returns nil once the time to live has elapsed")
    func missAfterExpiry() async {
        await cache.store([Fixtures.rick], for: "rick")

        clock.advance(by: 120)

        #expect(await cache.characters(for: "rick") == nil)
    }

    @Test("treats queries that differ only in case or surrounding spaces as the same key")
    func normalizesKeys() async {
        await cache.store([Fixtures.rick], for: "Rick")

        #expect(await cache.characters(for: "  rICK ") == [Fixtures.rick])
    }

    @Test("keeps results for different queries apart")
    func separatesQueries() async {
        await cache.store([Fixtures.rick], for: "rick")
        await cache.store([Fixtures.morty], for: "morty")

        #expect(await cache.characters(for: "rick") == [Fixtures.rick])
        #expect(await cache.characters(for: "morty") == [Fixtures.morty])
    }
}
