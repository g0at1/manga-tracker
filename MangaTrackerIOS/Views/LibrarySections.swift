import SwiftData
import SwiftUI

/// Library-wide numbers in one card that fits the phone's width: a reading
/// ring on the left, four small metrics beside it.
struct LibraryOverviewCard: View {
    let stats: MangaLibraryStats

    @Environment(\.locale) private var locale

    var body: some View {
        HStack(spacing: 18) {
            ProgressRing(fraction: stats.totalReadPercent / 100, lineWidth: 8) {
                VStack(spacing: 0) {
                    Text("\(Int(stats.totalReadPercent.rounded()))%")
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .monospacedDigit()
                    Text("przeczytane")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .textCase(.uppercase)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                .padding(10)
            }
            .frame(width: 92, height: 92)

            Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 14) {
                GridRow {
                    MiniMetric(value: "\(stats.mangaCount)", title: "serii", systemImage: "books.vertical.fill", tint: .blue)
                    MiniMetric(value: "\(stats.ownedVolumesCount)", title: "tomów", systemImage: "square.stack.3d.up.fill", tint: .green)
                }
                GridRow {
                    MiniMetric(
                        value: stats.totalPaid.formatted(.number.precision(.fractionLength(0)).locale(locale)),
                        title: "wartość",
                        systemImage: "wallet.pass.fill",
                        tint: .yellow,
                        unit: "zł"
                    )
                    MiniMetric(
                        value: "\(stats.currentReadStreak)",
                        title: "dni z rzędu",
                        systemImage: stats.didReadToday ? "flame.fill" : "flame",
                        tint: stats.didReadToday ? .orange : .secondary
                    )
                }
            }
        }
        .mtCard()
    }
}

/// "Czytaj dalej": a horizontal rail of series with an owned volume left to
/// read, each with a one-tap button that marks the next volume (or part).
struct ContinueReadingRail: View {
    let items: [(manga: Manga, stats: MangaVolumeStats)]
    let onOpen: (Manga) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            MTSectionHeader(title: "Czytaj dalej")
                .padding(.horizontal, MT.gutter)

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 10) {
                    ForEach(items, id: \.manga.persistentModelID) { item in
                        ContinueReadingCard(manga: item.manga, stats: item.stats) {
                            onOpen(item.manga)
                        }
                    }
                }
                .padding(.horizontal, MT.gutter)
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.viewAligned)
        }
    }
}

private struct ContinueReadingCard: View {
    let manga: Manga
    let stats: MangaVolumeStats
    let onOpen: () -> Void

    @State private var markedCount = 0

    private var nextLabel: String {
        guard let next = stats.nextUnread else { return "" }
        if let part = stats.nextUnreadPart {
            return L("Tom %lld · część %lld/%lld", next.number, part.index, next.parts.count)
        }
        return L("Tom %lld", next.number)
    }

    var body: some View {
        HStack(spacing: 12) {
            CoverImageView(url: URL(string: manga.coverURL ?? ""), cornerRadius: 8)
                .frame(width: 52, height: 78)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

            VStack(alignment: .leading, spacing: 4) {
                Text(manga.title)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                Text(nextLabel)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Spacer(minLength: 0)
                ReadingProgressBar(fraction: stats.readPercent / 100, height: 4)
                Text("\(stats.read) z \(stats.total)")
                    .font(.caption2.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(.tertiary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if let next = stats.nextUnread {
                Button {
                    next.markNextUnitRead()
                    markedCount += 1
                } label: {
                    Image(systemName: "checkmark")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(Color.black.opacity(0.85))
                        .frame(width: 40, height: 40)
                        .background(Circle().fill(Color.green))
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("Oznacz jako przeczytany: \(nextLabel)"))
                .sensoryFeedback(.success, trigger: markedCount)
            }
        }
        .padding(10)
        .frame(width: 290, height: 98)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color.white.opacity(0.05))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color.white.opacity(0.07), lineWidth: 1)
        )
        .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .onTapGesture(perform: onOpen)
    }
}

