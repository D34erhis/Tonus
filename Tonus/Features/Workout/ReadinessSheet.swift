import SwiftUI
import TonusCore

/// Drei kurze Fragen vor dem Training. Daraus schätzt der Coach die Tagesform.
struct ReadinessSheet: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    let session: PlannedSession
    let planID: UUID?

    @State private var check = ReadinessCheck()
    /// Fertige Einheit. Sie startet erst, wenn dieses Blatt geschlossen ist, sonst verschluckt iOS das Trainingsfenster.
    @State private var ready: (session: PlannedSession, adaptsLoad: Bool)?

    private var readiness: Readiness { app.readiness(check, focus: session.focus) }
    private var suggestsLighter: Bool { readiness.level <= .reduced }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Wie geht’s dir heute?").font(.heroTitle)
                        Text(unhyphenated: "Der Coach passt Gewichte und Umfang an deine Angaben an.").foregroundStyle(Palette.inkSecondary)
                    }
                    ScaleQuestion(title: "Energie", low: "müde", high: "voller Energie", value: $check.energy)
                    ScaleQuestion(title: "Schlaf", low: "schlecht", high: "sehr gut", note: sleepNote, value: $check.sleep)
                    ScaleQuestion(title: "Muskeln", low: "Muskelkater", high: "frisch", value: $check.freshness)
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 8) {
                            Circle().fill(tint).frame(width: 10, height: 10).accessibilityHidden(true)
                            Text(readiness.level.title).font(.blockTitle)
                        }
                        ForEach(readiness.reasons, id: \.self) { Text($0).font(.subheadline).foregroundStyle(Palette.inkSecondary) }
                    }
                    .animation(.snappy, value: readiness.level)
                }
                .padding(Space.page)
            }
            .page()
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } } }
            .bottomBar {
                Button(suggestsLighter ? "Leichter trainieren" : "Training starten") { start(lighter: suggestsLighter) }
                    .buttonStyle(.primary)
                    .accessibilityIdentifier("readiness.start")
                if suggestsLighter { Button("Wie geplant trainieren") { start(lighter: false) }.buttonStyle(.secondary) }
            }
        }
        .presentationDetents([.large])
        .onDisappear { if let ready { app.start(ready.session, planID: planID, readiness: check, adaptsLoad: ready.adaptsLoad) } }
    }

    /// Die gemessene Dauer fließt zusätzlich in die Einschätzung ein, dein Eindruck zählt genauso.
    private var sleepNote: String? { app.health.today?.sleepHours.map { String(localized: "Apple Health: \(Fmt.number($0)) Std.") } }

    private var tint: Color {
        switch readiness.level {
        case .high, .normal: Palette.green
        case .reduced: Palette.yellow
        case .low: Palette.blue
        }
    }

    private func start(lighter: Bool) {
        var adjusted = session
        if lighter {
            PlanAdvisor.shorten(&adjusted, by: 0.3)
            for i in adjusted.exercises.indices { adjusted.exercises[i].reserve += 1 }
        }
        ready = (adjusted, lighter)
        dismiss()
    }
}

/// Frage mit fünf Stufen.
private struct ScaleQuestion: View {
    let title: LocalizedStringKey
    let low: LocalizedStringKey
    let high: LocalizedStringKey
    var note: String?
    @Binding var value: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text(title).font(.system(.body, weight: .semibold))
                Spacer()
                if let note { Text(note).font(.footnote).foregroundStyle(Palette.inkSecondary) }
            }
            HStack(alignment: .bottom, spacing: 8) {
                ForEach(1 ..< 6) { n in
                    Button {
                        Haptics.tap()
                        value = n
                    } label: {
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(n <= value ? Palette.ink : Palette.control)
                            .frame(height: 10 + 7 * CGFloat(n))
                            .frame(height: 48, alignment: .bottom)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                }
            }
            .animation(.snappy(duration: 0.18), value: value)
            HStack {
                Text(low)
                Spacer()
                Text(high)
            }
            .font(.footnote).foregroundStyle(Palette.inkSecondary)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(title))
        .accessibilityValue([String(localized: "\(value) von 5"), note].compactMap { $0 }.joined(separator: ", "))
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: value = min(5, value + 1)
            case .decrement: value = max(1, value - 1)
            @unknown default: break
            }
        }
    }
}
