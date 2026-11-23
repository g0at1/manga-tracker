import SwiftData
import SwiftUI

/// The series' volumes: filter chips and one row per volume with
/// owned/read toggles (or "on its way" for an ordered one), plus a row per part under a split volume. Tapping a
/// volume opens the full editor, where the split is set up.
struct VolumesListView: View {
    @Environment(\.modelContext) private var modelContext
    @Bindable var manga: Manga

    @State private var filterMode: FilterMode = .all
    @State private var pendingBulkAction: BulkAction?
    @State private var editingVolume: Volume?
    @State private var isFetchingCovers = false

    enum FilterMode: String, CaseIterable, Identifiable {
        case all
        case missing
        case onTheirWay
        case unread

        var id: String {
            rawValue
        }

        var label: LocalizedStringKey {
            switch self {
            case .all: "Wszystkie"
            case .missing: "Brakujące"
            case .onTheirWay: "W drodze"
            case .unread: "Nieprzeczytane"
            }
        }
    }

    private enum BulkAction: Identifiable {
        case markOwnedUpTo(Volume)
        case markReadUpTo(Volume)

        var id: String {
            switch self {
            case let .markOwnedUpTo(volume): "owned-\(volume.persistentModelID)"
            case let .markReadUpTo(volume): "read-\(volume.persistentModelID)"
            }
        }
    }

    private var sortedVolumes: [Volume] {
        manga.volumes.sorted { $0.number < $1.number }
    }

    private var displayedVolumes: [Volume] {
        switch filterMode {
        case .all: sortedVolumes
        case .missing: sortedVolumes.filter { !$0.owned && !$0.isOnItsWay }
        case .onTheirWay: sortedVolumes.filter(\.isOnItsWay)
        case .unread: sortedVolumes.filter { !($0.read ?? false) }
        }
    }

    /// The cover column only appears once there's something to put in it,
    /// so a series whose covers were never fetched keeps its old density.
    private var showsCovers: Bool {
        manga.hasVolumeCovers
    }

    private func count(for mode: FilterMode) -> Int {
        switch mode {
        case .all: manga.volumes.count
        case .missing: manga.volumes.filter { !$0.owned && !$0.isOnItsWay }.count
        case .onTheirWay: manga.volumes.filter(\.isOnItsWay).count
        case .unread: manga.volumes.filter { !($0.read ?? false) }.count
        }
    }

    /// "W drodze" only earns a chip while something is ordered (or it's the
    /// filter in use).
    private var filterModes: [FilterMode] {
        FilterMode.allCases.filter { $0 != .onTheirWay || filterMode == $0 || count(for: $0) > 0 }
    }

