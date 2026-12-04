import SwiftUI
import ComposableArchitecture

@main
struct TCAApp: App {
    /// One store for the whole app; every screen gets a scope of it.
    private static let store = Store(initialState: AppFeature.State()) {
        AppFeature()
    }

    var body: some Scene {
        WindowGroup {
            AppView(store: Self.store)
        }
    }
}
