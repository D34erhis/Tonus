import PhotosUI
import SwiftUI
import TonusCore

/// Mahlzeit per Foto: Die App schlägt vor, der Nutzer bestätigt. Alle Mengen sind als Schätzung gekennzeichnet.
struct PhotoMealView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    let done: ([DiaryEntry]) -> Void

    struct Candidate: Identifiable {
        let id = UUID()
        var food: FoodItem
        var amount: Double
        var low: Double
        var high: Double
        var isOn: Bool
        /// Erkannt (0 bis 1); nil bei selbst ergänzten oder wiedererkannten Lebensmitteln.
        var confidence: Double?
    }

    @State private var image: UIImage?
    @State private var item: PhotosPickerItem?
    @State private var showsCamera = false
    @State private var isAnalyzing = false
    @State private var candidates: [Candidate] = []
    @State private var features: Data?
    @State private var wasRemembered = false
    @State private var showsSearch = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    if let image {
                        Image(uiImage: image).resizable().scaledToFill().frame(height: 240).frame(maxWidth: .infinity).clipShape(.rect(cornerRadius: 22, style: .continuous))
                            .accessibilityLabel("Dein Foto")
                        if isAnalyzing {
                            HStack(spacing: 12) { ProgressView(); Text("Erkenne Lebensmittel …") }
                        } else { suggestions }
                    } else { intro }
                }
                .padding(Space.page)
            }
            .page()
            .navigationTitle("Foto")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                if image != nil { ToolbarItem(placement: .topBarTrailing) { Button("Neues Foto") { reset() } } }
            }
            .bottomBar { if image != nil, !isAnalyzing { save } }
        }
        .fullScreenCover(isPresented: $showsCamera) {
            PhotoCamera { photo in
                showsCamera = false
                if let photo { analyze(photo) }
            }
            .ignoresSafeArea()
        }
        .sheet(isPresented: $showsSearch) {
            FoodBrowser(title: String(localized: "Ergänzen"), confirmTitle: "Übernehmen") { pick in
                candidates.append(Candidate(food: pick.food, amount: pick.amount, low: pick.amount, high: pick.amount, isOn: true, confidence: nil))
                showsSearch = false
            }
        }
        .onChange(of: item) { _, new in
            guard let new else { return }
            Task {
                guard let data = try? await new.loadTransferable(type: Data.self), let photo = UIImage(data: data) else {
                    app.problem = AppProblem(title: String(localized: "Foto nicht lesbar"), message: String(localized: "Wähle bitte ein anderes Bild."))
                    return
                }
                analyze(photo)
            }
        }
    }

    // MARK: Auswahl

    private var intro: some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Mahlzeit fotografieren").font(.heroTitle)
                Text("Fotografiere von schräg oben, sodass alles zu sehen ist. Die Erkennung läuft auf dem iPhone, das Bild verlässt es nicht.").foregroundStyle(Palette.inkSecondary)
            }
            if UIImagePickerController.isSourceTypeAvailable(.camera) { Button("Foto aufnehmen", systemImage: "camera") { openCamera() }.buttonStyle(.primary) }
            PhotosPicker(selection: $item, matching: .images) { Label("Aus Fotos wählen", systemImage: "photo") }.buttonStyle(.secondary)
            Text("Ein Foto kann Zutaten und Mengen nur grob zeigen. Du prüfst jeden Vorschlag, bevor er im Tagebuch landet.").font(.footnote).foregroundStyle(Palette.inkSecondary)
        }
    }

    private func openCamera() {
        Task {
            if await CameraAccess.request() { showsCamera = true } else {
                app.problem = AppProblem(title: String(localized: "Kein Zugriff auf die Kamera"), message: String(localized: "Erlaube den Zugriff in den iPhone-Einstellungen unter Tonus."))
            }
        }
    }

    // MARK: Vorschläge

    @ViewBuilder
    private var suggestions: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(headline).font(.blockTitle)
            Text(candidates.isEmpty ? "Such das Lebensmittel einfach selbst heraus." : "Schätzung aus dem Bild. Passe an, was nicht stimmt.").foregroundStyle(Palette.inkSecondary)
        }
        VStack(spacing: 0) {
            ForEach($candidates) { $candidate in
                CandidateRow(candidate: $candidate, showsEnergy: app.settings.showsEnergy)
                Hairline()
            }
        }
        Button("Lebensmittel ergänzen", systemImage: "plus") { showsSearch = true }.buttonStyle(.secondary)
        if app.settings.showsEnergy, let range { Text("Zusammen etwa \(Fmt.number(range.lowerBound, digits: 0)) bis \(Fmt.number(range.upperBound, digits: 0)) kcal").foregroundStyle(Palette.inkSecondary) }
    }

    private var headline: LocalizedStringKey {
        if candidates.isEmpty { return "Nichts sicher erkannt" }
        return wasRemembered ? "Sieht aus wie eine frühere Mahlzeit" : "Das könnte dabei sein"
    }

    private var chosen: [Candidate] { candidates.filter { $0.isOn && $0.amount > 0 } }

    private var range: ClosedRange<Double>? {
        guard !chosen.isEmpty else { return nil }
        func energy(_ amount: KeyPath<Candidate, Double>) -> Double { chosen.reduce(0) { $0 + $1.food.nutrients(for: $1[keyPath: amount]).amount(.kcal) } }
        return energy(\.low) ... max(energy(\.low), energy(\.high))
    }

    private var save: some View {
        Button(chosen.count == 1 ? "1 Lebensmittel eintragen" : "\(chosen.count) Lebensmittel eintragen") {
            let entries = chosen.map { candidate in
                DiaryEntry(day: .today(), mealID: "", food: candidate.food, amount: candidate.amount, amountLow: candidate.high > candidate.low ? candidate.low : nil, amountHigh: candidate.high > candidate.low ? candidate.high : nil)
            }
            if let features { app.nutrition.remember(features: features, items: chosen.map { RecipeIngredient(food: $0.food, amount: $0.amount) }) }
            dismiss()
            done(entries)
        }
        .buttonStyle(.primary)
        .disabled(chosen.isEmpty)
    }

    private func reset() {
        image = nil
        item = nil
        candidates = []
        features = nil
    }

    private func analyze(_ photo: UIImage) {
        image = photo
        isAnalyzing = true
        Task {
            await app.nutrition.prepareCatalog()
            guard let mapper = try? PhotoFoodMapper.bundled() else { isAnalyzing = false; return }
            let result = await FoodVision.analyze(photo, mapper: mapper, memories: app.nutrition.photoMemories)
            features = result.features
            if let memory = result.remembered {
                wasRemembered = true
                candidates = memory.items.map { Candidate(food: $0.food, amount: $0.amount, low: ($0.amount * 0.7).rounded(), high: ($0.amount * 1.3).rounded(), isOn: true, confidence: nil) }
            } else {
                wasRemembered = false
                candidates = result.matches.enumerated().compactMap { i, match in
                    app.nutrition.food(code: match.code).map { Candidate(food: $0, amount: match.grams, low: match.low, high: match.high, isOn: i == 0 || match.confidence >= 0.5, confidence: match.confidence) }
                }
            }
            isAnalyzing = false
        }
    }
}

