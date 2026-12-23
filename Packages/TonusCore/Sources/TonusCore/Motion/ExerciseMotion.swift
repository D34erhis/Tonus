import Foundation

/// Bewegungsablauf einer Übung als Endlosschleife aus wenigen Schlüsselhaltungen.
public struct ExerciseMotion: Sendable {
    struct Key: Sendable {
        var pose: Pose
        /// Sekunden bis zu dieser Haltung und Verweildauer darin.
        var travel: Double
        var hold: Double
    }

    let keys: [Key]
    let props: [Prop]
    /// Blickrichtung, aus der die Bewegung am besten zu erkennen ist.
    public let yaw: Double
    public let duration: Double
    let center: Vec3
    /// Halbe Breite und Höhe des sichtbaren Bereichs in Metern.
    public let halfWidth: Double
    public let halfHeight: Double

    init(_ keys: [Key], props: [Prop] = [], yaw: Double = -55) {
        let keys = Self.unified(keys)
        self.keys = keys; self.props = props; self.yaw = yaw
        duration = max(0.1, keys.reduce(0) { $0 + $1.travel + $1.hold })
        // Ausschnitt über den ganzen Ablauf samt Geräten, damit die Kamera ruhig bleibt.
        var points: [(Vec3, Double)] = [(Vec3(0, 0, 0), 0.02)]
        for key in keys {
            let j = Joints(key.pose)
            points += [(j.chest + j.headR.y * 0.24, 0.10), (j.hip, 0.13)]
            for chain in [j.armL, j.armR, j.legL, j.legR] { points += [(chain.mid, 0.06), (chain.tip, 0.05)] }
            for prop in props { points += FigureRenderer.extent(prop, j).map { ($0, 0.01) } }
        }
        let flat = Projector(FigureCamera(yaw: yaw), center: .zero)
        var x0 = Double.infinity, x1 = -Double.infinity, y0 = Double.infinity, y1 = -Double.infinity
        for (p, r) in points { let q = flat.point(p); x0 = min(x0, q.x - r); x1 = max(x1, q.x + r); y0 = min(y0, q.y - r); y1 = max(y1, q.y + r) }
        // Bildmitte zurück in den Raum legen, damit sich die Figur beim Drehen um ihre Mitte dreht.
        center = flat.right * ((x0 + x1) / 2) - flat.up * ((y0 + y1) / 2)
        halfWidth = max(0.5, (x1 - x0) / 2) + 0.05
        halfHeight = max(0.5, (y1 - y0) / 2) + 0.05
    }

    /// Beschreiben die Haltungen einen Arm oder ein Bein unterschiedlich (Zielpunkt oder Richtung), werden sie
    /// auf Richtungen vereinheitlicht. So bleibt jede Bewegung fließend.
    private static func unified(_ keys: [Key]) -> [Key] {
        var keys = keys
        let joints = keys.map { Joints($0.pose) }
        func kind(_ limb: Limb) -> Int { switch limb { case .at: 0; case .chest: 1; case .dir: 2 } }
        func fix(_ path: WritableKeyPath<Pose, Limb>, _ chain: KeyPath<Joints, Joints.ArmChain>) {
            guard Set(keys.map { kind($0.pose[keyPath: path]) }).count > 1 else { return }
            for i in keys.indices { let c = joints[i][keyPath: chain]; keys[i].pose[keyPath: path] = .dir(c.mid - c.root, c.end - c.mid) }
        }
        fix(\.armL, \.armL); fix(\.armR, \.armR); fix(\.legL, \.legL); fix(\.legR, \.legR)
        func fixFoot(_ path: WritableKeyPath<Pose, Double?>, _ chain: KeyPath<Joints, Joints.ArmChain>) {
            guard keys.contains(where: { $0.pose[keyPath: path] == nil }), keys.contains(where: { $0.pose[keyPath: path] != nil }) else { return }
            for i in keys.indices where keys[i].pose[keyPath: path] == nil {
                let c = joints[i][keyPath: chain], d = (c.tip - c.end).unit
                keys[i].pose[keyPath: path] = atan2(-d.y, d.dot(joints[i].pelvisR.x.cross(.up).unit)) * 180 / .pi
            }
        }
        fixFoot(\.footL, \.legL); fixFoot(\.footR, \.legR)
        return keys
    }

    /// Haltung zum Zeitpunkt `time` in Sekunden.
    func pose(at time: Double) -> Pose {
        guard keys.count > 1 else { return keys[0].pose }
        var t = time.truncatingRemainder(dividingBy: duration)
        if t < 0 { t += duration }
        for (i, key) in keys.enumerated() {
            let from = keys[(i + keys.count - 1) % keys.count].pose
            if t < key.travel { let u = t / key.travel; return from.mix(key.pose, u * u * (3 - 2 * u)) }
            t -= key.travel
            if t < key.hold { return key.pose }
            t -= key.hold
        }
        return keys[keys.count - 1].pose
    }

