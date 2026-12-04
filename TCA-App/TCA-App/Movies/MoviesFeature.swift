import Foundation
import ComposableArchitecture
import DomainKit
import PresentationKit

/// Everything the movies tab knows — the feed, both inputs, the saved marks, the
/// filter sheet and the stack of details pushed over it — in one value.
@Reducer
nonisolated struct MoviesFeature {
    @ObservableState
    struct State: Equatable {
        /// What we are doing.
        ///
        /// No `Task` here: state is a value, and the request in flight belongs to
        /// the effect cancelled by `CancelID.page`. What keeps the two in step is
        /// that every load cancels the one before it, and a cancelled effect can
        /// no longer send.
        enum Activity: Equatable {
            case idle
            case loading
            case failed(AppError)
        }

        enum Overlay: Equatable {
            case loading
            case empty(isSearch: Bool)
            case failure(message: String, retry: Bool)
        }

        var feed = Feed(query: .popular)
        var activity: Activity = .idle
        var hasAppeared = false

        /// The two independent inputs. Each changes only through an action that
        /// ends in `applyInputs`, so the query is always recomputed from both.
        var searchText: SearchText?
        var filter = MoviesFilter()

        /// The raw field contents, which the debounce leaves `searchText` a beat
        /// behind. Availability is read from here so the controls are never live
        /// over a search that is about to start.
        var typedSearch = ""

        /// Overlaid onto whatever the feed returned — the flag is deliberately
        /// not a field on `Movie`.
        var savedIDs: Set<Movie.ID> = []

        var toast: ToastMessage?

        @Presents var filterSheet: MoviesFilterFeature.State?
        var path = StackState<MovieDetailsFeature.State>()

        var items: [MovieGridItem] {
            @Dependency(\.imageURLBuilder) var imageURLBuilder
            return feed.movies.map { movie in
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

        /// Derived from the two axes: an overlay cannot cover a non-empty list,
        /// because every branch that produces one requires an empty feed.
        var overlay: Overlay? {
            switch activity {
            case .loading where feed.isEmpty:
                .loading
            case .failed(let error):
                // Cancellation is not transient, so isRetryable leaves it out.
                // Retrying is still the only useful action left: nothing was loaded.
                .failure(message: error.message, retry: error.isRetryable || error == .cancelled)
            case .idle where feed.isEmpty:
                .empty(isSearch: isSearching)
            default:
                nil
            }
        }

        // A search overrides both, and `/trending` accepts neither genre nor
        // sort, so under either the controls would be there to do nothing.
        var isSourceEnabled: Bool { SearchText(typedSearch) == nil }
        var isFilterEnabled: Bool { isSourceEnabled && filter.allowsRefinement }

        private var isSearching: Bool {
            if case .search = feed.query { true } else { false }
        }
    }

    enum Action {
        case appeared
        case searchTextChanged(String)
        case searchSettled(String)
        case sourceSelected(MoviesFilter.Source)
        case filterButtonTapped
        case refreshPulled
        case retryTapped
        case itemAppeared(Movie.ID)
        case movieTapped(Movie.ID)
        case watchlistToggled(Movie.ID)

        case pageLoaded(Page<Movie>)
        case pageFailed(AppError)
        case savedIDsLoaded(Set<Movie.ID>)
        case saveFailed(Movie.ID, wasSaved: Bool, AppError)

        case filterSheet(PresentationAction<MoviesFilterFeature.Action>)
        case path(StackActionOf<MovieDetailsFeature>)
    }

    private enum CancelID {
        case page
        case search
    }

    /// Two rows short of the end.
    private static let loadAheadItems = 6
    private static let searchDebounce: Duration = .milliseconds(300)

    @Dependency(\.fetchMovies) var fetchMovies
    @Dependency(\.fetchWatchlistIDs) var fetchWatchlistIDs
    @Dependency(\.addToWatchlist) var addToWatchlist
    @Dependency(\.removeFromWatchlist) var removeFromWatchlist

    var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            // The details screen this list pushes can change what is saved, and
            // there is no channel back — so the list re-reads on every appearance.
            case .appeared:
                guard !state.hasAppeared else { return loadSavedIDs() }
                state.hasAppeared = true
                return .merge(setQuery(state.feed.query, &state), loadSavedIDs())

            // The debounce is the effect itself: a newer keystroke cancels the
            // sleep before it ends.
            case .searchTextChanged(let text):
                state.typedSearch = text
                return .run { send in
                    try await Task.sleep(for: Self.searchDebounce)
                    await send(.searchSettled(text))
                }
                .cancellable(id: CancelID.search, cancelInFlight: true)

            // The failable init of SearchText *is* the "blank input is no reason
            // to hit the network" rule: nil means fall back to the filter.
            case .searchSettled(let text):
                state.searchText = SearchText(text)
                return applyInputs(&state)

            case .sourceSelected(let source):
                state.filter.source = source
                return applyInputs(&state)

            case .filterButtonTapped:
                state.filterSheet = MoviesFilterFeature.State(selection: state.filter)
                return .none

            case .refreshPulled, .retryTapped:
                return setQuery(state.feed.query, &state)

            case .itemAppeared(let id):
                guard let index = state.feed.movies.index(id: id),
                      index >= state.feed.count - Self.loadAheadItems
                else { return .none }
                return loadNextPage(&state)

            case .movieTapped(let id):
                guard let movie = state.feed.movies[id: id] else { return .none }
                state.path.append(MovieDetailsFeature.State(movie: movie))
                return .none

            case .watchlistToggled(let id):
                guard let movie = state.feed.movies[id: id] else { return .none }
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

            case .pageLoaded(let page):
                state.feed.append(page)
                state.activity = .idle
                return .none

            case .pageFailed(let error):
                if state.feed.isEmpty {
                    // Cancellation lands here too: a cancellation that is not
                    // followed by a new load — a system one from URLSession, for
                    // instance — would otherwise leave the screen with nothing to
                    // show and no way out.
                    state.activity = .failed(error)
                } else {
                    state.activity = .idle
                    // The list already has content: a page error must not replace
                    // it, and a cancellation is not worth reporting at all.
                    if error != .cancelled {
                        state.toast = ToastMessage(error.message)
                    }
                }
                return .none

            case .savedIDsLoaded(let ids):
                state.savedIDs = ids
                return .none

            case .saveFailed(let id, let wasSaved, let error):
                state.savedIDs.toggle(id, to: wasSaved)
                state.toast = ToastMessage(error.message)
                return .none

            case .filterSheet(.presented(.delegate(.apply(let filter)))):
                state.filter = filter
                return applyInputs(&state)

            case .filterSheet, .path:
                return .none
            }
        }
        .ifLet(\.$filterSheet, action: \.filterSheet) {
            MoviesFilterFeature()
        }
        .forEach(\.path, action: \.path) {
            MovieDetailsFeature()
        }
    }

    /// `MoviesQuery` is `Hashable` precisely so a query can be compared. Deleting
    /// typed text back to what is already on screen must not reload it.
    private func applyInputs(_ state: inout State) -> Effect<Action> {
        let query: MoviesQuery = if let searchText = state.searchText { .search(searchText) } else { state.filter.query }
        guard query != state.feed.query else { return .none }
        return setQuery(query, &state)
    }

    /// Reloading and changing the question are the same operation with a
    /// different argument — a direct consequence of `query` living inside `Feed`.
    private func setQuery(_ query: MoviesQuery, _ state: inout State) -> Effect<Action> {
        state.activity = .idle
        state.feed = Feed(query: query)
        return loadNextPage(&state)
    }

    private func loadNextPage(_ state: inout State) -> Effect<Action> {
        if case .loading = state.activity { return .none }
        guard let page = state.feed.nextPage else { return .none }

        state.activity = .loading
        return .run { [query = state.feed.query] send in
            do throws(AppError) {
                await send(.pageLoaded(try await fetchMovies(query: query, page: page)))
            } catch {
                await send(.pageFailed(error))
            }
        }
        .cancellable(id: CancelID.page, cancelInFlight: true)
    }

    private func loadSavedIDs() -> Effect<Action> {
        .run { send in
            // A read that failed leaves the previous marks alone: showing every
            // film as unsaved would be a worse answer than a slightly old one.
            guard let ids = try? await fetchWatchlistIDs() else { return }
            await send(.savedIDsLoaded(ids))
        }
    }
}
