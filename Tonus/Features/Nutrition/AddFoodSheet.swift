import SwiftUI
import TonusCore

/// Lebensmittel mit Menge, wie es aus Suche, Barcode oder Rezeptzutat zurückkommt.
struct FoodPick {
    var food: FoodItem
    var amount: Double
    var portion: Portion?
    var count: Double?
}

/// Eintragen in eine Mahlzeit: suchen, scannen, fotografieren. Bleibt offen, bis man fertig ist.
struct AddFoodSheet: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    let target: MealTarget
    @State private var added = 0

    private var meal: MealSlot? { app.settings.meals.first { $0.id == target.mealID } }

    var body: some View {
        FoodBrowser(title: meal?.name ?? String(localized: "Eintragen"), confirmTitle: "Eintragen", mealID: target.mealID, addedCount: added) { pick in
            add([DiaryEntry(day: target.day, mealID: target.mealID, food: pick.food, amount: pick.amount, portionLabel: pick.portion?.label, portionCount: pick.count)])
        } photo: { entries in
            add(entries.map { var entry = $0; entry.day = target.day; entry.mealID = target.mealID; return entry })
        } template: { template in
            add(template.items.map { DiaryEntry(day: target.day, mealID: target.mealID, food: $0.food, amount: $0.amount) })
        }
    }

    private func add(_ entries: [DiaryEntry]) {
        app.nutrition.add(entries)
        added += entries.count
        Haptics.plate()
    }
}