    var body: some View {
        let displayedVolumes = displayedVolumes
        // Read once here: the rows are built lazily while scrolling, and each
        // reading `showsCovers` itself would walk every volume again.
        let showsCovers = showsCovers

        Group {
            VStack(spacing: 0) {
                toolbar
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)

                Divider().overlay(Color.mtInk.opacity(0.06))

                if displayedVolumes.isEmpty {
                    ContentUnavailableView(
                        filterMode == .all ? "Brak tomów" : "Nic do pokazania",
                        systemImage: "books.vertical",
                        description: Text(
                            filterMode == .all
                                ? "Dodaj tomy w sekcji poniżej."
                                : "Żaden tom nie pasuje do filtra."
                        )
                    )
                    .frame(minHeight: 180)
                } else {
                    LazyVStack(spacing: 0) {
                        // One lazy item per volume, its parts included, so the stack
                        // can size rows without resolving every volume's parts up front.
                        ForEach(Array(displayedVolumes.enumerated()), id: \.element.persistentModelID) { index, volume in
                            VStack(spacing: 0) {
                                if index > 0 {
                                    Divider()
                                        .overlay(Color.mtInk.opacity(0.05))
                                        .padding(.leading, 14)
                                }
                                VolumeRow(
                                    volume: volume,
                                    isAlternate: index.isMultiple(of: 2),
                                    showsCover: showsCovers,
                                    onToggleOwned: { toggleOwned(volume) },
                                    onToggleRead: { toggleRead(volume) },
                                    onOpen: { editingVolume = volume }
                                )
                                .contextMenu {
                                    Button("Edytuj tom…", systemImage: "pencil") { editingVolume = volume }
                                    if volume.isOnItsWay {
                                        Button("Dostarczony", systemImage: "cart") { volume.markOwned(true) }
                                        Button("Cofnij zamówienie", systemImage: "arrow.uturn.backward") { volume.markOrdered(false) }
                                    } else if !volume.owned {
                                        Button("W drodze", systemImage: "shippingbox") { volume.markOrdered(true) }
                                    }
                                    Divider()
                                    Button("Usuń tom", systemImage: "trash", role: .destructive) { deleteVolume(volume) }
                                }
                                ForEach(volume.sortedParts, id: \.persistentModelID) { part in
                                    VolumePartRow(
                                        part: part,
                                        partCount: volume.parts.count,
                                        isAlternate: index.isMultiple(of: 2),
                                        showsCover: showsCovers,
                                        onToggleRead: { volume.markPart(part, read: !part.read) }
                                    )
                                }
                            }
                        }
                    }
                    .padding(.bottom, 6)
                }
            }
        }
        .mtCard(padding: 0)
        .confirmationDialog(
            "Zastosować także do poprzednich tomów?",
            isPresented: Binding(
                get: { pendingBulkAction != nil },
                set: {
                    if !$0 {
                        pendingBulkAction = nil
                    }
                }
            ),
            titleVisibility: .visible,
            presenting: pendingBulkAction
        ) { action in
            Button("Tak — oznacz wszystkie do tego tomu") { apply(action, markPrevious: true) }
            Button("Nie — tylko ten tom") { apply(action, markPrevious: false) }
            Button("Anuluj", role: .cancel) {}
        } message: { _ in
            Text("Możesz oznaczyć tylko ten tom albo wszystkie wcześniejsze.")
        }
        .sheet(item: $editingVolume) { volume in
            VolumeEditSheet(volume: volume, onDelete: { deleteVolume(volume) })
        }
    }

    // MARK: - Toolbar

    private var toolbar: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Tomy")
                    .font(.headline)
                Spacer()
                let onTheirWay = count(for: .onTheirWay)
                if onTheirWay > 0 {
                    SubtleButton(title: "Dostarczone (\(onTheirWay))", systemImage: "shippingbox", tint: .orange) {
                        markOrderDelivered()
                    }
                }
                Menu {
                    Button("Oznacz wszystkie jako kupione", systemImage: "cart") { setOwned(true, for: manga.volumes) }
                    Button("Oznacz wszystkie jako przeczytane", systemImage: "checkmark.circle") { setRead(true, for: manga.volumes) }
                    Divider()
                    Button("Pobierz okładki tomów", systemImage: "photo.on.rectangle") {
                        Task { await fetchVolumeCovers() }
                    }
                    .disabled(isFetchingCovers || manga.volumes.isEmpty)
                    Divider()
                    Button("Wyczyść postęp czytania", systemImage: "arrow.counterclockwise", role: .destructive) {
                        setRead(false, for: manga.volumes)
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(.secondary)
                        .frame(width: 28, height: 28)
                        .background(Color.mtInk.opacity(0.06), in: Circle())
                }
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(filterModes) { mode in
                        FilterChip(title: mode.label, count: count(for: mode), isSelected: filterMode == mode) {
                            filterMode = mode
                        }
                    }
                }
            }
            .scrollClipDisabled()
        }
    }

    // MARK: - Mutations

    private func setOwned(_ owned: Bool, for volumes: [Volume]) {
        for volume in volumes {
            volume.markOwned(owned)
        }
    }

    private func setRead(_ read: Bool, for volumes: [Volume]) {
        for volume in volumes {
            volume.markRead(read)
        }
    }

    private func markOrderDelivered() {
        let count = manga.markOrderDelivered()
        if filterMode == .onTheirWay {
            filterMode = .all
        }
        ToastService.shared.show(L("Dostarczono %lld tomów — oznaczone jako kupione.", count), type: .success)
    }

    // MARK: - MangaDex

    /// Pulls this series' per-volume covers. AniList only has a cover for the
    /// series, so the volume rows are filled from MangaDex instead, matched
    /// through the AniList id the series already carries.
    private func fetchVolumeCovers() async {
        guard !isFetchingCovers else { return }
        isFetchingCovers = true
        defer { isFetchingCovers = false }

        do {
            let applied = try await manga.fetchVolumeCovers()
            if applied > 0 {
                ToastService.shared.show(L("Pobrano okładki dla %lld tomów.", applied), type: .success)
            } else {
                ToastService.shared.show(L("Wszystkie tomy mają już okładki."), type: .info)
            }
        } catch MangaDexService.ServiceError.seriesNotFound {
            ToastService.shared.show(L("Nie znaleziono serii w MangaDex dla: %@", manga.title), type: .error)
        } catch {
            ToastService.shared.show(L("Nie udało się pobrać okładek tomów."), type: .error)
            print("MangaDex covers error:", error)
        }
    }

    private func toggleOwned(_ volume: Volume) {
        if volume.isOnItsWay {
            // It arrived; earlier volumes are their own orders.
            setOwned(true, for: [volume])
        } else if volume.owned {
            setOwned(false, for: [volume])
        } else if let previous = manga.volumes.first(where: { $0.number == volume.number - 1 }), !previous.owned {
            pendingBulkAction = .markOwnedUpTo(volume)
        } else {
            setOwned(true, for: [volume])
        }
    }

    private func toggleRead(_ volume: Volume) {
        if volume.read ?? false {
            setRead(false, for: [volume])
        } else if let previous = manga.volumes.first(where: { $0.number == volume.number - 1 }),
                  previous.owned, !(previous.read ?? false)
        {
            pendingBulkAction = .markReadUpTo(volume)
        } else {
            setRead(true, for: [volume])
        }
    }

    private func apply(_ action: BulkAction, markPrevious: Bool) {
        switch action {
        case let .markOwnedUpTo(target):
            let volumes = markPrevious
                ? manga.volumes.filter { $0.number <= target.number }
                : [target]
            setOwned(true, for: volumes)

        case let .markReadUpTo(target):
            if markPrevious {
                let lastPreviouslyRead = manga.volumes
                    .filter { $0.number < target.number && ($0.read ?? false) }
                    .map(\.number)
                    .max() ?? 0
                let volumes = manga.volumes.filter {
                    $0.number > lastPreviouslyRead && $0.number <= target.number
                }
                setRead(true, for: volumes)
            } else {
                setRead(true, for: [target])
            }
        }
    }

    private func deleteVolume(_ volume: Volume) {
        editingVolume = nil
        manga.volumes.removeAll { $0.persistentModelID == volume.persistentModelID }
        modelContext.delete(volume)
    }
}

