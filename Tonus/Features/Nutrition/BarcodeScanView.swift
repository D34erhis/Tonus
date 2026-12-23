import SwiftUI
import TonusCore

/// Barcode scannen oder eintippen. Zuerst offline, online nur mit Zustimmung.
struct BarcodeScanView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    let found: (FoodItem) -> Void
    let createOwn: (String) -> Void

    private enum Status: Equatable { case scanning, looking(String), unknown(code: String, reason: String), asksOnline(String) }

    @State private var status = Status.scanning
    @State private var hasAccess: Bool?
    @State private var isTorchOn = false
    @State private var typed = ""
    @State private var showsConsent = false
    @FocusState private var typing: Bool

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                camera
                panel.padding(Space.page).background(Palette.background)
            }
            .page()
            .navigationTitle("Barcode")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                if hasAccess == true { ToolbarItem(placement: .topBarTrailing) { Button { isTorchOn.toggle() } label: { Image(systemName: isTorchOn ? "flashlight.on.fill" : "flashlight.off.fill") }.accessibilityLabel("Licht") } }
            }
        }
        .task { hasAccess = CameraAccess.isAvailable ? await CameraAccess.request() : false }
        .onlineConsent(isPresented: $showsConsent) { if case let .asksOnline(code) = status { Task { await lookOnline(code) } } }
    }

    @ViewBuilder
    private var camera: some View {
        if hasAccess == true {
            BarcodeCamera(isTorchOn: isTorchOn, isPaused: status != .scanning) { code in Task { await look(code) } }
                .overlay {
                    RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(.white.opacity(0.9), lineWidth: 2).frame(width: 290, height: 150)
                }
                .overlay(alignment: .bottom) { Text("Halte den Barcode in den Rahmen").font(.subheadline).foregroundStyle(.white).padding(10).background(.black.opacity(0.55), in: .capsule).padding(.bottom, 20) }
        } else {
            VStack(spacing: 14) {
                Text(CameraAccess.isAvailable ? "Kein Zugriff auf die Kamera" : "Keine Kamera gefunden").font(.blockTitle)
                Text(unhyphenated: "Du kannst die Nummer unter dem Barcode auch eintippen.").foregroundStyle(Palette.inkSecondary).multilineTextAlignment(.center)
                if hasAccess == false, CameraAccess.isAvailable, let url = URL(string: UIApplication.openSettingsURLString) { Link("Einstellungen öffnen", destination: url).buttonStyle(.secondaryCompact) }
            }
            .padding(Space.page)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    @ViewBuilder
    private var panel: some View {
        switch status {
        case .scanning:
            HStack(spacing: 10) {
                TextField("Barcode eintippen", text: $typed).keyboardType(.numberPad).focused($typing)
                    .padding(.horizontal, 16).frame(height: 54).background(Palette.control, in: .rect(cornerRadius: 16, style: .continuous))
                    .accessibilityIdentifier("barcode.field")
                Button("Suchen") { typing = false; Task { await look(typed) } }.buttonStyle(.besidePrimary()).disabled(typed.count < 8).accessibilityIdentifier("barcode.search")
            }
        case .looking:
            HStack(spacing: 12) { ProgressView(); Text("Suche das Produkt …") }.frame(minHeight: 54)
        case let .asksOnline(code):
            unknown(title: "Nicht in der Datenbank auf dem iPhone", reason: String(localized: "Barcode \(code). Online ist das Produkt vielleicht bekannt."), code: code, canSearch: true)
        case let .unknown(code, reason):
            unknown(title: "Produkt nicht gefunden", reason: reason, code: code, canSearch: false)
        }
    }

    private func unknown(title: LocalizedStringKey, reason: String, code: String, canSearch: Bool) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).font(.blockTitle)
            Text(reason).foregroundStyle(Palette.inkSecondary)
            if canSearch { Button("Online nachsehen") { showsConsent = true }.buttonStyle(.primary) }
            Button("Selbst anlegen") {
                dismiss()
                createOwn(code)
            }
            .buttonStyle(.secondary)
            Button("Anderen Code scannen") { status = .scanning; typed = "" }.frame(maxWidth: .infinity, minHeight: 44).foregroundStyle(Palette.inkSecondary)
        }
    }

    private func look(_ raw: String) async {
        guard status == .scanning else { return }
        guard let code = Barcode.normalize(raw) else {
            Haptics.warning()
            status = .unknown(code: raw, reason: String(localized: "Diese Nummer ist kein gültiger Barcode. Prüfe die Ziffern."))
            return
        }
        status = .looking(code)
        if let food = await app.nutrition.localProduct(code) { finish(food); return }
        switch app.settings.onlineProducts {
        case true: await lookOnline(code)
        case false: status = .unknown(code: code, reason: String(localized: "Es fehlt in der Datenbank auf dem iPhone. Die Onlinesuche ist in den Einstellungen ausgeschaltet."))
        default: status = .asksOnline(code)
        }
    }

    private func lookOnline(_ code: String) async {
        status = .looking(code)
        do { finish(try await app.nutrition.onlineProduct(code)) } catch {
            Haptics.warning()
            status = .unknown(code: code, reason: error.localizedDescription)
        }
    }

    private func finish(_ food: FoodItem) {
        Haptics.success()
        dismiss()
        found(food)
    }
}