/// Suche über alle Quellen. Wird auch für Rezeptzutaten genutzt.
struct FoodBrowser: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    let title: String
    let confirmTitle: LocalizedStringKey
    var mealID: String?
    var addedCount = 0
    let pick: (FoodPick) -> Void
    var photo: (([DiaryEntry]) -> Void)?
    var template: ((MealTemplate) -> Void)?

    @State private var text = ""
    /// Suchfeld ist aktiv. Solange das so ist, blendet iOS die Leiste mit „Fertig“ aus.
    @State private var searchIsOpen = false
    @State private var result = FoodSearchResult()
    @State private var online: [FoodItem] = []
    @State private var onlineState = OnlineState.idle
    @State private var isSearching = false
    @State private var path = NavigationPath()
    @State private var cover: Cover?
    @State private var asksOnline = false

    enum OnlineState: Equatable { case idle, loading, done, failed(String) }
    enum Cover: String, Identifiable { case barcode, photo, label, custom; var id: String { rawValue } }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    if text.isEmpty { start } else { results }
                }
                .padding(.horizontal, Space.page)
                .padding(.bottom, 40)
            }
            .page()
            .searchable(text: $text, isPresented: $searchIsOpen, placement: .navigationBarDrawer(displayMode: .always), prompt: "Lebensmittel, Marke oder Barcode")
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button(addedCount == 0 ? "Schließen" : "Fertig") { dismiss() }.accessibilityIdentifier("food.done") }
            }
            .navigationDestination(for: FoodItem.self) { food in
                FoodAmountView(food: food, confirmTitle: confirmTitle, last: app.nutrition.lastEntry(of: food)) { new in
                    pick(new)
                    path = NavigationPath()
                    text = ""
                    searchIsOpen = false
                }
            }
        }
        .task(id: text) { await search() }
        // Das Formular folgt erst, wenn der Scanner ganz geschlossen ist. Zwei Fenster zugleich verschluckt iOS.
        .fullScreenCover(item: $cover, onDismiss: {
            if let code = scannedForOwn { ownBarcode = ScannedCode(value: code) }
            scannedForOwn = nil
        }) { cover in
            switch cover {
            case .barcode: BarcodeScanView { open($0) } createOwn: { scannedForOwn = $0 }
            case .photo: PhotoMealView { photo?($0) }
            case .label: LabelScanView { open($0.item) }
            case .custom: CustomFoodEditor(food: CustomFood(name: text)) { open($0.item) }
            }
        }
        .sheet(item: $ownBarcode) { code in CustomFoodEditor(food: CustomFood(barcode: code.value)) { open($0.item) } }
        .onlineConsent(isPresented: $asksOnline) { Task { await searchOnline() } }
    }

    private struct ScannedCode: Identifiable { let value: String; var id: String { value } }
    @State private var ownBarcode: ScannedCode?
    @State private var scannedForOwn: String?

    private func open(_ food: FoodItem) { path.append(food) }

    // MARK: Startansicht

    private var start: some View {
        VStack(alignment: .leading, spacing: 28) {
            HStack(spacing: 10) {
                source("Barcode", "barcode.viewfinder", .barcode)
                if photo != nil { source("Foto", "camera", .photo) }
                source("Tabelle", "text.viewfinder", .label)
                source("Eigenes", "square.and.pencil", .custom)
            }
            .padding(.top, 6)
            if addedCount > 0 {
                Label(addedCount == 1 ? "1 Eintrag gesichert" : "\(addedCount) Einträge gesichert", systemImage: "checkmark").font(.system(.subheadline, weight: .semibold)).foregroundStyle(Palette.green)
            }
            if app.nutrition.catalogFailed {
                EmptyHint(title: "Lebensmitteldatenbank fehlt", text: "Die mitgelieferten Dateien lassen sich nicht öffnen. Installiere die App bitte neu.")
            }
            if let template, !app.nutrition.templates.isEmpty {
                section("Vorlagen") {
                    ForEach(app.nutrition.templates) { item in
                        Button { template(item) } label: { LinkRow(title: item.name, detail: item.items.map(\.food.name).joined(separator: ", "), symbol: "bookmark") }.buttonStyle(.row)
                        Hairline()
                    }
                }
            }
            if !app.settings.favoriteFoods.isEmpty { section("Favoriten") { rows(app.settings.favoriteFoods) } }
            let recent = app.nutrition.suggestions(for: mealID ?? "")
            if !recent.isEmpty { section("Zuletzt gegessen") { rows(recent.map(\.food)) } }
            if recent.isEmpty, app.settings.favoriteFoods.isEmpty {
                Text(unhyphenated: "Über 7.000 Lebensmittel und 230.000 Produkte sind auf dem iPhone gespeichert. Die Suche funktioniert ohne Internet.").font(.subheadline).foregroundStyle(Palette.inkSecondary)
            }
        }
    }

    private func source(_ title: LocalizedStringKey, _ symbol: String, _ target: Cover) -> some View {
        Button { cover = target } label: {
            VStack(spacing: 8) {
                Image(systemName: symbol).font(.title2)
                Text(title).font(.footnote)
            }
            .frame(maxWidth: .infinity, minHeight: 78)
            .background(Palette.control, in: .rect(cornerRadius: 16, style: .continuous))
            .foregroundStyle(Palette.ink)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("food.source.\(target.rawValue)")
    }

    private func section<Content: View>(_ title: LocalizedStringKey, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.blockTitle).accessibilityAddTraits(.isHeader).padding(.bottom, 4)
            content()
        }
    }

    private func rows(_ foods: [FoodItem]) -> some View {
        ForEach(foods) { food in
            NavigationLink(value: food) { FoodRow(food: food, showsEnergy: app.settings.showsEnergy) }.buttonStyle(.row)
            Hairline()
        }
    }

    // MARK: Ergebnisse

    @ViewBuilder
    private var results: some View {
        VStack(alignment: .leading, spacing: 28) {
            if !result.own.isEmpty { section("Eigene") { rows(result.own) } }
            if !result.generic.isEmpty { section("Lebensmittel") { rows(result.generic) } }
            if !result.products.isEmpty { section("Produkte") { rows(result.products) } }
            if result.isEmpty, !isSearching {
                EmptyHint(title: "Nichts gefunden", text: "Prüfe die Schreibweise oder lege das Lebensmittel selbst an.", actionTitle: "Selbst anlegen") { cover = .custom }
            }
            if !isSearching { onlineSection }
        }
        .padding(.top, 10)
    }

    @ViewBuilder
    private var onlineSection: some View {
        switch onlineState {
        case .idle:
            Button("Online bei Open Food Facts suchen", systemImage: "globe") {
                if app.settings.onlineProducts == true { Task { await searchOnline() } } else { asksOnline = true }
            }
            .buttonStyle(.secondary)
        case .loading: ProgressView().frame(maxWidth: .infinity, minHeight: 60)
        case .done: if online.isEmpty { Text("Auch online gibt es dazu nichts.").foregroundStyle(Palette.inkSecondary) } else { section("Online gefunden") { rows(online) } }
        case let .failed(message): Text(message).foregroundStyle(Palette.inkSecondary)
        }
    }

    private func search() async {
        online = []
        onlineState = .idle
        guard !text.trimmingCharacters(in: .whitespaces).isEmpty else { result = FoodSearchResult(); return }
        isSearching = true
        // Kurz warten, bis das Tippen pausiert.
        try? await Task.sleep(for: .milliseconds(140))
        guard !Task.isCancelled else { return }
        let new = await app.nutrition.search(text)
        guard !Task.isCancelled else { return }
        result = new
        isSearching = false
    }

    private func searchOnline() async {
        onlineState = .loading
        do {
            let known = Set((result.products + result.own).map(\.id))
            online = try await app.nutrition.searchOnline(text).filter { !known.contains($0.id) }
            onlineState = .done
        } catch is CancellationError { onlineState = .idle } catch { onlineState = .failed(error.localizedDescription) }
    }
}

