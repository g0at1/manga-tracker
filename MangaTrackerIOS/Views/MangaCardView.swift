import SwiftUI

/// A single series in the library grid: the cover carries the progress
/// bar and status marks, with the title and a one-line summary below.
///
/// `stats` comes from the library, which computes them for every series in
/// one pass; walking `manga.volumes` here would fault the volumes and their
/// parts in on the main thread each time a card scrolls into view.
struct MangaCardView: View {
    let manga: Manga
    let stats: MangaVolumeStats

    private static let cornerRadius: CGFloat = 12

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            cover

            VStack(alignment: .leading, spacing: 2) {
                Text(manga.title)
                    .font(.footnote.weight(.semibold))
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)

                summary
                    .font(.caption2.weight(.medium))
                    .monospacedDigit()
                    .lineLimit(1)
            }
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var summary: some View {
        if stats.total == 0 {
            Text("Brak tomów")
                .foregroundStyle(.tertiary)
        } else if stats.allRead {
            Label("Przeczytane \(stats.total)", systemImage: "checkmark")
                .labelStyle(.titleAndIcon)
                .foregroundStyle(Color.mtAccent)
        } else {
            Text("\(stats.read) z \(stats.total) · \(Int(stats.readPercent.rounded()))%")
                .foregroundStyle(.secondary)
        }
    }

    /// 2:3 cover with the marks in the corners and progress along the bottom.
    private var cover: some View {
        Color.clear
            .aspectRatio(2 / 3, contentMode: .fit)
            .overlay(
                CoverImageView(
                    url: URL(string: manga.coverURL ?? ""),
                    cornerRadius: Self.cornerRadius
                )
            )
            .overlay(alignment: .bottom) {
                if stats.total > 0, !stats.allRead {
                    // Dark fade so the bar reads on light covers too.
                    LinearGradient(colors: [.clear, .black.opacity(0.65)], startPoint: .top, endPoint: .bottom)
                        .frame(height: 28)
                        .overlay(alignment: .bottom) {
                            ReadingProgressBar(fraction: stats.readPercent / 100, height: 4)
                                .padding(.horizontal, 8)
                                .padding(.bottom, 7)
                        }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: Self.cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Self.cornerRadius, style: .continuous)
                    .stroke(Color.mtInk.opacity(0.1), lineWidth: 1)
            )
            .overlay(alignment: .topLeading) {
                if manga.isFavorite ?? false {
                    CoverMark(systemImage: "heart.fill", tint: .red)
                        .padding(6)
                }
            }
            .overlay(alignment: .topTrailing) {
                VStack(spacing: 4) {
                    if stats.allRead {
                        CoverMark(systemImage: "checkmark", tint: Color.mtAccent, filled: true)
                    }
                    if manga.isSold ?? false {
                        CoverMark(systemImage: "tag.fill", tint: .red)
                    }
                    if manga.isPlanned ?? false {
                        CoverMark(systemImage: "bookmark.fill", tint: .blue)
                    }
                    if manga.isSpinOff ?? false {
                        CoverMark(systemImage: "arrow.triangle.branch", tint: .white)
                    }
                }
                .padding(6)
            }
    }
}

/// Small round icon pinned on a cover corner.
struct CoverMark: View {
    let systemImage: String
    let tint: Color
    var filled = false

    var body: some View {
        Image(systemName: systemImage)
            .font(.system(size: 10, weight: .bold))
            .foregroundStyle(filled ? Color.mtOnAccent : tint)
            .frame(width: 22, height: 22)
            // A flat fill rather than a material: a blur per card has to be
            // re-sampled every frame while scrolling.
            .background(Circle().fill(filled ? tint : Color.black.opacity(0.65)))
            .overlay(Circle().stroke(Color.white.opacity(filled ? 0 : 0.16), lineWidth: 1))
    }
}

/// Small capsule pinned on a cover: "Sprzedane", "Spin-off", "Planowana".
struct StatusBadge: View {
    let text: LocalizedStringKey
    let color: Color

    var body: some View {
        Text(text)
            .font(.caption2.weight(.bold))
            .foregroundStyle(.white)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(color.opacity(0.95), in: Capsule())
    }
}
