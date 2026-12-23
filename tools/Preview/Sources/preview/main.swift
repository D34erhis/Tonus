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

func color(_ tone: FigureTone, dark: Bool) -> String {
    switch tone {
    case .body: dark ? "#24292D" : "#D3D7D5"
    case .muscle: dark ? "#3D444A" : "#B4BABA"
    case .secondary: dark ? "#8E3F38" : "#E79A90"
    case .primary: dark ? "#E5392B" : "#D9291C"
    case .gearLight: dark ? "#8A9298" : "#8C9497"
    case .gear: dark ? "#6B7378" : "#5F676B"
    case .gearDark: dark ? "#4A5156" : "#3E4548"
    case .cable: dark ? "#C9CFD2" : "#2B3134"
    case .floor: dark ? "#171A1C" : "#E6E8E6"
    }
}

func figure(_ exercise: Exercise, at time: Double, x: Double, y: Double, w: Double, h: Double, dark: Bool, yaw: Double? = nil) -> String {
    let motion = ExerciseMotion.motion(for: exercise)
    let scale = min(w / (motion.halfWidth * 2), h / (motion.halfHeight * 2))
    let bg = dark ? "#0E1012" : "#F4F5F3"
    var out = "<g transform=\"translate(\(x + w / 2) \(y + h / 2)) scale(\(scale))\">"
    for shape in motion.shapes(at: time, yaw: yaw, primary: Set(exercise.primary), secondary: Set(exercise.secondary)) {
        let points = shape.points.map { String(format: "%.3f,%.3f", $0.x, $0.y) }.joined(separator: " ")
        let c = color(shape.tone, dark: dark)
        if let width = shape.lineWidth { out += "<polyline points=\"\(points)\" fill=\"none\" stroke=\"\(c)\" stroke-width=\"\(width)\" stroke-linecap=\"round\"/>" } else {
            out += "<polygon points=\"\(points)\" fill=\"\(c)\"" + (shape.isOutlined ? " stroke=\"\(bg)\" stroke-width=\"0.009\" stroke-linejoin=\"round\"" : " stroke=\"\(c)\" stroke-width=\"0.002\"") + "/>"
        }
    }
    return out + "</g>"
}

func sheet(_ list: [Exercise], columns: Int, cell: (Double, Double), dark: Bool) -> String {
    let rows = (list.count + columns - 1) / columns
    let w = Double(columns) * cell.0, h = Double(rows) * (cell.1 + 16)
    var out = "<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 \(w) \(h)\" width=\"\(w)\" height=\"\(h)\"><rect width=\"\(w)\" height=\"\(h)\" fill=\"\(dark ? "#0E1012" : "#F4F5F3")\"/>"
    for (i, e) in list.enumerated() {
        let x = Double(i % columns) * cell.0, y = Double(i / columns) * (cell.1 + 16)
        let m = ExerciseMotion.motion(for: e)
        out += figure(e, at: m.startPoint, x: x, y: y, w: cell.0 / 2, h: cell.1, dark: dark) + figure(e, at: m.turningPoint, x: x + cell.0 / 2, y: y, w: cell.0 / 2, h: cell.1, dark: dark)
        out += "<text x=\"\(x + 4)\" y=\"\(y + cell.1 + 11)\" font-family=\"Helvetica\" font-size=\"11\" fill=\"\(dark ? "#aaa" : "#333")\">\(i) \(e.id)</text>"
    }
    return out + "</svg>"
}

switch arguments.first {
case "sheet":
    let parts = arguments.dropFirst().map { $0 }
    let list: [Exercise] = parts[1].contains("-") && Int(parts[1].split(separator: "-")[0]) != nil
        ? { let r = parts[1].split(separator: "-").compactMap { Int($0) }; return Array(library.all[r[0] ... min(r[1], library.all.count - 1)]) }()
        : parts[1].split(separator: ",").compactMap { library[String($0)] }
    let columns = parts.count > 2 ? Int(parts[2])! : 5
    try sheet(list, columns: columns, cell: (parts.count > 3 ? Double(parts[3])! : 290, parts.count > 4 ? Double(parts[4])! : 150), dark: parts.count > 5).write(toFile: parts[0], atomically: true, encoding: .utf8)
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
