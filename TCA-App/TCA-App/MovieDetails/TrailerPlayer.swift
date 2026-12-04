import SwiftUI
import YouTubeiOSPlayerHelper

/// The YouTube player is a UIKit view; TMDB gives a YouTube id, not a playable
/// URL, so there is no SwiftUI player to use instead.
struct TrailerPlayer: UIViewRepresentable {
    let videoID: String

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeUIView(context: Context) -> YTPlayerView {
        let player = YTPlayerView()
        player.backgroundColor = .systemBackground
        // Read once, when the player builds its web view — which is why the
        // delegate is assigned before `load(withVideoId:)` rather than after.
        player.delegate = context.coordinator
        return player
    }

    /// The player reloads only when the id changes: SwiftUI updates this on any
    /// change to the card, and reloading would restart a video already playing.
    func updateUIView(_ player: YTPlayerView, context: Context) {
        guard context.coordinator.loadedVideoID != videoID else { return }
        context.coordinator.loadedVideoID = videoID
        player.load(withVideoId: videoID)
    }

    final class Coordinator: NSObject, YTPlayerViewDelegate {
        var loadedVideoID: String?

        /// This covers the web view and the player's own loading view. It does not
        /// reach the page: the bundled `YTPlayerView-iframe-player.html` hard-codes
        /// a black background, and the library gives no hook to restyle it.
        func playerViewPreferredWebViewBackgroundColor(_ playerView: YTPlayerView) -> UIColor {
            .systemBackground
        }
    }
}
