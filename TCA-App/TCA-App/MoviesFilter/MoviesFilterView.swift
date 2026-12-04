import SwiftUI
import ComposableArchitecture
import PresentationKit

/// Two sections of titles with a tick. Which title, and where the tick sits, is
/// the state's business.
struct MoviesFilterView: View {
    let store: StoreOf<MoviesFilterFeature>

    var body: some View {
        List {
            Section("Genre") {
                switch store.genreSection {
                case .rows(let rows):
                    ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                        rowButton(row) { store.send(.genreTapped(index)) }
                    }
                case .loading:
                    ProgressView()
                        .frame(maxWidth: .infinity)
                case .failure(let message, let retry):
                    ContentUnavailableView {
                        Label("Couldn't load genres", systemImage: "exclamationmark.triangle")
                    } description: {
                        Text(message)
                    } actions: {
                        if retry {
                            Button("Retry") { store.send(.retryTapped) }
                        }
                    }
                }
            }

            Section("Sort") {
                ForEach(Array(store.sortRows.enumerated()), id: \.offset) { index, row in
                    rowButton(row) { store.send(.sortTapped(index)) }
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Filter")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel", systemImage: "xmark") { store.send(.cancelTapped) }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Apply") { store.send(.applyTapped) }
            }
        }
        .onAppear { store.send(.appeared) }
    }

    private func rowButton(_ row: FilterRow, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(row.title)
                    .foregroundStyle(Color.primary)
                Spacer()
                if row.isChecked {
                    Image(systemName: "checkmark")
                        .foregroundStyle(.tint)
                }
            }
        }
    }
}
