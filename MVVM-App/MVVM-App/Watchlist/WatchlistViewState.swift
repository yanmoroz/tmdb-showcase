import PresentationKit

/// Deliberately the same shape as ``MoviesViewState`` minus the inputs: it is
/// the same grid and the same cell.
struct WatchlistViewState {
    enum Overlay: Equatable {
        case loading
        case empty
        case failure(message: String, retry: Bool)
    }

    let items: [MovieCell.Model]
    let overlay: Overlay?
    let toast: Toast?
}
