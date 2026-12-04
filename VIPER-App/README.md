# VIPER-App

UIKit + VIPER: MVP's presenter split three ways — an interactor that owns the use cases and the request in flight, a presenter that owns what is shown, and a router that builds and presents whatever a screen opens.

| | |
| --- | --- |
| Scheme | `VIPER-App` |
| Bundle ID | `yanmoroz.tmdb.viper` |
| Compared with | [MVP-App](../MVP-App/README.md) — the same screens before the split |
| Shared by every app | [conventions and behaviour](../README.md#conventions-every-app-follows) · domain and data from [SharedKit](../SharedKit/README.md) · views from [PresentationKit](../PresentationKit/README.md) |

## Structure

```
VIPER-App/
├── VIPER-App.xcodeproj
└── VIPER-App/
    ├── AppDelegate.swift
    ├── SceneDelegate.swift              window; opens the stores, builds the repositories
    ├── CompositionRoot.swift            assembles the tab bar and both root modules
    ├── AppConfig.swift                  reads the TMDB token from Info.plist
    ├── Movies/
    │   ├── MoviesViewController.swift
    │   ├── MoviesView.swift             what the view is told and what it reports
    │   ├── MoviesPresenter.swift
    │   ├── MoviesInteractor.swift       its input and output, and the requests
    │   ├── MoviesRouter.swift           builds and presents what the list opens
    │   └── MoviesFeed.swift
    ├── MoviesFilter/
    │   ├── MoviesFilterViewController.swift
    │   ├── MoviesFilterView.swift
    │   ├── MoviesFilterPresenter.swift
    │   ├── MoviesFilterInteractor.swift
    │   └── MoviesFilterRouter.swift     assembles the sheet; its module output protocol
    ├── MovieDetails/
    │   ├── MovieDetailsViewController.swift
    │   ├── MovieDetailsView.swift
    │   ├── MovieDetailsPresenter.swift
    │   ├── MovieDetailsInteractor.swift
    │   └── MovieDetailsRouter.swift     only makeModule; the card routes nowhere
    ├── Watchlist/
    │   ├── WatchlistViewController.swift
    │   ├── WatchlistView.swift
    │   ├── WatchlistPresenter.swift
    │   ├── WatchlistInteractor.swift
    │   └── WatchlistRouter.swift        pushes the card from the second tab
    ├── Info.plist
    └── Assets.xcassets
```

One folder per module, each file named `<Module><Role>.swift`; `MoviesFeed.swift` is not a role but the presenter's `Feed` — the pages accumulated for one query.

## The module

- **Four objects behind five protocols.** The controller knows the presenter only as its `…ViewOutput`; the presenter talks to the view, the interactor's input and the router; the interactor answers through its output.
- **Ownership:** the view owns the presenter, which owns the interactor and the router.
- **A screen that leads nowhere has no router object.** The details card is three objects behind four protocols, and `MovieDetailsRouter` is only its `makeModule`.
- **Every module is assembled in exactly one place** — `CompositionRoot` for the two tabs, the module's own `makeModule` otherwise.

## Worth knowing before reading the code

- **Up to three back-references are `weak` and assigned after construction:** `presenter.view`, `interactor.output`, `router.viewController`. Each one forgotten leaves a module that builds and silently does nothing — hence the single assembly point. MVP-App has one such reference.
- **Loading has two sources of truth.** The interactor owns the request; the presenter keeps a flag for the overlay and for pagination. MVP-App keeps the `Task` inside `Activity.loading`, which makes "loading with nothing in flight" unrepresentable; here only `loadPage`'s contract prevents it — starting a load abandons the one in flight, whose result is never reported, and every other load reports exactly once. The filter sheet, the details card and the watchlist repeat the arrangement.
- **Routers build what they open.** `MoviesRouter` calls the sheet's and the card's `makeModule` and presents or pushes the result, so it holds the movies, genres and watchlist repositories and the image URL builder for that alone: every dependency of every screen it opens passes through it. `WatchlistRouter` repeats the push to the card for the second tab. In MVP-App the same dependencies sat in `CompositionRoot` closures the controller only called.
- **A module reports back through a protocol.** The sheet hands its selection to `MoviesFilterModuleOutput`, which the movies presenter implements. It is `weak` but passed through `init`, so unlike the three above it cannot be forgotten.
- **Views neither route nor dismiss.** `showFilter`, `showDetails` and the sheet's `dismiss` moved from the view protocols to the routers.
- **`lastVisibleItem() -> Int?` is still the one question among the commands**, for the reason [MVP-App](../MVP-App/README.md#worth-knowing-before-reading-the-code) gives.
