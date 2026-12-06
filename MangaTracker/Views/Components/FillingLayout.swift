import SwiftUI

/// Takes exactly the space it's offered and gives it all to its content,
/// without ever asking the content how big it wants to be.
///
/// The window re-derives its minimum size from its content each time the
/// content changes, which while a long list scrolls is every frame. A
/// scroll view answers that by measuring everything inside it (at zero
/// width, so every `ViewThatFits` tries each of its layouts), and an
/// alignment query reaches it even through a fully bounded `.frame`. Behind
/// this layout those questions stop here.
///
/// Only for content that fills its container anyway, such as a page in the
/// detail column: offered no size, it reports none.
struct FillingLayout: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews _: Subviews, cache _: inout ()) -> CGSize {
        proposal.replacingUnspecifiedDimensions(by: .zero)
    }

    func placeSubviews(in bounds: CGRect, proposal _: ProposedViewSize, subviews: Subviews, cache _: inout ()) {
        for subview in subviews {
            subview.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
        }
    }

    /// The default merges the subviews' guides, which measures them.
    func explicitAlignment(
        of _: HorizontalAlignment,
        in _: CGRect,
        proposal _: ProposedViewSize,
        subviews _: Subviews,
        cache _: inout ()
    ) -> CGFloat? {
        nil
    }

    func explicitAlignment(
        of _: VerticalAlignment,
        in _: CGRect,
        proposal _: ProposedViewSize,
        subviews _: Subviews,
        cache _: inout ()
    ) -> CGFloat? {
        nil
    }
}
