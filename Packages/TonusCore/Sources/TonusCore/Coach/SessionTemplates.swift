import Foundation

enum SlotRole: Int { case main, support, accessory, core, finisher }

/// Platzhalter in einer Trainingseinheit, den der Generator mit der passendsten Übung füllt.
struct Slot {
    /// Bevorzugte Bewegungsmuster, das beste zuerst. Spätere dienen als Ersatz bei fehlender Ausrüstung.
    var patterns: [MovementPattern]
    var role: SlotRole
    /// 1 = unverzichtbar, größere Zahlen entfallen bei Zeitmangel zuerst.
    var priority: Int
    /// Wenn gesetzt, muss einer dieser Muskeln Hauptmuskel sein.
    var muscles: Set<Muscle> = []
    var isBalance = false
}

enum SessionKind: Hashable {
    case fullBody(Int), upper(Int), lower(Int), push(Int), pull(Int), legs(Int), custom(Int), recovery

    var name: String {
        func letter(_ i: Int) -> String { ["A", "B", "C", "D"][i % 4] }
        return switch self {
        case let .fullBody(i): L("Ganzkörper") + " " + letter(i)
        case let .upper(i): L("Oberkörper") + " " + letter(i)
        case let .lower(i): L("Unterkörper") + " " + letter(i)
        case let .push(i): i < 0 ? L("Push") : L("Push") + " " + letter(i)
        case let .pull(i): i < 0 ? L("Pull") : L("Pull") + " " + letter(i)
        case let .legs(i): i < 0 ? L("Beine") : L("Beine") + " " + letter(i)
        case let .custom(i): L("Einheit") + " " + letter(i)
        case .recovery: L("Ausdauer und Beweglichkeit")
        }
    }

    var focus: [Muscle] {
        switch self {
        case .fullBody: [.chestMid, .lats, .upperBack, .deltFront, .quads, .hamstrings, .glutes, .deepCore]
        case .upper: [.chestMid, .lats, .upperBack, .deltFront, .deltSide, .biceps, .triceps]
        case .lower: [.quads, .hamstrings, .glutes, .calves, .deepCore]
        case .push: [.chestMid, .chestUpper, .deltFront, .deltSide, .triceps]
        case .pull: [.lats, .upperBack, .deltRear, .biceps]
        case .legs: [.quads, .hamstrings, .glutes, .calves, .deepCore]
        case .custom, .recovery: []
        }
    }