// MARK: - Row

private struct VolumeRow: View {
    let volume: Volume
    let isAlternate: Bool
    let showsCover: Bool
    let onToggleOwned: () -> Void
    let onToggleRead: () -> Void
    let onOpen: () -> Void

    private var isRead: Bool {
        volume.read ?? false
    }

    /// "2/3" while a split volume is under way; nothing otherwise.
    private var partsProgress: String? {
        guard volume.isSplit, !isRead else { return nil }
        return "\(volume.readPartCount)/\(volume.parts.count)"
    }

    /// One line under the volume number saying where it stands.
    private var statusLine: Text {
        if volume.isOnItsWay {
            return Text("W drodze").foregroundStyle(Color.orange)
        }
        guard volume.owned else {
            return Text("Brak w kolekcji").foregroundStyle(.tertiary)
        }
        var line = isRead
            ? Text("Przeczytany").foregroundStyle(Color.mtAccent)
            : Text("Kupiony").foregroundStyle(.secondary)
        if isRead, let readDate = volume.readDate {
            line = line + Text(verbatim: " · \(readDate.yyyyMMdd())").foregroundStyle(.secondary)
        } else if let price = volume.price, price > 0 {
            line = line + Text(verbatim: " · ").foregroundStyle(.secondary)
                + Text(price, format: .currency(code: "PLN")).foregroundStyle(.secondary)
        }
        return line
    }

