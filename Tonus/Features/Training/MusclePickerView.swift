import SwiftUI
import TonusCore

/// Häufige Kombinationen zum schnellen Auswählen.
enum MusclePreset: String, CaseIterable, Identifiable {
    case full, upper, lower, push, pull, legs, core

    var id: String { rawValue }

    var title: String {
        switch self {
        case .full: String(localized: "Ganzkörper")
        case .upper: String(localized: "Oberkörper")
        case .lower: String(localized: "Unterkörper")
        case .push: String(localized: "Push")
        case .pull: String(localized: "Pull")
        case .legs: String(localized: "Beine")
        case .core: String(localized: "Rumpf")
        }
    }

    var muscles: Set<Muscle> {
        switch self {
        case .full: Set(Muscle.allCases)
        case .upper: Set(MuscleGroup.chest.muscles + MuscleGroup.shoulders.muscles + MuscleGroup.back.muscles + MuscleGroup.arms.muscles)
        case .lower: Set(MuscleGroup.legs.muscles)
        case .push: [.chestUpper, .chestMid, .chestLower, .deltFront, .deltSide, .triceps]
        case .pull: [.lats, .upperBack, .traps, .deltRear, .biceps, .forearms]
        case .legs: [.quads, .hamstrings, .glutes, .calves, .adductors, .abductors]
        case .core: Set(MuscleGroup.core.muscles)
        }
    }
}

/// Interaktive Muskelauswahl auf der Körperkarte, vorn und hinten.
struct MuscleSelector: View {
    @Environment(AppModel.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Binding var selection: Set<Muscle>
    var height: CGFloat = 430
    /// Zeigt zu jedem angetippten Muskel Aufgabe und Erholung.
    var showsInfo = true

    @State private var side = BodySide.front
    @State private var touched: Muscle?
    @State private var showsList = false

    var body: some View {
        VStack(spacing: 14) {
            presets
            map
            HStack(spacing: 10) {
                sideSwitch
                Button { showsList = true } label: { Image(systemName: "checklist").frame(width: 44, height: 44).background(Palette.control, in: .circle) }
                    .foregroundStyle(Palette.ink)
                    .accessibilityLabel("Als Liste auswählen")
            }
            if showsInfo, touched != nil || selection.isEmpty { info }
        }
        .sheet(isPresented: $showsList) { MuscleListSheet(selection: $selection) }
        // Vorbelegte Muskeln am Rücken sollen gleich zu sehen sein.
        .onAppear { if touched == nil, selection.bestSides == [.back] { side = .back } }
    }

    private var map: some View {
        ZStack {
            face(.front)
            face(.back)
        }
        .frame(height: height)
        .frame(maxWidth: .infinity)
        .contentShape(.rect)
        .simultaneousGesture(DragGesture(minimumDistance: 24).onEnded { value in
            guard abs(value.translation.width) > 50, abs(value.translation.width) > abs(value.translation.height) else { return }
            flip()
        })
    }

    private func face(_ face: BodySide) -> some View {
        let isVisible = side == face
        return BodyMapPicker(selection: $selection, side: face) { touched = $0 }
            .rotation3DEffect(.degrees(isVisible || reduceMotion ? 0 : (face == .front ? -180 : 180)), axis: (x: 0, y: 1, z: 0), perspective: 0.35)
            .opacity(isVisible ? 1 : 0)
            .allowsHitTesting(isVisible)
            .accessibilityHidden(!isVisible)
    }

    private var sideSwitch: some View {
        HStack(spacing: 4) {
            ForEach(BodySide.allCases) { value in
                Button { if side != value { flip() } } label: {
                    Text(value.title).font(.system(.subheadline, weight: .semibold))
                        .frame(width: 96, height: 36)
                        .foregroundStyle(side == value ? Palette.onInk : Palette.ink)
                        .background(side == value ? Palette.ink : Color.clear, in: .capsule)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(side == value ? .isSelected : [])
            }
        }
        .padding(4)
        .background(Palette.control, in: .capsule)
    }

    private func flip() {
        Haptics.tap()
        withAnimation(reduceMotion ? nil : .spring(duration: 0.55, bounce: 0.1)) { side = side == .front ? .back : .front }
    }

    @ViewBuilder
    private var info: some View {
        VStack(spacing: 3) {
            if let touched {
                HStack(spacing: 8) {
                    Text(touched.title).font(.system(.body, weight: .semibold))
                    let state = app.coach.recovery(of: touched)
                    if state != .fresh { RecoveryTag(state: state) }
                }
                Text(touched.role).font(.subheadline).foregroundStyle(Palette.inkSecondary).multilineTextAlignment(.center)
            } else {
                Text(unhyphenated: "Tippe auf die Muskeln, die du trainieren willst.").font(.subheadline).foregroundStyle(Palette.inkSecondary)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 58, alignment: .top)
        .animation(.snappy(duration: 0.2), value: touched)
    }

    private var presets: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(MusclePreset.allCases) { preset in
                    Chip(title: preset.title, isOn: selection == preset.muscles) {
                        withAnimation(.snappy(duration: 0.25)) { selection = selection == preset.muscles ? [] : preset.muscles }
                    }
                }
            }
            .padding(.horizontal, Space.page)
        }
        .padding(.horizontal, -Space.page)
    }
}