    /// Flächen in Zeichenreihenfolge, Mitte im Ursprung, Einheit Meter.
    public func shapes(at time: Double, yaw: Double? = nil, primary: Set<Muscle>, secondary: Set<Muscle>) -> [FigureShape] {
        let joints = Joints(pose(at: time))
        var renderer = FigureRenderer(camera: FigureCamera(yaw: yaw ?? self.yaw), center: center, primary: primary, secondary: secondary)
        for prop in props { renderer.prop(prop, joints) }
        renderer.body(joints)
        return [floor(joints, renderer.projector)] + renderer.shapes
    }

    /// Zeitpunkt der zweiten Schlüsselhaltung (Umkehrpunkt), für Standbilder.
    public var turningPoint: Double { keys.count > 1 ? keys[0].travel + keys[0].hold + keys[1].travel : 0 }
    public var startPoint: Double { keys[0].travel }

    private func floor(_ j: Joints, _ projector: Projector) -> FigureShape {
        // Weicher Bodenschatten unter Körpermitte und Füßen.
        let feet = [j.legL.tip, j.legR.tip, j.legL.mid, j.legR.mid, j.hip, j.chest, j.armL.tip, j.armR.tip]
        let x0 = feet.map(\.x).min()!, x1 = feet.map(\.x).max()!, z0 = feet.map(\.z).min()!, z1 = feet.map(\.z).max()!
        let c = Vec3((x0 + x1) / 2, 0, (z0 + z1) / 2), rx = (x1 - x0) / 2 + 0.12, rz = (z1 - z0) / 2 + 0.12
        return FigureShape(points: (0 ..< 36).map { let t = Double($0) / 36 * 2 * .pi; return projector.point(c + Vec3(cos(t) * rx, 0, sin(t) * rz)) }, tone: .floor, isOutlined: false, lineWidth: nil)
    }

    /// Ablauf für eine Übung. Unbekannte (eigene) Übungen erhalten eine Bewegung passend zum Muster.
    public static func motion(for exercise: Exercise) -> ExerciseMotion {
        MotionLibrary.upper(exercise.id) ?? MotionLibrary.lower(exercise.id) ?? MotionLibrary.core(exercise.id) ?? MotionLibrary.fallback(exercise.pattern)
    }

    static func hasOwnMotion(_ id: String) -> Bool { MotionLibrary.upper(id) != nil || MotionLibrary.lower(id) != nil || MotionLibrary.core(id) != nil }
}

/// Bausteine für die Bewegungen. Angaben für Arme und Beine gelten für die linke Seite (x > 0).
enum MotionLibrary {
    typealias M = ExerciseMotion

    static func loop(_ a: Pose, _ b: Pose, _ props: [Prop] = [], yaw: Double = -55, there: Double = 1.1, back: Double = 1.5, holdA: Double = 0.35, holdB: Double = 0.3) -> M {
        M([.init(pose: a, travel: back, hold: holdA), .init(pose: b, travel: there, hold: holdB)], props: props, yaw: yaw)
    }

    /// Haltübung mit leichter Atembewegung.
    static func hold(_ a: Pose, _ props: [Prop] = [], yaw: Double = -60) -> M {
        let b = a.with { $0.hip = $0.hip + Vec3(0, 0.006, 0); $0.spine.pitch -= 1.2 }
        return M([.init(pose: a, travel: 1.7, hold: 0.2), .init(pose: b, travel: 1.5, hold: 0.2)], props: props, yaw: yaw)
    }

    static func cycle(_ poses: [Pose], _ props: [Prop] = [], yaw: Double = -60, step: Double = 0.45, hold: Double = 0) -> M {
        M(poses.map { .init(pose: $0, travel: step, hold: hold) }, props: props, yaw: yaw)
    }

    static func at(_ x: Double, _ y: Double, _ z: Double, _ px: Double = 0.3, _ py: Double = 0, _ pz: Double = -1) -> Limb { .at(Vec3(x, y, z), pole: Vec3(px, py, pz)) }
    static func rel(_ x: Double, _ y: Double, _ z: Double, _ px: Double = 0.4, _ py: Double = -0.6, _ pz: Double = -0.8) -> Limb { .chest(Vec3(x, y, z), pole: Vec3(px, py, pz)) }
    static func dir(_ a: (Double, Double, Double), _ b: (Double, Double, Double)) -> Limb { .dir(Vec3(a.0, a.1, a.2), Vec3(b.0, b.1, b.2)) }

    // MARK: Grundhaltungen

