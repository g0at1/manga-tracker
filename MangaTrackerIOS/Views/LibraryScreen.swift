import SwiftData
import SwiftUI

/// Home screen: stat tiles, category chips and the collection as a grid.
/// Tapping a card pushes `MangaDetailScreen`.
struct LibraryScreen: View {
    let mangas: [Manga]
    @Binding var path: [Manga]

    @Environment(\.modelContext) private var modelContext

    @AppStorage("librarySortOption") private var sortOptionRaw: String = LibrarySortOption.manual.rawValue
    @AppStorage("librarySortAscending") private var sortAscending: Bool = true
    @AppStorage("libraryCategory") private var categoryRaw: String = LibraryCategory.all.rawValue
    @AppStorage("libraryHideSpinOffs") private var hideSpinOffs = false

    @State private var searchText = ""
    @State private var isAddingManga = false
    @State private var isScanningVolume = false
    @State private var isShowingSettings = false
    @State private var mangaToDelete: Manga?

    private let horizontalPadding: CGFloat = 16

    private var sortOption: LibrarySortOption {
        LibrarySortOption(rawValue: sortOptionRaw) ?? .manual
    }

    private var category: LibraryCategory {
        LibraryCategory(rawValue: categoryRaw) ?? .all
    }

    private func filteredMangas(_ statsByID: MangaStatsByID) -> [Manga] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        let stats: (Manga) -> MangaVolumeStats = { statsByID.stats(for: $0) }
        let matching = mangas.filter { manga in
            (!hideSpinOffs || manga.isSpinOff != true)
                && (query.isEmpty || manga.title.localizedCaseInsensitiveContains(query))
                && category.contains(manga, stats: stats(manga))
        }
        let sorted = sortOption.sorted(matching, stats: stats)
        return sortAscending ? sorted : sorted.reversed()
    }

    /// Series per section for the chips.
    private func categoryCounts(_ statsByID: MangaStatsByID) -> [LibraryCategory: Int] {
        var counts: [LibraryCategory: Int] = [:]
        for manga in mangas where !hideSpinOffs || manga.isSpinOff != true {
            let stats = statsByID.stats(for: manga)
            for section in LibraryCategory.allCases where section.contains(manga, stats: stats) {
                counts[section, default: 0] += 1
            }
        }
        return counts
    }

    /// Series with a volume ordered and not arrived yet.
    private func onTheirWay(_ statsByID: MangaStatsByID) -> [Manga] {
        mangas.filter { (statsByID[$0.persistentModelID]?.onItsWay ?? 0) > 0 }
    }

    private var stats: MangaLibraryStats {
        MangaLibraryStats(mangas: mangas)
    }

    /// Series with an owned volume left to read, most recently read first.
    private func continueReading(_ statsByID: MangaStatsByID) -> [(manga: Manga, stats: MangaVolumeStats)] {
        mangas
            .filter { LibraryCategory.all.contains($0) && (!hideSpinOffs || $0.isSpinOff != true) }
            .map { (manga: $0, stats: statsByID.stats(for: $0)) }
            .filter { $0.stats.nextUnread != nil }
            .sorted { ($0.stats.lastReadDate ?? .distantPast) > ($1.stats.lastReadDate ?? .distantPast) }
            .prefix(12)
            .map { $0 }
    }

    var body: some View {
        let statsByID = mangas.volumeStatsByID
        let ordered = onTheirWay(statsByID)
        // The home sections only show on the plain library view.
        let isHome = category == .all && searchText.isEmpty
        let reading = isHome ? continueReading(statsByID) : []

        ScrollView(.vertical) {
            LazyVStack(alignment: .leading, spacing: 20, pinnedViews: .sectionHeaders) {
                if isHome, !mangas.isEmpty {
                    LibraryOverviewCard(stats: stats)
                        .padding(.horizontal, horizontalPadding)
                }
                if !reading.isEmpty {
                    ContinueReadingRail(items: reading) { path.append($0) }
                }
                if isHome, !ordered.isEmpty {
                    OnTheirWayStrip(mangas: ordered) { path.append($0) }
                        .padding(.horizontal, horizontalPadding)
                }

                Section {
                    grid(mangas: filteredMangas(statsByID), statsByID: statsByID)
                } header: {
                    LibraryFilterBar(counts: categoryCounts(statsByID), selection: $categoryRaw) {
                        sortMenu
                    }
                }
            }
            .padding(.top, 4)
            .padding(.bottom, 32)
        }
        .background(AppBackgroundView())
        .navigationTitle("Biblioteka")
        .searchable(text: $searchText, prompt: "Szukaj tytułu…")
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button {
                    isShowingSettings = true
                } label: {
                    Label("Ustawienia", systemImage: "gearshape")
                }
            }
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button {
                    isScanningVolume = true
                } label: {
                    Label("Skanuj tom", systemImage: "barcode.viewfinder")
                }
                Button {
                    isAddingManga = true
                } label: {
                    Label("Dodaj mangę", systemImage: "plus")
                }
            }
        }
        .sheet(isPresented: $isAddingManga) {
            AddMangaSheet(nextSortOrder: (mangas.compactMap(\.sortOrder).max() ?? -1) + 1) { manga in
                path.append(manga)
            }
        }
        .sheet(isPresented: $isScanningVolume) {
            ScanVolumeSheet(
                mangas: mangas,
                nextSortOrder: (mangas.compactMap(\.sortOrder).max() ?? -1) + 1
            ) { manga in
                path.append(manga)
            }
        }
        .sheet(isPresented: $isShowingSettings) {
            SettingsScreen()
        }
        .confirmationDialog(
            "Usunąć tę serię?",
            isPresented: Binding(
                get: { mangaToDelete != nil },
                set: {
                    if !$0 {
                        mangaToDelete = nil
                    }
                }
            ),
            titleVisibility: .visible,
            presenting: mangaToDelete
        ) { manga in
            Button("Usuń", role: .destructive) { delete(manga) }
            Button("Anuluj", role: .cancel) {}
        } message: { manga in
            Text("„\(manga.title)” i wszystkie jej tomy zostaną usunięte także na pozostałych urządzeniach.")
        }
    }

    // MARK: - Sort

    private var sortMenu: some View {
        Menu {
            Picker("Sortuj", selection: $sortOptionRaw) {
                ForEach(LibrarySortOption.allCases) { option in
                    Label(option.label, systemImage: option.systemImage)
                        .tag(option.rawValue)
                }
            }
            .pickerStyle(.inline)

            Divider()

            Picker("Kierunek", selection: $sortAscending) {
                Label("Rosnąco", systemImage: "arrow.up").tag(true)
                Label("Malejąco", systemImage: "arrow.down").tag(false)
            }
            .pickerStyle(.inline)

            Divider()

            Toggle("Ukryj spin-offy", isOn: $hideSpinOffs)
        } label: {
            Image(systemName: "arrow.up.arrow.down")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(hideSpinOffs ? Color.mtAccent : .secondary)
                .frame(width: 32, height: 32)
                .background(Circle().fill(Color.mtInk.opacity(0.07)))
                .overlay(Circle().stroke(Color.mtInk.opacity(0.08), lineWidth: 1))
                .contentShape(Circle())
                .accessibilityLabel(Text("Sortuj"))
        }
    }

    // MARK: - Grid

    private func grid(
        mangas filteredMangas: [Manga],
        statsByID: MangaStatsByID
    ) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            if mangas.isEmpty {
                ContentUnavailableView {
                    Label("Pusta biblioteka", systemImage: "books.vertical")
                } description: {
                    Text("Dodaj pierwszą serię, żeby zacząć śledzić kolekcję.")
                } actions: {
                    Button("Dodaj mangę") { isAddingManga = true }
                        .buttonStyle(.borderedProminent)
                        .tint(Color.mtAccent)
                }
                .padding(.vertical, 40)
            } else if filteredMangas.isEmpty {
                ContentUnavailableView(
                    "Brak wyników",
                    systemImage: "magnifyingglass",
                    description: Text("Żadna seria nie pasuje do wybranych filtrów.")
                )
                .padding(.vertical, 40)
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 100, maximum: 180), spacing: 14, alignment: .top)], spacing: 22) {
                    ForEach(filteredMangas) { manga in
                        let stats = statsByID.stats(for: manga)
                        NavigationLink(value: manga) {
                            MangaCardView(manga: manga, stats: stats)
                        }
                        .buttonStyle(.plain)
                        .contextMenu { contextMenu(for: manga, stats: stats) }
                    }
                }
            }
        }
        .padding(.horizontal, horizontalPadding)
    }

    @ViewBuilder
    private func contextMenu(for manga: Manga, stats: MangaVolumeStats) -> some View {
        if stats.nextUnread != nil {
            Button("Oznacz kolejny tom jako przeczytany", systemImage: "checkmark.circle") {
                manga.markNextAsRead()
            }
        }
        Button(
            manga.isFavorite == true ? "Usuń z ulubionych" : "Dodaj do ulubionych",
            systemImage: manga.isFavorite == true ? "heart.slash" : "heart"
        ) {
            manga.isFavorite = !(manga.isFavorite ?? false)
        }
        Toggle("Planowana", systemImage: "bookmark", isOn: Binding(
            get: { manga.isPlanned ?? false },
            set: { manga.isPlanned = $0 }
        ))
        Toggle("Sprzedane", systemImage: "tag", isOn: Binding(
            get: { manga.isSold ?? false },
            set: { manga.isSold = $0 }
        ))
        Toggle("Spin-off", systemImage: "arrow.triangle.branch", isOn: Binding(
            get: { manga.isSpinOff ?? false },
            set: { manga.isSpinOff = $0 }
        ))
        Divider()
        Button("Usuń serię", systemImage: "trash", role: .destructive) {
            mangaToDelete = manga
        }
    }

    private func delete(_ manga: Manga) {
        path.removeAll { $0.persistentModelID == manga.persistentModelID }
        modelContext.delete(manga)
    }
}
