import Foundation
import DomainKit
import PresentationKit

protocol WatchlistPresentationLogic {
    func presentFeed(_ response: WatchlistScene.Feed.Response)
    func presentItem(_ response: WatchlistScene.Item.Response)
    func presentStatus(_ response: WatchlistScene.Status.Response)
    func presentFailure(_ response: WatchlistScene.Failure.Response)
}

final class WatchlistPresenter: WatchlistPresentationLogic {
    weak var viewController: (any WatchlistDisplayLogic)?

    private let imageURLBuilder: any MovieImageURLBuilder

    init(imageURLBuilder: any MovieImageURLBuilder) {
        self.imageURLBuilder = imageURLBuilder
    }

    func presentFeed(_ response: WatchlistScene.Feed.Response) {
        viewController?.displayFeed(
            WatchlistScene.Feed.ViewModel(
                items: response.movies.map { model(for: $0, isSaved: response.savedIDs.contains($0.id)) }
            )
        )
    }

    func presentItem(_ response: WatchlistScene.Item.Response) {
        viewController?.displayItem(
            WatchlistScene.Item.ViewModel(
                index: response.index,
                model: model(for: response.movie, isSaved: response.isSaved)
            )
        )
    }

    func presentStatus(_ response: WatchlistScene.Status.Response) {
        let overlay: WatchlistScene.Status.Overlay? = switch response.activity {
        case .loading where response.isEmpty:
            .loading
        case .failed(let error):
            .failure(message: error.message, retry: error.isRetryable)
        case .loaded where response.isEmpty:
            .empty
        default:
            nil
        }
        viewController?.displayStatus(WatchlistScene.Status.ViewModel(overlay: overlay))
    }

    func presentFailure(_ response: WatchlistScene.Failure.Response) {
        viewController?.displayFailure(WatchlistScene.Failure.ViewModel(message: response.error.message))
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