private struct CandidateRow: View {
    @Binding var candidate: PhotoMealView.Candidate
    let showsEnergy: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button {
                Haptics.tap()
                candidate.isOn.toggle()
            } label: {
                HStack(spacing: 14) {
                    CheckMark(isOn: candidate.isOn)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(candidate.food.name).font(.system(.body, weight: .medium)).foregroundStyle(Palette.ink).multilineTextAlignment(.leading)
                        if let confidence = candidate.confidence { Text(confidence >= 0.6 ? "ziemlich sicher" : (confidence >= 0.3 ? "wahrscheinlich" : "unsicher")).font(.footnote).foregroundStyle(Palette.inkSecondary) }
                    }
                    Spacer()
                    Text("\(Fmt.number(candidate.amount, digits: 0)) \(candidate.food.unit)").font(.figureSmall)
                }
            }
            .buttonStyle(.row)
            .accessibilityAddTraits(candidate.isOn ? .isSelected : [])
            if candidate.isOn {
                Slider(value: Binding(get: { candidate.amount }, set: { new in
                    // Mit der Menge verschiebt sich auch die Unsicherheit.
                    let old = max(candidate.amount, 1)
                    candidate.low = (candidate.low * new / old).rounded()
                    candidate.high = (candidate.high * new / old).rounded()
                    candidate.amount = new
                }), in: 5 ... max(600, candidate.amount), step: 5)
                    .tint(Palette.ink)
                    .accessibilityLabel("Menge \(candidate.food.name)")
                    .accessibilityValue("\(Fmt.number(candidate.amount, digits: 0)) \(candidate.food.unit)")
                if candidate.high > candidate.low {
                    Text("Vermutlich zwischen \(Fmt.number(candidate.low, digits: 0)) und \(Fmt.number(candidate.high, digits: 0)) \(candidate.food.unit)").font(.footnote).foregroundStyle(Palette.inkSecondary)
                }
            }
        }
        .padding(.vertical, 12)
    }
}