struct FoodRow: View {
    let food: FoodItem
    var showsEnergy = true

    var body: some View {
        HStack(spacing: 14) {
            food.category.icon.frame(width: 26).foregroundStyle(Palette.inkSecondary).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(food.name).foregroundStyle(Palette.ink).multilineTextAlignment(.leading).lineLimit(2)
                if let line = [food.brand, food.ref.isProduct ? food.detail : nil].compactMap({ $0 }).nonEmpty { Text(line.joined(separator: ", ")).font(.footnote).foregroundStyle(Palette.inkSecondary).lineLimit(1) }
            }
            Spacer(minLength: 8)
            if showsEnergy, let kcal = food.per100[.kcal] {
                VStack(alignment: .trailing, spacing: 0) {
                    Text(Fmt.number(kcal, digits: 0)).monospacedDigit().foregroundStyle(Palette.ink)
                    Text("kcal je 100 \(food.unit)").font(.caption2).foregroundStyle(Palette.inkTertiary)
                }
            }
        }
        .padding(.vertical, 10)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

extension FoodRef {
    var isProduct: Bool { if case .product = self { true } else { false } }
}

extension Array {
    var nonEmpty: Self? { isEmpty ? nil : self }
}

// MARK: Zustimmung zur Onlinesuche

private struct OnlineConsent: ViewModifier {
    @Environment(AppModel.self) private var app
    @Binding var isPresented: Bool
    let proceed: () -> Void

    func body(content: Content) -> some View {
        content.alert("Online bei Open Food Facts nachsehen?", isPresented: $isPresented) {
            Button("Erlauben") {
                app.updateSettings { $0.onlineProducts = true }
                proceed()
            }
            Button("Nicht erlauben", role: .cancel) { app.updateSettings { $0.onlineProducts = false } }
        } message: {
            Text(unhyphenated: "Dafür geht nur der Barcode oder Suchbegriff an die freie Datenbank Open Food Facts, wie bei jedem Aufruf auch deine IP-Adresse. Keine Angaben zu dir. Du kannst das in den Einstellungen ändern.")
        }
    }
}

extension View {
    func onlineConsent(isPresented: Binding<Bool>, proceed: @escaping () -> Void) -> some View { modifier(OnlineConsent(isPresented: isPresented, proceed: proceed)) }
}
