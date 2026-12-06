import SwiftUI

/// Runs `content` in a view of its own, so the observable properties it
/// reads invalidate only this scope instead of the view that builds it.
///
/// SwiftUI tracks observation per `body`: a model property read while a
/// parent builds a child's arguments makes the *parent* depend on it. Moving
/// that read in here keeps a change to it from re-rendering everything else
/// the parent draws.
struct ObservationScope<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        content()
    }
}
