import SwiftUI
import TonusCore

/// Eigene Übung anlegen oder ändern.
struct ExerciseEditor: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss

    private let original: Exercise?
    @State private var name: String
    @State private var primary: Set<Muscle>
    @State private var secondary: Set<Muscle>
    @State private var equipment: Set<Equipment>
    @State private var tracking: TrackingMode
    @State private var pattern: MovementPattern
    @State private var isUnilateral: Bool
    @State private var notes: String
    @State private var choosesSecondary = false
    @State private var side = BodySide.front
    @State private var showsList = false

    init(exercise: Exercise?) {
        original = exercise
        _name = State(initialValue: exercise?.name ?? "")
        _primary = State(initialValue: Set(exercise?.primary ?? []))
        _secondary = State(initialValue: Set(exercise?.secondary ?? []))
        _equipment = State(initialValue: (exercise?.allEquipment ?? []).subtracting([.none]))
        _tracking = State(initialValue: exercise?.tracking ?? .weightReps)
        _pattern = State(initialValue: exercise?.pattern ?? .hpush)
        _isUnilateral = State(initialValue: exercise?.unilateral ?? false)
        _notes = State(initialValue: exercise?.steps.joined(separator: "\n") ?? "")
    }

    private var isValid: Bool { !name.trimmingCharacters(in: .whitespaces).isEmpty && !primary.isEmpty }

    var body: some View {
        NavigationStack {
            Form {
                Section("Name") { TextField("Zum Beispiel Rudern im Türrahmen", text: $name) }
                    .listRowBackground(Palette.surface)
                Section {
                    Picker("Rolle", selection: $choosesSecondary) {
                        Text("Hauptmuskeln").tag(false)
                        Text("Hilfsmuskeln").tag(true)
                    }
                    .pickerStyle(.segmented)
                    Picker("Ansicht", selection: $side) { ForEach(BodySide.allCases) { Text($0.title).tag($0) } }.pickerStyle(.segmented)
                    BodyMapPicker(selection: choosesSecondary ? $secondary : $primary, side: side).frame(height: 380).frame(maxWidth: .infinity)
                    Text(selectionText).font(.footnote).foregroundStyle(Palette.inkSecondary)
                    Button("Als Liste auswählen", systemImage: "checklist") { showsList = true }.foregroundStyle(Palette.ink)
                } header: { Text("Muskeln") }
                    .listRowBackground(Palette.surface)
                    .listRowSeparator(.hidden)
                Section("Bewegung") {
                    Picker("Art", selection: $pattern) { ForEach(MovementPattern.allCases, id: \.self) { Text($0.title).tag($0) } }
                    Picker("Erfassen", selection: $tracking) {
                        Text("Gewicht und Wiederholungen").tag(TrackingMode.weightReps)
                        Text("Wiederholungen").tag(TrackingMode.bodyweightReps)
                        Text("Zeit in Sekunden").tag(TrackingMode.duration)
                        Text("Gewicht und Zeit").tag(TrackingMode.weightDuration)
                        Text("Minuten").tag(TrackingMode.minutes)
                    }
                    Toggle("Jede Seite einzeln", isOn: $isUnilateral).tint(Palette.green)
                }
                .listRowBackground(Palette.surface)
                Section("Ausrüstung") { SelectionChips(items: Equipment.ownable, title: \.title, selection: $equipment) }
                    .listRowBackground(Palette.surface)
                Section("Anleitung") { TextField("Ein Schritt pro Zeile", text: $notes, axis: .vertical).lineLimit(3 ... 10) }
                    .listRowBackground(Palette.surface)
            }
            .scrollContentBackground(.hidden)
            .page()
            .sheet(isPresented: $showsList) { MuscleListSheet(selection: choosesSecondary ? $secondary : $primary) }
            .navigationTitle(original == nil ? "Eigene Übung" : "Übung bearbeiten")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Sichern", action: save).disabled(!isValid) }
            }
        }
    }

    private var selectionText: String {
        let set = choosesSecondary ? secondary : primary
        return set.isEmpty ? String(localized: "Tippe auf die Muskeln, die arbeiten.") : Muscle.allCases.filter(set.contains).summary
    }

    private func save() {
        let main = Muscle.allCases.filter(primary.contains)
        let groups = Set(main.map(\.group))
        let region: BodyRegion = groups == [.legs] ? .lower : (groups == [.core] ? .core : (groups.contains(.legs) ? .full : .upper))
        let type: ExerciseType = switch pattern {
        case .cardio: .cardio
        case .conditioning: .conditioning
        case .mobility: .mobility
        case .antiext, .carry: .stability
        default: main.count > 1 || !secondary.isEmpty ? .compound : .isolation
        }
        let range = switch tracking {
        case .minutes: 10 ... 20
        case .duration, .weightDuration: 20 ... 40
        default: 8 ... 12
        }
        let exercise = Exercise(
            id: original?.id ?? "own-\(UUID().uuidString)", name: name.trimmingCharacters(in: .whitespaces), pattern: pattern, type: type, region: region,
            difficulty: original?.difficulty ?? .beginner, equipment: [equipment.isEmpty ? [.none] : Equipment.allCases.filter(equipment.contains)],
            primary: main, secondary: Muscle.allCases.filter { secondary.contains($0) && !primary.contains($0) }, tracking: tracking, unilateral: isUnilateral,
            range: range, rest: type == .compound ? 120 : 75, steps: notes.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }, isCustom: true)
        app.saveCustom(exercise)
        dismiss()
    }
}