    var slots: [Slot] {
        switch self {
        case let .fullBody(i):
            switch i % 3 {
            case 0: [
                    Slot(patterns: [.squat, .lunge], role: .main, priority: 1),
                    Slot(patterns: [.hpush], role: .main, priority: 1),
                    Slot(patterns: [.hpull, .vpull, .reardelt], role: .main, priority: 1),
                    Slot(patterns: [.hinge, .hipext, .kneeflex], role: .support, priority: 2),
                    Slot(patterns: [.antiext, .lateral], role: .core, priority: 2),
                    Slot(patterns: [.latraise, .vpush], role: .accessory, priority: 3),
                    Slot(patterns: [.curl, .vpull], role: .accessory, priority: 4),
                    Slot(patterns: [.calf], role: .accessory, priority: 5),
                ]
            case 1: [
                    Slot(patterns: [.hinge, .hipext], role: .main, priority: 1),
                    Slot(patterns: [.vpush, .hpush], role: .main, priority: 1),
                    Slot(patterns: [.vpull, .hpull, .reardelt], role: .main, priority: 1),
                    Slot(patterns: [.lunge, .squat], role: .support, priority: 2),
                    Slot(patterns: [.rotation, .lateral], role: .core, priority: 2),
                    Slot(patterns: [.fly, .hpush], role: .accessory, priority: 3),
                    Slot(patterns: [.triext, .hpush], role: .accessory, priority: 4),
                    Slot(patterns: [.hipabd, .hipadd], role: .accessory, priority: 5),
                ]
            default: [
                    Slot(patterns: [.lunge, .squat], role: .main, priority: 1),
                    Slot(patterns: [.hpush, .vpush], role: .main, priority: 1, muscles: [.chestUpper, .chestMid, .chestLower]),
                    Slot(patterns: [.hpull, .vpull, .reardelt], role: .main, priority: 1),
                    Slot(patterns: [.hipext, .kneeflex, .hinge], role: .support, priority: 2),
                    Slot(patterns: [.flexion, .antiext], role: .core, priority: 2),
                    Slot(patterns: [.reardelt, .rotator], role: .accessory, priority: 3),
                    Slot(patterns: [.curl, .triext], role: .accessory, priority: 4),
                    Slot(patterns: [.backext, .calf], role: .accessory, priority: 5),
                ]
            }
        case let .upper(i):
            i % 2 == 0 ? [
                Slot(patterns: [.hpush], role: .main, priority: 1),
                Slot(patterns: [.hpull, .vpull, .reardelt], role: .main, priority: 1),
                Slot(patterns: [.vpush, .hpush], role: .support, priority: 1),
                Slot(patterns: [.vpull, .hpull, .reardelt], role: .support, priority: 1),
                Slot(patterns: [.latraise, .reardelt], role: .accessory, priority: 3),
                Slot(patterns: [.curl], role: .accessory, priority: 3),
                Slot(patterns: [.triext, .hpush], role: .accessory, priority: 3),
            ] : [
                Slot(patterns: [.vpull, .hpull, .reardelt], role: .main, priority: 1),
                Slot(patterns: [.hpush], role: .main, priority: 1, muscles: [.chestUpper, .chestMid, .chestLower]),
                Slot(patterns: [.hpull, .vpull, .reardelt], role: .support, priority: 1),
                Slot(patterns: [.vpush, .latraise, .hpush], role: .support, priority: 2),
                Slot(patterns: [.reardelt, .rotator], role: .accessory, priority: 2),
                Slot(patterns: [.triext, .hpush], role: .accessory, priority: 3),
                Slot(patterns: [.curl], role: .accessory, priority: 3),
                Slot(patterns: [.fly], role: .accessory, priority: 4),
            ]
        case let .lower(i), let .legs(i):
            max(i, 0) % 2 == 0 ? [
                Slot(patterns: [.squat, .lunge], role: .main, priority: 1),
                Slot(patterns: [.hinge, .hipext], role: .main, priority: 1),
                Slot(patterns: [.lunge, .squat], role: .support, priority: 2),
                Slot(patterns: [.kneeflex, .hipext], role: .accessory, priority: 2),
                Slot(patterns: [.antiext, .flexion], role: .core, priority: 2),
                Slot(patterns: [.calf], role: .accessory, priority: 3),
                Slot(patterns: [.hipabd, .hipadd], role: .accessory, priority: 4),
            ] : [
                Slot(patterns: [.hinge, .hipext], role: .main, priority: 1),
                Slot(patterns: [.squat, .lunge], role: .main, priority: 1),
                Slot(patterns: [.hipext, .kneeflex], role: .support, priority: 2),
                Slot(patterns: [.kneeext, .lunge, .squat], role: .accessory, priority: 3),
                Slot(patterns: [.rotation, .lateral], role: .core, priority: 2),
                Slot(patterns: [.calf], role: .accessory, priority: 3),
                Slot(patterns: [.hipadd, .hipabd], role: .accessory, priority: 4),
            ]
        case let .push(i):
            max(i, 0) % 2 == 0 ? [
                Slot(patterns: [.hpush], role: .main, priority: 1),
                Slot(patterns: [.vpush, .hpush], role: .main, priority: 1),
                Slot(patterns: [.hpush, .fly], role: .support, priority: 2, muscles: [.chestUpper, .chestLower]),
                Slot(patterns: [.latraise], role: .accessory, priority: 2),
                Slot(patterns: [.triext, .hpush], role: .accessory, priority: 2),
                Slot(patterns: [.antiext], role: .core, priority: 3),
                Slot(patterns: [.fly], role: .accessory, priority: 4),
            ] : [
                Slot(patterns: [.vpush, .hpush], role: .main, priority: 1),
                Slot(patterns: [.hpush], role: .main, priority: 1, muscles: [.chestUpper, .chestMid]),
                Slot(patterns: [.fly, .hpush], role: .support, priority: 2),
                Slot(patterns: [.triext, .hpush], role: .accessory, priority: 2),
                Slot(patterns: [.latraise, .frontraise], role: .accessory, priority: 2),
                Slot(patterns: [.rotation, .antiext], role: .core, priority: 3),
            ]
        case let .pull(i):
            max(i, 0) % 2 == 0 ? [
                Slot(patterns: [.vpull, .hpull, .reardelt], role: .main, priority: 1),
                Slot(patterns: [.hpull, .vpull, .reardelt], role: .main, priority: 1),
                Slot(patterns: [.reardelt], role: .accessory, priority: 2),
                Slot(patterns: [.curl], role: .accessory, priority: 2),
                Slot(patterns: [.backext, .hinge], role: .support, priority: 3),
                Slot(patterns: [.lateral, .rotation], role: .core, priority: 3),
                Slot(patterns: [.shrug, .carry], role: .accessory, priority: 4),
            ] : [
                Slot(patterns: [.hpull, .vpull, .reardelt], role: .main, priority: 1),
                Slot(patterns: [.vpull, .hpull, .reardelt], role: .main, priority: 1),
                Slot(patterns: [.reardelt, .rotator], role: .accessory, priority: 2),
                Slot(patterns: [.curl], role: .accessory, priority: 2),
                Slot(patterns: [.carry, .shrug], role: .accessory, priority: 3),
                Slot(patterns: [.flexion, .antiext], role: .core, priority: 3),
            ]
        case .custom: []
        case .recovery: [
                Slot(patterns: [.cardio], role: .main, priority: 1),
                Slot(patterns: [.mobility], role: .accessory, priority: 1, muscles: [.hipFlexors]),
                Slot(patterns: [.mobility], role: .accessory, priority: 1, muscles: [.upperBack, .lats]),
                Slot(patterns: [.mobility], role: .accessory, priority: 1, muscles: [.hamstrings, .adductors]),
                Slot(patterns: [.mobility], role: .accessory, priority: 2, muscles: [.chestMid, .deltSide, .deltFront]),
                Slot(patterns: [.mobility], role: .accessory, priority: 2, muscles: [.calves, .glutes]),
                Slot(patterns: [.antiext], role: .core, priority: 3),
            ]
        }
    }

