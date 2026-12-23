import PhotosUI
import SwiftUI
import TonusCore

/// Mahlzeit per Foto: Die App schlägt vor, der Nutzer bestätigt. Alle Mengen sind als Schätzung gekennzeichnet.
struct PhotoMealView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    let done: ([DiaryEntry]) -> Void

    @State private var image: UIImage?
    @State private var item: PhotosPickerItem?
    @State private var showsCamera = false
    @State private var isAnalyzing = false
    @State private var candidates: [PhotoCandidate] = []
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
                        } else { PhotoSuggestions(candidates: $candidates, wasRemembered: wasRemembered) { showsSearch = true } }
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
                candidates.append(PhotoCandidate(food: pick.food, amount: pick.amount))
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
                Text(unhyphenated: "Fotografiere von schräg oben, sodass alles zu sehen ist. Die Erkennung läuft auf dem iPhone, das Bild verlässt es nicht.").foregroundStyle(Palette.inkSecondary)
            }
            if UIImagePickerController.isSourceTypeAvailable(.camera) { Button("Foto aufnehmen", systemImage: "camera") { openCamera() }.buttonStyle(.primary) }
            PhotosPicker(selection: $item, matching: .images) { Label("Aus Fotos wählen", systemImage: "photo") }.buttonStyle(.secondary)
            Text(unhyphenated: "Ein Foto kann Zutaten und Mengen nur grob zeigen. Du prüfst jeden Vorschlag, bevor er im Tagebuch landet.").font(.footnote).foregroundStyle(Palette.inkSecondary)
        }
    }

    private func openCamera() {
        Task {
            if await CameraAccess.request() { showsCamera = true } else {
                app.problem = AppProblem(title: String(localized: "Kein Zugriff auf die Kamera"), message: String(localized: "Erlaube den Zugriff in den iPhone-Einstellungen unter Tonus."))
            }
        }
    }

    // MARK: Übernehmen

    private var chosen: [PhotoCandidate] { candidates.filter { $0.isOn && $0.amount > 0 } }

    private var save: some View {
        Button(chosen.count == 1 ? "1 Lebensmittel eintragen" : "\(chosen.count) Lebensmittel eintragen") {
            let entries = chosen.map(\.entry)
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
                candidates = memory.items.map { candidate($0.food, grams: $0.amount, low: ($0.amount * 0.7).rounded(), high: ($0.amount * 1.3).rounded()) }
            } else {
                wasRemembered = false
                candidates = result.matches.enumerated().compactMap { i, match in
                    app.nutrition.food(code: match.code).map { candidate($0, grams: match.grams, low: match.low, high: match.high, isOn: match.confidence >= (i == 0 ? 0.3 : 0.5), confidence: match.confidence, others: match.others) }
                }
            }
            isAnalyzing = false
        }
    }

    /// Zur Auswahl stehen zuerst Gerichte, die auf dem Foto genauso aussehen können, dann andere Zubereitungen.
    private func candidate(_ food: FoodItem, grams: Double, low: Double, high: Double, isOn: Bool = true, confidence: Double? = nil, others: [String] = []) -> PhotoCandidate {
        var seen: Set<String> = [food.id]
        let variants = (others.compactMap(app.nutrition.food(code:)) + app.nutrition.variants(of: food)).filter { seen.insert($0.id).inserted }
        return PhotoCandidate(food: food, amount: grams, low: low, high: high, isOn: isOn, confidence: confidence, variants: Array(variants.prefix(14)))
    }
}