struct RecoveryTag: View {
    let state: RecoveryState

    var body: some View {
        HStack(spacing: 5) {
            Circle().fill(state.tint).frame(width: 8, height: 8)
            Text(state.title).font(.footnote).foregroundStyle(Palette.inkSecondary)
        }
        .accessibilityElement(children: .combine)
    }
}

extension RecoveryState {
    var tint: Color {
        switch self {
        case .fresh: Palette.muscle
        case .recovering: Palette.blue.opacity(0.55)
        case .loaded: Palette.blue
        }
    }
}

/// Alternative zur Karte, auch für Muskeln in der Tiefe und für VoiceOver.
struct MuscleListSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var selection: Set<Muscle>

    var body: some View {
        NavigationStack {
            List {
                ForEach(MuscleGroup.allCases) { group in
                    Section {
                        ForEach(group.muscles) { muscle in
                            Button {
                                Haptics.tap()
                                if selection.contains(muscle) { selection.remove(muscle) } else { selection.insert(muscle) }
                            } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(muscle.title).foregroundStyle(Palette.ink)
                                        Text(muscle.role).font(.footnote).foregroundStyle(Palette.inkSecondary)
                                    }
                                    Spacer()
                                    CheckMark(isOn: selection.contains(muscle))
                                }
                            }
                            .accessibilityAddTraits(selection.contains(muscle) ? .isSelected : [])
                        }
                    } header: {
                        HStack {
                            Text(group.title)
                            Spacer()
                            let all = selection.isSuperset(of: group.muscles)
                            Button(all ? "Keine" : "Alle") { if all { selection.subtract(group.muscles) } else { selection.formUnion(group.muscles) } }
                                .font(.footnote)
                        }
                    }
                    .listRowBackground(Palette.surface)
                }
            }
            .scrollContentBackground(.hidden)
            .page()
            .navigationTitle("Muskeln")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Fertig") { dismiss() } } }
        }
    }
}

/// Bildschirm: Muskeln wählen und daraus eine Einheit oder einen Wochenplan machen.
struct MusclePickerView: View {
    @State private var selection: Set<Muscle>
    @State private var showsPlan = false

    init(selection: Set<Muscle> = []) { _selection = State(initialValue: selection) }

    /// Platz für Schnellauswahl, Umschalter und Erklärung unter der Karte.
    private static let controls: CGFloat = 218

    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(spacing: 18) {
                    MuscleSelector(selection: $selection, height: max(300, proxy.size.height - Self.controls))
                    if !selection.isEmpty {
                        Text(Muscle.allCases.filter(selection.contains).summary).font(.subheadline).foregroundStyle(Palette.inkSecondary).multilineTextAlignment(.center)
                    }
                }
                .padding(.horizontal, Space.page)
                .padding(.bottom, 24)
            }
        }
        .page()
        .navigationTitle("Muskeln auswählen")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if !selection.isEmpty { ToolbarItem(placement: .topBarTrailing) { Button("Leeren") { withAnimation(.snappy) { selection = [] } } } }
        }
        .bottomBar {
            // Bei großer Schrift untereinander.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) { planButton(fullWidth: false); sessionButton }
                VStack(spacing: 10) { sessionButton; planButton(fullWidth: true) }
            }
        }
        .sheet(isPresented: $showsPlan) { PlanBuilderView(muscles: selection) }
    }

    private func planButton(fullWidth: Bool) -> some View {
        Button("Wochenplan") { showsPlan = true }
            .buttonStyle(.besidePrimary(fullWidth: fullWidth))
            .lineLimit(1)
            .accessibilityHint(selection.isEmpty ? "Erstellt einen Plan für die ganze Woche" : "Erstellt aus der Auswahl einen Plan für die ganze Woche")
    }

    private var sessionButton: some View {
        NavigationLink(selection.isEmpty ? "Ganzkörper für heute" : "Einheit für heute", value: Route.proposal(SessionRequest(muscles: selection)))
            .buttonStyle(.primary)
            .lineLimit(1)
            .accessibilityIdentifier("muscles.session")
    }
}
