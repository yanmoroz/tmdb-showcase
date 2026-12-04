import ComposableArchitecture
import DomainKit
import PresentationKit

/// Owns the genre catalogue itself: the movies feature knows only the chosen
/// `Genre.ID`, so nobody pays for this request unless the filter is opened.
@Reducer
nonisolated struct MoviesFilterFeature {
    @ObservableState
    struct State: Equatable {
        /// "Any genre" is a case rather than an absent `Genre`: it is a row the
        /// interface offers, not a domain value that failed to arrive.
        enum GenreOption: Equatable {
            case any
            case genre(Genre)

            var id: Genre.ID? {
                switch self {
                case .any: nil
                case .genre(let genre): genre.id
                }
            }

            var title: String {
                switch self {
                case .any: "All"
                case .genre(let genre): genre.name
                }
            }
        }

        enum Catalogue: Equatable {
            case loading
            case loaded([GenreOption])
            case failed(AppError)
        }

        /// The genre section carries its own load state as a single row rather
        /// than a sheet-wide overlay: sorting does not depend on the catalogue.
        enum GenreSection: Equatable {
            case rows([FilterRow])
            case loading
            case failure(message: String, retry: Bool)
        }

        var selection: MoviesFilter
        var catalogue: Catalogue = .loaded([.any])

        init(selection: MoviesFilter) {
            self.selection = selection
        }

        var genreSection: GenreSection {
            switch catalogue {
            case .loading:
                .loading
            case .failed(let error):
                // As on the movies and details screens: a geo-block returns the
                // same 403 however many times it is asked, so offering the button
                // would be a dead end. Cancellation is not retryable either, but
                // retrying is the only move left when nothing arrived.
                .failure(message: error.message, retry: error.isRetryable || error == .cancelled)
            case .loaded(let options):
                .rows(options.map { FilterRow(title: $0.title, isChecked: $0.id == selection.genreID) })
            }
        }

        var sortRows: [FilterRow] {
            MovieSortOption.allCases.map { FilterRow(title: $0.title, isChecked: $0 == selection.sort) }
        }
    }

    enum Action {
        case appeared
        case genreTapped(Int)
        case sortTapped(Int)
        case retryTapped
        case applyTapped
        case cancelTapped

        case genresLoaded([Genre])
        case genresFailed(AppError)

        case delegate(Delegate)

        enum Delegate {
            case apply(MoviesFilter)
        }
    }

    private enum CancelID {
        case genres
    }

    @Dependency(\.fetchGenres) var fetchGenres
    @Dependency(\.dismiss) var dismiss

    var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case .appeared, .retryTapped:
                state.catalogue = .loading
                return .run { send in
                    do throws(AppError) {
                        await send(.genresLoaded(try await fetchGenres()))
                    } catch {
                        await send(.genresFailed(error))
                    }
                }
                .cancellable(id: CancelID.genres, cancelInFlight: true)

            case .genreTapped(let index):
                guard case .loaded(let options) = state.catalogue, options.indices.contains(index) else {
                    return .none
                }
                state.selection.genreID = options[index].id
                return .none

            case .sortTapped(let index):
                guard MovieSortOption.allCases.indices.contains(index) else { return .none }
                state.selection.sort = MovieSortOption.allCases[index]
                return .none

            case .applyTapped:
                return .run { [selection = state.selection] send in
                    await send(.delegate(.apply(selection)))
                    await dismiss()
                }

            case .cancelTapped:
                return .run { _ in await dismiss() }

            case .genresLoaded(let genres):
                state.catalogue = .loaded([.any] + genres.map(State.GenreOption.genre))
                return .none

            case .genresFailed(let error):
                state.catalogue = .failed(error)
                return .none

            case .delegate:
                return .none
            }
        }
    }
}
