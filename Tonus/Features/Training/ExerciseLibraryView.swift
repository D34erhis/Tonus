import SwiftUI
import TonusCore

struct ExerciseRow: View {
    let exercise: Exercise
    var isFavorite = false

    var body: some View {
        HStack(spacing: 14) {
            ExerciseThumbnail(exercise: exercise).frame(width: 84, height: 72)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(exercise.name).font(.system(.body, weight: .medium)).foregroundStyle(Palette.ink).multilineTextAlignment(.leading)
                    if isFavorite { Image(systemName: "star.fill").font(.caption2).foregroundStyle(Palette.yellow).accessibilityLabel("Favorit") }
                }
                Text(exercise.primary.summary).font(.footnote).foregroundStyle(Palette.inkSecondary).lineLimit(1)
                Text(exercise.equipmentTitle).font(.footnote).foregroundStyle(Palette.inkSecondary).lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 6)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

/// Durchsuchbare Übungsdatenbank mit Filtern.
struct ExerciseLibraryView: View {
    @Environment(AppModel.self) private var app
    @State private var filter = ExerciseFilter()
    @State private var showsFilter = false
    @State private var showsEditor = false

    var body: some View {
        let hits = app.library.search(filter, favorites: app.settings.favoriteExercises)
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                FilterBar(filter: $filter) { showsFilter = true }
                    .padding(.bottom, 10)
                Text(Count.exercises(hits.count)).font(.footnote).foregroundStyle(Palette.inkSecondary).padding(.bottom, 4)
                ForEach(hits) { exercise in
                    NavigationLink(value: Route.exercise(exercise.id)) { ExerciseRow(exercise: exercise, isFavorite: app.isFavorite(exercise)) }
                        .buttonStyle(.row)
                    Hairline()
                }
                if hits.isEmpty {
                    EmptyHint(title: "Nichts gefunden", text: "Entferne einen Filter oder lege eine eigene Übung an.", actionTitle: "Filter zurücksetzen") { filter = ExerciseFilter() }
                        .padding(.top, 20)
                }
            }
            .padding(.horizontal, Space.page)
            .padding(.bottom, 40)
        }
        .page()
        .searchable(text: $filter.text, placement: .navigationBarDrawer(displayMode: .always), prompt: "Name, Muskel oder Gerät")
        .navigationTitle("Übungen")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Eigene Übung", systemImage: "plus") { showsEditor = true }
            }
        }
        .sheet(isPresented: $showsFilter) { ExerciseFilterSheet(filter: $filter) }
        .sheet(isPresented: $showsEditor) { ExerciseEditor(exercise: nil) }
    }
}

/// Wichtige Filter als Chips, alle weiteren im Blatt.
private struct FilterBar: View {
    @Environment(AppModel.self) private var app
    @Binding var filter: ExerciseFilter
    let showAll: () -> Void

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                Chip(title: filter.activeCount == 0 ? String(localized: "Filter") : String(localized: "Filter: \(filter.activeCount)"), symbol: "line.3.horizontal.decrease", isOn: filter.activeCount > 0, action: showAll)
                Chip(title: String(localized: "Meine Ausrüstung"), isOn: filter.availableWith != nil) { filter.availableWith = filter.availableWith == nil ? app.profile.equipment : nil }
                Chip(title: String(localized: "Favoriten"), isOn: filter.onlyFavorites) { filter.onlyFavorites.toggle() }
                ForEach(MuscleGroup.allCases) { group in
                    let isOn = !filter.muscles.isDisjoint(with: group.muscles)
                    Chip(title: group.title, isOn: isOn) { if isOn { filter.muscles.subtract(group.muscles) } else { filter.muscles.formUnion(group.muscles) } }
                }
            }
            .padding(.horizontal, Space.page)
        }
        .padding(.horizontal, -Space.page)
    }
}

