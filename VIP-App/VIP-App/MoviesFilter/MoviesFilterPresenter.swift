import Foundation
import DomainKit
import PresentationKit

protocol MoviesFilterPresentationLogic {
    func presentGenres(_ response: MoviesFilterScene.Genres.Response)
    func presentSort(_ response: MoviesFilterScene.Sort.Response)
}

/// Decides each row's title and where the tick sits.
final class MoviesFilterPresenter: MoviesFilterPresentationLogic {
    weak var viewController: (any MoviesFilterDisplayLogic)?

    func presentGenres(_ response: MoviesFilterScene.Genres.Response) {
        let viewModel: MoviesFilterScene.Genres.ViewModel = switch response.catalogue {
        case .loading:
            .loading
        case .failed(let error):
            // As on the movies and details screens: a geo-block returns the same
            // 403 however many times it is asked, so offering the button would be
            // a dead end. Cancellation is not retryable either, but retrying is
            // the only move left when nothing arrived.
            .failure(message: error.message, retry: error.isRetryable || error == .cancelled)
        case .loaded(let options):
            .rows(options.map { FilterRow(title: title(for: $0), isChecked: $0.id == response.selectedID) })
        }
        viewController?.displayGenres(viewModel)
    }

    func presentSort(_ response: MoviesFilterScene.Sort.Response) {
        viewController?.displaySort(
            MoviesFilterScene.Sort.ViewModel(
                rows: MovieSortOption.allCases.map {
                    FilterRow(title: $0.title, isChecked: $0 == response.selected)
                }
            )
        )
    }

    private func title(for option: MoviesFilterScene.GenreOption) -> String {
        switch option {
        case .any: "All"
        case .genre(let genre): genre.name
        }
    }
}
