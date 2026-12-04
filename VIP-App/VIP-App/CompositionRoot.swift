import DataKit
import DomainKit
import PresentationKit
import UIKit

/// Where every scene is assembled — Clean Swift's configurator, one method per
/// scene, gathered in one type.
///
/// A named type rather than a method on the scene delegate, for the reason
/// MVC-App gives: it takes repositories rather than building them, so opening a
/// store stays the scene delegate's business and this can be exercised without
/// touching the disk.
///
/// A scene is built from the end of its cycle back to the start: presenter,
/// interactor, router, view. The two back-references, `presenter.viewController`
/// and `router.viewController`, are `weak` and assigned last; either one
/// forgotten leaves a scene that builds and then never draws, or never leads
/// anywhere.
enum CompositionRoot {
    static func makeTabBar(
        movies: any MoviesRepository,
        genres: any GenresRepository,
        watchlist: any WatchlistRepository,
        imageURLBuilder: any MovieImageURLBuilder
    ) -> UITabBarController {
        let tabBar = UITabBarController()
        tabBar.viewControllers = [
            makeMovies(movies: movies, genres: genres, watchlist: watchlist, imageURLBuilder: imageURLBuilder),
            makeWatchlist(movies: movies, watchlist: watchlist, imageURLBuilder: imageURLBuilder),
        ]
        return tabBar
    }

    /// Each tab owns its navigation controller: a router pushes details only
    /// while its screen is the top of the stack, which only holds per stack.
    static func makeMovies(
        movies: any MoviesRepository,
        genres: any GenresRepository,
        watchlist: any WatchlistRepository,
        imageURLBuilder: any MovieImageURLBuilder
    ) -> UINavigationController {
        let presenter = MoviesPresenter(imageURLBuilder: imageURLBuilder)
        let interactor = MoviesInteractor(
            presenter: presenter,
            fetchMovies: FetchMovies(repository: movies),
            fetchWatchlistIDs: FetchWatchlistIDs(repository: watchlist),
            addToWatchlist: AddToWatchlist(repository: watchlist),
            removeFromWatchlist: RemoveFromWatchlist(repository: watchlist)
        )
        let router = MoviesRouter(
            dataStore: interactor,
            makeFilter: { selection, moviesDataStore in
                makeMoviesFilter(
                    fetchGenres: FetchGenres(repository: genres),
                    selection: selection,
                    moviesDataStore: moviesDataStore
                )
            },
            makeDetails: { movie in
                makeMovieDetails(
                    movie: movie,
                    movies: movies,
                    watchlist: watchlist,
                    imageURLBuilder: imageURLBuilder
                )
            }
        )
        let view = MoviesViewController(interactor: interactor, router: router)

        presenter.viewController = view
        router.viewController = view
        view.tabBarItem = UITabBarItem(title: "Movies", image: UIImage(systemName: "film"), tag: 0)

        return UINavigationController(rootViewController: view)
    }

    static func makeWatchlist(
        movies: any MoviesRepository,
        watchlist: any WatchlistRepository,
        imageURLBuilder: any MovieImageURLBuilder
    ) -> UINavigationController {
        let presenter = WatchlistPresenter(imageURLBuilder: imageURLBuilder)
        let interactor = WatchlistInteractor(
            presenter: presenter,
            fetchWatchlist: FetchWatchlist(repository: watchlist),
            addToWatchlist: AddToWatchlist(repository: watchlist),
            removeFromWatchlist: RemoveFromWatchlist(repository: watchlist)
        )
        let router = WatchlistRouter(
            dataStore: interactor,
            makeDetails: { movie in
                makeMovieDetails(
                    movie: movie,
                    movies: movies,
                    watchlist: watchlist,
                    imageURLBuilder: imageURLBuilder
                )
            }
        )
        let view = WatchlistViewController(interactor: interactor, router: router)

        presenter.viewController = view
        router.viewController = view
        view.tabBarItem = UITabBarItem(title: "Watchlist", image: UIImage(systemName: "bookmark"), tag: 1)

        return UINavigationController(rootViewController: view)
    }

    static func makeMoviesFilter(
        fetchGenres: any FetchGenresUseCase,
        selection: MoviesFilter,
        moviesDataStore: any MoviesDataStore
    ) -> UIViewController {
        let presenter = MoviesFilterPresenter()
        let interactor = MoviesFilterInteractor(
            presenter: presenter,
            fetchGenres: fetchGenres,
            selection: selection
        )
        let router = MoviesFilterRouter(dataStore: interactor, moviesDataStore: moviesDataStore)
        let view = MoviesFilterViewController(interactor: interactor, router: router)

        presenter.viewController = view
        router.viewController = view
        return view
    }

    /// No router: the card leads nowhere.
    static func makeMovieDetails(
        movie: Movie,
        movies: any MoviesRepository,
        watchlist: any WatchlistRepository,
        imageURLBuilder: any MovieImageURLBuilder
    ) -> UIViewController {
        let presenter = MovieDetailsPresenter(imageURLBuilder: imageURLBuilder)
        let interactor = MovieDetailsInteractor(
            presenter: presenter,
            movie: movie,
            fetchDetails: FetchMovieDetails(repository: movies),
            fetchWatchlistIDs: FetchWatchlistIDs(repository: watchlist),
            addToWatchlist: AddToWatchlist(repository: watchlist),
            removeFromWatchlist: RemoveFromWatchlist(repository: watchlist)
        )
        let view = MovieDetailsViewController(interactor: interactor)

        presenter.viewController = view
        return view
    }
}
