# VIP-App

UIKit + VIP (Clean Swift): each scene is a one-way cycle — the view sends a request to the interactor, the interactor sends a response to the presenter, the presenter sends a view model back to the view.

| | |
| --- | --- |
| Scheme | `VIP-App` |
| Bundle ID | `yanmoroz.tmdb.vip` |
| Compared with | [VIPER-App](../VIPER-App/README.md) — the same four roles, wired in a loop instead of around the presenter |
| Shared by every app | [conventions and behaviour](../README.md#conventions-every-app-follows) · domain and data from [SharedKit](../SharedKit/README.md) · views from [PresentationKit](../PresentationKit/README.md) |

## Structure

```
VIP-App/
├── VIP-App.xcodeproj
└── VIP-App/
    ├── AppDelegate.swift
    ├── SceneDelegate.swift                  window; opens the stores, builds the repositories
    ├── CompositionRoot.swift                the configurator: assembles every scene
    ├── AppConfig.swift                      reads the TMDB token from Info.plist
    ├── Movies/
    │   ├── MoviesScene.swift                requests, responses and view models
    │   ├── MoviesViewController.swift       display logic
    │   ├── MoviesInteractor.swift           business logic and data store
    │   ├── MoviesPresenter.swift            presentation logic
    │   ├── MoviesRouter.swift               routing logic and data passing
    │   └── MoviesFeed.swift
    ├── MoviesFilter/
    │   ├── MoviesFilterScene.swift
    │   ├── MoviesFilterViewController.swift
    │   ├── MoviesFilterInteractor.swift
    │   ├── MoviesFilterPresenter.swift
    │   └── MoviesFilterRouter.swift         passes the selection back on Apply
    ├── MovieDetails/
    │   ├── MovieDetailsScene.swift
    │   ├── MovieDetailsViewController.swift
    │   ├── MovieDetailsInteractor.swift
    │   └── MovieDetailsPresenter.swift      no router: the card leads nowhere
    ├── Watchlist/
    │   ├── WatchlistScene.swift
    │   ├── WatchlistViewController.swift
    │   ├── WatchlistInteractor.swift
    │   ├── WatchlistPresenter.swift
    │   └── WatchlistRouter.swift            pushes the card from the second tab
    ├── Info.plist
    └── Assets.xcassets
```

Each protocol sits in the file of the object that implements it: `…DisplayLogic` with the controller, `…BusinessLogic` and `…DataStore` with the interactor, `…PresentationLogic` with the presenter, `…RoutingLogic` and `…DataPassing` with the router. `MoviesFeed.swift` is the interactor's `Feed`.

## The cycle

- **One direction.** The controller knows the interactor and the router; the interactor knows the presenter; the presenter knows the controller, `weak`. Nobody answers the object that called it.
- **Each boundary has its own type.** `MoviesScene.Feed.Response` carries `[Movie]` and the saved ids; `MoviesScene.Feed.ViewModel` carries `[MovieCell.Model]`. Requests and responses are not paired one to one: a reload ends in a feed and a status, a toggle in an item and perhaps a failure. The models are named `<Scene>Scene` rather than Clean Swift's bare scene name because `MovieDetails` and `MoviesFilter` are already taken by DomainKit and PresentationKit.
- **The interactor owns the state and the request together.** The feed, both inputs, the saved ids and the `Task` inside `Activity.loading` — so "loading with nothing in flight" is unrepresentable again, as in MVP-App and unlike VIPER-App.
- **The presenter keeps no state.** Every view model is a function of the response in front of it: the overlay, the Retry rule, the bookmark icon.
- **The use cases are the workers.** Clean Swift's worker role is already filled by DomainKit; the interactor calls them directly.

## Worth knowing before reading the code

- **Routing reads the data store.** The controller calls `router.routeToMovieDetails(at:)`; the router takes the `Movie` from the interactor through `MoviesDataStore` and hands it to a factory from `CompositionRoot`. Neither the interactor nor the presenter takes part.
- **The filter comes back through the data store too.** The sheet's router is given the movies scene's `MoviesDataStore` and writes the selection into its `filter` on Apply; `didSet` there recomputes the query, the same invariant MVP-App and VIPER-App hold with `didSet` on the presenter. The sheet's interactor never applies anything.
- **Two `weak` back-references per scene,** `presenter.viewController` and `router.viewController`, assigned after construction. A missing one leaves a scene that builds and never draws or never routes. `router.dataStore` and the sheet's `moviesDataStore` come through `init` and cannot be forgotten.
- **The view re-reports the last visible item after showing a feed.** The interactor cannot ask what is on screen, so `displayFeed` sends `LoadMore` for it, or the list stalls at the bottom with nothing left to trigger the next page. The call arrives while the interactor is still presenting the page that just landed, which is why the interactor presents the status after the feed.
- **Search availability is read from the keystroke, not the debounced value,** as in MVP-App.