/// Ordered volumes on the home screen, compact: one line per series and a
/// button that marks the whole lot as bought when the parcel comes.
struct OnTheirWayStrip: View {
    /// Series with at least one volume on its way, in display order.
    let mangas: [Manga]
    let onOpen: (Manga) -> Void

    private var volumeCount: Int {
        mangas.reduce(0) { $0 + $1.volumesOnTheirWay.count }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "shippingbox.fill")
                    .foregroundStyle(.orange)
                Text("W drodze")
                    .font(.subheadline.weight(.bold))
                Text("\(volumeCount)")
                    .font(.caption.weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(.orange)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(Color.orange.opacity(0.18)))
                Spacer(minLength: 8)
                Button {
                    let count = mangas.reduce(0) { $0 + $1.markOrderDelivered() }
                    ToastService.shared.show(L("Dostarczono %lld tomów — oznaczone jako kupione.", count), type: .success)
                } label: {
                    Label("Dostarczone", systemImage: "checkmark")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(Color.black.opacity(0.85))
                        .padding(.horizontal, 11)
                        .padding(.vertical, 7)
                        .background(Capsule().fill(Color.orange))
                }
                .buttonStyle(.plain)
            }

            ForEach(mangas) { manga in
                Button {
                    onOpen(manga)
                } label: {
                    HStack(spacing: 10) {
                        CoverImageView(url: URL(string: manga.coverURL ?? ""), cornerRadius: 3)
                            .frame(width: 20, height: 30)
                            .clipShape(RoundedRectangle(cornerRadius: 3, style: .continuous))
                        Text(manga.title)
                            .font(.footnote.weight(.semibold))
                            .lineLimit(1)
                        Spacer(minLength: 8)
                        Text(manga.volumesOnTheirWay.map { "#\($0.number)" }.joined(separator: ", "))
                            .font(.caption.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                        Image(systemName: "chevron.right")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(.tertiary)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .mtCard(padding: 14, tint: .orange)
    }
}

/// The category chips, pinned under the navigation bar while the grid
/// scrolls, with the sort menu fixed at the trailing edge.
struct LibraryFilterBar<SortMenu: View>: View {
    let counts: [LibraryCategory: Int]
    @Binding var selection: String
    @ViewBuilder var sortMenu: SortMenu

    @State private var isPinned = false

    var body: some View {
        HStack(spacing: 0) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(LibraryCategory.allCases) { section in
                        let count = counts[section, default: 0]
                        // Empty sections stay out of the way, unless selected.
                        if count > 0 || section == .all || selection == section.rawValue {
                            FilterChip(
                                title: section.chipLabel,
                                systemImage: section.systemImage,
                                count: count,
                                isSelected: selection == section.rawValue
                            ) {
                                withAnimation(.snappy(duration: 0.2)) {
                                    selection = section.rawValue
                                }
                            }
                        }
                    }
                }
                .padding(.leading, MT.gutter)
                .padding(.trailing, 8)
                .padding(.vertical, 10)
            }
            .mask(
                // Fade the chips out under the sort button.
                HStack(spacing: 0) {
                    Color.black
                    LinearGradient(colors: [.black, .clear], startPoint: .leading, endPoint: .trailing)
                        .frame(width: 16)
                }
            )

            sortMenu
                .padding(.trailing, MT.gutter)
                .padding(.leading, 4)
        }
        // Opaque only while stuck under the navigation bar; at rest it sits
        // on the page like the sections above it.
        .background(MT.base.opacity(isPinned ? 0.97 : 0))
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(Color.white.opacity(isPinned ? 0.08 : 0))
                .frame(height: 0.5)
        }
        .onGeometryChange(for: Bool.self) { proxy in
            proxy.frame(in: .scrollView).minY <= 0.5
        } action: { pinned in
            withAnimation(.easeOut(duration: 0.15)) { isPinned = pinned }
        }
    }
}
