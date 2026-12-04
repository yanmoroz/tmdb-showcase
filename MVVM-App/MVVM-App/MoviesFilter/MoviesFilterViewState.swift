import PresentationKit

/// The two sections of the filter sheet.
///
/// The genre section carries its own load state as a single row rather than a
/// screen overlay: sorting does not depend on the catalogue, and covering the
/// whole sheet would take the sort options away too.
struct MoviesFilterViewState {
    enum Genres: Equatable {
        case rows([FilterRow])
        case loading
        case failure(message: String, retry: Bool)
    }

    let genres: Genres
    let sortRows: [FilterRow]
}
