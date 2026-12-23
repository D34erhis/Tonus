import SwiftUI
import TonusCore

/// Eingabe eines Satzes am unteren Rand: Gewicht, Wiederholungen oder Zeit.
struct SetPanel: View {
    @Environment(AppModel.self) private var app
    let workout: ActiveWorkout
    let set: LoggedSet
    let exercise: Exercise
    /// Korrektur eines bereits erledigten Satzes.
    let isCorrection: Bool
    let confirm: () -> Void

    @AppStorage("workout.showsPlates") private var showsPlates = true

    private var usesBarbell: Bool { exercise.tracking.usesWeight && exercise.allEquipment.contains(.barbell) }

    var body: some View {
        VStack(spacing: 14) {
            if usesBarbell, showsPlates, let weight = set.weight, weight > 0 {
                WeightPlatesView(total: weight, bar: app.settings.barWeight, available: app.settings.plates)
                    .onTapGesture { withAnimation(.snappy) { showsPlates = false } }
            }
            HStack(alignment: .top, spacing: 12) {
                if showsWeight { weightField }
                if exercise.tracking.usesReps { repsField } else { timeField }
            }
            if isCorrection, exercise.tracking != .minutes, set.kind == .work { ReservePicker(value: set.reserve) { new in workout.edit(set.id) { $0.reserve = new } } }
            buttons
        }
    }

    /// Bei Körpergewichtsübungen erscheint das Zusatzgewicht erst, wenn es genutzt wird.
    private var showsWeight: Bool { exercise.tracking.usesWeight || (exercise.tracking == .bodyweightReps && set.weight != nil) }

    private var weightTitle: LocalizedStringKey {
        switch exercise.tracking {
        case .assistedReps: "kg Unterstützung"
        case .bodyweightReps: "kg zusätzlich"
        default: exercise.allEquipment.contains(.dumbbell) ? "kg je Hantel" : "kg"
        }
    }

    private var weightField: some View {
        ValueStepper(title: weightTitle, value: Binding(get: { set.weight }, set: { new in workout.edit(set.id) { $0.weight = new } }), digits: 2, step: app.advisor.step(for: exercise), start: usesBarbell ? app.settings.barWeight : app.advisor.step(for: exercise))
            .accessibilityIdentifier("set.weight")
    }

    private var repsField: some View {
        ValueStepper(title: exercise.unilateral ? "Wiederholungen je Seite" : "Wiederholungen",
                     value: Binding(get: { set.reps.map(Double.init) }, set: { new in workout.edit(set.id) { $0.reps = new.map { Int($0) } } }), digits: 0, step: 1, start: 8)
            .accessibilityIdentifier("set.reps")
    }

    private var isMinutes: Bool { exercise.tracking == .minutes }

    @ViewBuilder
    private var timeField: some View {
        if let start = workout.holdStart, !isCorrection {
            HoldClock(start: start, target: set.seconds ?? 30)
        } else {
            ValueStepper(title: isMinutes ? "Minuten" : (exercise.unilateral ? "Sekunden je Seite" : "Sekunden"),
                         value: Binding(get: { set.seconds.map { Double($0) / (isMinutes ? 60 : 1) } }, set: { new in workout.edit(set.id) { $0.seconds = new.map { Int(($0 * (isMinutes ? 60 : 1)).rounded()) } } }),
                         digits: 0, step: isMinutes ? 1 : 5, start: isMinutes ? 10 : 30)
        }
    }

    @ViewBuilder
    private var buttons: some View {
        if isCorrection {
            Button("Fertig", action: confirm).buttonStyle(.primary)
        } else if exercise.tracking.usesTime, workout.holdStart != nil {
            Button("Stopp und eintragen") {
                if let seconds = workout.stopHold() { workout.edit(set.id) { $0.seconds = seconds } }
                confirm()
            }
            .buttonStyle(.primary)
        } else if exercise.tracking.usesTime {
            HStack(spacing: 10) {
                Button("Uhr starten", systemImage: "stopwatch") { workout.startHold() }.buttonStyle(.besidePrimary(fullWidth: true))
                Button("Eintragen", action: confirm).buttonStyle(.primary).disabled((set.seconds ?? 0) < 1)
            }
        } else {
            HStack(spacing: 10) {
                if usesBarbell, !showsPlates {
                    Button { withAnimation(.snappy) { showsPlates = true } } label: { Image(systemName: "dumbbell").frame(width: 24) }
                        .buttonStyle(.besidePrimary())
                        .accessibilityLabel("Scheiben anzeigen")
                }
                Button(set.kind == .warmup ? "Aufwärmsatz erledigt" : "Satz abschließen", action: confirm)
                    .buttonStyle(.primary)
                    .disabled((set.reps ?? 0) < 1)
                    .accessibilityIdentifier("set.complete")
            }
        }
    }
}

/// Große Zahl mit Plus und Minus. Tippen auf die Zahl öffnet die Tastatur.
struct ValueStepper: View {
    let title: LocalizedStringKey
    @Binding var value: Double?
    let digits: Int
    let step: Double
    /// Erster Wert, wenn noch keiner gesetzt ist.
    let start: Double

