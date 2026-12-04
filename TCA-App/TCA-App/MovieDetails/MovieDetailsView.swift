import SwiftUI
import ComposableArchitecture
import NukeUI
import DomainKit
import PresentationKit

/// Draws the card the state projects. It holds no `MovieDetails` and no idea
/// whether anything is still loading.
struct MovieDetailsView: View {
    let store: StoreOf<MovieDetailsFeature>

    var body: some View {
        let card = store.card

        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let backdropURL = card.backdropURL {
                    artwork(backdropURL, aspectRatio: 16.0 / 9.0)
                }

                HStack(alignment: .top, spacing: 12) {
                    if let posterURL = card.posterURL {
                        artwork(posterURL, aspectRatio: 2.0 / 3.0)
                            .frame(width: 100)
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text(card.title)
                            .font(.title2.weight(.semibold))
                        optional(card.originalTitle, .subheadline)
                        optional(card.metadata, .footnote)
                        optional(card.genres, .footnote)
                    }
                }

                optional(card.tagline, .callout)
                if let overview = card.overview {
                    Text(overview).font(.body)
                }

                if let trailerKey = card.trailerKey {
                    TrailerPlayer(videoID: trailerKey)
                        .aspectRatio(16.0 / 9.0, contentMode: .fit)
                }

                status
            }
            .padding(16)
        }
        .navigationTitle(store.movie.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    store.send(.bookmarkTapped)
                } label: {
                    Image(systemName: store.isSaved ? "bookmark.fill" : "bookmark")
                }
                .accessibilityLabel(store.isSaved ? "Remove from watchlist" : "Add to watchlist")
            }
        }
        .toast(store.toast)
        .onAppear { store.send(.appeared) }
    }

    @ViewBuilder
    private var status: some View {
        switch store.status {
        case nil:
            EmptyView()
        case .loading:
            ProgressView()
                .frame(maxWidth: .infinity)
        case .failure(let message, let retry):
            ContentUnavailableView {
                Label("Couldn't load the details", systemImage: "exclamationmark.triangle")
            } description: {
                Text(message)
            } actions: {
                if retry {
                    Button("Retry") { store.send(.retryTapped) }
                }
            }
        }
    }

    private func artwork(_ url: URL, aspectRatio: CGFloat) -> some View {
        Color(uiColor: .secondarySystemFill)
            .aspectRatio(aspectRatio, contentMode: .fit)
            .overlay {
                LazyImage(url: url) { state in
                    state.image?.resizable().scaledToFill()
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    @ViewBuilder
    private func optional(_ text: String?, _ font: Font) -> some View {
        if let text {
            Text(text)
                .font(font)
                .foregroundStyle(.secondary)
        }
    }
}
