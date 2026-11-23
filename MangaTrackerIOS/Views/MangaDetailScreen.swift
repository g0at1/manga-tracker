import SwiftData
import SwiftUI

/// One series: banner hero, stats and progress, the volumes list, then the
/// add-volumes form, note and synopsis.
struct MangaDetailScreen: View {
    @Bindable var manga: Manga

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale

    @State private var isRefreshingAniList = false
    @State private var isEditing = false
    @State private var showDeleteConfirm = false
    @State private var showMarketSheet = false
    @State private var hoveredRating: Double?

    private let horizontalPadding: CGFloat = 16

    var body: some View {
        // A series deleted underneath an open page (sync) can't be read;
        // `RootView` pops it, this just avoids touching it until then.
        if manga.isDeleted {
            Color.clear
        } else {
            content
        }
    }

    private var content: some View {
        ScrollView(.vertical) {
            VStack(alignment: .leading, spacing: 20) {
                DetailHeaderView(manga: manga)

                VStack(alignment: .leading, spacing: 16) {
                    progressCard
                    VolumesListView(manga: manga)
                    DetailSidePanelView(manga: manga)
                }
                .padding(.horizontal, horizontalPadding)
            }
            .padding(.bottom, 32)
        }
        .background(AppBackgroundView())
        .navigationTitle(manga.title.isEmpty ? "Szczegóły" : manga.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button {
                    manga.isFavorite = !(manga.isFavorite ?? false)
                } label: {
                    Label(
                        manga.isFavorite == true ? "Usuń z ulubionych" : "Dodaj do ulubionych",
                        systemImage: manga.isFavorite == true ? "heart.fill" : "heart"
                    )
                }
                .tint(manga.isFavorite == true ? .red : nil)
                .sensoryFeedback(.selection, trigger: manga.isFavorite)

                Menu {
                    Button("Odśwież z AniList", systemImage: "arrow.clockwise") {
                        Task { await refreshAniListInfo() }
                    }
                    .disabled(isRefreshingAniList || manga.title.trimmingCharacters(in: .whitespaces).isEmpty)
                    Button("Szukaj ogłoszeń", systemImage: "tag") { showMarketSheet = true }
                        .disabled(manga.title.trimmingCharacters(in: .whitespaces).isEmpty)
                    Button("Edytuj tytuł i okładkę…", systemImage: "pencil") { isEditing = true }
                    Divider()
                    if !(manga.isPlanned ?? false) {
                        Toggle("Sprzedane", systemImage: "tag", isOn: Binding(
                            get: { manga.isSold ?? false },
                            set: { manga.isSold = $0 }
                        ))
                    }
                    Toggle("Spin-off", systemImage: "arrow.triangle.branch", isOn: Binding(
                        get: { manga.isSpinOff ?? false },
                        set: { manga.isSpinOff = $0 }
                    ))
                    Toggle("Planowana", systemImage: "bookmark", isOn: Binding(
                        get: { manga.isPlanned ?? false },
                        set: { manga.isPlanned = $0 }
                    ))
                    Divider()
                    Button("Usuń serię", systemImage: "trash", role: .destructive) { showDeleteConfirm = true }
                } label: {
                    if isRefreshingAniList {
                        ProgressView()
                    } else {
                        Label("Więcej", systemImage: "ellipsis")
                    }
                }
            }
        }
        .sheet(isPresented: $isEditing) {
            EditMangaSheet(manga: manga)
        }
        .sheet(isPresented: $showMarketSheet) {
            MarketSearchView(initialQuery: manga.title)
        }
        .confirmationDialog("Usunąć tę serię?", isPresented: $showDeleteConfirm, titleVisibility: .visible) {
            Button("Usuń", role: .destructive) {
                dismiss()
                modelContext.delete(manga)
            }
            Button("Anuluj", role: .cancel) {}
        } message: {
            Text("„\(manga.title)” i wszystkie jej tomy zostaną usunięte także na pozostałych urządzeniach.")
        }
    }

    // MARK: - Progress

    /// Reading ring, the collection numbers, what to do next and the rating.
    private var progressCard: some View {
        let stats = manga.volumeStats

        return VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 16) {
                ProgressRing(fraction: stats.readPercent / 100, lineWidth: 7) {
                    Text("\(Int(stats.readPercent.rounded()))%")
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                        .monospacedDigit()
                }
                .frame(width: 70, height: 70)

                VStack(alignment: .leading, spacing: 6) {
                    Text("\(stats.read) z \(stats.total) przeczytanych")
                        .font(.headline)
                        .monospacedDigit()
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 12) { collectionFacts(stats) }
                        VStack(alignment: .leading, spacing: 4) { collectionFacts(stats) }
                    }
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                }
            }

            Divider().overlay(Color.mtInk.opacity(0.08))

            nextStep(stats)

            Divider().overlay(Color.mtInk.opacity(0.08))

            HStack(spacing: 10) {
                StarRatingView(
                    rating: Binding(
                        get: { manga.rating ?? 0 },
                        set: { manga.rating = $0 }
                    ),
                    hoverRating: $hoveredRating,
                    starSize: 24,
                    spacing: 8
                )
                Spacer()
                Text((manga.rating ?? 0) == 0 ? "Oceń" : String(format: "%.1f", manga.rating ?? 0))
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle((manga.rating ?? 0) == 0 ? .secondary : .primary)
            }
        }
        .mtCard()
    }

    @ViewBuilder
    private func collectionFacts(_ stats: MangaVolumeStats) -> some View {
        Label("\(stats.owned) kupionych", systemImage: "cart.fill")
        Label(
            stats.totalPaid.formatted(.currency(code: "PLN").locale(locale)),
            systemImage: "wallet.pass.fill"
        )
        if stats.onItsWay > 0 {
            Label("\(stats.onItsWay) w drodze", systemImage: "shippingbox.fill")
                .foregroundStyle(.orange)
        }
    }

    @ViewBuilder
    private func nextStep(_ stats: MangaVolumeStats) -> some View {
        if let next = stats.nextUnread {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Następny do przeczytania")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    if let part = stats.nextUnreadPart {
                        Text("Tom \(next.number) · część \(part.index)/\(next.parts.count)")
                            .font(.subheadline.weight(.semibold))
                    } else {
                        Text("Tom \(next.number)")
                            .font(.subheadline.weight(.semibold))
                    }
                }
                Spacer()
                AccentButton(title: "Przeczytany", systemImage: "checkmark") {
                    next.markNextUnitRead()
                }
            }
        } else if stats.onItsWay > 0 {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Czekasz na dostawę")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text("W drodze: \(stats.onItsWay)")
                        .font(.subheadline.weight(.semibold))
                }
                Spacer()
                SubtleButton(title: "Dostarczone", systemImage: "shippingbox", tint: .orange) {
                    manga.markOrderDelivered()
                }
            }
        } else if let missing = stats.firstMissing {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Następny do kupienia")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text("Tom \(missing.number)")
                        .font(.subheadline.weight(.semibold))
                }
                Spacer()
                SubtleButton(title: "Kupiony", systemImage: "cart") {
                    missing.markOwned(true)
                }
            }
        } else if stats.total == 0 {
            Text("Dodaj tomy poniżej")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        } else {
            Label("Wszystkie tomy przeczytane", systemImage: "checkmark.seal.fill")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.mtAccent)
        }
    }

    // MARK: - AniList

    private func refreshAniListInfo() async {
        let title = manga.title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else {
            ToastService.shared.show(L("Najpierw wpisz tytuł mangi."), type: .error)
            return
        }

        isRefreshingAniList = true
        defer { isRefreshingAniList = false }

        do {
            guard let info = try await AniListService.fetchMangaInfo(title: title) else {
                ToastService.shared.show(L("Nie znaleziono danych w AniList dla: %@", title), type: .error)
                return
            }
            manga.applyAniListInfo(info)

            // AniList has a cover for the series only, so the volumes it just
            // created are filled from MangaDex. A failure here is silent: the
            // series data is already in, and the volume list has a menu item
            // to try the covers again.
            _ = try? await manga.fetchVolumeCovers()

            ToastService.shared.show(L("Dane z AniList odświeżone dla %@.", title), type: .success)
        } catch {
            ToastService.shared.show(L("Nie udało się odświeżyć danych z AniList."), type: .error)
            print("AniList refresh error:", error)
        }
    }
}

