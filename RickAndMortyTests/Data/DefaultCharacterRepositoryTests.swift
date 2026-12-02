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

    @Test("fetches from the network and maps the response to domain characters")
    func fetchesAndMaps() async throws {
        let client = HTTPClientStub()
        let repository = makeRepository(client: client)

        let characters = try await repository.searchCharacters(named: "rick")

        #expect(characters == [Fixtures.rick])
        #expect(await client.requestCount == 1)
    }

    @Test("requests the character endpoint filtered by name")
    func buildsSearchURL() async throws {
        let client = HTTPClientStub()
        let repository = makeRepository(client: client)

        _ = try await repository.searchCharacters(named: "rick sanchez")

        let url = try #require(await client.requestedURLs.first)
        #expect(url.absoluteString == "https://rickandmortyapi.com/api/character?name=rick%20sanchez")
    }

    @Test("returns cached results without calling the network again")
    func usesCacheWhileValid() async throws {
        let client = HTTPClientStub()
        let repository = makeRepository(client: client)

        _ = try await repository.searchCharacters(named: "rick")
        clock.advance(by: 60)
        let cached = try await repository.searchCharacters(named: "Rick")

        #expect(cached == [Fixtures.rick])
        #expect(await client.requestCount == 1)
    }

    @Test("goes back to the network once the cached entry has expired")
    func refetchesAfterExpiry() async throws {
        let client = HTTPClientStub()
        let repository = makeRepository(client: client, timeToLive: 180)

        _ = try await repository.searchCharacters(named: "rick")
        clock.advance(by: 181)
        _ = try await repository.searchCharacters(named: "rick")
        _ = try await repository.searchCharacters(named: "rick")

        // The second call refreshed the cache, so the third one is served from it.
        #expect(await client.requestCount == 2)
    }

    @Test("treats the API's 404 'nothing here' answer as an empty result")
    func notFoundIsEmpty() async throws {
        let client = HTTPClientStub(statusCode: 404, body: Fixtures.notFound)
        let repository = makeRepository(client: client)

        let characters = try await repository.searchCharacters(named: "zzzz")

        #expect(characters.isEmpty)
    }

    @Test("throws an HTTP status error for other failing status codes")
    func serverErrorThrows() async {
        let client = HTTPClientStub(statusCode: 500, body: Data())
        let repository = makeRepository(client: client)

        await #expect(throws: NetworkError.httpStatus(500)) {
            try await repository.searchCharacters(named: "rick")
        }
    }

    @Test("throws a decoding error when the body is not the expected JSON")
    func invalidBodyThrows() async {
        let client = HTTPClientStub(statusCode: 200, body: Data("not json".utf8))
        let repository = makeRepository(client: client)

        await #expect(throws: NetworkError.decoding) {
            try await repository.searchCharacters(named: "rick")
        }
    }

    @Test("does not cache failed requests")
    func doesNotCacheFailures() async {
        let client = HTTPClientStub(statusCode: 500, body: Data())
        let repository = makeRepository(client: client)

        _ = try? await repository.searchCharacters(named: "rick")
        _ = try? await repository.searchCharacters(named: "rick")

        #expect(await client.requestCount == 2)
    }
}
