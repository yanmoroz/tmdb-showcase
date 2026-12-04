import Foundation
import Observation
import DomainKit
import PresentationKit

/// Everything the movies screen knows. What it draws is ``state``, derived on
/// every read.
@Observable
final class MoviesViewModel {
    /// What we are doing.
    ///
    /// The task lives inside the case on purpose: "loading with nothing in
    /// flight" and "a request nobody is waiting on" both become unrepresentable.
    private enum Activity {
        case idle
        case loading(Task<Void, Never>)
        case failed(AppError)
    }

    /// Two rows short of the end.
    private static let loadAheadItems = 6

    private let fetchMovies: any FetchMoviesUseCase
    private let fetchWatchlistIDs: any FetchWatchlistIDsUseCase
    private let addToWatchlist: any AddToWatchlistUseCase
    private let removeFromWatchlist: any RemoveFromWatchlistUseCase
    private let imageURLBuilder: any MovieImageURLBuilder
    private let searchDebouncer = Debouncer(interval: .milliseconds(300))

    private var feed = Feed(query: .popular)
    private var activity: Activity = .idle

    /// The two independent inputs. Each is changed only through a method that
    /// ends in `applyInputs()`, so the query is always recomputed from both.
    private var searchText: SearchText?
    private(set) var filter = MoviesFilter()

    /// The raw field contents, which the debounce leaves `searchText` a beat
    /// behind. Availability is read from here so the controls are never live over
    /// a search that is about to start.
    private var typedSearch = ""

    /// Overlaid onto whatever the feed returned — the flag is deliberately not
    /// a field on `Movie`.
    private var savedIDs: Set<Movie.ID> = []

    private var toast: Toast?

    init(
        fetchMovies: any FetchMoviesUseCase,
        fetchWatchlistIDs: any FetchWatchlistIDsUseCase,
        addToWatchlist: any AddToWatchlistUseCase,
        removeFromWatchlist: any RemoveFromWatchlistUseCase,
        imageURLBuilder: any MovieImageURLBuilder
    ) {
        self.fetchMovies = fetchMovies
        self.fetchWatchlistIDs = fetchWatchlistIDs
        self.addToWatchlist = addToWatchlist
        self.removeFromWatchlist = removeFromWatchlist
        self.imageURLBuilder = imageURLBuilder
    }

    // MARK: - State

    var state: MoviesViewState {
        let hasSearchText = SearchText(typedSearch) != nil

        return MoviesViewState(
            items: feed.movies.map(model(for:)),
            overlay: overlay,
            isLoading: isLoading,
            // A search overrides both, and `/trending` accepts neither genre nor
            // sort, so under either the controls would be there to do nothing.
            isSourceEnabled: !hasSearchText,
            isFilterEnabled: !hasSearchText && filter.allowsRefinement,
            query: feed.query,
            toast: toast
        )
    }

    /// Derived from the two axes rather than assigned by hand: an overlay cannot
    /// cover a non-empty list, because every branch that produces one requires an
    /// empty feed.
    private var overlay: MoviesViewState.Overlay? {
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

    private var isLoading: Bool {
        if case .loading = activity { true } else { false }
    }

    private var isSearching: Bool {
        if case .search = feed.query { true } else { false }
    }

    private func model(for movie: Movie) -> MovieCell.Model {
        MovieCell.Model(
            posterURL: imageURLBuilder.posterURL(path: movie.posterPath),
            title: movie.title,
            year: MovieFormatting.year(movie.releaseDate),
            rating: MovieFormatting.rating(average: movie.voteAverage, count: movie.voteCount),
            isSaved: savedIDs.contains(movie.id)
        )
    }

    // MARK: - Input

    func start() {
        reload()
    }

    func searchTextChanged(_ input: String) {
        typedSearch = input

        searchDebouncer.schedule { [weak self] in
            // The failable init of SearchText *is* the "blank input is no reason
            // to hit the network" rule: nil means fall back to the filter.
            self?.searchText = SearchText(input)
            self?.applyInputs()
        }
    }

    func selectSource(_ source: MoviesFilter.Source) {
        filter.source = source
        applyInputs()
    }

    func applyFilter(_ filter: MoviesFilter) {
        self.filter = filter
        applyInputs()
    }

    func refresh() {
        reload()
    }

    func retry() {
        reload()
    }

    func willDisplayItem(at index: Int) {
        guard index >= feed.count - Self.loadAheadItems else { return }
        loadNextPage()
    }

    func movie(at index: Int) -> Movie? {
        feed.movies.indices.contains(index) ? feed[index] : nil
    }

    // MARK: - Watchlist

    func refreshWatchlist() {
        // The details screen this list pushed can change what is saved, and
        // there is no channel back — so the list re-reads on the way in.
        Task { [weak self] in
            guard let self, let saved = try? await fetchWatchlistIDs(), saved != savedIDs else { return }

            // A read that failed leaves the previous marks alone: showing every
            // film as unsaved would be a worse answer than a slightly old one.
            savedIDs = saved
        }
    }

    func toggleWatchlist(at index: Int) {
        guard let movie = movie(at: index) else { return }
        let wasSaved = savedIDs.contains(movie.id)
        setSaved(!wasSaved, for: movie.id)

        Task { [weak self] in
            guard let self else { return }

            do throws(AppError) {
                if wasSaved {
                    try await removeFromWatchlist(id: movie.id)
                } else {
                    try await addToWatchlist(movie)
                }
            } catch {
                setSaved(wasSaved, for: movie.id)
                toast = Toast(message: error.message)
            }
        }
    }

    private func setSaved(_ isSaved: Bool, for id: Movie.ID) {
        if isSaved {
            savedIDs.insert(id)
        } else {
            savedIDs.remove(id)
        }
    }

    // MARK: - Loading

    /// `MoviesQuery` is `Hashable` precisely so a query can be compared. Deleting
    /// typed text back to what is already on screen must not reload it.
    private func applyInputs() {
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
        loadNextPage()
    }

    private func reload() {
        setQuery(feed.query)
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
                    feed.append(result)
                    activity = .idle
                } catch {
                    guard !Task.isCancelled else { return }
                    handle(error)
                }
            }
        )
    }

    private func handle(_ error: AppError) {
        if feed.isEmpty {
            // Cancellation lands here too: a cancellation that is not followed by
            // a new load — a system one from URLSession, for instance — would
            // otherwise leave the screen with nothing to show and no way out.
            activity = .failed(error)
        } else {
            activity = .idle
            // The list already has content: a page error must not replace it,
            // and a cancellation is not worth reporting at all.
            if error != .cancelled {
                toast = Toast(message: error.message)
            }
        }
    }
}
