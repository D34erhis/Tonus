import PhotosUI
import SwiftUI
import TonusCore

/// Nährwerttabelle einer Packung abfotografieren und als eigenes Lebensmittel übernehmen.
struct LabelScanView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    let done: (CustomFood) -> Void

    @State private var item: PhotosPickerItem?
    @State private var showsCamera = false
    @State private var isReading = false
    @State private var failed = false
    @State private var food: CustomFood?
    @State private var needsReview = false

    var body: some View {
        NavigationStack {
            Group {
                if let food { CustomFoodForm(food: food, notice: needsReview ? "Die gelesenen Werte passen nicht ganz zusammen. Vergleiche sie bitte mit der Packung." : "Vergleiche die gelesenen Werte kurz mit der Packung.") { saved in
                    dismiss()
                    done(saved)
                } } else { intro }
            }
            .page()
            .navigationTitle("Nährwerttabelle")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } } }
        }
        .fullScreenCover(isPresented: $showsCamera) {
            PhotoCamera { photo in
                showsCamera = false
                if let photo { read(photo) }
            }
            .ignoresSafeArea()
        }
        .onChange(of: item) { _, new in
            guard let new else { return }
            Task {
                if let data = try? await new.loadTransferable(type: Data.self), let photo = UIImage(data: data) { read(photo) } else { failed = true }
            }
        }
    }

    private var intro: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Tabelle abfotografieren").font(.heroTitle)
                    Text(unhyphenated: "Halte das iPhone gerade vor die Tabelle, sodass sie das Bild füllt. Die App liest die Werte je 100 g.").foregroundStyle(Palette.inkSecondary)
                }
                if failed { Text(unhyphenated: "Keine Nährwerte erkannt. Versuche es mit mehr Licht und ohne Spiegelung.").foregroundStyle(Palette.red) }
                if isReading {
                    HStack(spacing: 12) { ProgressView(); Text("Lese die Tabelle …") }.frame(minHeight: 54)
                } else {
                    if UIImagePickerController.isSourceTypeAvailable(.camera) {
                        Button("Foto aufnehmen", systemImage: "camera") {
                            Task {
                                if await CameraAccess.request() { showsCamera = true } else {
                                    app.problem = AppProblem(title: String(localized: "Kein Zugriff auf die Kamera"), message: String(localized: "Erlaube den Zugriff in den iPhone-Einstellungen unter Tonus."))
                                }
                            }
                        }
                        .buttonStyle(.primary)
                    }
                    PhotosPicker(selection: $item, matching: .images) { Label("Aus Fotos wählen", systemImage: "photo") }.buttonStyle(.secondary)
                }
            }
            .padding(Space.page)
        }
    }

    private func read(_ photo: UIImage) {
        isReading = true
        failed = false
        Task {
            let result = LabelParser.parse(await FoodVision.readLines(photo))
            isReading = false
            guard result.isUsable else { failed = true; return }
            needsReview = result.needsReview
            food = CustomFood(isLiquid: result.isLiquid, per100: result.profile)
        }
    }
}
