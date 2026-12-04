import Foundation
import Observation
import DomainKit
import PresentationKit

/// Seeded with the `Movie` the list already holds, so the screen is never blank:
/// title, artwork, year, rating and overview are on screen before `/movie/{id}`
/// is asked, and the rest appears when it answers.
@Observable
final class MovieDetailsViewModel {
    private enum Details {
        case idle
        case loading(Task<Void, Never>)
        case loaded(MovieDetails)
        case failed(AppError)
    }

    private let movie: Movie
    private let fetchDetails: any FetchMovieDetailsUseCase
    private let fetchWatchlistIDs: any FetchWatchlistIDsUseCase
    private let addToWatchlist: any AddToWatchlistUseCase
    private let removeFromWatchlist: any RemoveFromWatchlistUseCase
    private let imageURLBuilder: any MovieImageURLBuilder

    private var details: Details = .idle
    private var isSaved = false
    private var toast: Toast?

    init(
        movie: Movie,
        fetchDetails: any FetchMovieDetailsUseCase,
        fetchWatchlistIDs: any FetchWatchlistIDsUseCase,
        addToWatchlist: any AddToWatchlistUseCase,
        removeFromWatchlist: any RemoveFromWatchlistUseCase,
        imageURLBuilder: any MovieImageURLBuilder
    ) {
        self.movie = movie
        self.fetchDetails = fetchDetails
        self.fetchWatchlistIDs = fetchWatchlistIDs
        self.addToWatchlist = addToWatchlist
        self.removeFromWatchlist = removeFromWatchlist
        self.imageURLBuilder = imageURLBuilder
    }

    var title: String { movie.title }

    // MARK: - State

    var state: MovieDetailsViewState {
        MovieDetailsViewState(
            card: MovieDetailsModel(movie: movie, details: loadedDetails, imageURLBuilder: imageURLBuilder),
            isSaved: isSaved,
            status: status,
            toast: toast
        )
    }

    private var loadedDetails: MovieDetails? {
        if case .loaded(let details) = details { details } else { nil }
    }

    private var status: MovieDetailsViewState.Status? {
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

    // MARK: - Input

    func start() {
        load()
        loadWatchlistState()
    }

    func retry() {
        load()
    }

    /// The seeded `Movie` is what gets saved, so this works before
    /// `/movie/{id}` answers — and offline, where it may never answer.
    func toggleWatchlist() {
        let wasSaved = isSaved
        isSaved = !wasSaved

        Task { [weak self] in
            guard let self else { return }

            do throws(AppError) {
                if wasSaved {
                    try await removeFromWatchlist(id: movie.id)
                } else {
                    try await addToWatchlist(movie)
                }
            } catch {
                isSaved = wasSaved
                toast = Toast(message: error.message)
            }
        }
    }

    // MARK: - Loading

    private func loadWatchlistState() {
        Task { [weak self] in
            guard let self, let saved = try? await fetchWatchlistIDs() else { return }
            isSaved = saved.contains(movie.id)
        }
    }

    private func load() {
        if case .loading(let task) = details {
            task.cancel()
        }

        details = .loading(
            Task { [weak self] in
                guard let self else { return }

                do throws(AppError) {
                    let loaded = try await fetchDetails(id: movie.id)
                    guard !Task.isCancelled else { return }
                    details = .loaded(loaded)
                } catch {
                    guard !Task.isCancelled else { return }
                    details = .failed(error)
                }
            }
        )
    }
}
