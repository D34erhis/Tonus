import Foundation
import TonusCore

/// Aktivitätsdaten aus Apple Health oder ersatzweise vom Bewegungssensor.
extension AppModel {
    var usesSensor: Bool { !local.healthConnected && local.usesStepSensor == true }
    var showsActivity: Bool { local.healthConnected || usesSensor }

    /// Verbindet Apple Health. Schlägt das fehl, bleibt der Bewegungssensor als Ersatz.
    func connectHealth(writing: Bool) async -> Bool {
        guard await health.connect(writing: writing) else { return false }
        updateLocal {
            $0.healthConnected = true
            $0.usesStepSensor = nil
            if writing { $0.writesWorkouts = true }
        }
        return true
    }

    func connectSensor() async {
        if await health.connectSensor() {
            updateLocal { $0.usesStepSensor = true }
        } else {
            problem = AppProblem(title: String(localized: "Keine Bewegungsdaten"), message: String(localized: "Erlaube Tonus in den iPhone-Einstellungen unter Datenschutz den Zugriff auf Bewegung und Fitness."))
        }
    }

    func refreshActivity() async {
        if local.healthConnected { await health.refresh() } else if usesSensor { _ = await health.connectSensor() }
    }
}
