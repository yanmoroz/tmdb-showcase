import Foundation

/// A message the view shows once.
///
/// Carried in the state like everything else, so a view model never talks to
/// its view. The id is what makes it an event: two failures with the same text
/// are two toasts, and a render for an unrelated change must not repeat one.
struct Toast: Equatable {
    let id = UUID()
    let message: String
}