struct ExerciseFilterSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var filter: ExerciseFilter

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    ForEach(MuscleGroup.allCases) { group in
                        section(group.title, group.muscles, title: \.title, selection: $filter.muscles)
                    }
                    section(String(localized: "Schwierigkeit"), Difficulty.allCases, title: \.title, selection: $filter.difficulties)
                    section(String(localized: "Ausrüstung"), Equipment.allCases, title: \.title, selection: $filter.equipment)
                    section(String(localized: "Übungstyp"), ExerciseType.allCases, title: \.title, selection: $filter.types)
                    section(String(localized: "Trainingsbereich"), BodyRegion.allCases, title: \.title, selection: $filter.regions)
                }
                .padding(Space.page)
            }
            .page()
            .navigationTitle("Filter")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Zurücksetzen") {
                        let text = filter.text
                        filter = ExerciseFilter()
                        filter.text = text
                    }
                }
                ToolbarItem(placement: .confirmationAction) { Button("Fertig") { dismiss() } }
            }
        }
    }

    private func section<Item: Identifiable & Hashable>(_ name: String, _ items: [Item], title: KeyPath<Item, String>, selection: Binding<Set<Item>>) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(name).font(.system(.body, weight: .semibold)).accessibilityAddTraits(.isHeader)
            SelectionChips(items: items, title: title, selection: selection)
        }
    }
}

/// Mehrfachauswahl als umbrechende Chips.
struct SelectionChips<Item: Identifiable & Hashable>: View {
    let items: [Item]
    let title: KeyPath<Item, String>
    @Binding var selection: Set<Item>

    var body: some View {
        FlowLayout(spacing: 8) {
            ForEach(items) { item in
                Chip(title: item[keyPath: title], isOn: selection.contains(item)) {
                    if selection.contains(item) { selection.remove(item) } else { selection.insert(item) }
                }
            }
        }
    }
}

/// Übung auswählen, z. B. zum Tauschen. Passende Alternativen stehen oben.
struct ExercisePicker: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    let title: LocalizedStringKey
    var alternativesFor: Exercise?
    /// Abweichende Ausrüstung, solange das Profil noch nicht gesichert ist.
    var equipment: Set<Equipment>?
    let pick: (Exercise) -> Void

    @State private var filter = ExerciseFilter()

    init(title: LocalizedStringKey, alternativesFor: Exercise? = nil, equipment: Set<Equipment>? = nil, pick: @escaping (Exercise) -> Void) {
        self.title = title
        self.alternativesFor = alternativesFor
        self.equipment = equipment
        self.pick = pick
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    if let current = alternativesFor, filter.text.isEmpty {
                        Text(unhyphenated: "Trainiert ähnliche Muskeln wie \(current.name) und passt zu deiner Ausrüstung.").font(.subheadline).foregroundStyle(Palette.inkSecondary).padding(.bottom, 8)
                        list(app.library.alternatives(for: current, profile: app.profile, limit: 10))
                        Text("Alle Übungen").font(.blockTitle).padding(.top, 28).padding(.bottom, 8)
                    }
                    list(app.library.search(filter, favorites: app.settings.favoriteExercises))
                }
                .padding(.horizontal, Space.page)
                .padding(.bottom, 40)
            }
            .page()
            .searchable(text: $filter.text, placement: .navigationBarDrawer(displayMode: .always), prompt: "Name, Muskel oder Gerät")
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                ToolbarItem(placement: .topBarTrailing) {
                    Toggle("Nur meine Ausrüstung", systemImage: "dumbbell", isOn: Binding(get: { filter.availableWith != nil }, set: { filter.availableWith = $0 ? equipment ?? app.profile.equipment : nil })).toggleStyle(.button)
                }
            }
        }
        .onAppear { filter.availableWith = equipment ?? app.profile.equipment }
    }

    private func list(_ exercises: [Exercise]) -> some View {
        ForEach(exercises) { exercise in
            Button {
                Haptics.tap()
                pick(exercise)
                dismiss()
            } label: { ExerciseRow(exercise: exercise, isFavorite: app.isFavorite(exercise)) }
            .buttonStyle(.row)
            Hairline()
        }
    }
}
