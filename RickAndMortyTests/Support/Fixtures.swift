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

    /// Trimmed-down copy of a real `/character/?name=rick` response.
    static let charactersPage = Data("""
    {
      "info": { "count": 1, "pages": 1, "next": null, "prev": null },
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

    /// Body the API returns (with status 404) when no character matches.
    static let notFound = Data(#"{ "error": "There is nothing here" }"#.utf8)
}
