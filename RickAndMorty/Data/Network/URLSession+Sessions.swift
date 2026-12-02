//
//  URLSession+Sessions.swift
//  RickAndMorty
//

import Foundation

extension URLSession {
    private static let imageDiskCacheCapacity = 200 * 1024 * 1024

    /// Session for API calls. It has no HTTP cache on purpose: the API answers with a 90-day
    /// `max-age`, so URLCache would serve stale searches after `CharacterSearchCache` expires.
    /// The search cache TTL is the single source of truth for freshness.
    static let api: URLSession = {
        let configuration = URLSessionConfiguration.default
        configuration.urlCache = nil
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        return URLSession(configuration: configuration)
    }()

    /// Session for character avatars. They are immutable (`Cache-Control: immutable`), so they
    /// are kept in a dedicated disk cache and survive relaunches. Decoded images live in memory
    /// in `CachedImageLoader`, so URLCache needs no memory capacity of its own.
    static let images: URLSession = {
        let configuration = URLSessionConfiguration.default
        configuration.urlCache = URLCache(
            memoryCapacity: 0,
            diskCapacity: imageDiskCacheCapacity,
            directory: URL.cachesDirectory.appending(path: "images", directoryHint: .isDirectory)
        )
        configuration.requestCachePolicy = .returnCacheDataElseLoad
        return URLSession(configuration: configuration)
    }()
}
