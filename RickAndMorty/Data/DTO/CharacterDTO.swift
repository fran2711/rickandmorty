//
//  CharacterDTO.swift
//  RickAndMorty
//

import Foundation

/// Response of `GET /character`. Only the fields the app uses are decoded.
struct CharacterPageDTO: Decodable, Sendable {
    let results: [CharacterDTO]
}

struct CharacterDTO: Decodable, Sendable {
    let id: Int
    let name: String
    let status: String
    let species: String
    let type: String
    let gender: String
    let origin: NamedResourceDTO
    let location: NamedResourceDTO
    let image: String
    let episode: [String]
}

struct NamedResourceDTO: Decodable, Sendable {
    let name: String
}

extension CharacterDTO {
    func toDomain() -> RickAndMortyCharacter {
        RickAndMortyCharacter(
            id: id,
            name: name,
            status: CharacterStatus(apiValue: status),
            species: species,
            type: type,
            gender: gender,
            originName: origin.name,
            locationName: location.name,
            imageURL: URL(string: image),
            episodeCount: episode.count
        )
    }
}
