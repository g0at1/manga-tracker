import SwiftUI

/// Shared surface used behind every column so the sidebar,
/// library and detail views read as one surface.
///
/// A flat base (charcoal, or a cool off-white in light mode) with two soft
/// radial glows: the chosen accent in the top-left and its companion colour
/// in the bottom-right.
struct AppBackgroundView: View {
    @Environment(\.colorScheme) private var colorScheme

    /// Tints read much stronger on a light base, so they're halved there.
    private var glowStrength: Double {
        colorScheme == .dark ? 1 : 0.5
    }

    var body: some View {
        ZStack {
            Color.mtBase

            RadialGradient(
                colors: [
                    Color.mtAccent.opacity(0.14 * glowStrength),
                    Color.mtAccent.opacity(0.04 * glowStrength),
                    .clear,
                ],
                center: .topLeading,
                startRadius: 0,
                endRadius: 900
            )

            RadialGradient(
                colors: [
                    Color.mtGlow.opacity(0.10 * glowStrength),
                    Color.mtGlow.opacity(0.03 * glowStrength),
                    .clear,
                ],
                center: .bottomTrailing,
                startRadius: 0,
                endRadius: 1100
            )

            // Slight vertical falloff so the bottom of tall windows stays grounded.
            LinearGradient(
                colors: [.clear, Color.black.opacity(colorScheme == .dark ? 0.25 : 0.03)],
                startPoint: .top,
                endPoint: .bottom
            )
        }
        .ignoresSafeArea()
    }
}