    var body: some View {
        HStack(spacing: 12) {
            if showsCover {
                CoverImageView(
                    url: volume.coverURL.flatMap(URL.init(string:)),
                    cornerRadius: 4,
                    maxPixelSize: ImageCache.thumbnailMaxPixelSize
                )
                .frame(width: 30, height: 44)
                .opacity(volume.owned || volume.isOnItsWay ? 1 : 0.45)
            } else {
                Text("\(volume.number)")
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(volume.owned ? .primary : .secondary)
                    .frame(width: 38, height: 38)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(Color.mtInk.opacity(volume.owned ? 0.08 : 0.03))
                    )
            }

            VStack(alignment: .leading, spacing: 2) {
                Text("Tom \(volume.number)")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(volume.owned || volume.isOnItsWay ? .primary : .secondary)
                statusLine
                    .font(.caption)
                    .monospacedDigit()
                    .lineLimit(1)
            }

            Spacer(minLength: 4)

            if volume.isOnItsWay {
                RoundToggleButton(
                    systemImage: "shippingbox.fill",
                    accessibilityTitle: "W drodze",
                    isOn: true,
                    tint: .orange,
                    isSoft: true,
                    action: onToggleOwned
                )
            } else {
                RoundToggleButton(
                    systemImage: "cart.fill",
                    accessibilityTitle: "Kupiony",
                    isOn: volume.owned,
                    isSoft: true,
                    action: onToggleOwned
                )
            }
            RoundToggleButton(
                systemImage: "checkmark",
                accessibilityTitle: "Przeczytany",
                isOn: isRead,
                text: partsProgress,
                action: onToggleRead
            )
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .contentShape(Rectangle())
        .onTapGesture(perform: onOpen)
    }
}

/// One part of a split volume, indented under its volume's row.
private struct VolumePartRow: View {
    let part: VolumePart
    let partCount: Int
    let isAlternate: Bool
    let showsCover: Bool
    let onToggleRead: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            if showsCover {
                Color.clear.frame(width: 30, height: 1)
            } else {
                Color.clear.frame(width: 38, height: 1)
            }

            HStack(spacing: 3) {
                Image(systemName: "arrow.turn.down.right")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(.tertiary)
                Text("\(part.index)/\(partCount)")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 4)

            if let readDate = part.readDate {
                Text(readDate.yyyyMMdd())
                    .font(.caption)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }

            RoundToggleButton(
                systemImage: "checkmark",
                accessibilityTitle: "Przeczytana",
                isOn: part.read,
                action: onToggleRead
            )
            .scaleEffect(0.85)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 2)
    }
}

// MARK: - Editor

/// Everything about one volume: status, price, the three dates, and the
/// split into parts with each part's own read state.
private struct VolumeEditSheet: View {
    @Bindable var volume: Volume
    let onDelete: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var showDeleteConfirm = false

    /// Its price is known once it's ordered, even though it only counts
    /// once it arrives.
    private var hasPrice: Bool {
        volume.owned || volume.isOnItsWay
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle("Kupiony", isOn: Binding(
                        get: { volume.owned },
                        set: { volume.markOwned($0) }
                    ))
                    if !volume.owned {
                        Toggle("W drodze", isOn: Binding(
                            get: { volume.isOnItsWay },
                            set: { volume.markOrdered($0) }
                        ))
                    }
                    Toggle("Przeczytany", isOn: Binding(
                        get: { volume.read ?? false },
                        set: { volume.markRead($0) }
                    ))
                }

