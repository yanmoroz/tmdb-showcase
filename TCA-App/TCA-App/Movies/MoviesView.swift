import SwiftUI
import ComposableArchitecture
import PresentationKit

/// The movies tab: the grid, its inputs, the filter sheet and the details stack.
/// It sends what the reader does and draws what the state holds.
struct MoviesView: View {
    @Bindable var store: StoreOf<MoviesFeature>

    var body: some View {
        NavigationStack(path: $store.scope(state: \.path, action: \.path)) {
            MovieGridView(
                items: store.items,
                onItemAppear: { store.send(.itemAppeared($0)) },
                onSelect: { store.send(.movieTapped($0)) },
                onToggleWatchlist: { store.send(.watchlistToggled($0)) }
            )
            .overlay { overlay }
            // Waits for the page the pull asked for, so the spinner ends when
            // the feed does.
            .refreshable { await store.send(.refreshPulled).finish() }
            .searchable(
                text: Binding(get: { store.typedSearch }, set: { store.send(.searchTextChanged($0)) }),
                prompt: "Search movies"
            )
            // Film titles are proper nouns in every language TMDB carries, so
            // the keyboard must not second-guess them.
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .navigationTitle("Movies")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Picker(
                        "Source",
                        selection: Binding(get: { store.filter.source }, set: { store.send(.sourceSelected($0)) })
                    ) {
                        ForEach(MoviesFilter.Source.allCases, id: \.self) { source in
                            Text(source.title).tag(source)
                        }
                    }
                    .pickerStyle(.segmented)
                    .disabled(!store.isSourceEnabled)
                }
                ToolbarItem(placement: .primaryAction) {
                    Button("Filter", systemImage: "line.3.horizontal.decrease.circle") {
                        store.send(.filterButtonTapped)
                    }
                    .disabled(!store.isFilterEnabled)
                }
            }
            .toast(store.toast)
            .onAppear { store.send(.appeared) }
            .sheet(item: $store.scope(state: \.filterSheet, action: \.filterSheet)) { filterStore in
                NavigationStack {
                    MoviesFilterView(store: filterStore)
                }
            }
        } destination: { detailsStore in
            MovieDetailsView(store: detailsStore)
        }
    }

    @ViewBuilder
    private var overlay: some View {
        switch store.overlay {
        case nil:
            EmptyView()
        case .loading:
            ProgressView()
        case .empty(isSearch: true):
            ContentUnavailableView.search
        case .empty(isSearch: false):
            ContentUnavailableView("No movies", systemImage: "film", description: Text("Nothing to show here."))
        case .failure(let message, let retry):
            ContentUnavailableView {
                Label("Couldn't load", systemImage: "exclamationmark.triangle")
            } description: {
                Text(message)
            } actions: {
                if retry {
                    Button("Retry") { store.send(.retryTapped) }
                }
            }
        }
    }
}
