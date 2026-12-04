import Foundation
import DomainKit
import PresentationKit

protocol MovieDetailsPresentationLogic {
    func presentCard(_ response: MovieDetailsScene.Card.Response)
    func presentSaved(_ response: MovieDetailsScene.Saved.Response)
    func presentStatus(_ response: MovieDetailsScene.Status.Response)
    func presentFailure(_ response: MovieDetailsScene.Failure.Response)
}

final class MovieDetailsPresenter: MovieDetailsPresentationLogic {
    weak var viewController: (any MovieDetailsDisplayLogic)?

    private let imageURLBuilder: any MovieImageURLBuilder

    init(imageURLBuilder: any MovieImageURLBuilder) {
        self.imageURLBuilder = imageURLBuilder
    }

    func presentCard(_ response: MovieDetailsScene.Card.Response) {
        viewController?.displayCard(
            MovieDetailsScene.Card.ViewModel(
                card: MovieDetailsModel(
                    movie: response.movie,
                    details: response.details,
                    imageURLBuilder: imageURLBuilder
                )
            )
        )
    }

    func presentSaved(_ response: MovieDetailsScene.Saved.Response) {
        viewController?.displaySaved(
            MovieDetailsScene.Saved.ViewModel(
                imageName: response.isSaved ? "bookmark.fill" : "bookmark",
                accessibilityLabel: response.isSaved ? "Remove from watchlist" : "Add to watchlist"
            )
        )
    }

    func presentStatus(_ response: MovieDetailsScene.Status.Response) {
        let viewModel: MovieDetailsScene.Status.ViewModel = switch response.activity {
        case .idle, .loaded:
            .hidden
        case .loading:
            .loading
        case .failed(let error):
            // Same reasoning as the movies screen: cancellation is not
            // retryable, but retrying is the only move left when nothing
            // arrived.
            .failure(message: error.message, retry: error.isRetryable || error == .cancelled)
        }
        viewController?.displayStatus(viewModel)
    }

    func presentFailure(_ response: MovieDetailsScene.Failure.Response) {
        viewController?.displayFailure(MovieDetailsScene.Failure.ViewModel(message: response.error.message))
    }
}
