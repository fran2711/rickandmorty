//
//  RickAndMortyApp.swift
//  RickAndMorty
//
//  Created by Francisco Lucena on 23/4/24.
//

import SwiftUI

@main
struct RickAndMortyApp: App {
    @State private var searchViewModel = AppDependencies.makeSearchViewModel()

    var body: some Scene {
        WindowGroup {
            SearchView(viewModel: searchViewModel)
                .environment(\.imageLoader, AppDependencies.imageLoader)
        }
    }
}
