import Observation

/// Calls `render` now, and again after every change to anything it read.
///
/// UIKit tracks observation by itself only from iOS 18, so on 17 the loop is
/// closed by hand. `onChange` fires once, on `willSet`, before the new value is
/// stored: re-arming from a main-actor task reads the value that was set, and
/// folds every change made in the same turn into one render.
///
/// Nothing has to stop it. Once the owner `render` captures weakly is gone, the
/// closure reads nothing, so nothing is tracked and `onChange` never fires again.
func observeChanges(_ render: @escaping @MainActor @Sendable () -> Void) {
    withObservationTracking {
        render()
    } onChange: {
        Task { @MainActor in
            observeChanges(render)
        }
    }
}
