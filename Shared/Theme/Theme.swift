import SwiftUI
#if canImport(UIKit)
    import UIKit
#elseif canImport(AppKit)
    import AppKit
#endif

// MARK: - Choices

/// Light / dark mode, picked in Ustawienia. Stored per device.
enum AppAppearance: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    static let storageKey = "appAppearance"
    /// The apps were dark-only before the setting existed, so they stay dark
    /// until someone picks otherwise.
    static let fallback: AppAppearance = .dark

    var id: String {
        rawValue
    }

    var title: LocalizedStringKey {
        switch self {
        case .system: "Systemowy"
        case .light: "Jasny"
        case .dark: "Ciemny"
        }
    }

    var systemImage: String {
        switch self {
        case .system: "circle.lefthalf.filled"
        case .light: "sun.max.fill"
        case .dark: "moon.fill"
        }
    }

    /// `nil` follows the system.
    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}

/// The app's highlight colour: buttons, selection, progress, read state and
/// the background glow. Stored per device.
enum AppAccent: String, CaseIterable, Identifiable {
    case green
    case teal
    case blue
    case indigo
    case purple
    case pink
    case orange

    static let storageKey = "appAccent"
    static let fallback: AppAccent = .green

    var id: String {
        rawValue
    }

    var title: LocalizedStringKey {
        switch self {
        case .green: "Zielony"
        case .teal: "Morski"
        case .blue: "Niebieski"
        case .indigo: "Indygo"
        case .purple: "Fioletowy"
        case .pink: "Różowy"
        case .orange: "Pomarańczowy"
        }
    }

    /// The system colours already have tuned light and dark variants.
    var color: Color {
        switch self {
        case .green: .green
        case .teal: .teal
        case .blue: .blue
        case .indigo: .indigo
        case .purple: .purple
        case .pink: .pink
        case .orange: .orange
        }
    }

    /// The second, cooler glow in the background's opposite corner.
    var glow: Color {
        switch self {
        case .green: .teal
        case .teal: .blue
        case .blue: .indigo
        case .indigo: .purple
        case .purple: .pink
        case .pink: .purple
        case .orange: .pink
        }
    }

    /// Text and icons drawn on a solid accent fill.
    var onAccent: Color {
        switch self {
        case .green, .teal, .orange: Color.black.opacity(0.85)
        case .blue, .indigo, .purple, .pink: .white
        }
    }
}

// MARK: - Store

/// The chosen appearance and accent. Observable, so any view body that reads
/// `Color.mtAccent` (or the store) redraws when the choice changes; no tree
/// rebuild and no environment plumbing through every view.
@Observable
final class ThemeStore {
    static let shared = ThemeStore()

    var appearance: AppAppearance {
        didSet { defaults.set(appearance.rawValue, forKey: AppAppearance.storageKey) }
    }

    var accent: AppAccent {
        didSet { defaults.set(accent.rawValue, forKey: AppAccent.storageKey) }
    }

    @ObservationIgnored private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        appearance = defaults.string(forKey: AppAppearance.storageKey)
            .flatMap(AppAppearance.init(rawValue:)) ?? .fallback
        accent = defaults.string(forKey: AppAccent.storageKey)
            .flatMap(AppAccent.init(rawValue:)) ?? .fallback
    }
}

// MARK: - Tokens

extension Color {
    /// The chosen accent. Read inside a view body so the view tracks it.
    static var mtAccent: Color {
        ThemeStore.shared.accent.color
    }

    /// Foreground for content on a solid `mtAccent` fill.
    static var mtOnAccent: Color {
        ThemeStore.shared.accent.onAccent
    }

    /// The background's second glow colour.
    static var mtGlow: Color {
        ThemeStore.shared.accent.glow
    }

    /// The app background's flat base, for surfaces that must be opaque
    /// (a pinned header, a fade into the page).
    static let mtBase = Color(
        light: (0.953, 0.957, 0.965),
        dark: (0.055, 0.06, 0.07)
    )

    /// A step above the base: sticky table headers.
    static let mtElevated = Color(
        light: (0.925, 0.93, 0.94),
        dark: (0.075, 0.08, 0.09)
    )

    /// Floating chrome such as chart hover labels.
    static let mtRaised = Color(
        light: (1, 1, 1),
        dark: (0.1, 0.11, 0.12)
    )

    /// Ink for translucent overlays: white on dark, black on light. Use with
    /// `.opacity(_:)` for fills, strokes, hovers and dividers.
    static let mtInk = Color(light: (0, 0, 0), dark: (1, 1, 1))

    /// Card fill: a faint lift on dark, near-white on light.
    static let mtCard = Color(
        light: (1, 1, 1, 0.72),
        dark: (1, 1, 1, 0.04)
    )

    /// Card hairline.
    static let mtCardStroke = Color(
        light: (0, 0, 0, 0.07),
        dark: (1, 1, 1, 0.07)
    )
}

private extension Color {
    typealias RGB = (Double, Double, Double)
    typealias RGBA = (Double, Double, Double, Double)

    init(light: RGB, dark: RGB) {
        self.init(light: (light.0, light.1, light.2, 1), dark: (dark.0, dark.1, dark.2, 1))
    }

    /// A colour that resolves per appearance, so a static token follows the
    /// view's colour scheme without being re-created in every body.
    init(light: RGBA, dark: RGBA) {
        #if canImport(UIKit)
            self.init(uiColor: UIColor { traits in
                let c = traits.userInterfaceStyle == .dark ? dark : light
                return UIColor(red: c.0, green: c.1, blue: c.2, alpha: c.3)
            })
        #elseif canImport(AppKit)
            self.init(nsColor: NSColor(name: nil) { appearance in
                let isDark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
                let c = isDark ? dark : light
                return NSColor(srgbRed: c.0, green: c.1, blue: c.2, alpha: c.3)
            })
        #endif
    }
}

// MARK: - Applying

extension View {
    /// Applies the chosen appearance and accent to a window's content.
    func themed(_ theme: ThemeStore = .shared) -> some View {
        modifier(ThemeModifier(theme: theme))
    }
}

private struct ThemeModifier: ViewModifier {
    let theme: ThemeStore

    func body(content: Content) -> some View {
        content
            .tint(theme.accent.color)
            // Set on the window (iOS) or the app (macOS) rather than with
            // `preferredColorScheme`: that one doesn't reach a sheet that is
            // already open (Ustawienia itself) and doesn't reliably go back
            // to following the system once set.
            .onAppear { Self.apply(theme.appearance) }
            .onChange(of: theme.appearance) { _, appearance in Self.apply(appearance) }
    }

    #if os(iOS)
        private static func apply(_ appearance: AppAppearance) {
            let style: UIUserInterfaceStyle = switch appearance {
            case .system: .unspecified
            case .light: .light
            case .dark: .dark
            }
            for case let scene as UIWindowScene in UIApplication.shared.connectedScenes {
                for window in scene.windows {
                    window.overrideUserInterfaceStyle = style
                }
            }
        }
    #elseif os(macOS)
        private static func apply(_ appearance: AppAppearance) {
            NSApp.appearance = switch appearance {
            case .system: nil
            case .light: NSAppearance(named: .aqua)
            case .dark: NSAppearance(named: .darkAqua)
            }
        }
    #endif
}
