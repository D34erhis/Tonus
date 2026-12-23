import SwiftUI
import TonusCore

/// Reiter „Training“: Plan, freie Einheit, Übungen und Protokoll.
struct TrainingView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var path = NavigationPath()
    @State private var showsBuilder = false
    @State private var showsWish = false

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(alignment: .leading, spacing: Space.block) {
                    TabTitle("Training")
                    plan
                    free
                    more
                }
                .padding(.horizontal, Space.page)
                .padding(.top, 12)
                .padding(.bottom, 32)
            }
            .rootPage("Training")
            .navigationDestination(for: Route.self) { RouteView(route: $0) }
            .sheet(isPresented: $showsBuilder) { PlanBuilderView() }
            .sheet(isPresented: $showsWish) { WishSheet { path.append(Route.proposal($0)) } }
        }
        // Die eben trainierte Einheit soll danach nicht noch einmal zum Starten offen stehen.
        .onChange(of: app.workouts.count) { old, new in if new > old { path = NavigationPath() } }
    }

    // MARK: Plan

    @ViewBuilder
    private var plan: some View {
        if let plan = app.activePlan {
            Block(verbatim: plan.name, accessory: { NavigationLink("Ansehen", value: Route.plan(plan.id)) }) {
                VStack(spacing: 0) {
                    let next = app.nextSession?.id
                    ForEach(plan.sessions) { session in
                        NavigationLink(value: Route.session(plan: plan.id, session: session.id)) { SessionRow(session: session, isNext: session.id == next) }
                            .buttonStyle(.row)
                        if session.id != plan.sessions.last?.id { Hairline() }
                    }
                }
            }
        } else {
            VStack(alignment: .leading, spacing: 16) {
                Text("Noch kein Plan").font(.blockTitle)
                Text(unhyphenated: "Sag dem Coach, wann du Zeit hast und was du trainieren willst. Er stellt dir eine passende Woche zusammen.").foregroundStyle(Palette.inkSecondary)
                Button("Plan erstellen") { showsBuilder = true }.buttonStyle(.primary).accessibilityIdentifier("training.createPlan")
            }
            .panel()
        }
    }

    // MARK: Freies Training

    private var free: some View {
        Block("Ohne Plan trainieren") {
            VStack(spacing: 12) {
                NavigationLink(value: Route.muscles()) {
                    Group {
                        if typeSize.isAccessibilitySize {
                            VStack(alignment: .leading, spacing: 18) { musclesPicture; musclesText }
                        } else {
                            HStack(spacing: 18) { musclesPicture; musclesText; Spacer(minLength: 0) }
                        }
                    }
                    .panel()
                }
                .buttonStyle(.row)
                .accessibilityIdentifier("training.muscles")
                Button { showsWish = true } label: {
                    HStack(spacing: 14) {
                        Image(systemName: "text.bubble").font(.title3).foregroundStyle(Palette.ink)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Dem Coach schreiben").font(.system(.body, weight: .medium)).foregroundStyle(Palette.ink)
                            Text(unhyphenated: "„25 Minuten, nur Kurzhanteln, Schulter zwickt“").font(.footnote).foregroundStyle(Palette.inkSecondary)
                        }
                        Spacer(minLength: 0)
                    }
                    .panel(radius: 18, padding: 16)
                }
                .buttonStyle(.row)
                .accessibilityIdentifier("training.wish")
            }
        }
    }

    private var musclesPicture: some View { BodyMapThumbnail(muscles: [.chestMid, .chestUpper, .chestLower, .lats, .quads, .glutes], showsFibers: true).frame(height: 150) }

    private var musclesText: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Muskeln auswählen").font(.blockTitle).foregroundStyle(Palette.ink).multilineTextAlignment(.leading)
            Text(unhyphenated: "Tippe auf den Körper, der Coach macht eine Einheit daraus.").font(.subheadline).foregroundStyle(Palette.inkSecondary).multilineTextAlignment(.leading)
        }
    }

    // MARK: Weiteres

    private var more: some View {
        Block("Nachschlagen") {
            VStack(spacing: 0) {
                NavigationLink(value: Route.library) { LinkRow(title: String(localized: "Übungen"), detail: String(localized: "\(app.library.all.count) Bewegungen mit Anleitung"), symbol: "figure.strengthtraining.traditional") }
                    .accessibilityIdentifier("training.library")
                Hairline()
                NavigationLink(value: Route.history) { LinkRow(title: String(localized: "Protokoll"), detail: String(localized: "Alle bisherigen Trainings"), symbol: "clock.arrow.circlepath", value: "\(app.workouts.count)") }
                Hairline()
                Button { showsBuilder = true } label: { LinkRow(title: String(localized: "Neuen Plan erstellen"), symbol: "calendar.badge.plus") }
                let others = app.plans.filter { !$0.isActive }
                ForEach(others) { plan in
                    Hairline()
                    NavigationLink(value: Route.plan(plan.id)) { LinkRow(title: plan.name, detail: String(localized: "Früherer Plan vom \(DateText.year(plan.createdOn))"), symbol: "archivebox") }
                }
            }
            .buttonStyle(.row)
        }
    }
}

/// Freier Wunsch in eigenen Worten. Die App zeigt, was sie verstanden hat.
private struct WishSheet: View {
    @Environment(\.dismiss) private var dismiss
    let start: (SessionRequest) -> Void
    @State private var text = ""
    @FocusState private var focused: Bool

    private var wish: SessionWish { WishParser.parse(text) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    TextField("Was passt heute?", text: $text, axis: .vertical)
                        .font(.title3)
                        .lineLimit(3 ... 6)
                        .focused($focused)
                        .accessibilityIdentifier("wish.text")
                    if text.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Zum Beispiel").font(.footnote).foregroundStyle(Palette.inkSecondary)
                            ForEach(Self.examples, id: \.self) { example in
                                Button(example) { text = example }.buttonStyle(.secondaryCompact)
                            }
                        }
                    } else if wish.isEmpty {
                        Text(unhyphenated: "Nenne zum Beispiel Zeit, Muskeln, Geräte oder etwas, das geschont werden soll.").font(.subheadline).foregroundStyle(Palette.inkSecondary)
                    } else {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Verstanden").font(.footnote).foregroundStyle(Palette.inkSecondary)
                            FlowLayout {
                                ForEach(wish.summary, id: \.self) { part in
                                    Text(part).font(.system(.subheadline, weight: .medium)).padding(.horizontal, 14).frame(minHeight: 36).background(Palette.control, in: .capsule)
                                }
                            }
                        }
                    }
                    Text(unhyphenated: "Der Coach wertet deinen Text auf dem iPhone aus. Er versteht einfache Angaben, keine Unterhaltung.").font(.footnote).foregroundStyle(Palette.inkTertiary)
                }
                .padding(Space.page)
            }
            .page()
            .navigationTitle("Einheit wünschen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } } }
            .bottomBar {
                Button("Einheit zusammenstellen") {
                    let request = SessionRequest(wish: wish)
                    dismiss()
                    start(request)
                }
                .buttonStyle(.primary)
                .disabled(wish.isEmpty)
                .accessibilityIdentifier("wish.create")
            }
            .onAppear { focused = true }
        }
    }

    private static let examples = ["25 Minuten, nur Kurzhanteln", "Rücken und Bizeps, 45 Minuten", "Ganzkörper ohne Geräte, Knie schonen"]
}
