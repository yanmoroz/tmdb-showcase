# PresentationKit

A local Swift package of views, formatting and view state shared by the implementations. The UIKit apps (MVC, MVP, MVVM, VIPER and VIP) use the UIKit views; TCA-App uses the SwiftUI ones, drawn from the same models.

iOS 17+, Swift 6 language mode. Depends on `DomainKit` and `NukeUI`. `Package.swift` declares macOS 14 only because SwiftPM checks that floor against its dependencies; the sources are UIKit and do not build for macOS, so build the package through an app scheme or an iOS destination, not `swift build`.

## What belongs here

Anything that is not an architectural choice. A poster cell, a date-to-year rule or a debouncer is the same in every architecture, and rewriting it per app would make the comparison noisier, not sharper. What an architecture *does* differ on — who owns state, who loads, who routes — stays in the app.

## What lives where

```
Sources/PresentationKit/
├── Debouncer.swift                  runs the last work scheduled within a quiet interval; cancels inside schedule
├── Formatting/
│   ├── MovieFormatting.swift        year, rating and runtime strings from flat values
│   ├── AppError+Message.swift       AppError.message — the user-facing copy for every error
│   └── MovieSortOption+Title.swift  the sort option's title
├── ViewState/
│   ├── MoviesFilter.swift           what the user configured: source, genre, sort; derives the MoviesQuery
│   ├── FilterRow.swift              one row of the filter sheet, title and tick already decided
│   └── MovieDetailsModel.swift      the details card, flat and formatted; a pure projection of seed plus loaded details
├── Views/
│   ├── MovieCell.swift              the poster cell with its watchlist chip
│   ├── MovieGrid.swift              the grid layout both list screens use
│   └── ToastView.swift              a transient message for errors that must not replace loaded content
└── SwiftUI/
    ├── MovieCellView.swift          MovieCell for SwiftUI, from the same MovieCell.Model
    ├── MovieGridView.swift          MovieGrid for SwiftUI, keyed by Movie.ID
    └── ToastModifier.swift          ToastView for SwiftUI; ToastMessage carries the id that makes it an event
```

## Worth knowing

- **`MoviesFilter` is kept apart from `MoviesQuery`** so a filter survives a search: the domain forbids combining the two, but the choice itself should not be forgotten because someone typed in the search field. `allowsRefinement` is false under Trending, because `/trending` takes neither genre nor sort; disabling the controls under a search is each app's job.
- **`MovieGrid` exists because both list screens want the grid identically**; a copy would drift the moment one was tuned.
- **`MovieCell`'s watchlist chip has an enlarged hit area.** The chip stays small so it does not cover the poster, but a ~28pt target in a three-up grid is below the 44pt guideline, and every missed tap pushes the details screen instead.
- **Formatting takes flat values, not entities or controllers.**
