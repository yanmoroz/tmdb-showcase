# MVP-App

UIKit + MVP: each screen is a presenter that owns the state and a passive view that obeys a protocol of commands.

| | |
| --- | --- |
| Scheme | `MVP-App` |
| Bundle ID | `yanmoroz.tmdb.mvp` |
| Compared with | [MVC-App](../MVC-App/README.md) (state moves out of the controller) · [VIPER-App](../VIPER-App/README.md) (the presenter is split three ways) |
| Shared by every app | [conventions and behaviour](../README.md#conventions-every-app-follows) · domain and data from [SharedKit](../SharedKit/README.md) · views from [PresentationKit](../PresentationKit/README.md) |

## Structure

```
MVP-App/
├── MVP-App.xcodeproj
└── MVP-App/
    ├── AppDelegate.swift
    ├── SceneDelegate.swift          window; opens the stores, builds the repositories
    ├── CompositionRoot.swift        assembles each screen; one method per screen
    ├── AppConfig.swift              reads the TMDB token from Info.plist
    ├── Movies/
    │   ├── MoviesViewController.swift
    │   ├── MoviesView.swift         the commands the presenter may give the screen
    │   ├── MoviesPresenter.swift
    │   ├── MoviesFeed.swift
    │   ├── MoviesFilterViewController.swift
    │   ├── MoviesFilterView.swift
    │   └── MoviesFilterPresenter.swift
    ├── MovieDetails/
    │   ├── MovieDetailsViewController.swift
    │   ├── MovieDetailsView.swift
    │   └── MovieDetailsPresenter.swift
    ├── Watchlist/
    │   ├── WatchlistViewController.swift
    │   ├── WatchlistView.swift
    │   └── WatchlistPresenter.swift
    ├── Info.plist
    └── Assets.xcassets
```

Every screen is three files: `<Screen>ViewController`, the `<Screen>View` protocol it conforms to, and `<Screen>Presenter`. The filter sheet lives in `Movies/`; VIPER gives it a folder of its own.

## The presenter contract

- **The view protocol is a list of commands** — for `MoviesView`, `show(_:)`, `showLoading()`, `showFailure(_:retry:)`, `showToast(_:)` — not a single `render(state:)`, which is the shape MVVM will take. The other screens follow the same shape.
- **The presenter owns the state:** the feed, the paging cursor, both inputs and the in-flight `Task`. The controller owns the collection view and holds none of them.
- **The `Task` lives inside `Activity.loading`**, so "loading with nothing in flight" is unrepresentable. VIPER loses this.
- **Routing splits three ways.** The presenter decides *when* (`showFilter`, `showDetails`), `CompositionRoot` builds *what* through a factory closure, and the controller decides *how* — `present` for the sheet, `push` for details. No router: that is the seam VIPER and TCA differ on.

## Worth knowing before reading the code

- **`lastVisibleItem() -> Int?` is the one question among the commands.** After a page lands the presenter has to know whether the reader is already at the bottom: `willDisplay` fired for those cells while the request was in flight and found a load in progress, so without asking, the list stalls with nothing left to trigger the next page. That is where a passive view leaks.
- **Assembly is three steps per screen, and the third fails silently.** `presenter.view = view` assigns a `weak` reference; a missed assignment leaves a screen that builds, launches and never draws. `CompositionRoot` keeps the ritual in one method per screen. MVC-App needs none of it.
- **Search availability is read from the keystroke, not the debounced value.** The controller reports every keystroke; the presenter updates availability at once and debounces the query, so the controls are never live over a search about to start.
- **The filter sheet sends whole sections, not row deltas.** The presenter re-sends the rows and the controller reloads the section. At twenty rows with `.none` animation the difference is invisible, and the presenter would otherwise have to track which row changed. MVC reloads only the two rows whose tick moved.
- **The details view has no command that could blank the card**, which is how a failure is kept beside it rather than over it.
