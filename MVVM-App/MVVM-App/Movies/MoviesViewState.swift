import DomainKit
import PresentationKit

/// Everything the movies screen draws, and nothing it is doing: no page cursor,
/// no `Task`, no raw search text.
struct MoviesViewState {
    enum Overlay: Equatable {
        case loading
        case empty(isSearch: Bool)
        case failure(message: String, retry: Bool)
    }

    let items: [MovieCell.Model]
    let overlay: Overlay?
    let isLoading: Bool

    let isSourceEnabled: Bool
    let isFilterEnabled: Bool

    /// What is on screen is the answer to this. The view scrolls to the top when
    /// it changes, which is the only thing it reads it for.
    let query: MoviesQuery

    let toast: Toast?
}
