import SwiftUI
import NukeUI

/// `MovieCell` for SwiftUI: the same poster, chip and two lines, drawn from the
/// same `MovieCell.Model`.
public struct MovieCellView: View {
    private let model: MovieCell.Model
    private let onTap: () -> Void
    private let onToggleWatchlist: () -> Void

    public init(
        model: MovieCell.Model,
        onTap: @escaping () -> Void,
        onToggleWatchlist: @escaping () -> Void
    ) {
        self.model = model
        self.onTap = onTap
        self.onToggleWatchlist = onToggleWatchlist
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Color(uiColor: .secondarySystemFill)
                .aspectRatio(2.0 / 3.0, contentMode: .fit)
                .overlay {
                    LazyImage(url: model.posterURL) { state in
                        state.image?.resizable().scaledToFill()
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(alignment: .topTrailing) { bookmarkChip }

            Text(model.title)
                .font(.caption)
                .lineLimit(2)

            Text(subtitle)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .contentShape(Rectangle())
        // A tap gesture rather than a Button around the cell: the chip is a
        // button of its own, and a button nested in another does not get its taps.
        .onTapGesture(perform: onTap)
        // `.combine` would read the chip's label first, announcing the cell
        // that opens details as "Add to watchlist". The chip stays reachable as
        // an action of the cell instead.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(model.title)
        .accessibilityValue(subtitle)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(named: model.isSaved ? "Remove from watchlist" : "Add to watchlist") {
            onToggleWatchlist()
        }
    }

    private var subtitle: String {
        [model.year, model.rating].compactMap { $0 }.joined(separator: " · ")
    }

    /// The padding around the visible chip is part of the button, for the reason
    /// `MovieCell`'s chip gives: a ~28pt target in a three-up grid is below the
    /// 44pt guideline, and every miss pushes the details screen instead.
    private var bookmarkChip: some View {
        Button(action: onToggleWatchlist) {
            Image(systemName: model.isSaved ? "bookmark.fill" : "bookmark")
                .font(.footnote)
                .foregroundStyle(.white)
                .padding(6)
                // The glyph sits on artwork of any colour, so it carries its own ground.
                .background(.black.opacity(0.45), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .padding(8)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(-4)
        .accessibilityLabel(model.isSaved ? "Remove from watchlist" : "Add to watchlist")
    }
}
