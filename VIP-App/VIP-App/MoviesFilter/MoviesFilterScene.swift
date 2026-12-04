import DomainKit
import PresentationKit

/// What crosses each boundary of the filter sheet.
enum MoviesFilterScene {
    /// "Any genre" is a case rather than an absent `Genre`: it is a row the
    /// interface offers, not a domain value that failed to arrive. It lives here
    /// because both sides index into the same list — the interactor to select,
    /// the presenter to draw.
    enum GenreOption {
        case any
        case genre(Genre)

        var id: Genre.ID? {
            switch self {
            case .any: nil
            case .genre(let genre): genre.id
            }
        }
    }

    // MARK: - Requests

    /// The first load of the catalogue, and Retry.
    enum LoadGenres {
        struct Request {}
    }

    enum SelectGenre {
        struct Request {
            let index: Int
        }
    }

    enum SelectSort {
        struct Request {
            let index: Int
        }
    }

    // MARK: - Presentations

    enum Genres {
        enum Catalogue {
            case loading
            case loaded([GenreOption])
            case failed(AppError)
        }

        struct Response {
            let catalogue: Catalogue
            let selectedID: Genre.ID?
        }

        /// The genre section carries its own load state as a single row rather
        /// than a screen overlay: sorting does not depend on the catalogue, and
        /// covering the whole sheet would take the sort options away too.
        enum ViewModel {
            case rows([FilterRow])
            case loading
            case failure(message: String, retry: Bool)
        }
    }

    enum Sort {
        struct Response {
            let selected: MovieSortOption
        }

        struct ViewModel {
            let rows: [FilterRow]
        }
    }
}
