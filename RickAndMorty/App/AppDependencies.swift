//
//  AppDependencies.swift
//  RickAndMorty
//

import Foundation

/// Composition root: the only place that knows the concrete type of every layer.
enum AppDependencies {
    /// One loader for the whole app, so the list and the detail share the same image cache.
    static let imageLoader: any ImageLoading = CachedImageLoader(client: URLSessionHTTPClient(session: .images))

    @MainActor
    static func makeSearchViewModel(launchArguments: [String] = ProcessInfo.processInfo.arguments) -> SearchViewModel {
        let isUITesting = isUITesting(launchArguments)
        let repository = DefaultCharacterRepository(
            remoteDataSource: CharacterRemoteDataSource(client: makeHTTPClient(isUITesting: isUITesting)),
            // UI tests must start from a clean state, so they never read or write the disk cache.
            cache: CharacterSearchCache(store: isUITesting ? nil : FileCacheStore())
        )
        return SearchViewModel(searchCharacters: SearchCharactersUseCase(repository: repository))
    }

    /// UI tests launch the app with `UITestingHTTPClient.launchArgument` so they never hit the real API.
    private static func isUITesting(_ launchArguments: [String]) -> Bool {
        #if DEBUG
        launchArguments.contains(UITestingHTTPClient.launchArgument)
        #else
        false
        #endif
    }

    private static func makeHTTPClient(isUITesting: Bool) -> HTTPClient {
        #if DEBUG
        if isUITesting {
            return UITestingHTTPClient()
        }
        #endif
        return URLSessionHTTPClient()
    }
}

/// The Data-layer loader satisfies what Presentation needs; declared here so neither layer depends on the other.
extension CachedImageLoader: ImageLoading {}
