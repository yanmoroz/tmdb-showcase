import UIKit
import DomainKit
import PresentationKit

protocol MoviesRoutingLogic {
    func routeToFilter()
    func routeToMovieDetails(at index: Int)
}

protocol MoviesDataPassing {
    var dataStore: any MoviesDataStore { get }
}

/// Reads what a destination needs from the data store and opens it.
///
/// `viewController` is `weak`: the view owns this. The destinations come from
/// `CompositionRoot` as factories, so passing data is handing it to one.
final class MoviesRouter: MoviesRoutingLogic, MoviesDataPassing {
    weak var viewController: UIViewController?

    let dataStore: any MoviesDataStore
    private let makeFilter: (MoviesFilter, any MoviesDataStore) -> UIViewController
    private let makeDetails: (Movie) -> UIViewController

    init(
        dataStore: any MoviesDataStore,
        makeFilter: @escaping (MoviesFilter, any MoviesDataStore) -> UIViewController,
        makeDetails: @escaping (Movie) -> UIViewController
    ) {
        self.dataStore = dataStore
        self.makeFilter = makeFilter
        self.makeDetails = makeDetails
    }

    /// The sheet is handed this scene's data store along with the selection: its
    /// router writes the applied filter back there.
    func routeToFilter() {
        guard let viewController, viewController.presentedViewController == nil else { return }

        let filter = makeFilter(dataStore.filter, dataStore)
        viewController.present(UINavigationController(rootViewController: filter), animated: true)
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
