import SwiftUI
import ComposableArchitecture
import PresentationKit

/// The same grid and the same cell as the movies tab, without the inputs.
struct WatchlistView: View {
    @Bindable var store: StoreOf<WatchlistFeature>

    var body: some View {
        NavigationStack(path: $store.scope(state: \.path, action: \.path)) {
            MovieGridView(
                items: store.items,
                onSelect: { store.send(.movieTapped($0)) },
                onToggleWatchlist: { store.send(.watchlistToggled($0)) }
            )
            .overlay { overlay }
            .navigationTitle("Watchlist")
            .navigationBarTitleDisplayMode(.inline)
            .toast(store.toast)
            .onAppear { store.send(.appeared) }
        } destination: { detailsStore in
            MovieDetailsView(store: detailsStore)
        }
    }

    @ViewBuilder
    private var overlay: some View {
        switch store.overlay {
        case nil:
            EmptyView()
        case .loading:
            ProgressView()
        case .empty:
            ContentUnavailableView(
                "Nothing saved yet",
                systemImage: "bookmark",
                description: Text("Bookmark a film and it turns up here.")
            )
        case .failure(let message, let retry):
            ContentUnavailableView {
                Label("Couldn't load", systemImage: "exclamationmark.triangle")
            } description: {
                Text(message)
            } actions: {
                if retry {
                    Button("Retry") { store.send(.retryTapped) }
                }
            }
        }
    }
}
