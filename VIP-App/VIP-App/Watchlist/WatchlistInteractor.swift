import Foundation
import DomainKit

protocol WatchlistBusinessLogic {
    func load(_ request: WatchlistScene.Load.Request)
    func toggleWatchlist(_ request: WatchlistScene.ToggleWatchlist.Request)
}

protocol WatchlistDataStore: AnyObject {
    var movies: [Movie] { get }
}

/// The films the reader saved, newest first.
///
/// Everything listed here is saved, so the cell's bookmark is always filled and
/// tapping one un-saves.
final class WatchlistInteractor: WatchlistBusinessLogic, WatchlistDataStore {
    private enum Saved {
        case idle
        case loading(Task<Void, Never>)
        case loaded([Movie])
        case failed(AppError)
    }

    private let presenter: any WatchlistPresentationLogic
    private let fetchWatchlist: any FetchWatchlistUseCase
    private let addToWatchlist: any AddToWatchlistUseCase
    private let removeFromWatchlist: any RemoveFromWatchlistUseCase

    private var saved: Saved = .idle

    /// Un-saving leaves the row in place until the next appearance, so which
    /// films are still saved has to be tracked apart from which are listed.
    private var savedIDs: Set<Movie.ID> = []

    var movies: [Movie] {
        if case .loaded(let movies) = saved { movies } else { [] }
    }

    init(
        presenter: any WatchlistPresentationLogic,
        fetchWatchlist: any FetchWatchlistUseCase,
        addToWatchlist: any AddToWatchlistUseCase,
        removeFromWatchlist: any RemoveFromWatchlistUseCase
    ) {
        self.presenter = presenter
        self.fetchWatchlist = fetchWatchlist
        self.addToWatchlist = addToWatchlist
        self.removeFromWatchlist = removeFromWatchlist
    }

    deinit {
        if case .loading(let task) = saved {
            task.cancel()
        }
    }

    // MARK: - WatchlistBusinessLogic

    /// Saving happens on the other tab and on the details screen, and there is no
    /// channel back — so the view asks for this every time it appears.
    func load(_ request: WatchlistScene.Load.Request) {
        if case .loading(let task) = saved {
            task.cancel()
        }

        saved = .loading(
            Task { [weak self] in
                guard let self else { return }

                do throws(AppError) {
                    let movies = try await fetchWatchlist()
                    guard !Task.isCancelled else { return }
                    savedIDs = Set(movies.map(\.id))
                    saved = .loaded(movies)
                } catch {
                    guard !Task.isCancelled else { return }
                    saved = .failed(error)
                }
                presentFeed()
            }
        )
        presentFeed()
    }

    /// Un-saving does not drop the row: the mark empties and the film goes on the
    /// next appearance. A mis-tap is then undone in place, and nothing has to
    /// reconcile a delete against a grid being scrolled.
    func toggleWatchlist(_ request: WatchlistScene.ToggleWatchlist.Request) {
        guard movies.indices.contains(request.item) else { return }
        let movie = movies[request.item]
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
                presenter.presentFailure(WatchlistScene.Failure.Response(error: error))
            }
        }
    }

    private func setSaved(_ isSaved: Bool, for movie: Movie) {
        if isSaved {
            savedIDs.insert(movie.id)
        } else {
            savedIDs.remove(movie.id)
        }

        guard let index = movies.firstIndex(where: { $0.id == movie.id }) else { return }
        presenter.presentItem(WatchlistScene.Item.Response(index: index, movie: movie, isSaved: isSaved))
    }

    // MARK: - Presenting

    private func presentFeed() {
        presenter.presentFeed(WatchlistScene.Feed.Response(movies: movies, savedIDs: savedIDs))

        let activity: WatchlistScene.Status.Activity = switch saved {
        case .idle: .idle
        case .loading: .loading
        case .loaded: .loaded
        case .failed(let error): .failed(error)
        }
        presenter.presentStatus(WatchlistScene.Status.Response(activity: activity, isEmpty: movies.isEmpty))
    }
}