    var body: some View {
        VStack(spacing: 6) {
            HStack(spacing: 4) {
                button("minus", -1)
                NumberField(placeholder: "–", value: $value, digits: digits, alignment: .center)
                    .font(.figureLarge.monospacedDigit())
                    .minimumScaleFactor(0.5)
                    .frame(maxWidth: .infinity)
                    .contentTransition(.numericText())
                    .accessibilityLabel(title)
                button("plus", 1)
            }
            Text(title).font(.footnote).foregroundStyle(Palette.inkSecondary).lineLimit(1).minimumScaleFactor(0.8)
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 6)
        .frame(maxWidth: .infinity)
        .background(Palette.control.opacity(0.6), in: .rect(cornerRadius: 18, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(title)
    }

    private func button(_ symbol: String, _ direction: Double) -> some View {
        Button {
            Haptics.tap()
            guard let current = value else { value = start; return }
            // Vom krummen Wert auf das nächste Vielfache, danach in festen Schritten.
            let grid = (current / step).rounded(direction > 0 ? .down : .up) * step
            value = max(0, grid + direction * step)
        } label: {
            Image(systemName: symbol).font(.system(.title3, weight: .bold)).frame(width: 42, height: 50).contentShape(.rect)
        }
        .buttonRepeatBehavior(.enabled)
        .foregroundStyle(Palette.ink)
        .accessibilityLabel(direction > 0 ? "Mehr" : "Weniger")
    }
}

/// Laufende Uhr einer Halteübung.
private struct HoldClock: View {
    let start: Date
    let target: Int

    var body: some View {
        TimelineView(.periodic(from: start, by: 0.5)) { timeline in
            let seconds = max(0, Int(timeline.date.timeIntervalSince(start)))
            VStack(spacing: 8) {
                Text(Fmt.seconds(seconds)).font(.figureLarge.monospacedDigit()).contentTransition(.numericText())
                Meter(share: Double(seconds) / Double(max(1, target)), tint: seconds >= target ? Palette.green : Palette.red, height: 8)
                Text("Ziel \(Fmt.seconds(target))").font(.footnote).foregroundStyle(Palette.inkSecondary)
            }
            .padding(14)
            .frame(maxWidth: .infinity)
            .background(Palette.control.opacity(0.6), in: .rect(cornerRadius: 18, style: .continuous))
            .onChange(of: seconds >= target) { _, reached in if reached { Haptics.success() } }
        }
    }
}

/// Wie viele Wiederholungen noch gegangen wären.
struct ReservePicker: View {
    let value: Int?
    let choose: (Int?) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Wie viele wären noch gegangen?").font(.footnote).foregroundStyle(Palette.inkSecondary)
            HStack(spacing: 6) {
                ForEach(0 ..< 5) { n in
                    let isOn = value == n
                    Button {
                        Haptics.tap()
                        choose(isOn ? nil : n)
                    } label: {
                        Text(n == 4 ? "4+" : "\(n)").font(.figureSmall)
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .foregroundStyle(isOn ? Palette.onInk : Palette.ink)
                            .background(isOn ? Palette.ink : Palette.control, in: .rect(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(n == 4 ? "4 oder mehr" : "\(n)")
                    .accessibilityAddTraits(isOn ? .isSelected : [])
                }
            }
        }
    }
}

/// Pause zwischen zwei Sätzen.
struct RestPanel: View {
    let workout: ActiveWorkout

    var body: some View {
        if let rest = workout.rest {
            VStack(spacing: 14) {
                TimelineView(.periodic(from: rest.start, by: 0.25)) { timeline in
                    let left = max(0, rest.end.timeIntervalSince(timeline.date))
                    VStack(spacing: 10) {
                        HStack {
                            stepButton("−15 s", -15)
                            Text(Fmt.seconds(Int(left.rounded(.up)))).font(.figureLarge.monospacedDigit()).contentTransition(.numericText(countsDown: true)).frame(maxWidth: .infinity)
                                .accessibilityLabel("Pause, noch \(Int(left.rounded(.up))) Sekunden")
                            stepButton("+15 s", 15)
                        }
                        Meter(share: left / max(1, rest.end.timeIntervalSince(rest.start)), tint: Palette.blue, height: 8)
                    }
                }
                if let id = workout.justDone, let set = workout.logged(id) {
                    ReservePicker(value: set.reserve) { new in workout.edit(id) { $0.reserve = new } }
                }
                Button(nextTitle) { workout.endRest() }
                    .buttonStyle(.primary)
                    .accessibilityIdentifier("rest.skip")
            }
        }
    }

    private var nextTitle: String {
        guard let set = workout.openSet, let exercise = workout.currentExercise else { return String(localized: "Pause beenden") }
        return String(localized: "Weiter mit \(SetText.target(set, exercise: exercise))")
    }

    private func stepButton(_ title: String, _ seconds: Int) -> some View {
        Button(title) {
            Haptics.tap()
            workout.extendRest(by: seconds)
        }
        .font(.system(.subheadline, weight: .semibold))
        .frame(width: 70, height: 44)
        .background(Palette.control, in: .capsule)
        .foregroundStyle(Palette.ink)
        .buttonStyle(.plain)
    }
}
