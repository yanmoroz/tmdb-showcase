# MVVM-App

UIKit + MVVM: each screen is an `@Observable` view model that derives one state value, and a controller that re-renders whenever what it read changes.

| | |
| --- | --- |
| Scheme | `MVVM-App` |
| Bundle ID | `yanmoroz.tmdb.mvvm` |
| Compared with | [MVP-App](../MVP-App/README.md) — the same screens, with the command protocol replaced by observed state |
| Shared by every app | [conventions and behaviour](../README.md#conventions-every-app-follows) · domain and data from [SharedKit](../SharedKit/README.md) · views from [PresentationKit](../PresentationKit/README.md) |

## Structure

```
MVVM-App/
├── MVVM-App.xcodeproj
└── MVVM-App/
    ├── AppDelegate.swift
    ├── SceneDelegate.swift              window; opens the stores, builds the repositories
    ├── CompositionRoot.swift            assembles each screen; one method per screen
    ├── AppConfig.swift                  reads the TMDB token from Info.plist
    ├── ObserveChanges.swift             the binding: re-runs a render after every change it read
    ├── Toast.swift                      a one-off message carried in state
    ├── Movies/
    │   ├── MoviesViewController.swift
    │   ├── MoviesViewState.swift        everything the screen draws
    │   ├── MoviesViewModel.swift
    │   └── MoviesFeed.swift
    ├── MoviesFilter/
    │   ├── MoviesFilterViewController.swift
    │   ├── MoviesFilterViewState.swift
    │   └── MoviesFilterViewModel.swift
    ├── MovieDetails/
    │   ├── MovieDetailsViewController.swift
    │   ├── MovieDetailsViewState.swift
    │   └── MovieDetailsViewModel.swift
    ├── Watchlist/
    │   ├── WatchlistViewController.swift
    │   ├── WatchlistViewState.swift
    │   └── WatchlistViewModel.swift
    ├── Info.plist
    └── Assets.xcassets
```

Every screen is three files: `<Screen>ViewController`, the `<Screen>ViewState` it draws, and `<Screen>ViewModel`.

## The view model contract

- **`state` is computed, not stored.** The view model keeps the same private model the MVP presenter does — the feed, the paging cursor, both inputs, the in-flight `Task` inside `Activity.loading` — and `state` projects it on every read. There is no `show…()` call to forget: a change to the model *is* a change to what is drawn.
- **The binding is `withObservationTracking`, re-armed by hand.** `observeChanges { render(viewModel.state) }` in `viewDidLoad`; UIKit tracks observation by itself only from iOS 18, and the floor is 17. Changes made in one turn of the main actor fold into one render.
- **The view model never sees the view.** No `weak var view`, no protocol of commands, no back-reference in `CompositionRoot`. One-off messages are state too: a `Toast` with an id, shown once by the controller.
- **Routing belongs to the controller.** It asks the view model for the `Movie` at a tapped index or the current `MoviesFilter`, and builds the destination through `CompositionRoot`'s factory closures. The filter sheet dismisses itself after `apply()`.
- **The controller keeps what it last drew** and compares, because one state value means every change re-renders everything: the grid reloads only when its models differ, the overlay only when its case does, the trailer only when its id does.

## Worth knowing before reading the code

- **The view re-reports the last visible item after a page lands.** MVP's presenter asked `lastVisibleItem()`; a view model cannot ask. After a reload that grew the grid the controller says it again, or the list stalls at the bottom with nothing left to trigger the next page. The report is deferred to the next turn: a change made inside a render lands before tracking re-arms, and would never be drawn.
- **A grid of the same length is reconfigured in place.** Comparing models cannot tell a flipped bookmark from a reload that came back the same size, so either way the visible cells get the new models and the rest pick them up when dequeued.
- **The query rides in the state only so the view can scroll to the top when it changes.**
- **There is no `deinit` that cancels the request in flight.** The `@Observable` accessors are main-actor isolated and a `deinit` on iOS 17 is not, and each `Task` holds the view model until it answers anyway — which is also what happens in MVP.
- **`MovieCell.Model` is `Equatable`** for this app: the controller cannot skip an unchanged grid without it.
