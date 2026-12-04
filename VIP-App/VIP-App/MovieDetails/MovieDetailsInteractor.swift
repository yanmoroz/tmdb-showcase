import Foundation
import DomainKit

protocol MovieDetailsBusinessLogic {
    func load(_ request: MovieDetailsScene.Load.Request)
    func toggleWatchlist(_ request: MovieDetailsScene.ToggleWatchlist.Request)
}

/// Seeded with the `Movie` the list already holds, so the card is never blank:
/// title, artwork, year, rating and overview are on screen before `/movie/{id}`
/// is asked, and the rest appears when it answers.
final class MovieDetailsInteractor: MovieDetailsBusinessLogic {
    private enum Details {
        case idle
        case loading(Task<Void, Never>)
        case loaded(MovieDetails)
        case failed(AppError)
    }

    private let presenter: any MovieDetailsPresentationLogic
    private let movie: Movie
    private let fetchDetails: any FetchMovieDetailsUseCase
    private let fetchWatchlistIDs: any FetchWatchlistIDsUseCase
    private let addToWatchlist: any AddToWatchlistUseCase
    private let removeFromWatchlist: any RemoveFromWatchlistUseCase

    private var details: Details = .idle
    private var isSaved = false

    init(
        presenter: any MovieDetailsPresentationLogic,
        movie: Movie,
        fetchDetails: any FetchMovieDetailsUseCase,
        fetchWatchlistIDs: any FetchWatchlistIDsUseCase,
        addToWatchlist: any AddToWatchlistUseCase,
        removeFromWatchlist: any RemoveFromWatchlistUseCase
    ) {
        self.presenter = presenter
        self.movie = movie
        self.fetchDetails = fetchDetails
        self.fetchWatchlistIDs = fetchWatchlistIDs
        self.addToWatchlist = addToWatchlist
        self.removeFromWatchlist = removeFromWatchlist
    }

    deinit {
        if case .loading(let task) = details {
            task.cancel()
        }
    }

    // MARK: - MovieDetailsBusinessLogic

    /// The watchlist state is read only on the first load; Retry is about the
    /// details, which are all that can have failed.
    func load(_ request: MovieDetailsScene.Load.Request) {
        if case .idle = details {
            presentSaved()
            loadWatchlistState()
        }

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
                    presentCard()
                } catch {
                    guard !Task.isCancelled else { return }
                    details = .failed(error)
                }
                presentStatus()
            }
        )
        presentCard()
        presentStatus()
    }

    /// The seeded `Movie` is what gets saved, so this works before
    /// `/movie/{id}` answers — and offline, where it may never answer.
    func toggleWatchlist(_ request: MovieDetailsScene.ToggleWatchlist.Request) {
        let wasSaved = isSaved
        setSaved(!wasSaved)

        Task { [weak self] in
            guard let self else { return }

            do throws(AppError) {
                if wasSaved {
                    try await removeFromWatchlist(id: movie.id)
                } else {
                    try await addToWatchlist(movie)
                }
            } catch {
                setSaved(wasSaved)
                presenter.presentFailure(MovieDetailsScene.Failure.Response(error: error))
            }
        }
    }

    // MARK: - Watchlist

    private func loadWatchlistState() {
        Task { [weak self] in
            guard let self, let saved = try? await fetchWatchlistIDs() else { return }
            setSaved(saved.contains(movie.id))
        }
    }

    private func setSaved(_ isSaved: Bool) {
        self.isSaved = isSaved
        presentSaved()
    }

    // MARK: - Presenting

    private func presentCard() {
        let loaded: MovieDetails? = if case .loaded(let details) = details { details } else { nil }
        presenter.presentCard(MovieDetailsScene.Card.Response(movie: movie, details: loaded))
    }

    private func presentSaved() {
        presenter.presentSaved(MovieDetailsScene.Saved.Response(isSaved: isSaved))
    }

    private func presentStatus() {
        let activity: MovieDetailsScene.Status.Activity = switch details {
        case .idle: .idle
        case .loading: .loading
        case .loaded: .loaded
        case .failed(let error): .failed(error)
        }
        presenter.presentStatus(MovieDetailsScene.Status.Response(activity: activity))
    }
}
