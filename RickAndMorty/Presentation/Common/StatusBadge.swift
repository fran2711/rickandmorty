//
//  StatusBadge.swift
//  RickAndMorty
//

import SwiftUI

struct StatusBadge: View {
    let status: CharacterStatus

    var body: some View {
        Label(status.title, systemImage: "circle.fill")
            .font(.caption)
            .labelStyle(.titleAndIcon)
            .foregroundStyle(status.color)
    }
}
