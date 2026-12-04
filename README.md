# TMDB Showcase (iOS)

One application implemented six times, each on a different UI architecture. The
domain, the data layer and the API are identical every time; only presentation
changes, so the implementations can be compared directly.

## Architectures

The only place progress is tracked. Each implementation's README describes what
is in its code, not when it got there.

| #   | Architecture                      | Status         | Notes                                  |
| --- | --------------------------------- | -------------- | -------------------------------------- |
| 1   | MVC                               | ✅ done         | [MVC-App/README.md](MVC-App/README.md)     |
| 2   | MVP                               | ✅ done         | [MVP-App/README.md](MVP-App/README.md)     |
| 3   | MVVM                              | ✅ done         | [MVVM-App/README.md](MVVM-App/README.md)   |
| 4   | VIPER                             | ✅ done         | [VIPER-App/README.md](VIPER-App/README.md) |
| 5   | VIP (Clean Swift)                 | ✅ done         | [VIP-App/README.md](VIP-App/README.md)     |
| 6   | TCA (The Composable Architecture) | ✅ done         | [TCA-App/README.md](TCA-App/README.md)     |

"Done" means all four screens: the movies grid, the filter sheet, the details
screen and the Watchlist tab.

## Repository layout

```
TMDB-Showcase.xcworkspace           open this, not the individual projects
├── SharedKit/                      local Swift package — domain and data
│   └── Sources/
│       ├── DomainKit/              entities, use case and repository protocols, AppError
│       └── DataKit/                DTOs, TMDB client, repository implementations, error mapping, SwiftData cache
├── PresentationKit/                local Swift package, iOS only — UIKit views and view state the apps share
├── MVC-App/                        one Xcode project per architecture
├── MVP-App/
├── MVVM-App/
├── VIPER-App/
├── VIP-App/
└── TCA-App/
```

| Document | What it holds |
| --- | --- |
| [SharedKit/README.md](SharedKit/README.md) | The layer boundaries every implementation must respect, and what lives where in `DomainKit` and `DataKit` |
| [PresentationKit/README.md](PresentationKit/README.md) | What the apps share, and the rule for what belongs there |
| `<Name>-App/README.md` | How that architecture is applied: structure, contract, pitfalls |

## Demo app: Movie Catalog

