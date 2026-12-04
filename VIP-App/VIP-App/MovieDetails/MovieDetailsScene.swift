import DomainKit
import PresentationKit

/// What crosses each boundary of the details card.
enum MovieDetailsScene {
    // MARK: - Requests

    /// The first load, and Retry.
    enum Load {
        struct Request {}
    }

    enum ToggleWatchlist {
        struct Request {}
    }

    // MARK: - Presentations

    enum Card {
        struct Response {
            let movie: Movie
            let details: MovieDetails?
        }

        struct ViewModel {
            let card: MovieDetailsModel
        }
    }

    enum Saved {
        struct Response {
            let isSaved: Bool
        }

        struct ViewModel {
            let imageName: String
            let accessibilityLabel: String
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
        }

        /// Additive, never an overlay, and nothing here can blank the card: the
        /// screen is seeded with the `Movie` the list already holds, so there is
        /// always something on it and a failure must not replace it.
        enum ViewModel {
            case hidden
            case loading
            case failure(message: String, retry: Bool)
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
