//
//  Fixtures.swift
//  RickAndMortyTests
//

import Foundation
@testable import RickAndMorty

enum Fixtures {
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
        episodeCount: 2
    )

    static let morty = RickAndMortyCharacter(
        id: 2,
        name: "Morty Smith",
        status: .alive,
        species: "Human",
        type: "",
        gender: "Male",
        originName: "unknown",
        locationName: "Citadel of Ricks",
        imageURL: URL(string: "https://rickandmortyapi.com/api/character/avatar/2.jpeg"),
        episodeCount: 1
    )

    static func page(_ characters: [RickAndMortyCharacter], next: Int? = nil) -> CharacterPage {
        CharacterPage(characters: characters, nextPage: next)
    }

    /// Trimmed-down copy of a real `/character?name=rick` response that has a second page.
    static let firstPageJSON = Data("""
    {
      "info": {
        "count": 21,
        "pages": 2,
        "next": "https://rickandmortyapi.com/api/character?page=2&name=rick",
        "prev": null
      },
      "results": [
        {
          "id": 1,
          "name": "Rick Sanchez",
          "status": "Alive",
          "species": "Human",
          "type": "",
          "gender": "Male",
          "origin": { "name": "Earth (C-137)", "url": "https://rickandmortyapi.com/api/location/1" },
          "location": { "name": "Citadel of Ricks", "url": "https://rickandmortyapi.com/api/location/3" },
          "image": "https://rickandmortyapi.com/api/character/avatar/1.jpeg",
          "episode": [
            "https://rickandmortyapi.com/api/episode/1",
            "https://rickandmortyapi.com/api/episode/2"
          ],
          "url": "https://rickandmortyapi.com/api/character/1",
          "created": "2017-11-04T18:48:46.250Z"
        }
      ]
    }
    """.utf8)

    /// Last page of a search: `next` is null.
    static let lastPageJSON = Data("""
    {
      "info": { "count": 1, "pages": 1, "next": null, "prev": null },
      "results": [
        {
          "id": 2,
          "name": "Morty Smith",
          "status": "Alive",
          "species": "Human",
          "type": "",
          "gender": "Male",
          "origin": { "name": "unknown", "url": "" },
          "location": { "name": "Citadel of Ricks", "url": "https://rickandmortyapi.com/api/location/3" },
          "image": "https://rickandmortyapi.com/api/character/avatar/2.jpeg",
          "episode": ["https://rickandmortyapi.com/api/episode/1"],
          "url": "https://rickandmortyapi.com/api/character/2",
          "created": "2017-11-04T18:50:21.651Z"
        }
      ]
    }
    """.utf8)

    /// Body the API returns (with status 404) when no character matches.
    static let notFound = Data(#"{ "error": "There is nothing here" }"#.utf8)
}
