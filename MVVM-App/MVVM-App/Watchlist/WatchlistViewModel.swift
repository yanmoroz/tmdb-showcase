import Foundation
import Observation
import DomainKit
import PresentationKit

/// The films the reader saved, newest first.
///
/// Everything listed here is saved, so the cell's bookmark is always filled and
/// tapping one un-saves.
@Observable
final class WatchlistViewModel {
    private enum Saved {
        case idle
        case loading(Task<Void, Never>)
        case loaded([Movie])
        case failed(AppError)
    }

    private let fetchWatchlist: any FetchWatchlistUseCase
    private let addToWatchlist: any AddToWatchlistUseCase
    private let removeFromWatchlist: any RemoveFromWatchlistUseCase
    private let imageURLBuilder: any MovieImageURLBuilder

    private var saved: Saved = .idle

    /// Un-saving leaves the row in place until the next appearance, so which
    /// films are still saved has to be tracked apart from which are listed.
    private var savedIDs: Set<Movie.ID> = []

    private var toast: Toast?

    private var movies: [Movie] {
        if case .loaded(let movies) = saved { movies } else { [] }
    }

    init(
        fetchWatchlist: any FetchWatchlistUseCase,
        addToWatchlist: any AddToWatchlistUseCase,
        removeFromWatchlist: any RemoveFromWatchlistUseCase,
        imageURLBuilder: any MovieImageURLBuilder
    ) {
        self.fetchWatchlist = fetchWatchlist
        self.addToWatchlist = addToWatchlist
        self.removeFromWatchlist = removeFromWatchlist
        self.imageURLBuilder = imageURLBuilder
    }

    // MARK: - State

    var state: WatchlistViewState {
        WatchlistViewState(
            items: movies.map(model(for:)),
            overlay: overlay,
            toast: toast
        )
    }

    private var overlay: WatchlistViewState.Overlay? {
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

    /// Saving happens on the other tab and on the details screen, and there is no
    /// channel back — so the view calls this every time it appears.
    func load() {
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
            }
        )
    }

    func retry() {
        load()
    }

    func movie(at index: Int) -> Movie? {
        movies.indices.contains(index) ? movies[index] : nil
    }

    /// Un-saving does not drop the row: the mark empties and the film goes on the
    /// next appearance. A mis-tap is then undone in place, and nothing has to
    /// reconcile a delete against a grid being scrolled.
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
}
