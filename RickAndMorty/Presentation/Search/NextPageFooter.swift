//
//  NextPageFooter.swift
//  RickAndMorty
//

import SwiftUI

/// Last row of the results list: loads the next page as soon as it becomes visible.
struct NextPageFooter: View {
    let state: SearchViewModel.NextPageState
    let loadNextPage: () -> Void

    var body: some View {
        // A VStack (not a Group) keeps the row's shape stable whichever branch runs.
        VStack(spacing: 8) {
            switch state {
            case .none:
                EmptyView()
            case .available:
                ProgressView().onAppear(perform: loadNextPage)
            case .loading:
                ProgressView()
            case .failed(let message):
                Text(message)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                Button("Reintentar", action: loadNextPage)
            }
        }
        .frame(maxWidth: .infinity)
        .listRowSeparator(.hidden)
    }
}
