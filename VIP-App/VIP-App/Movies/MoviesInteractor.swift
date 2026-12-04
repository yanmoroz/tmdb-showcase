import Foundation
import DomainKit
import PresentationKit

protocol MoviesBusinessLogic {
    func load(_ request: MoviesScene.Load.Request)
    func search(_ request: MoviesScene.Search.Request)
    func selectSource(_ request: MoviesScene.SelectSource.Request)
    func loadMore(_ request: MoviesScene.LoadMore.Request)
    func toggleWatchlist(_ request: MoviesScene.ToggleWatchlist.Request)
    func refreshWatchlist(_ request: MoviesScene.RefreshWatchlist.Request)
}

/// What a router may read from this scene, or hand back to it.
protocol MoviesDataStore: AnyObject {
    var movies: [Movie] { get }
    var filter: MoviesFilter { get set }
}

/// Everything the movies scene knows, and the request in flight. It draws
/// nothing: every outcome goes to the presenter as a business fact.
final class MoviesInteractor: MoviesBusinessLogic, MoviesDataStore {
    /// What we are doing.
    ///
    /// The task lives inside the case on purpose: "loading with nothing in
    /// flight" and "a request nobody is waiting on" both become unrepresentable.
    /// VIPER-App lost this by splitting the two across objects; here the request
    /// is back with the state it changes.
    private enum Activity {
        case idle
        case loading(Task<Void, Never>)
        case failed(AppError)
    }

    /// Two rows short of the end.
    private static let loadAheadItems = 6

    private let presenter: any MoviesPresentationLogic
    private let fetchMovies: any FetchMoviesUseCase
    private let fetchWatchlistIDs: any FetchWatchlistIDsUseCase
    private let addToWatchlist: any AddToWatchlistUseCase
    private let removeFromWatchlist: any RemoveFromWatchlistUseCase
    private let searchDebouncer = Debouncer(interval: .milliseconds(300))

    private var feed = Feed(query: .popular)
    private var activity: Activity = .idle

    /// The two independent inputs. `didSet` is what holds the invariant: an input
    /// cannot change without the query being recomputed from both — including
    /// when the filter sheet's router writes `filter` back through the data store.
    private var searchText: SearchText? { didSet { applyInputs() } }
    var filter = MoviesFilter() { didSet { applyInputs() } }

    /// The raw field contents, which the debounce leaves `searchText` a beat
    /// behind. Availability is read from here so the controls are never live over
    /// a search that is about to start.
    private var typedSearch = ""

    /// Overlaid onto whatever the feed returned — the flag is deliberately not
    /// a field on `Movie`.
    private var savedIDs: Set<Movie.ID> = []

    var movies: [Movie] { feed.movies }

    init(
        presenter: any MoviesPresentationLogic,
        fetchMovies: any FetchMoviesUseCase,
        fetchWatchlistIDs: any FetchWatchlistIDsUseCase,
        addToWatchlist: any AddToWatchlistUseCase,
        removeFromWatchlist: any RemoveFromWatchlistUseCase
    ) {
        self.presenter = presenter
        self.fetchMovies = fetchMovies
        self.fetchWatchlistIDs = fetchWatchlistIDs
        self.addToWatchlist = addToWatchlist
        self.removeFromWatchlist = removeFromWatchlist
    }

    deinit {
        if case .loading(let task) = activity {
            task.cancel()
        }
    }

    // MARK: - MoviesBusinessLogic

    func load(_ request: MoviesScene.Load.Request) {
        presentInputs()
        setQuery(feed.query)
    }

    func search(_ request: MoviesScene.Search.Request) {
        typedSearch = request.text
        presentInputs()

        searchDebouncer.schedule { [weak self] in
            // The failable init of SearchText *is* the "blank input is no reason
            // to hit the network" rule: nil means fall back to the filter.
            self?.searchText = SearchText(request.text)
        }
    }

    func selectSource(_ request: MoviesScene.SelectSource.Request) {
        filter.source = request.source
    }

    func loadMore(_ request: MoviesScene.LoadMore.Request) {
        guard request.item >= feed.count - Self.loadAheadItems else { return }
        loadNextPage()
    }