// MARK: - Header

/// Banner fading into the page, the cover beside the title overlapping its
/// bottom edge, then one row of metadata and genre pills.
private struct DetailHeaderView: View {
    let manga: Manga

    private let bannerHeight: CGFloat = 210
    private let coverWidth: CGFloat = 108
    /// How far the cover/title row reaches up into the banner.
    private let overlap: CGFloat = 96

    private var coverHeight: CGFloat {
        coverWidth * 1.5
    }

    private var genres: [String] {
        manga.aniListGenresRaw?
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty } ?? []
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            banner
                .frame(height: bannerHeight)
                .frame(maxWidth: .infinity)

            HStack(alignment: .bottom, spacing: 14) {
                cover

                VStack(alignment: .leading, spacing: 6) {
                    statusBadges
                    Text(manga.title)
                        .font(.system(size: 24, weight: .bold, design: .rounded))
                        .lineLimit(3)
                        .minimumScaleFactor(0.8)
                        .fixedSize(horizontal: false, vertical: true)
                    if let author = manga.aniListAuthor, !author.isEmpty {
                        Text(author)
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                .padding(.bottom, 2)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 16)
            .padding(.top, -overlap - 14)

            metadataRow
        }
    }

    @ViewBuilder
    private var statusBadges: some View {
        let isSold = manga.isSold ?? false
        let isSpinOff = manga.isSpinOff ?? false
        let isPlanned = manga.isPlanned ?? false
        if isSold || isSpinOff || isPlanned {
            HStack(spacing: 6) {
                if isSold {
                    StatusBadge(text: "Sprzedane", color: .red)
                }
                if isSpinOff {
                    StatusBadge(text: "Spin-off", color: .gray)
                }
                if isPlanned {
                    StatusBadge(text: "Planowana", color: .blue)
                }
            }
        }
    }

