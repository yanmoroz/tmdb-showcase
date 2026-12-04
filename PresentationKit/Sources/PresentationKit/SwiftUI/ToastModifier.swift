import SwiftUI

/// A message to show once. The id is what makes it an event: two failures with
/// the same text are two toasts.
public struct ToastMessage: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let message: String

    public init(_ message: String) {
        self.id = UUID()
        self.message = message
    }
}

extension View {
    /// `ToastView` for SwiftUI: shows each new message above the bottom safe area
    /// for the same four seconds, then hides it.
    public func toast(_ toast: ToastMessage?) -> some View {
        modifier(ToastModifier(toast: toast))
    }
}

private struct ToastModifier: ViewModifier {
    private static let visibleDuration: Duration = .seconds(4)

    let toast: ToastMessage?
    @State private var visible: ToastMessage?

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .bottom) {
                if let visible {
                    Text(visible.message)
                        .font(.subheadline)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 12)
                        .padding(.horizontal, 16)
                        .background(
                            Color(uiColor: .secondarySystemBackground),
                            in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                        )
                        .padding(16)
                        .transition(.opacity)
                }
            }
            .task(id: toast?.id) {
                guard let toast else { return }
                withAnimation(.easeInOut(duration: 0.2)) { visible = toast }

                try? await Task.sleep(for: Self.visibleDuration)
                guard !Task.isCancelled else { return }
                withAnimation(.easeInOut(duration: 0.2)) { visible = nil }
            }
    }
}
