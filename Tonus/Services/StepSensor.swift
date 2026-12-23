import CoreMotion
import Foundation
import TonusCore

/// Schritte und Strecke direkt vom Bewegungssensor des iPhones (letzte 7 Tage).
/// Springt ein, wenn Apple Health nicht verfügbar ist, etwa bei einer Installation ohne HealthKit-Berechtigung.
enum StepSensor {
    static var isAvailable: Bool { CMPedometer.isStepCountingAvailable() }
    static var isDenied: Bool { [.denied, .restricted].contains(CMPedometer.authorizationStatus()) }

    /// Fragt beim ersten Aufruf nach der Erlaubnis für Bewegungsdaten.
    static func days() async -> [ActivityDay] {
        guard isAvailable else { return [] }
        let pedometer = CMPedometer()
        let calendar = Calendar.tonus
        var result: [ActivityDay] = []
        for day in DayKey.range(from: DayKey.today().adding(days: -6), to: .today()) {
            let start = calendar.startOfDay(for: day.date())
            let end = min(Date(), calendar.startOfDay(for: day.adding(days: 1).date()))
            guard let data = await query(pedometer, from: start, to: end) else { continue }
            result.append(ActivityDay(day: day, steps: data.steps, walking: data.distance))
        }
        return result
    }

    private static func query(_ pedometer: CMPedometer, from start: Date, to end: Date) async -> (steps: Double, distance: Double?)? {
        await withCheckedContinuation { continuation in
            pedometer.queryPedometerData(from: start, to: end) { data, _ in
                continuation.resume(returning: data.map { ($0.numberOfSteps.doubleValue, $0.distance?.doubleValue) })
            }
        }
    }
}
