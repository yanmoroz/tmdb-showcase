import Foundation
import DomainKit
import PresentationKit

protocol MoviesPresentationLogic {
    func presentFeed(_ response: MoviesScene.Feed.Response)
    func presentItem(_ response: MoviesScene.Item.Response)
    func presentStatus(_ response: MoviesScene.Status.Response)
    func presentInputs(_ response: MoviesScene.Inputs.Response)
    func presentFailure(_ response: MoviesScene.Failure.Response)
}

/// Turns what the interactor reports into what the view draws. It keeps no
/// state: every answer is a function of the response in front of it.
///
/// `viewController` is `weak`: the view owns the interactor that owns this.
final class MoviesPresenter: MoviesPresentationLogic {
    weak var viewController: (any MoviesDisplayLogic)?

    private let imageURLBuilder: any MovieImageURLBuilder

    init(imageURLBuilder: any MovieImageURLBuilder) {
        self.imageURLBuilder = imageURLBuilder
    }

    func presentFeed(_ response: MoviesScene.Feed.Response) {
        viewController?.displayFeed(
            MoviesScene.Feed.ViewModel(
                items: response.movies.map { model(for: $0, isSaved: response.savedIDs.contains($0.id)) },
                scrollsToTop: response.isNewQuery
            )
        )
    }

    func presentItem(_ response: MoviesScene.Item.Response) {
        viewController?.displayItem(
            MoviesScene.Item.ViewModel(
                index: response.index,
                model: model(for: response.movie, isSaved: response.isSaved)
            )
        )
    }

    /// An overlay cannot cover a non-empty list: every branch that produces one
    /// requires an empty feed.
    func presentStatus(_ response: MoviesScene.Status.Response) {
        let overlay: MoviesScene.Status.Overlay?
        let isLoading: Bool

        switch response.activity {
        case .loading:
            overlay = response.isFeedEmpty ? .loading : nil
            isLoading = true
        case .failed(let error):
            // Cancellation is not transient, so isRetryable leaves it out.
            // Retrying is still the only useful action left: nothing was loaded.
            overlay = .failure(message: error.message, retry: error.isRetryable || error == .cancelled)
            isLoading = false
        case .idle:
            overlay = response.isFeedEmpty ? .empty(isSearch: response.isSearch) : nil
            isLoading = false
        }

        viewController?.displayStatus(MoviesScene.Status.ViewModel(overlay: overlay, isLoading: isLoading))
    }

    /// A search overrides both, and `/trending` accepts neither genre nor sort,
    /// so under either the controls would be there to do nothing.
    func presentInputs(_ response: MoviesScene.Inputs.Response) {
        viewController?.displayInputs(
            MoviesScene.Inputs.ViewModel(
                isSourceEnabled: !response.hasSearchText,
                isFilterEnabled: !response.hasSearchText && response.allowsRefinement
            )
        )
    }

    func presentFailure(_ response: MoviesScene.Failure.Response) {
        viewController?.displayFailure(MoviesScene.Failure.ViewModel(message: response.error.message))
    }

    private func model(for movie: Movie, isSaved: Bool) -> MovieCell.Model {
        MovieCell.Model(
            posterURL: imageURLBuilder.posterURL(path: movie.posterPath),
            title: movie.title,
            year: MovieFormatting.year(movie.releaseDate),
            rating: MovieFormatting.rating(average: movie.voteAverage, count: movie.voteCount),
            isSaved: isSaved
        )
    }
}