    static func stand(_ width: Double = 0.11, _ change: (inout Pose) -> Void = { _ in }) -> Pose {
        var p = Pose()
        p.hip = Vec3(0, 0.925, 0)
        p.legs(at(width, 0.075, 0.0, 0.25, 0, 1))
        change(&p)
        return p
    }

    /// `depth` 0 = stehend, 1 = Oberschenkel waagerecht.
    static func squat(_ depth: Double, width: Double = 0.17, lean: Double = 36, _ change: (inout Pose) -> Void = { _ in }) -> Pose {
        var p = Pose()
        p.hip = Vec3(0, 0.92 - depth * 0.42, -depth * 0.27)
        p.pelvis.pitch = lean * depth
        p.head = -lean * depth * 0.55
        p.toeOut = 18
        p.legs(at(width, 0.075, 0.02, 0.55 * width / 0.17, 0, 1))
        change(&p)
        return p
    }

    /// Hüftbeuge: `depth` 1 = Oberkörper fast waagerecht.
    static func hinge(_ depth: Double, width: Double = 0.12, knee: Double = 0.07, _ change: (inout Pose) -> Void = { _ in }) -> Pose {
        var p = Pose()
        p.hip = Vec3(0, 0.925 - depth * knee, -depth * 0.25)
        p.pelvis.pitch = 74 * depth
        p.head = -30 * depth
        p.legs(at(width, 0.075, 0, 0.2, 0, 1))
        change(&p)
        return p
    }

    static func lunge(_ depth: Double, front: Double = 0.34, rear: Double = -0.44, lean: Double = 6, _ change: (inout Pose) -> Void = { _ in }) -> Pose {
        var p = Pose()
        p.hip = Vec3(0, 0.84 - depth * 0.33, -0.04 + depth * 0.02)
        p.pelvis.pitch = lean
        p.legL = at(0.10, 0.075, front, 0.1, 0, 1)
        p.legR = at(-0.10, 0.17, rear, -0.1, -0.4, 1)
        p.footR = 58
        change(&p)
        return p
    }

    /// Rückenlage. `incline` in Grad (0 = flach), `y` ist die Höhe des Beckens.
    static func supine(_ y: Double, incline: Double = 0, _ change: (inout Pose) -> Void = { _ in }) -> Pose {
        var p = Pose()
        p.hip = Vec3(0, y, 0.2)
        p.pelvis.pitch = -90 + incline
        p.legs(at(0.19, 0.075, 0.6, 0.25, 1, 0.5))
        change(&p)
        return p
    }

    static let floorLie = 0.105, benchLie = 0.56

    /// Bank für die Rückenlage samt Beinen, optional mit schräger Lehne.
    static func bench(incline: Double = 0) -> [Prop] {
        if incline == 0 { return [.pad(Vec3(0, 0.42, -0.14), Vec3(0.28, 0.07, 1.12), 0), .frame(Vec3(0, 0.0, 0.25), Vec3(0, 0.38, 0.25)), .frame(Vec3(0, 0.0, -0.55), Vec3(0, 0.38, -0.55))] }
        let a = (90 - incline) * .pi / 180
        let up = Vec3(0, cos(a), -sin(a)), front = Vec3(0, sin(a), cos(a)), hip = Vec3(0, benchLie, 0.2)
        let back = hip + up * 0.34 - front * 0.135
        return [.pad(back, Vec3(0.28, 0.07, 0.84), incline), .pad(Vec3(0, 0.42, 0.27), Vec3(0.28, 0.07, 0.3), 0), .frame(Vec3(0, 0, 0.27), Vec3(0, 0.38, 0.27)), .frame(Vec3(0, 0, back.z), Vec3(0, back.y - 0.05, back.z))]
    }

    static func seated(_ y: Double = 0.55, lean: Double = 0, _ change: (inout Pose) -> Void = { _ in }) -> Pose {
        var p = Pose()
        p.hip = Vec3(0, y, 0)
        p.pelvis.pitch = lean
        p.legs(at(0.14, 0.075, 0.44, 0.15, 1, 0.6))
        change(&p)
        return p
    }

    static let stool: [Prop] = [.pad(Vec3(0, 0.42, 0.04), Vec3(0.34, 0.07, 0.34), 0), .frame(Vec3(0, 0, 0.02), Vec3(0, 0.38, 0.02))]
    static let chair: [Prop] = stool + [.pad(Vec3(0, 0.83, -0.155), Vec3(0.28, 0.62, 0.06), 0), .frame(Vec3(0, 0, -0.2), Vec3(0, 0.8, -0.2))]

