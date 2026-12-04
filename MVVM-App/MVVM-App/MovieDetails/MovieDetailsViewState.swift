import PresentationKit

/// The details card plus whatever is still on its way.
///
/// The status is additive rather than an overlay, and nothing here can blank the
/// card: the screen is seeded with the `Movie` the list already holds, so there
/// is always something on it and a failure must not replace it.
struct MovieDetailsViewState {
    enum Status: Equatable {
        case loading
        case failure(message: String, retry: Bool)
    }

    let card: MovieDetailsModel
    let isSaved: Bool
    let status: Status?
    let toast: Toast?
}
