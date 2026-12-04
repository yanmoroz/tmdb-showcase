# MVC-App

UIKit + MVC — the baseline the other implementations are compared against.

| | |
| --- | --- |
| Scheme | `MVC-App` |
| Bundle ID | `yanmoroz.tmdb.mvc` |
| Shared by every app | [conventions and behaviour](../README.md#conventions-every-app-follows) · domain and data from [SharedKit](../SharedKit/README.md) · views from [PresentationKit](../PresentationKit/README.md) |

## Structure

```
MVC-App/
├── MVC-App.xcodeproj
└── MVC-App/
    ├── AppDelegate.swift
    ├── SceneDelegate.swift          window; opens the stores, builds the repositories
    ├── CompositionRoot.swift        builds the tab bar and both navigation stacks
    ├── AppConfig.swift              reads the TMDB token from Info.plist
    ├── Movies/
    │   ├── MoviesViewController.swift         the grid: state, data source, delegate, loading, routing
    │   ├── MoviesFeed.swift
    │   └── MoviesFilterViewController.swift   the sheet; owns the genre catalogue
    ├── MovieDetails/
    │   └── MovieDetailsViewController.swift   pushed from both tabs
    ├── Watchlist/
    │   └── WatchlistViewController.swift
    ├── Info.plist
    └── Assets.xcassets
```

## How MVC is applied

The reading is deliberately literal — the Massive View Controller.

- **The controller owns everything.** `MoviesViewController` holds the accumulated list, the paging cursor and the in-flight `Task`, implements `UICollectionViewDataSource` and `UICollectionViewDelegate` itself, calls `FetchMovies` itself and classifies `AppError` itself.
- **Classic `dataSource`, not diffable.** It leaves the state juggling on display, which is the point of the exercise.
- **Routing is the controller's.** It presents the filter sheet itself and takes the result through a closure passed to the sheet's init, and it pushes details itself. No coordinator — that is the seam VIPER's router and TCA's navigation state differ on.
- **The constructor carries what it routes to.** `MoviesViewController.init` takes eight parameters: two (`FetchGenres`, `FetchMovieDetails`) it never calls, only hands to the screens it opens, and three more it both uses and passes down. A router would own those.
- **Assembly.** `CompositionRoot` takes repositories rather than opening stores, so `SceneDelegate` keeps that job. Each tab owns its navigation controller: `showDetails(for:)` guards on being the top view controller, which only holds per stack, so two quick taps cannot push two copies.

### State modelling is orthogonal to the pattern

The grid's state is modelled on two axes rather than left as parallel variables: `Feed` is what we have (movies plus the paging cursor), `Activity` is what we are doing (`idle` / `loading(Task)` / `failed`). The task lives inside `.loading`, so "loading with nothing in flight" and "a request nobody waits on" do not compile, and cancellation is read from `Task.isCancelled` rather than a generation counter.

A competent MVC does this too, and moving the same variables into a presenter would reproduce the same bugs one layer up. Keeping it here means the comparison with the other implementations measures the architecture, not how carelessly the first one was written. The filter sheet models its own load on the same axis.

## Worth knowing before reading the code

- **Two inputs, one derived query.** The search text and `MoviesFilter` are separate properties; `didSet` on each recomputes the query. That is what keeps them from drifting, and why a filter survives a search.
- **Search reuses the domain instead of reimplementing it.** `SearchText`'s failable initialiser *is* the "blank input does not hit the network" rule — `nil` means fall back to the filter, and no trimming is written here. Because `MoviesQuery` is `Hashable`, editing the text back to what is on screen compares equal and reloads nothing.
- **Debouncing** is `Debouncer` from PresentationKit, which cancels the previous work inside `schedule`. The interval is the `searchDebounce` init parameter.
- **Search availability is read from the search bar's text directly**, so the controls are never live over a search about to start.
- **Empty states use `contentUnavailableConfiguration`** (iOS 17+): loading, no results (`searchConfiguration`) and failure with Retry. A hand-rolled view was written and deleted; UIKit covers all three.
- **The filter sheet reloads only the two rows whose tick moved.** MVP reloads the section instead.
- **The details screen** holds a `Details` state (`idle` / `loading(Task)` / loaded / failed) and draws a `MovieDetailsModel` from PresentationKit — a pure projection of the seed plus whatever has loaded.
- **The details screen has no channel back** to the grid it was pushed from, which is why the grid re-reads the watchlist in `viewWillAppear`.