    /// Einheiten aus frei gewählten Muskeln: erst Grundübungen je Gruppe, dann gezielte Ergänzungen.
    static func customSlots(for muscles: Set<Muscle>, variant: Int) -> [Slot] {
        var slots: [Slot] = []
        for muscle in Muscle.allCases where muscles.contains(muscle) {
            let options = patterns(for: muscle)
            let siblings = muscles.filter { $0.group == muscle.group }
            let covered = slots.contains { $0.role == .main && $0.muscles.contains(muscle) }
            if let compound = options.compound, !covered {
                // Brustregionen teilen sich eine Grundübung, die Beine nicht.
                let shared: Set<Muscle> = muscle.group == .chest ? siblings : [muscle]
                slots.append(Slot(patterns: compound, role: .main, priority: 1, muscles: shared))
            }
            if let isolation = options.isolation {
                let essential = options.compound == nil || (muscle.group == .chest && muscles.count <= 4)
                slots.append(Slot(patterns: isolation, role: muscle.group == .core ? .core : .accessory, priority: essential ? 1 : 3, muscles: [muscle]))
            }
            if muscles.count <= 2, let compound = options.compound {
                slots.append(Slot(patterns: Array(compound.reversed()), role: .support, priority: 2, muscles: [muscle]))
            }
        }
        // Reihenfolge je Variante drehen, damit nicht immer derselbe Muskel zuletzt kommt.
        let mains = slots.filter { $0.role == .main }
        let rest = slots.filter { $0.role != .main }
        func rotate(_ list: [Slot]) -> [Slot] { list.isEmpty ? [] : Array(list[(variant % list.count)...] + list[..<(variant % list.count)]) }
        return rotate(mains) + rotate(rest.filter { $0.role == .support }) + rotate(rest.filter { $0.role == .accessory }) + rest.filter { $0.role == .core }
    }

    private static func patterns(for muscle: Muscle) -> (compound: [MovementPattern]?, isolation: [MovementPattern]?) {
        switch muscle {
        case .chestUpper, .chestMid, .chestLower: ([.hpush], [.fly, .hpush])
        case .deltFront: ([.vpush], [.frontraise, .vpush])
        case .deltSide: (nil, [.latraise])
        case .deltRear: (nil, [.reardelt, .rotator])
        case .traps: (nil, [.shrug, .reardelt, .vpull])
        case .lats: ([.vpull, .hpull], [.vpull])
        case .upperBack: ([.hpull, .reardelt], nil)
        case .lowerBack: (nil, [.backext, .mobility])
        case .biceps: (nil, [.curl])
        case .triceps: (nil, [.triext, .hpush])
        case .forearms: (nil, [.carry, .curl, .vpull, .wrist])
        case .wrists: (nil, [.wrist])
        case .abs: (nil, [.flexion, .antiext])
        case .obliques: (nil, [.rotation, .lateral, .carry])
        case .deepCore: (nil, [.antiext])
        case .quads: ([.squat, .lunge], [.kneeext, .squat])
        case .hamstrings: ([.hinge], [.kneeflex, .hinge])
        case .glutes: ([.hipext, .hinge, .lunge], [.hipext])
        case .calves: (nil, [.calf])
        case .adductors: ([.lunge, .squat], [.hipadd])
        case .abductors: (nil, [.hipabd])
        case .hipFlexors: (nil, [.hipflex, .conditioning])
        }
    }

    /// Gegenspieler, die bei einseitiger Auswahl ergänzt werden.
    static func counterparts(for muscles: Set<Muscle>) -> [Muscle] {
        func has(_ list: Muscle...) -> Bool { !muscles.isDisjoint(with: list) }
        var result: [Muscle] = []
        if has(.chestUpper, .chestMid, .chestLower), !has(.upperBack, .lats) { result.append(.upperBack) }
        if has(.lats, .upperBack), !has(.chestUpper, .chestMid, .chestLower), !has(.deltFront) { result.append(.chestMid) }
        if has(.deltFront), !has(.deltRear, .upperBack), !result.contains(.upperBack) { result.append(.deltRear) }
        if has(.biceps), !has(.triceps) { result.append(.triceps) }
        if has(.triceps), !has(.biceps) { result.append(.biceps) }
        if has(.quads), !has(.hamstrings, .glutes) { result.append(.hamstrings) }
        if has(.hamstrings), !has(.quads) { result.append(.quads) }
        if has(.abs, .obliques), !has(.lowerBack, .deepCore) { result.append(.deepCore) }
        if has(.adductors), !has(.abductors) { result.append(.abductors) }
        if has(.abductors), !has(.adductors) { result.append(.adductors) }
        return result.filter { !muscles.contains($0) }
    }
}
