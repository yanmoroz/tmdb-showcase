import UIKit
import DomainKit

protocol WatchlistRoutingLogic {
    func routeToMovieDetails(at index: Int)
}

protocol WatchlistDataPassing {
    var dataStore: any WatchlistDataStore { get }
}

/// Pushes the card from the second tab. The same push as ``MoviesRouter``'s,
/// against a different data store.
final class WatchlistRouter: WatchlistRoutingLogic, WatchlistDataPassing {
    weak var viewController: UIViewController?

    let dataStore: any WatchlistDataStore
    private let makeDetails: (Movie) -> UIViewController

    init(dataStore: any WatchlistDataStore, makeDetails: @escaping (Movie) -> UIViewController) {
        self.dataStore = dataStore
        self.makeDetails = makeDetails
    }

    func routeToMovieDetails(at index: Int) {
        guard
            dataStore.movies.indices.contains(index),
            let viewController,
            let navigation = viewController.navigationController,
            navigation.topViewController === viewController
        else { return }

        navigation.pushViewController(makeDetails(dataStore.movies[index]), animated: true)
    }
}
