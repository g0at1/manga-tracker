import SwiftUI

/// Small building blocks shared by the phone screens. Kept apart from the
/// Mac's `DetailCard` & co. so the phone can use tighter, touch-sized chrome
/// without changing the desktop layout.
enum MT {
    static let gutter: CGFloat = 16
    static let cardRadius: CGFloat = 16
    /// The app background's base colour; used where a surface has to be
    /// opaque (a pinned header) without a blur to re-sample while scrolling.
    static let base = Color(red: 0.055, green: 0.06, blue: 0.07)
}

extension View {
    /// Flat rounded surface for a group of content.
    func mtCard(padding: CGFloat = 16, tint: Color? = nil) -> some View {
        self
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: MT.cardRadius, style: .continuous)
                    .fill(tint.map { $0.opacity(0.08) } ?? Color.white.opacity(0.05))
            )
            .overlay(
                RoundedRectangle(cornerRadius: MT.cardRadius, style: .continuous)
                    .stroke(tint.map { $0.opacity(0.22) } ?? Color.white.opacity(0.07), lineWidth: 1)
            )
    }
}

/// Section title with an optional trailing accessory.
struct MTSectionHeader<Trailing: View>: View {
    let title: LocalizedStringKey
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(.title3.weight(.bold))
            Spacer(minLength: 8)
            trailing
        }
    }
}

extension MTSectionHeader where Trailing == EmptyView {
    init(title: LocalizedStringKey) {
        self.title = title
        trailing = EmptyView()
    }
}

/// Circular progress with an optional centre label.
struct ProgressRing<Label: View>: View {
    /// 0 to 1.
    let fraction: Double
    var lineWidth: CGFloat = 6
    var tint: Color = .green
    @ViewBuilder var label: Label

    var body: some View {
        ZStack {
            Circle()
                .stroke(Color.white.opacity(0.08), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: min(max(fraction, 0), 1))
                .stroke(tint, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
            label
        }
        .animation(.easeOut(duration: 0.3), value: fraction)
    }
}

/// One small number with a caption, for the overview cards.
struct MiniMetric: View {
    let value: String
    let title: LocalizedStringKey
    let systemImage: String
    var tint: Color = .secondary
    var unit: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(value)
                    .font(.system(size: 19, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                if let unit {
                    Text(unit)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
            }
            Label {
                Text(title)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            } icon: {
                Image(systemName: systemImage)
                    .foregroundStyle(tint)
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            .labelStyle(.titleAndIcon)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Round 34pt toggle used on the volume rows: filled with its tint when on.
struct RoundToggleButton: View {
    let systemImage: String
    let accessibilityTitle: LocalizedStringKey
    let isOn: Bool
    var tint: Color = .green
    /// Replaces the icon (e.g. "2/3" parts read) when set.
    var text: String? = nil
    /// A tinted wash instead of a solid fill when on, for the state that is
    /// on for most rows (bought) so the solid one (read) stands out.
    var isSoft = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle()
                    .fill(isOn ? tint.opacity(isSoft ? 0.2 : 1) : Color.white.opacity(0.06))
                Circle()
                    .stroke(isOn ? Color.clear : Color.white.opacity(0.1), lineWidth: 1)
                if let text {
                    Text(text)
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(tint)
                } else {
                    Image(systemName: systemImage)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(isOn ? (isSoft ? tint : Color.black.opacity(0.85)) : Color.secondary)
                }
            }
            .frame(width: 36, height: 36)
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityTitle)
        .accessibilityAddTraits(isOn ? .isSelected : [])
        .sensoryFeedback(.selection, trigger: isOn)
    }
}
