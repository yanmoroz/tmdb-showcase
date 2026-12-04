# TCA-App

SwiftUI + The Composable Architecture: each screen is a reducer over one value of state, every change is an action, and all work that leaves the reducer is an effect.

| | |
| --- | --- |
| Scheme | `TCA-App` |
| Bundle ID | `yanmoroz.tmdb.tca` |
| Compared with | [MVVM-App](../MVVM-App/README.md) — observed state too, but mutated only by actions · [VIP-App](../VIP-App/README.md) — one-way too, with the whole cycle in one type |
| Shared by every app | [conventions and behaviour](../README.md#conventions-every-app-follows) · domain and data from [SharedKit](../SharedKit/README.md) · formatting, view state and the SwiftUI views from [PresentationKit](../PresentationKit/README.md) |

## Structure

```
TCA-App/
├── TCA-App.xcodeproj
└── TCA-App/
    ├── TCAApp.swift                     the App struct and the one Store
    ├── CompositionRoot.swift            opens the stores; the live value of every dependency
    ├── AppConfig.swift                  reads the TMDB token from Info.plist
    ├── Set+Toggle.swift
    ├── App/
    │   ├── AppFeature.swift             the two tabs
    │   └── AppView.swift
    ├── Movies/
    │   ├── MoviesFeature.swift          the feed, both inputs, the sheet and the details stack
    │   ├── MoviesView.swift
    │   └── MoviesFeed.swift
    ├── MoviesFilter/
    │   ├── MoviesFilterFeature.swift
    │   └── MoviesFilterView.swift
    ├── MovieDetails/
    │   ├── MovieDetailsFeature.swift
    │   ├── MovieDetailsView.swift
    │   └── TrailerPlayer.swift          the YouTube player, wrapped for SwiftUI
    ├── Watchlist/
    │   ├── WatchlistFeature.swift
    │   └── WatchlistView.swift
    ├── Info.plist
    └── Assets.xcassets
```

Every screen is a `<Screen>Feature` reducer and a `<Screen>View` that holds its store.

## The feature

- **State is one value per screen,** and the parent's state contains the children's: `AppFeature.State` holds both tabs, `MoviesFeature.State` holds the filter sheet (`@Presents`) and the details stack (`StackState`). What the view draws — the grid items, the overlay, which controls are enabled — are computed properties of that value.
- **Only an action changes state.** The view sends what the reader did; effects send back what happened (`pageLoaded`, `saveFailed`). Every transition is a case in one `switch`.
- **Requests are effects, not tasks in state.** A load is a `.run` effect with a `CancelID`; `cancelInFlight` abandons the one before it, and a cancelled effect can no longer send.
- **Navigation is state.** Pushing details appends to `path`; opening the filter sets `filterSheet`. The sheet hands its selection back as a delegate action and dismisses itself.
- **Dependencies come through `@Dependency`.** `CompositionRoot` defines the live use cases over the repositories it opens, so no feature imports DataKit or sees a repository.

## Worth knowing before reading the code

- **Default main-actor isolation meets TCA.** Reducers, their nested types and the `Feed` extension are `nonisolated`: TCA needs their `Equatable`, `Hashable` and `Sendable` conformances usable off the main actor, which main-actor-isolated types cannot provide. Views stay on the main actor.
- **The image URL builder is read inside computed state.** `items` and `card` read `@Dependency(\.imageURLBuilder)` where they build their models, so posters come from the same live builder without storing a derived URL in state.
- **There is no clock, UUID or test value.** The search debounce is a cancellable effect that sleeps; a new keystroke cancels it. A dependency exists only where production supplies a value.
- **The feed drops repeated films.** TMDB's ranking can shift between page requests and return a film twice; `IdentifiedArray` keeps the first, which `ForEach` needs to key rows by id. The UIKit apps index by position and show the repeat.
- **Pagination needs no second report.** Each cell's `onAppear` sends `itemAppeared`, and the rows a landed page adds appear on their own.
- **Pull-to-refresh awaits the effect:** `store.send(.refreshPulled).finish()` ends the spinner when the page answers.
- **Both list screens re-read on `onAppear`,** which fires on every return from details and every tab switch — SwiftUI's `viewWillAppear`.
