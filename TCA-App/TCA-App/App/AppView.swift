import SwiftUI
import ComposableArchitecture

struct AppView: View {
    let store: StoreOf<AppFeature>

    var body: some View {
        TabView {
            MoviesView(store: store.scope(state: \.movies, action: \.movies))
                .tabItem { Label("Movies", systemImage: "film") }

            WatchlistView(store: store.scope(state: \.watchlist, action: \.watchlist))
                .tabItem { Label("Watchlist", systemImage: "bookmark") }
        }
    }
}
