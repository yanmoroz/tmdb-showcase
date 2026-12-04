import Foundation
import DomainKit
import PresentationKit

protocol MoviesFilterBusinessLogic {
    func loadGenres(_ request: MoviesFilterScene.LoadGenres.Request)
    func selectGenre(_ request: MoviesFilterScene.SelectGenre.Request)
    func selectSort(_ request: MoviesFilterScene.SelectSort.Request)
}

protocol MoviesFilterDataStore: AnyObject {
    var selection: MoviesFilter { get }
}

/// Owns the genre catalogue itself: the movies scene knows only the chosen
/// `Genre.ID`, so nobody pays for this request unless the filter is opened.
///
/// It never applies anything. Handing the selection back is data passing, which
/// is the router's job.
final class MoviesFilterInteractor: MoviesFilterBusinessLogic, MoviesFilterDataStore {
    private enum Catalogue {
        case loading(Task<Void, Never>)
        case loaded([MoviesFilterScene.GenreOption])
        case failed(AppError)
    }

    private let presenter: any MoviesFilterPresentationLogic
    private let fetchGenres: any FetchGenresUseCase

    private(set) var selection: MoviesFilter
    private var catalogue: Catalogue = .loaded([.any])

    init(
        presenter: any MoviesFilterPresentationLogic,
        fetchGenres: any FetchGenresUseCase,
        selection: MoviesFilter
    ) {
        self.presenter = presenter
        self.fetchGenres = fetchGenres
        self.selection = selection
    }

    deinit {
        if case .loading(let task) = catalogue {
            task.cancel()
        }
    }

    // MARK: - MoviesFilterBusinessLogic

    func loadGenres(_ request: MoviesFilterScene.LoadGenres.Request) {
        if case .loading(let task) = catalogue {
            task.cancel()
        }

        catalogue = .loading(
            Task { [weak self] in
                guard let self else { return }

                do throws(AppError) {
                    let genres = try await fetchGenres()
                    guard !Task.isCancelled else { return }
                    catalogue = .loaded([.any] + genres.map(MoviesFilterScene.GenreOption.genre))
                } catch {
                    guard !Task.isCancelled else { return }
                    catalogue = .failed(error)
                }
                presentGenres()
            }
        )
        presentGenres()
        presentSort()
    }

    func selectGenre(_ request: MoviesFilterScene.SelectGenre.Request) {
        guard case .loaded(let options) = catalogue, options.indices.contains(request.index) else { return }
        selection.genreID = options[request.index].id
        presentGenres()
    }

    func selectSort(_ request: MoviesFilterScene.SelectSort.Request) {
        guard MovieSortOption.allCases.indices.contains(request.index) else { return }
        selection.sort = MovieSortOption.allCases[request.index]
        presentSort()
    }

    // MARK: - Presenting

    private func presentGenres() {
        let response: MoviesFilterScene.Genres.Catalogue = switch catalogue {
        case .loading: .loading
        case .loaded(let options): .loaded(options)
        case .failed(let error): .failed(error)
        }
        presenter.presentGenres(
            MoviesFilterScene.Genres.Response(catalogue: response, selectedID: selection.genreID)
        )
    }

    private func presentSort() {
        presenter.presentSort(MoviesFilterScene.Sort.Response(selected: selection.sort))
    }
}
