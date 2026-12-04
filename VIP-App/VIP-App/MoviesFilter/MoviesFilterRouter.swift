import UIKit
import PresentationKit

protocol MoviesFilterRoutingLogic {
    func routeBackApplying()
    func routeBack()
}

protocol MoviesFilterDataPassing {
    var dataStore: any MoviesFilterDataStore { get }
}

/// Closes the sheet, and on Apply passes the selection back to the scene that
/// opened it.
///
/// `moviesDataStore` is `weak` and comes through `init`, so it cannot be
/// forgotten; writing `filter` there is what reloads the movies feed.
final class MoviesFilterRouter: MoviesFilterRoutingLogic, MoviesFilterDataPassing {
    weak var viewController: UIViewController?

    let dataStore: any MoviesFilterDataStore
    private weak var moviesDataStore: (any MoviesDataStore)?

    init(dataStore: any MoviesFilterDataStore, moviesDataStore: any MoviesDataStore) {
        self.dataStore = dataStore
        self.moviesDataStore = moviesDataStore
    }

    func routeBackApplying() {
        moviesDataStore?.filter = dataStore.selection
        routeBack()
    }

    func routeBack() {
        viewController?.dismiss(animated: true)
    }
}
