import ComposableArchitecture
import DomainKit
import PresentationKit

/// The films the reader saved, newest first.
///
/// Everything listed here is saved, so the cell's bookmark is always filled and
/// tapping one un-saves.
@Reducer
nonisolated struct WatchlistFeature {
    @ObservableState
    struct State: Equatable {
        enum Saved: Equatable {
            case idle
            case loading
            case loaded(IdentifiedArrayOf<Movie>)
            case failed(AppError)
        }

        enum Overlay: Equatable {
            case loading
            case empty
            case failure(message: String, retry: Bool)
        }

        var saved: Saved = .idle

        /// Un-saving leaves the row in place until the next appearance, so which
        /// films are still saved has to be tracked apart from which are listed.
        var savedIDs: Set<Movie.ID> = []

        var toast: ToastMessage?
        var path = StackState<MovieDetailsFeature.State>()

        var movies: IdentifiedArrayOf<Movie> {
            if case .loaded(let movies) = saved { movies } else { [] }
        }

        var items: [MovieGridItem] {
            @Dependency(\.imageURLBuilder) var imageURLBuilder
            return movies.map { movie in
                MovieGridItem(
                    id: movie.id,
                    model: MovieCell.Model(
                        posterURL: imageURLBuilder.posterURL(path: movie.posterPath),
                        title: movie.title,
                        year: MovieFormatting.year(movie.releaseDate),
                        rating: MovieFormatting.rating(average: movie.voteAverage, count: movie.voteCount),
                        isSaved: savedIDs.contains(movie.id)
                    )
                )
            }
        }

        var overlay: Overlay? {
            switch saved {
            case .loading where movies.isEmpty:
                .loading
            case .failed(let error):
                .failure(message: error.message, retry: error.isRetryable)
            case .loaded(let movies) where movies.isEmpty:
                .empty
            default:
                nil
            }
        }
    }

    enum Action {
        case appeared
        case retryTapped
        case movieTapped(Movie.ID)
        case watchlistToggled(Movie.ID)

        case watchlistLoaded([Movie])
        case watchlistFailed(AppError)
        case saveFailed(Movie.ID, wasSaved: Bool, AppError)

        case path(StackActionOf<MovieDetailsFeature>)
    }

    private enum CancelID {
        case watchlist
    }

    @Dependency(\.fetchWatchlist) var fetchWatchlist
    @Dependency(\.addToWatchlist) var addToWatchlist
    @Dependency(\.removeFromWatchlist) var removeFromWatchlist

    var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            // Saving happens on the other tab and on the details screen, and
            // there is no channel back — so the list is re-read every time it
            // appears.
            case .appeared, .retryTapped:
                state.saved = .loading
                return .run { send in
                    do throws(AppError) {
                        await send(.watchlistLoaded(try await fetchWatchlist()))
                    } catch {
                        await send(.watchlistFailed(error))
                    }
                }
                .cancellable(id: CancelID.watchlist, cancelInFlight: true)

            case .movieTapped(let id):
                guard let movie = state.movies[id: id] else { return .none }
                state.path.append(MovieDetailsFeature.State(movie: movie))
                return .none

            // Un-saving does not drop the row: the mark empties and the film goes
            // on the next appearance. A mis-tap is then undone in place, and
            // nothing has to reconcile a delete against a grid being scrolled.
            case .watchlistToggled(let id):
                guard let movie = state.movies[id: id] else { return .none }
                let wasSaved = state.savedIDs.contains(id)
                state.savedIDs.toggle(id, to: !wasSaved)
                return .run { send in
                    do throws(AppError) {
                        if wasSaved {
                            try await removeFromWatchlist(id: movie.id)
                        } else {
                            try await addToWatchlist(movie)
                        }
                    } catch {
                        await send(.saveFailed(movie.id, wasSaved: wasSaved, error))
                    }
                }

            case .watchlistLoaded(let movies):
                state.savedIDs = Set(movies.map(\.id))
                state.saved = .loaded(IdentifiedArray(uniqueElements: movies))
                return .none

            case .watchlistFailed(let error):
                state.saved = .failed(error)
                return .none

            case .saveFailed(let id, let wasSaved, let error):
                state.savedIDs.toggle(id, to: wasSaved)
                state.toast = ToastMessage(error.message)
                return .none

            case .path:
                return .none
            }
        }
        .forEach(\.path, action: \.path) {
            MovieDetailsFeature()
        }
    }
}
