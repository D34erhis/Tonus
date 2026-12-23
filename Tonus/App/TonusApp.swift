import SwiftUI
import TonusCore
import UserNotifications

@main
@MainActor
struct TonusApp: App {
    @State private var state = LaunchState.start()

    init() {
        UNUserNotificationCenter.current().delegate = ForegroundNotifications.shared
        // Große Titel in der breiten Schrift der App, sonst bleibt die Leiste wie im System.
        UINavigationBar.appearance().largeTitleTextAttributes = [.font: UIFont.systemFont(ofSize: 34, weight: .heavy, width: .expanded)]
    }

    var body: some Scene {
        WindowGroup {
            switch state {
            case let .ready(app): RootView().environment(app)
            case let .failed(message, database): LaunchFailureView(message: message, database: database) { state = .start() }
            }
        }
    }
}

/// Spielt den Ton am Ende der Pause auch bei geöffneter App ab, ohne ein Banner über das Training zu legen.
private final class ForegroundNotifications: NSObject, UNUserNotificationCenterDelegate {
    static let shared = ForegroundNotifications()

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions { [.sound] }
}

/// Die Datenbank ließ sich nicht öffnen. Daten werden nie stillschweigend gelöscht.
private struct LaunchFailureView: View {
    let message: String
    let database: URL?
    let retry: () -> Void
    @Environment(\.scenePhase) private var phase
    @State private var confirmsReset = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Spacer()
            Text(unhyphenated: "Deine Daten lassen sich gerade nicht öffnen").font(.heroTitle)
            Text(message).foregroundStyle(Palette.inkSecondary)
            Text(unhyphenated: "Versuche es noch einmal oder starte das iPhone neu. Sichere die Datei, bevor du sie zurücksetzt.").foregroundStyle(Palette.inkSecondary)
            Spacer()
            Button("Erneut versuchen", action: retry).buttonStyle(.primary)
            if let database {
                ShareLink("Datei sichern", item: database).buttonStyle(.secondary)
                Button("Zurücksetzen", role: .destructive) { confirmsReset = true }.frame(maxWidth: .infinity, minHeight: 44)
            }
        }
        .padding(Space.page)
        .page()
        // Startet iOS die App im Hintergrund bei gesperrtem iPhone, ist die Datenbank noch verschlüsselt.
        .onChange(of: phase, initial: true) { _, new in if new == .active { retry() } }
        .alert("Alle Daten auf diesem iPhone löschen?", isPresented: $confirmsReset) {
            Button("Löschen und neu beginnen", role: .destructive) {
                if let database { for suffix in ["", "-wal", "-shm"] { try? FileManager.default.removeItem(atPath: database.path + suffix) } }
                retry()
            }
            Button("Abbrechen", role: .cancel) {}
        }
    }
}
