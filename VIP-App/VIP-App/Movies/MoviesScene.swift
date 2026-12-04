import DomainKit
import PresentationKit

/// What crosses each boundary of the movies scene: a `Request` from the view to
/// the interactor, a `Response` from the interactor to the presenter, a
/// `ViewModel` from the presenter to the view.
///
/// Requests and responses are not paired one to one. A reload ends in a new feed
/// and a new status; a toggle ends in an item, and perhaps a failure.
enum MoviesScene {
    // MARK: - Requests

    /// The first load, pull-to-refresh and Retry: the current query, from page one.
    enum Load {
        struct Request {}
    }

    enum Search {
        struct Request {
            let text: String
        }
    }

    enum SelectSource {
        struct Request {
            let source: MoviesFilter.Source
        }
    }

    enum LoadMore {
        struct Request {
            let item: Int
        }
    }

    enum ToggleWatchlist {
        struct Request {
            let item: Int
        }
    }

    enum RefreshWatchlist {
        struct Request {}
    }

    // MARK: - Presentations

    enum Feed {
        struct Response {
            let movies: [Movie]
            let savedIDs: Set<Movie.ID>
            let isNewQuery: Bool
        }

        struct ViewModel {
            let items: [MovieCell.Model]
            let scrollsToTop: Bool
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
            case failed(AppError)
        }

        struct Response {
            let activity: Activity
            let isFeedEmpty: Bool
            let isSearch: Bool
        }

        enum Overlay {
            case loading
            case empty(isSearch: Bool)
            case failure(message: String, retry: Bool)
        }

        struct ViewModel {
            let overlay: Overlay?
            let isLoading: Bool
        }
    }

    enum Inputs {
        struct Response {
            let hasSearchText: Bool
            let allowsRefinement: Bool
        }

        struct ViewModel {
            let isSourceEnabled: Bool
            let isFilterEnabled: Bool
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
