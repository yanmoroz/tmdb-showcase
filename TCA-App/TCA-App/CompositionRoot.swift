import ComposableArchitecture
import DataKit
import DomainKit

/// The live value of every dependency the features read, and the stores behind
/// them — what `SceneDelegate` and `CompositionRoot` share between them in the
/// UIKit apps.
///
/// The repositories are built once, the first time any feature reads a
/// dependency. A feature never sees this type: it reads use cases through
/// `@Dependency`.
nonisolated enum CompositionRoot {
    struct Repositories: Sendable {
        let movies: any MoviesRepository
        let genres: any GenresRepository
        let watchlist: any WatchlistRepository
        let imageURLBuilder: any MovieImageURLBuilder
    }

    static let live: Repositories = {
        let configuration = AppConfig.tmdb

        var movies: any MoviesRepository = TMDBMoviesRepository(configuration: configuration)
        var genres: any GenresRepository = TMDBGenresRepository(configuration: configuration)

        // Unlike the cache, a watchlist that will not open is not something to
        // run silently without: the stand-in reports the failure when the reader
        // actually tries to save.
        var watchlist: any WatchlistRepository = UnavailableWatchlistRepository()
        if let stored = SwiftDataWatchlistRepository() {
            watchlist = stored
        }

        // A store that will not open leaves the app running uncached rather than
        // not running at all.
        if let cache = MovieCache() {
            movies = CachingMoviesRepository(wrapping: movies, cache: cache)
            genres = CachingGenresRepository(wrapping: genres, cache: cache)
        }

        return Repositories(
            movies: movies,
            genres: genres,
            watchlist: watchlist,
            imageURLBuilder: TMDBImageURLBuilder(configuration: configuration)
        )
    }()
}

// MARK: - Dependency keys

private nonisolated enum FetchMoviesKey: DependencyKey {
    static let liveValue: any FetchMoviesUseCase = FetchMovies(repository: CompositionRoot.live.movies)
}

private nonisolated enum FetchGenresKey: DependencyKey {
    static let liveValue: any FetchGenresUseCase = FetchGenres(repository: CompositionRoot.live.genres)
}

private nonisolated enum FetchMovieDetailsKey: DependencyKey {
    static let liveValue: any FetchMovieDetailsUseCase = FetchMovieDetails(repository: CompositionRoot.live.movies)
}

private nonisolated enum FetchWatchlistKey: DependencyKey {
    static let liveValue: any FetchWatchlistUseCase = FetchWatchlist(repository: CompositionRoot.live.watchlist)
}

private nonisolated enum FetchWatchlistIDsKey: DependencyKey {
    static let liveValue: any FetchWatchlistIDsUseCase = FetchWatchlistIDs(repository: CompositionRoot.live.watchlist)
}

private nonisolated enum AddToWatchlistKey: DependencyKey {
    static let liveValue: any AddToWatchlistUseCase = AddToWatchlist(repository: CompositionRoot.live.watchlist)
}

private nonisolated enum RemoveFromWatchlistKey: DependencyKey {
    static let liveValue: any RemoveFromWatchlistUseCase = RemoveFromWatchlist(repository: CompositionRoot.live.watchlist)
}

private nonisolated enum ImageURLBuilderKey: DependencyKey {
    static let liveValue: any MovieImageURLBuilder = CompositionRoot.live.imageURLBuilder
}

// Read-only: nothing in the app replaces a live value.
extension DependencyValues {
    nonisolated var fetchMovies: any FetchMoviesUseCase { self[FetchMoviesKey.self] }
    nonisolated var fetchGenres: any FetchGenresUseCase { self[FetchGenresKey.self] }
    nonisolated var fetchMovieDetails: any FetchMovieDetailsUseCase { self[FetchMovieDetailsKey.self] }
    nonisolated var fetchWatchlist: any FetchWatchlistUseCase { self[FetchWatchlistKey.self] }
    nonisolated var fetchWatchlistIDs: any FetchWatchlistIDsUseCase { self[FetchWatchlistIDsKey.self] }
    nonisolated var addToWatchlist: any AddToWatchlistUseCase { self[AddToWatchlistKey.self] }
    nonisolated var removeFromWatchlist: any RemoveFromWatchlistUseCase { self[RemoveFromWatchlistKey.self] }
    nonisolated var imageURLBuilder: any MovieImageURLBuilder { self[ImageURLBuilderKey.self] }
}
