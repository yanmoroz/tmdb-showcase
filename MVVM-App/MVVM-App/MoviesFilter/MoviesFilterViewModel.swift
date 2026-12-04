import Foundation
import Observation
import DomainKit
import PresentationKit

/// Owns the genre catalogue itself: the movies screen knows only the chosen
/// `Genre.ID`, so nobody pays for this request unless the filter is opened.
@Observable
final class MoviesFilterViewModel {
    private enum Catalogue {
        case loading(Task<Void, Never>)
        case loaded([GenreRow])
        case failed(AppError)
    }

    /// "Any genre" is a case rather than an absent `Genre`: it is a row the
    /// interface offers, not a domain value that failed to arrive.
    private enum GenreRow {
        case any
        case genre(Genre)

        var title: String {
            switch self {
            case .any: "All"
            case .genre(let genre): genre.name
            }
        }

        var id: Genre.ID? {
            switch self {
            case .any: nil
            case .genre(let genre): genre.id
            }
        }
    }

    private let fetchGenres: any FetchGenresUseCase
    private let onApply: (MoviesFilter) -> Void

    private var selection: MoviesFilter
    private var catalogue: Catalogue = .loaded([.any])

    init(
        fetchGenres: any FetchGenresUseCase,
        selection: MoviesFilter,
        onApply: @escaping (MoviesFilter) -> Void
    ) {
        self.fetchGenres = fetchGenres
        self.selection = selection
        self.onApply = onApply
    }

    // MARK: - State

    var state: MoviesFilterViewState {
        MoviesFilterViewState(
            genres: genres,
            sortRows: MovieSortOption.allCases.map {
                FilterRow(title: $0.title, isChecked: $0 == selection.sort)
            }
        )
    }

    private var genres: MoviesFilterViewState.Genres {
        switch catalogue {
        case .loading:
            .loading
        case .failed(let error):
            // As on the movies and details screens: a geo-block returns the same
            // 403 however many times it is asked, so offering the button would be
            // a dead end. Cancellation is not retryable either, but retrying is
            // the only move left when nothing arrived.
            .failure(message: error.message, retry: error.isRetryable || error == .cancelled)
        case .loaded(let rows):
            .rows(rows.map { FilterRow(title: $0.title, isChecked: $0.id == selection.genreID) })
        }
    }

    private var genreRows: [GenreRow] {
        if case .loaded(let rows) = catalogue { rows } else { [] }
    }

    // MARK: - Input

    func start() {
        loadCatalogue()
    }

    func selectGenre(at index: Int) {
        guard genreRows.indices.contains(index) else { return }
        selection.genreID = genreRows[index].id
    }

    func selectSort(at index: Int) {
        guard MovieSortOption.allCases.indices.contains(index) else { return }
        selection.sort = MovieSortOption.allCases[index]
    }

    func retry() {
        loadCatalogue()
    }

    func apply() {
        onApply(selection)
    }

    // MARK: - Catalogue

    private func loadCatalogue() {
        if case .loading(let task) = catalogue {
            task.cancel()
        }

        catalogue = .loading(
            Task { [weak self] in
                guard let self else { return }

                do throws(AppError) {
                    let genres = try await fetchGenres()
                    guard !Task.isCancelled else { return }
                    catalogue = .loaded([.any] + genres.map(GenreRow.genre))
                } catch {
                    guard !Task.isCancelled else { return }
                    catalogue = .failed(error)
                }
            }
        )
    }
}