A movie catalogue built on the [TMDB API](https://developer.themoviedb.org/docs/getting-started).

- **Movies tab** — popular and trending feeds with pagination, search with debounce, a modal sheet for genre filter and sort order, push to details
- **Watchlist tab** — films saved locally; the "in watchlist" mark is shown on every grid
- **Details** — pushed from both tabs; shows the trailer

## Behaviour every implementation shares

These are product decisions, not architectural ones, so they hold in every app.
Each app README covers only how its architecture achieves them.

- **Search and filter do not combine.** TMDB's search endpoint accepts neither `with_genres` nor `sort_by`, and `/trending` accepts neither either; `MoviesQuery` makes the combination unrepresentable. In the UI they are disabled controls — the filter button under a search or under Trending, the source control under a search — rather than settings that silently do nothing.
- **A filter survives a search.** `MoviesFilter` (what the user configured) and the search text (what they typed) are separate inputs and the query is derived from both, so clearing the search brings back the filtered feed, not Popular. Popular/Trending is a value on `MoviesFilter`, so a genre survives a detour through Trending the same way.
- **The genre catalogue belongs to the filter sheet.** Nobody pays for that request unless the sheet is opened, and its loading state never layers over the movie grid.
- **Details is seeded with the `Movie` the list already holds.** Title, artwork, year, rating and overview are on screen before `/movie/{id}` answers; only tagline, genres, runtime and the trailer wait for it. A failure sits beside the card, not over it, so a film never opened before still shows a usable card offline.
- **Bookmarking is optimistic.** The mark flips immediately; a failed write puts it back and shows a toast, because a save that vanished silently would leave the reader believing a film is on their list.
- **The Watchlist uses the movies grid and cell.** Every mark there is filled and tapping one un-saves, but the film stays until the next appearance: that undoes a mis-tap in place and avoids reconciling a delete against a grid being scrolled.
- **Both list screens re-read on `viewWillAppear`.** Nothing observes the watchlist store; replacing that is one of the seams the architectures differ on.
- **Errors.** Every failure arrives as `AppError`. A failure with nothing loaded becomes the screen's empty state; a failure over loaded content becomes a toast instead of replacing it. `.regionRestricted` has no Retry — without a VPN a retry returns the same 403.
- **Offline.** Reads go through a SwiftData cache wired only in `SceneDelegate`; screens take use cases and cannot tell a cached answer from a live one. With a warm cache the grid simply appears. The remaining signals are a toast when scrolling reaches a page the cache never stored (it keeps page one only), and offline pull-to-refresh re-serving the same rows as if it succeeded. Both costs are deliberate — see [SharedKit/README.md](SharedKit/README.md).

TMDB is geo-blocked at the CDN for RU/BY. The block answers 403 with an empty body; a rejected token answers 401, or 403 carrying TMDB's status body. Only the empty 403 becomes `.regionRestricted`, so the VPN advice reaches only the users it applies to.

## Conventions every app follows

Each `-App` project departs from the Xcode template the same way. The app READMEs do not repeat this.

- **No storyboards, no xibs.** `Main.storyboard` and `LaunchScreen.storyboard` are removed together with `INFOPLIST_KEY_UIMainStoryboardFile` and `INFOPLIST_KEY_UILaunchStoryboardName`, and the scene manifest has no `UISceneStoryboardFile`; `SceneDelegate` builds the window and the root controller in code. TCA-App is SwiftUI: an `App` struct with a `WindowGroup` takes the place of both delegates.
- **No tests.** Neither the unit nor the UI test target from the template is kept: the repository demonstrates the architectures themselves, not how testable each one is.
- **`Info.plist` is a real file** (`INFOPLIST_FILE`) alongside `GENERATE_INFOPLIST_FILE`. It holds only what build settings cannot express: `TMDBAccessToken`, the scene manifest and an empty `UILaunchScreen` dictionary. TCA-App has no scene manifest there: `INFOPLIST_KEY_UIApplicationSceneManifest_Generation` lets Xcode generate it for the SwiftUI lifecycle. Orientations and other `INFOPLIST_KEY_*` stay in build settings.
- **Token path: `Config.xcconfig` → `Info.plist` → `AppConfig.swift`.** `Config.xcconfig` sits in the repository root and is each project's base configuration (`../Config.xcconfig`). `AppConfig` is the only place that touches `Bundle.main`; a missing or placeholder token aborts the app at launch.
- **`import DataKit` appears only in `SceneDelegate`, `CompositionRoot` and `AppConfig`.** `SceneDelegate` opens the stores and builds the repositories; screens take use cases. In TCA-App, `CompositionRoot` opens the stores and builds the live value of every dependency; features read use cases through `@Dependency`.
- **Build settings:** `IPHONEOS_DEPLOYMENT_TARGET = 17.0` on the project, `SWIFT_VERSION = 6.0`, `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor` with `SWIFT_APPROACHABLE_CONCURRENCY`. Presentation is main-actor isolated by default; leaving that actor is written out as `nonisolated`. The packages build with their own flags.
- **Bundle ID** `yanmoroz.tmdb.<architecture>` (`mvc`, `mvp`, `mvvm`, `viper`, `vip`, `tca`), iPhone + iPad.
- **Packages linked by the app target:** `DomainKit`, `DataKit`, `PresentationKit`, `Nuke`, `NukeUI`, `YouTubeiOSPlayerHelper`, and in TCA-App also `ComposableArchitecture`. `SharedKit` and `PresentationKit` are attached to the workspace, so a project opened on its own will not resolve them.

## Stack

- Swift 6 language mode, iOS 17+ (the floor for SwiftData)
- SPM
- TMDB REST API
- [Nuke](https://github.com/kean/Nuke) for loading and caching posters — through `PresentationKit`'s cell on the grids, and directly in each details screen
- [youtube-ios-player-helper](https://github.com/youtube/youtube-ios-player-helper) for the trailer — TMDB returns a YouTube id, not a playable URL
- Those two are the only third-party dependencies, and both stop at presentation: the domain and data layers import nothing but `Foundation`
- CI: GitLab CI / Fastlane (planned)

## Language

Everything in this repository is in English: source, comments, README files and
user-facing strings.

The app is deliberately not localised. There is one language and it is hard-coded,
so `AppError.message`, screen titles and empty-state copy are plain literals rather
than lookups in `Localizable.strings`. Adding localisation would mean six parallel
string catalogues for no gain on the thing this repository is actually comparing.

## Setting up

1. Sign up at [themoviedb.org](https://www.themoviedb.org/signup) and take the **API Read Access Token** (v4, a long JWT) from Settings → API. The short v3 API key will not do — requests go out with an `Authorization: Bearer` header
2. Copy `Config.xcconfig.example` to `Config.xcconfig` **in the repository root** and paste the token. The file is gitignored
3. From RU/BY, switch on a VPN to reach the API
4. Open `TMDB-Showcase.xcworkspace`, pick a scheme named after the app (`MVC-App`, `MVP-App`, `MVVM-App`, `VIPER-App`, `VIP-App`, `TCA-App`) and an iOS 17+ simulator
