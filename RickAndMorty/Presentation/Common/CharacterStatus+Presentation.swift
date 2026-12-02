//
//  CharacterStatus+Presentation.swift
//  RickAndMorty
//

import SwiftUI

extension CharacterStatus {
    var title: LocalizedStringKey {
        switch self {
        case .alive: "Vivo"
        case .dead: "Muerto"
        case .unknown: "Desconocido"
        }
    }

    var color: Color {
        switch self {
        case .alive: .green
        case .dead: .red
        case .unknown: .gray
        }
    }
}
