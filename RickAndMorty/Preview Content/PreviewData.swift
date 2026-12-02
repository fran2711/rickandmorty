//
//  PreviewData.swift
//  RickAndMorty
//

#if DEBUG
import Foundation

/// Sample data for SwiftUI previews only.
enum PreviewData {
    static let rick = RickAndMortyCharacter(
        id: 1,
        name: "Rick Sanchez",
        status: .alive,
        species: "Human",
        type: "",
        gender: "Male",
        originName: "Earth (C-137)",
        locationName: "Citadel of Ricks",
        imageURL: URL(string: "https://rickandmortyapi.com/api/character/avatar/1.jpeg"),
        episodeCount: 51
    )

    @MainActor
    static var searchViewModel: SearchViewModel {
        SearchViewModel(searchCharacters: SearchCharactersUseCase(repository: StubRepository()))
    }

    private struct StubRepository: CharacterRepository {
        func searchCharacters(named query: String, page: Int) async throws -> CharacterPage {
            CharacterPage(characters: [rick], nextPage: nil)
        }
    }
}
#endif
