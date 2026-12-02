//
//  URLSessionConfigurationTests.swift
//  RickAndMortyTests
//

import Foundation
import Testing
@testable import RickAndMorty

@Suite("URLSession configurations")
struct URLSessionConfigurationTests {
    /// The API answers with `max-age` of 90 days; if URLCache kept those responses, an expired
    /// `CharacterSearchCache` entry would be served from disk instead of the network.
    @Test("the API session bypasses URLCache so the search cache TTL is the only cache")
    func apiSessionHasNoHTTPCache() {
        let configuration = URLSession.api.configuration

        #expect(configuration.urlCache == nil)
        #expect(configuration.requestCachePolicy == .reloadIgnoringLocalCacheData)
    }

    /// Avatars are immutable (`Cache-Control: immutable`), ~40 KB each: keep them on disk across launches.
    @Test("the image session keeps a dedicated disk cache large enough for avatars")
    func imageSessionHasDiskCache() throws {
        let cache = try #require(URLSession.images.configuration.urlCache)

        #expect(cache.diskCapacity >= 100 * 1024 * 1024)
        #expect(URLSession.images.configuration.requestCachePolicy == .returnCacheDataElseLoad)
    }
}