    func toggleWatchlist(_ request: MoviesScene.ToggleWatchlist.Request) {
        guard feed.movies.indices.contains(request.item) else { return }
        let movie = feed[request.item]
        let wasSaved = savedIDs.contains(movie.id)
        setSaved(!wasSaved, for: movie)

        Task { [weak self] in
            guard let self else { return }

            do throws(AppError) {
                if wasSaved {
                    try await removeFromWatchlist(id: movie.id)
                } else {
                    try await addToWatchlist(movie)
                }
            } catch {
                setSaved(wasSaved, for: movie)
                presenter.presentFailure(MoviesScene.Failure.Response(error: error))
            }
        }
    }

    func refreshWatchlist(_ request: MoviesScene.RefreshWatchlist.Request) {
        // The details screen this list pushes can change what is saved, and
        // there is no channel back — so the list re-reads on the way in.
        Task { [weak self] in
            guard let self, let saved = try? await fetchWatchlistIDs(), saved != savedIDs else { return }

            // A read that failed leaves the previous marks alone: showing every
            // film as unsaved would be a worse answer than a slightly old one.
            savedIDs = saved
            presentFeed(isNewQuery: false)
        }
    }

    // MARK: - Watchlist

    private func setSaved(_ isSaved: Bool, for movie: Movie) {
        if isSaved {
            savedIDs.insert(movie.id)
        } else {
            savedIDs.remove(movie.id)
        }

        guard let index = feed.index(of: movie.id) else { return }
        presenter.presentItem(MoviesScene.Item.Response(index: index, movie: movie, isSaved: isSaved))
    }

    // MARK: - Loading

    /// `MoviesQuery` is `Hashable` precisely so a query can be compared. Deleting
    /// typed text back to what is already on screen must not reload it.
    private func applyInputs() {
        presentInputs()

        let query: MoviesQuery = if let searchText { .search(searchText) } else { filter.query }
        guard query != feed.query else { return }
        setQuery(query)
    }

    /// Reloading and changing the question are the same operation with a
    /// different argument — a direct consequence of `query` living inside `Feed`.
    private func setQuery(_ query: MoviesQuery) {
        if case .loading(let task) = activity {
            task.cancel()
        }
        activity = .idle
        feed = Feed(query: query)
        presentFeed(isNewQuery: true)

        loadNextPage()
    }

    private func loadNextPage() {
        if case .loading = activity { return }
        guard let page = feed.nextPage else { return }

        activity = .loading(
            Task { [weak self] in
                guard let self else { return }

                // Cancelled while the request flew: another load owns the state
                // now, and the cancellation flag outlives the suspension.
                do throws(AppError) {
                    let result = try await fetchMovies(query: feed.query, page: page)
                    guard !Task.isCancelled else { return }
                    append(result)
                } catch {
                    guard !Task.isCancelled else { return }
                    handle(error)
                }
            }
        )
        presentStatus()
    }

    /// The status goes out after the feed: showing the feed can bring the view
    /// back with a request for the next page, and the status must say so.
    private func append(_ page: Page<Movie>) {
        feed.append(page)
        activity = .idle
        presentFeed(isNewQuery: false)
        presentStatus()
    }

    private func handle(_ error: AppError) {
        if feed.isEmpty {
            // Cancellation lands here too: a cancellation that is not followed by
            // a new load — a system one from URLSession, for instance — would
            // otherwise leave the screen with nothing to show and no way out.
            activity = .failed(error)
            presentStatus()
        } else {
            activity = .idle
            presentStatus()
            // The list already has content: a page error must not replace it,
            // and a cancellation is not worth reporting at all.
            if error != .cancelled {
                presenter.presentFailure(MoviesScene.Failure.Response(error: error))
            }
        }
    }

    // MARK: - Presenting

    private func presentFeed(isNewQuery: Bool) {
        presenter.presentFeed(
            MoviesScene.Feed.Response(movies: feed.movies, savedIDs: savedIDs, isNewQuery: isNewQuery)
        )
    }

    private func presentStatus() {
        let status: MoviesScene.Status.Activity = switch activity {
        case .idle: .idle
        case .loading: .loading
        case .failed(let error): .failed(error)
        }
        let isSearch = if case .search = feed.query { true } else { false }

        presenter.presentStatus(
            MoviesScene.Status.Response(activity: status, isFeedEmpty: feed.isEmpty, isSearch: isSearch)
        )
    }

    private func presentInputs() {
        presenter.presentInputs(
            MoviesScene.Inputs.Response(
                hasSearchText: SearchText(typedSearch) != nil,
                allowsRefinement: filter.allowsRefinement
            )
        )
    }
}
