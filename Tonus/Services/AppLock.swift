import LocalAuthentication
import Observation
import SwiftUI
import UIKit

/// Sperrt die App mit Face ID oder Code und verdeckt Inhalte in der App-Übersicht.
/// Ein eigenes Fenster liegt dabei auch über geöffneten Blättern.
@MainActor
@Observable
final class AppLock {
    /// Beim Start bleibt der Inhalt verborgen, bis klar ist, ob gesperrt werden muss.
    private(set) var hidesContent = true
    @ObservationIgnored private var window: UIWindow?
    @ObservationIgnored private var isLocked = true
    @ObservationIgnored private var isAuthenticating = false
    /// Fragt nach dem Öffnen nur einmal von selbst. Nach einem Abbruch entscheidet der Knopf.
    @ObservationIgnored private var asksByItself = true

    static var isAvailable: Bool { LAContext().canEvaluatePolicy(.deviceOwnerAuthentication, error: nil) }

    static func authenticate(_ reason: String) async -> Bool {
        (try? await LAContext().evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason)) ?? false
    }

    func phaseChanged(_ phase: ScenePhase, isEnabled: Bool, scheme: ColorScheme?) {
        guard isEnabled else {
            // Beim Einschalten in den Einstellungen gilt die App bereits als entsperrt.
            isLocked = false
            hidesContent = false
            hide()
            return
        }
        switch phase {
        case .background:
            isLocked = true
            asksByItself = true
            show(scheme)
        case .inactive: if !isAuthenticating { show(scheme) }
        case .active:
            guard isLocked else { hide(); return }
            show(scheme)
            if asksByItself { asksByItself = false; unlock() }
        @unknown default: break
        }
    }

    private func unlock() {
        guard !isAuthenticating else { return }
        // Ohne Gerätecode gibt es nichts mehr zu prüfen, sonst bliebe die App für immer gesperrt.
        guard Self.isAvailable else { isLocked = false; hide(); return }
        isAuthenticating = true
        Task {
            let success = await Self.authenticate(String(localized: "Entsperrt deine Trainings- und Ernährungsdaten."))
            if success { isLocked = false }
            isAuthenticating = false
            if success { hide() }
        }
    }

    private func show(_ scheme: ColorScheme?) {
        guard window == nil, let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first else { return }
        let window = UIWindow(windowScene: scene)
        window.windowLevel = .alert + 1
        window.rootViewController = UIHostingController(rootView: LockView { [weak self] in self?.unlock() }.preferredColorScheme(scheme))
        window.makeKeyAndVisible()
        self.window = window
        hidesContent = false
    }

    private func hide() {
        guard let window else { return }
        window.isHidden = true
        self.window = nil
        // Ohne Schlüsselfenster käme danach keine Tastatur mehr.
        window.windowScene?.windows.first { $0.windowLevel == .normal && !$0.isHidden }?.makeKey()
    }
}

private struct LockView: View {
    let unlock: () -> Void

    var body: some View {
        VStack(spacing: 28) {
            Spacer()
            Wordmark().frame(width: 150)
            Spacer()
            Button("Entsperren", action: unlock).buttonStyle(.primary)
        }
        .padding(Space.page)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .page()
    }
}
