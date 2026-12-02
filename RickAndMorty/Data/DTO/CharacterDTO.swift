//
//  CharacterDTO.swift
//  RickAndMorty
//

import Foundation

/// Response of `GET /character`. Only the fields the app uses are decoded.
struct CharacterPageDTO: Decodable, Sendable {
    static let empty = CharacterPageDTO(info: PageInfoDTO(next: nil), results: [])

    let info: PageInfoDTO
    let results: [CharacterDTO]
}

struct PageInfoDTO: Decodable, Sendable {
    /// Full URL of the next page, e.g. `.../character?page=2&name=rick`, or nil on the last page.
    let next: String?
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

extension CharacterPageDTO {
    func toDomain() -> CharacterPage {
        CharacterPage(characters: results.map { $0.toDomain() }, nextPage: nextPageNumber)
    }

    private var nextPageNumber: Int? {
        guard let next = info.next, let components = URLComponents(string: next) else { return nil }
        return components.queryItems?
            .first { $0.name == "page" }?
            .value
            .flatMap(Int.init)
    }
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
