import ComposableArchitecture
import DomainKit
import PresentationKit

/// Seeded with the `Movie` the list already holds, so the card is never blank:
/// title, artwork, year, rating and overview are on screen before `/movie/{id}`
/// is asked, and the rest appears when it answers.
@Reducer
nonisolated struct MovieDetailsFeature {
    @ObservableState
    struct State: Equatable {
        enum Details: Equatable {
            case idle
            case loading
            case loaded(MovieDetails)
            case failed(AppError)
        }

        /// Additive, never an overlay, and nothing here can blank the card.
        enum Status: Equatable {
            case loading
            case failure(message: String, retry: Bool)
        }

        let movie: Movie
        var details: Details = .idle
        var isSaved = false
        var toast: ToastMessage?

        init(movie: Movie) {
            self.movie = movie
        }

        var card: MovieDetailsModel {
            @Dependency(\.imageURLBuilder) var imageURLBuilder
            let loaded: MovieDetails? = if case .loaded(let details) = details { details } else { nil }
            return MovieDetailsModel(movie: movie, details: loaded, imageURLBuilder: imageURLBuilder)
        }

        var status: Status? {
            switch details {
            case .idle, .loaded:
                nil
            case .loading:
                .loading
            case .failed(let error):
                // Same reasoning as the movies screen: cancellation is not
                // retryable, but retrying is the only move left when nothing
                // arrived.
                .failure(message: error.message, retry: error.isRetryable || error == .cancelled)
            }
        }
    }

    enum Action {
        case appeared
        case retryTapped
        case bookmarkTapped

        case detailsLoaded(MovieDetails)
        case detailsFailed(AppError)
        case savedIDsLoaded(Set<Movie.ID>)
        case saveFailed(wasSaved: Bool, AppError)
    }

    private enum CancelID {
        case details
    }

    @Dependency(\.fetchMovieDetails) var fetchMovieDetails
    @Dependency(\.fetchWatchlistIDs) var fetchWatchlistIDs
    @Dependency(\.addToWatchlist) var addToWatchlist
    @Dependency(\.removeFromWatchlist) var removeFromWatchlist

    var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            // `onAppear` fires again on every return to this tab; only the first
            // one loads.
            case .appeared:
                guard case .idle = state.details else { return .none }
                return .merge(load(&state), loadSavedState(of: state.movie))

            case .retryTapped:
                return load(&state)

            // The seeded `Movie` is what gets saved, so this works before
            // `/movie/{id}` answers — and offline, where it may never answer.
            case .bookmarkTapped:
                let wasSaved = state.isSaved
                state.isSaved = !wasSaved
                return .run { [movie = state.movie] send in
                    do throws(AppError) {
                        if wasSaved {
                            try await removeFromWatchlist(id: movie.id)
                        } else {
                            try await addToWatchlist(movie)
                        }
                    } catch {
                        await send(.saveFailed(wasSaved: wasSaved, error))
                    }
                }

            case .detailsLoaded(let details):
                state.details = .loaded(details)
                return .none

            case .detailsFailed(let error):
                state.details = .failed(error)
                return .none

            case .savedIDsLoaded(let ids):
                state.isSaved = ids.contains(state.movie.id)
                return .none

            case .saveFailed(let wasSaved, let error):
                state.isSaved = wasSaved
                state.toast = ToastMessage(error.message)
                return .none
            }
        }
    }

    private func load(_ state: inout State) -> Effect<Action> {
        state.details = .loading
        return .run { [id = state.movie.id] send in
            do throws(AppError) {
                await send(.detailsLoaded(try await fetchMovieDetails(id: id)))
            } catch {
                await send(.detailsFailed(error))
            }
        }
        .cancellable(id: CancelID.details, cancelInFlight: true)
    }

    private func loadSavedState(of movie: Movie) -> Effect<Action> {
        .run { send in
            guard let ids = try? await fetchWatchlistIDs() else { return }
            await send(.savedIDsLoaded(ids))
        }
    }
}
