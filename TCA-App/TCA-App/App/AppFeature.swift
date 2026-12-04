import ComposableArchitecture

/// The two tabs, each with its own navigation stack: a details screen pushed on
/// one tab is not on the other's.
@Reducer
nonisolated struct AppFeature {
    @ObservableState
    struct State: Equatable {
        var movies = MoviesFeature.State()
        var watchlist = WatchlistFeature.State()
    }

    enum Action {
        case movies(MoviesFeature.Action)
        case watchlist(WatchlistFeature.Action)
    }

    var body: some ReducerOf<Self> {
        Scope(state: \.movies, action: \.movies) {
            MoviesFeature()
        }
        Scope(state: \.watchlist, action: \.watchlist) {
            WatchlistFeature()
        }
    }
}