    /// AniList status, score, years and genres in one swipeable row.
    @ViewBuilder
    private var metadataRow: some View {
        let hasMetadata = manga.aniListStatus != nil || manga.aniListAverageScore != nil
            || manga.aniListStartDate != nil || manga.aniListEndDate != nil || !genres.isEmpty
        if hasMetadata {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    if let status = manga.aniListStatus {
                        MetadataPill(
                            icon: "dot.radiowaves.left.and.right",
                            text: formatAniListStatus(status),
                            tint: Color.mtAccent
                        )
                    }
                    if let score = manga.aniListAverageScore {
                        MetadataPill(icon: "star.fill", text: "\(score)%", tint: .yellow)
                    }
                    if manga.aniListStartDate != nil || manga.aniListEndDate != nil {
                        MetadataPill(icon: "calendar", text: dateRangeText)
                    }
                    ForEach(genres, id: \.self) { genre in
                        Text(genre)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(Color.mtInk.opacity(0.04), in: Capsule())
                    }
                }
                .padding(.horizontal, 16)
            }
        }
    }

    private var banner: some View {
        GeometryReader { proxy in
            ZStack {
                if let url = URL(string: manga.bannerImage ?? ""), !(manga.bannerImage ?? "").isEmpty {
                    BannerImageView(url: url, size: proxy.size)
                } else if let url = URL(string: manga.coverURL ?? ""), !(manga.coverURL ?? "").isEmpty {
                    // No banner: the cover, blown up and blurred once
                    // (static, so it isn't re-sampled while scrolling).
                    CoverImageView(url: url, cornerRadius: 0)
                        .frame(width: proxy.size.width, height: proxy.size.height)
                        .blur(radius: 30)
                        .opacity(0.5)
                        .clipped()
                } else {
                    RadialGradient(
                        colors: [Color.mtAccent.opacity(0.22), .clear],
                        center: .topLeading,
                        startRadius: 0,
                        endRadius: 500
                    )
                }

                LinearGradient(
                    colors: [.clear, MT.base.opacity(0.6), MT.base],
                    startPoint: UnitPoint(x: 0.5, y: 0.25),
                    endPoint: .bottom
                )
            }
        }
    }

    private var cover: some View {
        Color.clear
            .frame(width: coverWidth, height: coverHeight)
            .overlay(
                CoverImageView(url: URL(string: manga.coverURL ?? ""), cornerRadius: 12)
            )
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(Color.mtInk.opacity(0.12), lineWidth: 1)
            )
            // Shadow cast by a plain shape behind the cover: shadowing the
            // image itself needs an offscreen pass on every scrolled frame.
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color.black)
                    .shadow(color: .black.opacity(0.55), radius: 18, y: 10)
            )
    }

    private var dateRangeText: String {
        func year(_ date: Date?) -> String {
            guard let date else { return "…" }
            return String(Calendar.current.component(.year, from: date))
        }
        let start = year(manga.aniListStartDate)
        let end = manga.aniListEndDate == nil
            ? (manga.aniListStatus == "RELEASING" ? L("obecnie") : "…")
            : year(manga.aniListEndDate)
        return start == end ? start : "\(start) – \(end)"
    }
}
