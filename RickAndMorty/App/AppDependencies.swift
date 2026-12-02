//
//  AppDependencies.swift
//  RickAndMorty
//

import Foundation

/// Composition root: the only place that knows the concrete type of every layer.
enum AppDependencies {
    @MainActor
    static func makeSearchViewModel(launchArguments: [String] = ProcessInfo.processInfo.arguments) -> SearchViewModel {
        let repository = DefaultCharacterRepository(
            remoteDataSource: CharacterRemoteDataSource(client: makeHTTPClient(launchArguments: launchArguments)),
            cache: CharacterSearchCache()
        )
        return SearchViewModel(searchCharacters: SearchCharactersUseCase(repository: repository))
    }

    /// UI tests launch the app with `UITestingHTTPClient.launchArgument` so they never hit the real API.
    private static func makeHTTPClient(launchArguments: [String]) -> HTTPClient {
        #if DEBUG
        if launchArguments.contains(UITestingHTTPClient.launchArgument) {
            return UITestingHTTPClient()
        }
        #endif
        return URLSessionHTTPClient()
    }
}