                Section {
                    Stepper(value: Binding(
                        get: { volume.unitCount },
                        set: { volume.setPartCount($0) }
                    ), in: 1 ... 50) {
                        HStack {
                            Text("Liczba części")
                            Spacer()
                            Text(volume.isSplit ? "\(volume.parts.count)" : "—")
                                .foregroundStyle(.secondary)
                                .monospacedDigit()
                        }
                    }
                    ForEach(volume.sortedParts, id: \.persistentModelID) { part in
                        Toggle(isOn: Binding(
                            get: { part.read },
                            set: { volume.markPart(part, read: $0) }
                        )) {
                            HStack {
                                Text("Część \(part.index)")
                                Spacer()
                                if let readDate = part.readDate {
                                    Text(readDate.yyyyMMdd())
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .monospacedDigit()
                                }
                            }
                        }
                    }
                } header: {
                    Text("Części")
                } footer: {
                    Text("Wydanie zbiorcze (np. deluxe) mieści kilka oryginalnych tomów. Każdą część oznaczysz jako przeczytaną osobno, a postęp liczy się częściami.")
                }

                Section("Cena") {
                    HStack {
                        PriceField(price: $volume.price)
                        Text("PLN")
                            .foregroundStyle(.secondary)
                    }
                    .disabled(!hasPrice)
                    .foregroundStyle(hasPrice ? .primary : .secondary)
                }

                Section("Daty") {
                    OptionalDateRow(title: volume.isOnItsWay ? "Zamówienie" : "Zakup", date: $volume.purchaseDate) {
                        // An order's date stays an order date until it arrives.
                        if !volume.isOnItsWay {
                            volume.markOwned(true)
                        }
                    }
                    OptionalDateRow(title: "Przeczytano", date: $volume.readDate) { volume.markRead(true) }
                    OptionalDateRow(title: "Premiera", date: $volume.releaseDate)
                }

                Section {
                    Button("Usuń tom", role: .destructive) { showDeleteConfirm = true }
                }
            }
            .scrollContentBackground(.hidden)
            .background(AppBackgroundView())
            .navigationTitle("Tom \(volume.number)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Gotowe") { dismiss() }
                }
            }
            .confirmationDialog("Usunąć ten tom?", isPresented: $showDeleteConfirm, titleVisibility: .visible) {
                Button("Usuń", role: .destructive) {
                    dismiss()
                    onDelete()
                }
                Button("Anuluj", role: .cancel) {}
            }
        }
        .presentationDetents([.large])
    }
}

/// Price input backed by raw text. A `value:`/`format:` TextField reformats
/// on every keystroke on iOS ("2" becomes "2,00", so the next "0" lands after
/// the decimals), so the text is only formatted when the field appears and
/// parsed into the price as the user types.
private struct PriceField: View {
    @Binding var price: Double?

    @State private var text = ""

    var body: some View {
        TextField("0,00", text: $text)
            .keyboardType(.decimalPad)
            .onAppear {
                text = price.map { $0.formatted(.number.precision(.fractionLength(2)).grouping(.never)) } ?? ""
            }
            .onChange(of: text) { _, newValue in
                let sanitized = Self.sanitize(newValue)
                if sanitized != newValue {
                    text = sanitized
                    return
                }
                let normalized = sanitized.replacingOccurrences(of: ",", with: ".")
                price = normalized.isEmpty ? nil : Double(normalized) ?? price
            }
    }

    /// Keeps digits and a single decimal separator with at most two decimals.
    private static func sanitize(_ input: String) -> String {
        var result = ""
        var separatorSeen = false
        var decimals = 0
        for char in input {
            if char.isASCII, char.isNumber {
                if separatorSeen {
                    guard decimals < 2 else { continue }
                    decimals += 1
                }
                result.append(char)
            } else if char == "," || char == ".", !separatorSeen {
                separatorSeen = true
                result.append(",")
            }
        }
        return result
    }
}

/// A date that can be unset: a toggle reveals the picker.
private struct OptionalDateRow: View {
    let title: LocalizedStringKey
    @Binding var date: Date?
    var onSet: () -> Void = {}

    var body: some View {
        Toggle(title, isOn: Binding(
            get: { date != nil },
            set: { isOn in
                date = isOn ? .now : nil
                if isOn {
                    onSet()
                }
            }
        ))
        if let current = date {
            DatePicker(
                title,
                selection: Binding(
                    get: { current },
                    set: { date = $0 }
                ),
                displayedComponents: .date
            )
            .labelsHidden()
            .datePickerStyle(.compact)
        }
    }
}
