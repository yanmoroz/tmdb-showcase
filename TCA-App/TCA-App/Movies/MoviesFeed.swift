import ComposableArchitecture
import DomainKit

nonisolated extension MoviesFeature {
    /// The accumulated answer to one query.
    ///
    /// `query` is a `let` on purpose: page 3 of `.popular` and page 3 of a search
    /// are different things, so changing the question has to mean building a new
    /// `Feed`. That makes "pages accumulated for a query we are no longer asking"
    /// unrepresentable instead of a reset somebody has to remember.
    struct Feed: Equatable {
        let query: MoviesQuery

        /// An `IdentifiedArray` drops a film TMDB returns on two pages — its
        /// ranking shifts between requests — which `ForEach` needs: it keys rows
        /// by id, and two rows with one id draw wrongly.
        private(set) var movies: IdentifiedArrayOf<Movie> = []
        private(set) var loadedPage = 0
        private(set) var totalPages = 1

        var isEmpty: Bool { movies.isEmpty }
        var count: Int { movies.count }

        /// `nil` once the pages run out.
        var nextPage: Int? { loadedPage < totalPages ? loadedPage + 1 : nil }

        mutating func append(_ page: Page<Movie>) {
            movies.append(contentsOf: page.items)
            loadedPage = page.page
            totalPages = page.totalPages
        }
    }
}
