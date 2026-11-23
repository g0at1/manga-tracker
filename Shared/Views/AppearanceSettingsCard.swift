import SwiftUI

/// Ustawienia card for light / dark mode and the accent colour.
struct AppearanceSettingsCard: View {
    @Bindable var theme: ThemeStore = .shared

    var body: some View {
        DetailCard {
            VStack(alignment: .leading, spacing: 14) {
                DetailCardTitle(title: "Wygląd", systemImage: "paintpalette.fill")

                Picker("Tryb", selection: $theme.appearance) {
                    ForEach(AppAppearance.allCases) { appearance in
                        Label(appearance.title, systemImage: appearance.systemImage)
                            .tag(appearance)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()

                VStack(alignment: .leading, spacing: 8) {
                    Text("Kolor akcentu")
                        .font(.subheadline)
                    HStack(spacing: 10) {
                        ForEach(AppAccent.allCases) { accent in
                            AccentSwatch(accent: accent, isSelected: theme.accent == accent) {
                                withAnimation(.easeOut(duration: 0.2)) {
                                    theme.accent = accent
                                }
                            }
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

private struct AccentSwatch: View {
    let accent: AppAccent
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Circle()
                .fill(accent.color)
                .frame(width: 26, height: 26)
                .overlay {
                    if isSelected {
                        Image(systemName: "checkmark")
                            .font(.system(size: 11, weight: .heavy))
                            .foregroundStyle(accent.onAccent)
                    }
                }
                .padding(3)
                .overlay(
                    Circle().stroke(isSelected ? accent.color : .clear, lineWidth: 2)
                )
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(accent.title))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        #if os(iOS)
            .sensoryFeedback(.selection, trigger: isSelected) { _, selected in selected }
        #endif
    }
}
