import SwiftUI
import DomainKit

/// One film on the SwiftUI grid: the cell's model under the id the grid keys it by.
public struct MovieGridItem: Identifiable, Equatable {
    public let id: Movie.ID
    public let model: MovieCell.Model

    public init(id: Movie.ID, model: MovieCell.Model) {
        self.id = id
        self.model = model
    }
}

/// `MovieGrid` for SwiftUI: three posters a row, the same insets and spacing.
public struct MovieGridView: View {
    private let items: [MovieGridItem]
    private let onItemAppear: (Movie.ID) -> Void
    private let onSelect: (Movie.ID) -> Void
    private let onToggleWatchlist: (Movie.ID) -> Void

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 12, alignment: .top), count: 3)

    public init(
        items: [MovieGridItem],
        onItemAppear: @escaping (Movie.ID) -> Void = { _ in },
        onSelect: @escaping (Movie.ID) -> Void,
        onToggleWatchlist: @escaping (Movie.ID) -> Void
    ) {
        self.items = items
        self.onItemAppear = onItemAppear
        self.onSelect = onSelect
        self.onToggleWatchlist = onToggleWatchlist
    }

    public var body: some View {
        ScrollView {
            LazyVGrid(columns: columns, spacing: 16) {
                ForEach(items) { item in
                    MovieCellView(
                        model: item.model,
                        onTap: { onSelect(item.id) },
                        onToggleWatchlist: { onToggleWatchlist(item.id) }
                    )
                    .onAppear { onItemAppear(item.id) }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 16)
        }
    }
}
