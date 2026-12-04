import DomainKit
import PresentationKit

/// What crosses each boundary of the watchlist scene. Deliberately the same
/// vocabulary as ``MoviesScene`` minus the inputs: it is the same grid and the
/// same cell.
enum WatchlistScene {
    // MARK: - Requests

    /// Every appearance, and Retry.
    enum Load {
        struct Request {}
    }

    enum ToggleWatchlist {
        struct Request {
            let item: Int
        }
    }

    // MARK: - Presentations

    enum Feed {
        struct Response {
            let movies: [Movie]
            let savedIDs: Set<Movie.ID>
        }

        struct ViewModel {
            let items: [MovieCell.Model]
        }
    }

    enum Item {
        struct Response {
            let index: Int
            let movie: Movie
            let isSaved: Bool
        }

        struct ViewModel {
            let index: Int
            let model: MovieCell.Model
        }
    }

    enum Status {
        enum Activity {
            case idle
            case loading
            case loaded
            case failed(AppError)
        }

        struct Response {
            let activity: Activity
            let isEmpty: Bool
        }

        enum Overlay {
            case loading
            case empty
            case failure(message: String, retry: Bool)
        }

        struct ViewModel {
            let overlay: Overlay?
        }
    }

    enum Failure {
        struct Response {
            let error: AppError
        }

        struct ViewModel {
            let message: String
        }
    }
}