    /// Gerade Körperlinie von den Knöcheln (oder Knien) bis zu den Schultern, Gesicht nach unten.
    static func plank(shoulder y: Double, pivot: Vec3 = Vec3(0, 0.10, -1.24), onKnees: Bool = false, sag: Double = 0, _ change: (inout Pose) -> Void = { _ in }) -> Pose {
        let legs = onKnees ? Body.thigh + 0.01 : Body.thigh + Body.shank + 0.01
        let total = legs + Body.spine
        let b = asin(max(-0.95, min(0.95, (y - pivot.y) / total)))
        let e = Vec3(0, sin(b), cos(b))
        var p = Pose()
        p.hip = pivot + e * legs + Vec3(0, sag, 0)
        p.pelvis.pitch = 90 - b * 180 / .pi
        p.head = -14
        if onKnees { p.legs(.dir(Vec3(0.02, -e.y, -e.z), Vec3(0, 0.42, -0.9))); p.feet(nil) } else { p.legs(.at(pivot + Vec3(0.075, 0, 0), pole: Vec3(0, -1, 0.2))); p.feet(82) }
        p.toeOut = 0
        change(&p)
        return p
    }

    /// Vierfüßlerstand.
    static func quadruped(_ change: (inout Pose) -> Void = { _ in }) -> Pose {
        var p = Pose()
        p.hip = Vec3(0, 0.505, -0.2)
        p.pelvis.pitch = 86
        p.head = -12
        p.arms(at(0.18, 0.07, 0.28, 0.6, 0, -1))
        p.legs(dir((0, -1, 0), (0, -0.06, -1)))
        p.feet(nil)
        change(&p)
        return p
    }

    static func hang(_ shoulder: Double, width: Double = 0.3, z: Double = 0, lean: Double = 0, pole: Vec3 = Vec3(1, -1, 0.25), _ change: (inout Pose) -> Void = { _ in }) -> Pose {
        var p = Pose()
        let up = Rotation(pitch: lean).y
        p.hip = Vec3(0, shoulder, z) - up * Body.spine
        p.pelvis.pitch = lean
        p.arms(.at(Vec3(width, 2.235, 0.0), pole: pole))
        p.legs(dir((0.02, -1, 0.1), (0, -1, -0.45)))
        p.feet(nil)
        p.head = lean < 0 ? 0 : -4
        change(&p)
        return p
    }

    /// Bauchlage auf dem Boden.
    static func prone(_ change: (inout Pose) -> Void = { _ in }) -> Pose {
        var p = Pose()
        p.hip = Vec3(0, 0.105, -0.1)
        p.pelvis.pitch = 90
        p.legs(dir((0.06, 0, -1), (0.02, 0, -1)))
        p.feet(nil)
        p.head = -8
        change(&p)
        return p
    }

    /// Seitenlage auf der rechten Seite, Blick nach vorn (+z), Kopf bei +y in Körperrichtung −x.
    static func sideLying(_ y: Double = 0.215, _ change: (inout Pose) -> Void = { _ in }) -> Pose {
        var p = Pose()
        p.hip = Vec3(0.1, y, 0)
        p.pelvis = Angles(0, roll: 90)
        p.armR = dir((-0.9, -0.1, 0.35), (-0.55, 0.45, 0.2))
        p.armL = dir((0.35, -0.55, 0.8), (-0.1, -0.7, 0.5))
        p.legL = dir((1, 0.02, 0), (1, 0.02, 0)); p.legR = dir((1, -0.03, 0), (1, 0, 0))
        p.feet(nil)
        change(&p)
        return p
    }

    static func fallback(_ pattern: MovementPattern) -> M {
        let id: String = switch pattern {
        case .hpush: "push_up"
        case .vpush: "overhead_press_standing_dumbbell"
        case .hpull: "row_chest_supported"
        case .vpull: "lat_pulldown"
        case .fly: "fly_dumbbell"
        case .latraise: "lateral_raise_dumbbell"
        case .frontraise: "front_raise_dumbbell"
        case .reardelt, .rotator: "rear_delt_fly_dumbbell"
        case .shrug: "shrug_dumbbell"
        case .squat: "squat_bodyweight"
        case .lunge: "lunge_bodyweight"
        case .hinge: "deadlift_romanian_dumbbell"
        case .hipext: "glute_bridge"
        case .kneeext: "leg_extension"
        case .kneeflex: "leg_curl_lying"
        case .hipabd: "hip_abduction_lying"
        case .hipadd: "hip_adduction_lying"
        case .hipflex: "psoas_hold"
        case .calf: "calf_raise"
        case .curl: "curl_dumbbell"
        case .triext: "triceps_overhead_dumbbell"
        case .wrist: "wrist_curl"
        case .antiext: "plank"
        case .flexion: "crunch"
        case .rotation: "russian_twist"
        case .lateral: "plank_side"
        case .backext: "superman"
        case .carry: "farmers_walk"
        case .conditioning: "jumping_jack"
        case .cardio: "running"
        case .mobility: "cat_cow"
        }
        return upper(id) ?? lower(id) ?? core(id) ?? hold(stand())
    }
}
