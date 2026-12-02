//
//  DefaultCharacterRepositoryTests.swift
//  RickAndMortyTests
//

import Foundation
import Testing
@testable import RickAndMorty

@Suite("DefaultCharacterRepository")
struct DefaultCharacterRepositoryTests {
    private let clock = TestClock()

    private func makeRepository(client: HTTPClientStub, timeToLive: TimeInterval = 180) -> DefaultCharacterRepository {
        let clock = clock
        return DefaultCharacterRepository(
            remoteDataSource: CharacterRemoteDataSource(client: client),
            cache: CharacterSearchCache(timeToLive: timeToLive, now: { clock.now() })
        )
    }

    @Test("fetches from the network and maps the response to a domain page")
    func fetchesAndMaps() async throws {
        let client = HTTPClientStub()
        let repository = makeRepository(client: client)

        let page = try await repository.searchCharacters(named: "rick", page: 1)

        #expect(page == Fixtures.page([Fixtures.rick], next: 2))
        #expect(await client.requestCount == 1)
    }

    @Test("reports no next page on the last page")
    func lastPageHasNoNext() async throws {
        let client = HTTPClientStub(body: Fixtures.lastPageJSON)
        let repository = makeRepository(client: client)

        let page = try await repository.searchCharacters(named: "morty", page: 1)

        #expect(page == Fixtures.page([Fixtures.morty], next: nil))
    }

    @Test("requests the character endpoint filtered by name and page")
    func buildsSearchURL() async throws {
        let client = HTTPClientStub()
        let repository = makeRepository(client: client)

        _ = try await repository.searchCharacters(named: "rick sanchez", page: 2)

        let url = try #require(await client.requestedURLs.first)
        #expect(url.absoluteString == "https://rickandmortyapi.com/api/character?name=rick%20sanchez&page=2")
    }

    @Test("returns cached results without calling the network again")
    func usesCacheWhileValid() async throws {
        let client = HTTPClientStub()
        let repository = makeRepository(client: client)

        _ = try await repository.searchCharacters(named: "rick", page: 1)
        clock.advance(by: 60)
        let cached = try await repository.searchCharacters(named: "Rick", page: 1)

        #expect(cached == Fixtures.page([Fixtures.rick], next: 2))
        #expect(await client.requestCount == 1)
    }

    @Test("caches each page separately")
    func cachesPerPage() async throws {
        let client = HTTPClientStub()
        let repository = makeRepository(client: client)

        _ = try await repository.searchCharacters(named: "rick", page: 1)
        _ = try await repository.searchCharacters(named: "rick", page: 2)

        #expect(await client.requestCount == 2)
    }

    @Test("goes back to the network once the cached entry has expired")
    func refetchesAfterExpiry() async throws {
        let client = HTTPClientStub()
        let repository = makeRepository(client: client, timeToLive: 180)

        _ = try await repository.searchCharacters(named: "rick", page: 1)
        clock.advance(by: 181)
        _ = try await repository.searchCharacters(named: "rick", page: 1)
        _ = try await repository.searchCharacters(named: "rick", page: 1)

        // The second call refreshed the cache, so the third one is served from it.
        #expect(await client.requestCount == 2)
    }

    @Test("treats the API's 404 'nothing here' answer as an empty result")
    func notFoundIsEmpty() async throws {
        let client = HTTPClientStub(statusCode: 404, body: Fixtures.notFound)
        let repository = makeRepository(client: client)

        let page = try await repository.searchCharacters(named: "zzzz", page: 1)

        #expect(page == .empty)
    }

    @Test("throws an HTTP status error for other failing status codes")
    func serverErrorThrows() async {
        let client = HTTPClientStub(statusCode: 500, body: Data())
        let repository = makeRepository(client: client)

        await #expect(throws: NetworkError.httpStatus(500)) {
            try await repository.searchCharacters(named: "rick", page: 1)
        }
    }

    @Test("throws a decoding error when the body is not the expected JSON")
    func invalidBodyThrows() async {
        let client = HTTPClientStub(statusCode: 200, body: Data("not json".utf8))
        let repository = makeRepository(client: client)

        await #expect(throws: NetworkError.decoding) {
            try await repository.searchCharacters(named: "rick", page: 1)
        }
    }

    @Test("does not cache failed requests")
    func doesNotCacheFailures() async {
        let client = HTTPClientStub(statusCode: 500, body: Data())
        let repository = makeRepository(client: client)

        _ = try? await repository.searchCharacters(named: "rick", page: 1)
        _ = try? await repository.searchCharacters(named: "rick", page: 1)

        #expect(await client.requestCount == 2)
    }
}
