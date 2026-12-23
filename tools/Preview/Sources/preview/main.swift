import Foundation
import TonusCore

let arguments = CommandLine.arguments.dropFirst()
let library = try ExerciseLibrary.bundled()

func show(_ title: String, _ profile: UserProfile, split: SplitKind = .automatic, muscles: Set<Muscle> = [], seed: UInt64 = 1) {
    let plan = PlanGenerator(library: library, settings: AppSettings()).makePlan(PlanRequest(profile: profile, split: split, muscles: muscles, seed: seed))
    print("\n=== \(title): \(plan.name) · Tage \(plan.weekdays)")
    for reason in plan.reasons { print("  • \(reason)") }
    for session in plan.sessions {
        print("  [\(session.name)] \(session.minutes) Min., \(session.totalSets) Sätze, Aufwärmen: \(session.warmup.compactMap { library[$0.exerciseID]?.name }.joined(separator: ", "))")
        for e in session.exercises { print("     \(e.sets)×\(e.targetText) R\(e.reserve) P\(e.rest)\(e.superset.map { " ⇄\($0)" } ?? "")  \(library[e.exerciseID]!.name)") }
    }
}

switch arguments.first {
case "plans":
    var a = UserProfile(); a.age = AgeRecord(years: 16); a.equipment = Equipment.gym; a.daysPerWeek = 3; a.minutesPerSession = 45
    show("16 J., Studio, 3×45", a)
    a.level = .intermediate; a.daysPerWeek = 5; a.minutesPerSession = 60
    show("16 J., fortgeschritten, 5×60, Fokus Brust+Bizeps", a, muscles: [.chestUpper, .chestMid, .chestLower, .biceps])
    var b = UserProfile(); b.age = AgeRecord(years: 30); b.level = .advanced; b.styles = [.strength]; b.equipment = Equipment.gym; b.daysPerWeek = 6; b.minutesPerSession = 75
    show("30 J., erfahren, Kraft, 6×75", b)
    var c = UserProfile(); c.daysPerWeek = 3; c.minutesPerSession = 25
    show("Ohne Geräte, 3×25", c)
    var d = UserProfile(); d.age = AgeRecord(years: 40); d.level = .intermediate; d.equipment = [.dumbbell, .bench]; d.daysPerWeek = 4; d.limitations = [.knee]; d.minutesPerSession = 50
    show("40 J., KH+Bank, 4×50, Knie", d)
    show("Individuell Brust+Trizeps, 3×45", a, split: .custom, muscles: [.chestMid, .chestUpper, .triceps])
    show("Individuell nur Bauch", c, split: .custom, muscles: [.abs, .obliques])
    show("PPL 3 Tage", b, split: .pushPullLegs)
case "wish":
    let wish = WishParser.parse(arguments.dropFirst().joined(separator: " "))
    print(wish.summary, wish)
default:
    print("Aufruf: preview plans")
}
