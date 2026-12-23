import Foundation

public enum FigureTone: Hashable, Sendable {
    case body, muscle, secondary, primary
    case gearLight, gear, gearDark, cable, floor
}

/// Fertige Fläche in Bildkoordinaten (Meter, y nach unten, Mitte im Ursprung).
public struct FigureShape: Sendable {
    public let points: [Vec2]
    public let tone: FigureTone
    /// Mit Trennlinie zum Nachbarn zeichnen.
    public let isOutlined: Bool
    /// Offene Linie statt Fläche, Breite in Metern.
    public let lineWidth: Double?
}

public struct FigureCamera: Hashable, Sendable {
    /// 0 = von vorn, negativ = von der rechten Seite der Figur, in Grad.
    public var yaw: Double
    public var pitch: Double
    public init(yaw: Double, pitch: Double = 9) { self.yaw = yaw; self.pitch = pitch }
}

/// Verankerung für Hanteln, Seile und Bänder.
enum Anchor: Sendable {
    case handL, handR, hands, ankleL, ankleR, footL, footR, feet, knees, thighs, neck, hips, chest, point(Vec3)
}

enum GripAxis: Sendable { case across, along, hammer, vertical }

enum Prop: Sendable {
    case barbell(Anchor, plates: Double = 0.2, half: Double = 0.95, offset: Vec3 = .zero)
    case shortBar(Anchor, half: Double)
    case dumbbells(GripAxis), dumbbell(Anchor, GripAxis)
    case kettlebell(Anchor), kettlebells
    case box(Vec3, Vec3)
    /// Polster: Mitte, Größe, Neigung in Grad um die Querachse.
    case pad(Vec3, Vec3, Double)
    case frame(Vec3, Vec3)
    case bar(Double, Double, half: Double)
    case rails(y: Double, gap: Double, from: Double, to: Double)
    case cable(from: Vec3, to: Anchor), tower(Vec3)
    case band(Anchor, Anchor)
    /// Straff gehaltenes Handtuch.
    case towel(Anchor, Anchor)
    case wall(z: Double), sideWall(x: Double)
    case roller(Anchor)
    case lever(Vec3, Anchor)
    case pedals
    /// Schwungrad oder Drehpunkt einer Maschine.
    case disc(Vec3)
}

struct Projector {
    let right: Vec3, up: Vec3, toward: Vec3
    let center: Vec3

    init(_ camera: FigureCamera, center: Vec3) {
        let w = camera.yaw * .pi / 180, p = camera.pitch * .pi / 180
        right = Vec3(cos(w), 0, -sin(w))
        up = Vec3(-sin(p) * sin(w), cos(p), -sin(p) * cos(w))
        toward = Vec3(cos(p) * sin(w), sin(p), cos(p) * cos(w))
        self.center = center
    }

    func point(_ v: Vec3) -> Vec2 { let d = v - center; return Vec2(d.dot(right), -d.dot(up)) }
    func depth(_ v: Vec3) -> Double { (v - center).dot(toward) }
}

/// Setzt die Figur aus weichen Körperformen zusammen und sortiert sie nach Tiefe.
struct FigureRenderer {
    let projector: Projector
    let primary: Set<Muscle>
    let secondary: Set<Muscle>
    private var items: [(depth: Double, shape: FigureShape)] = []

    init(camera: FigureCamera, center: Vec3, primary: Set<Muscle>, secondary: Set<Muscle>) {
        projector = Projector(camera, center: center)
        self.primary = primary; self.secondary = secondary
    }

    var shapes: [FigureShape] { items.sorted { $0.depth < $1.depth }.map(\.shape) }

    private func tone(_ muscle: Muscle) -> FigureTone { primary.contains(muscle) ? .primary : (secondary.contains(muscle) ? .secondary : .muscle) }

    // MARK: Grundformen

    /// Hülle zweier Kugeln.
    mutating func cone(_ a: Vec3, _ ra: Double, _ b: Vec3, _ rb: Double, _ tone: FigureTone, outlined: Bool = true, bias: Double = 0) {
        let p = projector.point(a), q = projector.point(b)
        let dx = q.x - p.x, dy = q.y - p.y, distance = hypot(dx, dy)
        var points: [Vec2] = []
        if distance <= abs(ra - rb) + 1e-6 {
            let (c, r) = ra > rb ? (p, ra) : (q, rb)
            for i in 0 ..< 20 { let t = Double(i) / 20 * 2 * .pi; points.append(Vec2(c.x + cos(t) * r, c.y + sin(t) * r)) }
        } else {
            let base = atan2(dy, dx), spread = acos((ra - rb) / distance)
            for i in 0 ... 9 { let t = base + spread + Double(i) / 9 * (2 * .pi - 2 * spread); points.append(Vec2(p.x + cos(t) * ra, p.y + sin(t) * ra)) }
            for i in 0 ... 9 { let t = base - spread + Double(i) / 9 * 2 * spread; points.append(Vec2(q.x + cos(t) * rb, q.y + sin(t) * rb)) }
        }
        items.append(((projector.depth(a) + projector.depth(b)) / 2 + bias, FigureShape(points: points, tone: tone, isOutlined: outlined, lineWidth: nil)))
    }

    private mutating func muscle(_ a: Vec3, _ ra: Double, _ b: Vec3, _ rb: Double, _ m: Muscle, bias: Double = 0.012) { cone(a, ra, b, rb, tone(m), bias: bias) }

    /// Stange: in kurze Stücke geteilt, damit Körperteile richtig davor und dahinter liegen.
    mutating func rod(_ a: Vec3, _ b: Vec3, _ radius: Double, _ tone: FigureTone, split: Bool = true) {
        let n = split ? max(1, Int((b - a).length / 0.16)) : 1
        for i in 0 ..< n { cone(a.mix(b, Double(i) / Double(n)), radius, a.mix(b, Double(i + 1) / Double(n)), radius, tone, outlined: false) }
    }

    mutating func disc(_ center: Vec3, axis: Vec3, radius: Double, width: Double, face: FigureTone = .gear, edge: FigureTone = .gearDark) {
        let n = axis.unit
        let u = (abs(n.y) < 0.9 ? n.cross(.up) : n.cross(.left)).unit, v = n.cross(u)
        func ring(_ c: Vec3, _ r: Double) -> [Vec2] { (0 ..< 26).map { let t = Double($0) / 26 * 2 * .pi; return projector.point(c + u * (cos(t) * r) + v * (sin(t) * r)) } }
        let near = n.dot(projector.toward) >= 0 ? n : -n
        let depth = projector.depth(center)
        items.append((depth, FigureShape(points: Self.hull(ring(center + n * (width / 2), radius) + ring(center - n * (width / 2), radius)), tone: edge, isOutlined: true, lineWidth: nil)))
        if abs(n.dot(projector.toward)) > 0.12 {
            items.append((depth + 0.0005, FigureShape(points: ring(center + near * (width / 2), radius * 0.9), tone: face, isOutlined: false, lineWidth: nil)))
            items.append((depth + 0.001, FigureShape(points: ring(center + near * (width / 2), radius * 0.28), tone: edge, isOutlined: false, lineWidth: nil)))
        }
    }

    mutating func box(_ center: Vec3, _ size: Vec3, pitch: Double = 0, tones: (FigureTone, FigureTone, FigureTone) = (.gearLight, .gear, .gearDark)) {
        let r = Rotation(pitch: pitch)
        let h = size * 0.5
        for (axis, extentU, extentV, half, tone) in [(r.y, r.x * h.x, r.z * h.z, h.y, tones.0), (r.z, r.x * h.x, r.y * h.y, h.z, tones.1), (r.x, r.y * h.y, r.z * h.z, h.x, tones.2)] {
            let n = axis.dot(projector.toward) >= 0 ? axis : -axis
            let c = center + n * half
            let corners = [c + extentU + extentV, c + extentU - extentV, c - extentU - extentV, c - extentU + extentV].map(projector.point)
            items.append((projector.depth(center) + projector.depth(c) * 0.02 - projector.depth(center) * 0.02, FigureShape(points: corners, tone: tone, isOutlined: true, lineWidth: nil)))
        }
    }

    mutating func line(_ a: Vec3, _ b: Vec3, width: Double, _ tone: FigureTone) {
        let n = max(1, Int((b - a).length / 0.25))
        for i in 0 ..< n {
            let p = a.mix(b, Double(i) / Double(n)), q = a.mix(b, Double(i + 1) / Double(n))
            items.append(((projector.depth(p) + projector.depth(q)) / 2, FigureShape(points: [projector.point(p), projector.point(q)], tone: tone, isOutlined: false, lineWidth: width)))
        }
    }

    static func hull(_ points: [Vec2]) -> [Vec2] {
        let sorted = points.sorted { ($0.x, $0.y) < ($1.x, $1.y) }
        guard sorted.count > 2 else { return sorted }
        func half(_ list: [Vec2]) -> [Vec2] {
            var out: [Vec2] = []
            for p in list {
                while out.count >= 2 {
                    let a = out[out.count - 2], b = out[out.count - 1]
                    if (b.x - a.x) * (p.y - a.y) - (b.y - a.y) * (p.x - a.x) <= 0 { out.removeLast() } else { break }
                }
                out.append(p)
            }
            return Array(out.dropLast())
        }
        return half(sorted) + half(sorted.reversed())
    }

    // MARK: Körper

    mutating func body(_ j: Joints) {
        let P = j.pelvisR, C = j.chestR
        func pel(_ x: Double, _ y: Double, _ z: Double) -> Vec3 { j.hip + P * Vec3(x, y, z) }
        func ches(_ x: Double, _ y: Double, _ z: Double) -> Vec3 { j.chest + C * Vec3(x, y, z) }
        // Rumpf
        cone(pel(0.05, 0.0, 0), 0.098, pel(-0.05, 0.0, 0), 0.098, .body, outlined: false, bias: -0.02)
        for s in [1.0, -1.0] {
            cone(pel(s * 0.042, 0.06, 0), 0.088, ches(s * 0.062, -0.17, 0.005), 0.096, .body, outlined: false, bias: -0.02)
            cone(ches(s * 0.062, -0.17, 0.005), 0.098, ches(s * 0.088, -0.03, 0), 0.082, .body, outlined: false, bias: -0.02)
        }
        // Kopf und Hals
        let neck = ches(0, 0.035, -0.012), skull = neck + j.headR * Vec3(0, 0.13, 0.022)
        cone(neck, 0.052, skull, 0.05, .body, outlined: false)
        cone(skull + j.headR * Vec3(0, -0.020, 0.018), 0.058, skull + j.headR * Vec3(0, 0.050, -0.002), 0.081, .body)

        for s in [1.0, -1.0] {
            // Brust in drei Bereichen
            muscle(ches(s * 0.032, -0.048, 0.072), 0.030, ches(s * 0.118, -0.032, 0.052), 0.030, .chestUpper)
            muscle(ches(s * 0.034, -0.088, 0.080), 0.030, ches(s * 0.122, -0.066, 0.056), 0.031, .chestMid)
            muscle(ches(s * 0.036, -0.126, 0.080), 0.028, ches(s * 0.112, -0.104, 0.060), 0.029, .chestLower)
            // Bauch
            let topAbs = ches(s * 0.030, -0.175, 0.080), lowAbs = pel(s * 0.026, 0.055, 0.076)
            muscle(topAbs, 0.030, topAbs.mix(lowAbs, 0.42), 0.030, .abs)
            muscle(topAbs.mix(lowAbs, 0.58), 0.029, lowAbs, 0.026, .abs)
            muscle(ches(s * 0.108, -0.19, 0.030), 0.048, pel(s * 0.090, 0.085, 0.026), 0.046, .obliques, bias: 0.004)
            muscle(pel(s * 0.050, 0.062, 0.060), 0.030, pel(s * 0.030, 0.012, 0.074), 0.026, .deepCore, bias: 0.006)
            // Rücken
            muscle(ches(s * 0.112, -0.085, -0.040), 0.056, pel(s * 0.050, 0.175, -0.050), 0.040, .lats)
            muscle(ches(s * 0.040, -0.030, -0.060), 0.040, ches(s * 0.110, -0.050, -0.052), 0.042, .upperBack, bias: 0.014)
            muscle(neck + C * Vec3(s * 0.026, 0.03, -0.020), 0.030, ches(s * 0.120, 0.030, -0.018), 0.030, .traps)
            muscle(ches(s * 0.020, 0.0, -0.066), 0.024, ches(s * 0.016, -0.12, -0.074), 0.018, .traps, bias: 0.02)
            muscle(ches(s * 0.030, -0.19, -0.066), 0.030, pel(s * 0.032, 0.045, -0.066), 0.036, .lowerBack, bias: 0.016)
            // Hüfte
            muscle(pel(s * 0.066, 0.012, -0.048), 0.074, pel(s * 0.078, -0.055, -0.046), 0.070, .glutes)
            muscle(pel(s * 0.116, 0.052, -0.008), 0.044, pel(s * 0.128, -0.018, 0.0), 0.044, .abductors, bias: 0.006)
            muscle(pel(s * 0.076, 0.045, 0.062), 0.032, pel(s * 0.084, -0.020, 0.062), 0.034, .hipFlexors, bias: 0.008)
        }
        arm(j.armL, C, side: 1); arm(j.armR, C, side: -1)
        leg(j.legL, P, side: 1); leg(j.legR, P, side: -1)
    }

    private mutating func arm(_ a: Joints.ArmChain, _ C: Rotation, side s: Double) {
        let axis = (a.mid - a.root).unit, fore = (a.end - a.mid).unit
        func across(_ v: Vec3) -> Vec3 { v - axis * v.dot(axis) }
        let front = (across(fore) + across(C.z) * 0.12 + across(.up) * 0.02).unit
        let outer = (across(C.x * s) + across(.up) * 0.05).unit
        // Schulter
        muscle(a.root + C.z * 0.026 + axis * 0.010, 0.042, a.root + C.z * 0.014 + axis * 0.095, 0.026, .deltFront, bias: 0.014)
        muscle(a.root + outer * 0.022 + axis * 0.012, 0.046, a.root + outer * 0.018 + axis * 0.115, 0.024, .deltSide, bias: 0.012)
        muscle(a.root - C.z * 0.028 + axis * 0.012, 0.041, a.root - C.z * 0.016 + axis * 0.095, 0.026, .deltRear, bias: 0.014)
        // Oberarm
        cone(a.root + axis * 0.02, 0.040, a.mid, 0.033, .body, outlined: false)
        muscle(a.root + axis * 0.090 + front * 0.014, 0.029, a.root + axis * 0.215 + front * 0.015, 0.030, .biceps)
        muscle(a.root + axis * 0.075 - front * 0.016, 0.031, a.root + axis * 0.205 - front * 0.015, 0.030, .triceps)
        // Unterarm und Hand
        let bend = (fore - axis * fore.dot(axis)).unit
        cone(a.mid, 0.032, a.end, 0.021, .body, outlined: false)
        muscle(a.mid + fore * 0.030 + bend * 0.004, 0.036, a.mid + fore * 0.150, 0.026, .forearms, bias: 0.006)
        muscle(a.mid + fore * 0.190, 0.024, a.end - fore * 0.004, 0.021, .wrists, bias: 0.006)
        cone(a.end + fore * 0.012, 0.024, a.tip, 0.026, .body)
    }

    private mutating func leg(_ l: Joints.ArmChain, _ P: Rotation, side s: Double) {
        let axis = (l.mid - l.root).unit, shin = (l.end - l.mid).unit
        func across(_ v: Vec3, _ a: Vec3) -> Vec3 { v - a * v.dot(a) }
        let front = (-across(shin, axis) + across(P.z, axis) * 0.15).unit
        let inner = (across(P.x * -s, axis)).unit
        cone(l.root, 0.082, l.mid, 0.050, .body, outlined: false)
        muscle(l.root + axis * 0.070 + front * 0.026 - inner * 0.012, 0.062, l.root + axis * 0.330 + front * 0.014 - inner * 0.004, 0.049, .quads)
        muscle(l.root + axis * 0.250 + front * 0.018 + inner * 0.022, 0.034, l.root + axis * 0.370 + front * 0.014 + inner * 0.018, 0.034, .quads, bias: 0.014)
        muscle(l.root + axis * 0.110 - front * 0.030, 0.056, l.root + axis * 0.340 - front * 0.018, 0.042, .hamstrings)
        muscle(l.root + axis * 0.050 + inner * 0.040, 0.046, l.root + axis * 0.240 + inner * 0.030, 0.034, .adductors, bias: 0.004)
        cone(l.mid - axis * 0.012 + front * 0.010, 0.046, l.mid + shin * 0.030 + front * 0.008, 0.042, .body)
        // Unterschenkel
        let shinFront = (across(axis, shin) + across(P.z, shin) * 0.15).unit
        cone(l.mid, 0.046, l.end, 0.030, .body, outlined: false)
        muscle(l.mid + shin * 0.070 - shinFront * 0.020, 0.049, l.mid + shin * 0.215 - shinFront * 0.010, 0.036, .calves)
        cone(l.mid + shin * 0.060 + shinFront * 0.014, 0.032, l.end - shin * 0.04 + shinFront * 0.004, 0.026, .body)
        // Fuß
        let heel = l.end + (l.end - l.mid).unit * 0.022 + (l.end - l.tip).unit * 0.030
        cone(heel, 0.034, l.tip, 0.024, .body)
    }

    // MARK: Geräte

    /// Punkte, die der Bildausschnitt mindestens zeigen soll.
    static func extent(_ prop: Prop, _ j: Joints) -> [Vec3] {
        switch prop {
        case let .barbell(anchor, plates, half, offset):
            let c = resolve(anchor, j) + offset, x = half - 0.02
            return [Vec3(x, plates, 0), Vec3(x, -plates, 0), Vec3(-x, plates, 0), Vec3(-x, -plates, 0), Vec3(x, 0, plates), Vec3(-x, 0, plates)].map { c + $0 }
        case .dumbbells: return [resolve(.handL, j) + .left * 0.1, resolve(.handR, j) - .left * 0.1, resolve(.handL, j) + .up * 0.08, resolve(.handL, j) - .up * 0.08]
        case let .kettlebell(anchor): return [resolve(anchor, j) + .down * 0.2]
        case let .box(c, size): return [c + size * 0.5, c - size * 0.5]
        case let .pad(c, size, _): return [c + Vec3(size.x / 2, 0, 0), c - Vec3(size.x / 2, 0, 0)]
        case let .bar(y, z, half): return [Vec3(half, y + 0.03, z), Vec3(-half, y + 0.03, z)]
        case let .rails(y, gap, from, to): return [Vec3(gap, y, from), Vec3(-gap, y, to)]
        case let .tower(p): return [Vec3(p.x + (p.x > 0 ? 0.07 : -0.07), min(p.y, 1.6), p.z + (p.z > 0 ? 0.07 : -0.07))]
        case let .disc(c): return [c + Vec3(0, 0, c.y < 0.45 ? 0.24 : 0.09)]
        case let .lever(from, _): return [from]
        default: return []
        }
    }

    static func resolve(_ anchor: Anchor, _ j: Joints) -> Vec3 {
        func palm(_ a: Joints.ArmChain) -> Vec3 { a.end + (a.tip - a.end) * 0.62 }
        switch anchor {
        case .handL: return palm(j.armL)
        case .handR: return palm(j.armR)
        case .hands: return (palm(j.armL) + palm(j.armR)) * 0.5
        case .ankleL: return j.legL.end
        case .ankleR: return j.legR.end
        case .footL: return (j.legL.end + j.legL.tip) * 0.5 + .down * 0.03
        case .footR: return (j.legR.end + j.legR.tip) * 0.5 + .down * 0.03
        case .feet: return (j.legL.end + j.legL.tip + j.legR.end + j.legR.tip) * 0.25 + .down * 0.03
        case .knees: return (j.legL.mid + j.legR.mid) * 0.5
        case .thighs: return (j.legL.root + j.legR.root + j.legL.mid + j.legR.mid) * 0.25 + j.pelvisR.z * 0.07
        case .neck: return j.chest + j.chestR * Vec3(0, 0.045, -0.085)
        case .hips: return j.hip + j.pelvisR * Vec3(0, -0.02, 0.135)
        case .chest: return j.chest + j.chestR * Vec3(0, -0.08, 0.13)
        case let .point(p): return p
        }
    }

    private mutating func dumbbell(_ center: Vec3, _ axis: Vec3, size: Double = 1) {
        let n = axis.unit
        rod(center - n * 0.075 * size, center + n * 0.075 * size, 0.012, .gearLight)
        disc(center + n * 0.092 * size, axis: n, radius: 0.052 * size, width: 0.062 * size)
        disc(center - n * 0.092 * size, axis: n, radius: 0.052 * size, width: 0.062 * size)
    }

    private func grip(_ axis: GripAxis, _ arm: Joints.ArmChain) -> Vec3 {
        let fore = (arm.end - arm.mid).unit
        switch axis {
        case .across: return (.left - fore * Vec3.left.dot(fore)).unit
        case .along: return (.forward - fore * Vec3.forward.dot(fore)).unit
        case .hammer: return fore.cross(.left).unit
        case .vertical: return .up
        }
    }

    mutating func prop(_ prop: Prop, _ j: Joints) {
        func at(_ a: Anchor) -> Vec3 { Self.resolve(a, j) }
        switch prop {
        case let .barbell(anchor, plates, half, offset):
            let c = at(anchor) + offset
            rod(c - .left * half, c + .left * half, 0.013, .gearLight)
            for s in [1.0, -1.0] where plates > 0 {
                disc(c + .left * (s * (half - 0.13)), axis: .left, radius: plates, width: 0.05)
                disc(c + .left * (s * (half - 0.07)), axis: .left, radius: plates * 0.72, width: 0.035)
            }
        case let .shortBar(anchor, half):
            let c = at(anchor)
            rod(c - .left * half, c + .left * half, 0.013, .gearLight)
        case let .dumbbells(axis):
            dumbbell(at(.handL), grip(axis, j.armL)); dumbbell(at(.handR), grip(axis, j.armR))
        case let .dumbbell(anchor, axis):
            let arm = if case .handL = anchor { j.armL } else { j.armR }
            dumbbell(at(anchor), grip(axis, arm), size: 1.12)
        case let .kettlebell(anchor):
            let c = at(anchor)
            let hang = (c - (j.armL.mid + j.armR.mid) * 0.5).unit
            let direction = if case .hands = anchor { hang } else { Vec3.down }
            cone(c + .left * 0.035, 0.012, c - .left * 0.035, 0.012, .gearLight)
            cone(c + direction * 0.115, 0.078, c + direction * 0.125, 0.078, .gear)
        case .kettlebells:
            for hand in [Anchor.handL, .handR] { let c = at(hand); cone(c + .down * 0.115, 0.075, c + .down * 0.125, 0.075, .gear) }
        case let .box(center, size): box(center, size)
        case let .pad(center, size, pitch): box(center, size, pitch: pitch, tones: (.gearLight, .gear, .gear))
        case let .frame(a, b): rod(a, b, 0.022, .gearDark, split: false)
        case let .bar(y, z, half):
            rod(Vec3(-half, y, z), Vec3(half, y, z), 0.016, .gearLight)
            for s in [1.0, -1.0] { rod(Vec3(s * half, 0, z), Vec3(s * half, y, z), 0.022, .gearDark, split: false) }
        case let .rails(y, gap, from, to):
            for s in [1.0, -1.0] {
                rod(Vec3(s * gap, y, from), Vec3(s * gap, y, to), 0.018, .gearLight)
                rod(Vec3(s * gap, 0, from), Vec3(s * gap, y, from), 0.02, .gearDark, split: false)
                rod(Vec3(s * gap, 0, to), Vec3(s * gap, y, to), 0.02, .gearDark, split: false)
            }
        case let .cable(from, to): line(from, at(to), width: 0.011, .cable)
        case let .tower(p):
            box(Vec3(p.x, p.y / 2 + 0.06, p.z), Vec3(0.13, p.y + 0.12, 0.13), tones: (.gearLight, .gearDark, .gearDark))
        case let .band(a, b): line(at(a), at(b), width: 0.018, .cable)
        case let .towel(a, b): line(at(a), at(b), width: 0.046, .gear)
        case let .wall(z): box(Vec3(0, 1.0, z), Vec3(1.5, 2.0, 0.03), tones: (.gearLight, .floor, .floor))
        case let .sideWall(x): box(Vec3(x, 1.0, 0), Vec3(0.03, 2.0, 1.3), tones: (.gearLight, .floor, .floor))
        case let .roller(anchor):
            let c = at(anchor)
            rod(c - .left * 0.15, c + .left * 0.15, 0.013, .gearLight)
            disc(c, axis: .left, radius: 0.09, width: 0.045)
        case let .lever(from, to): rod(from, at(to), 0.02, .gearDark)
        case let .disc(c): disc(c, axis: .left, radius: c.y < 0.45 ? 0.24 : 0.09, width: 0.04)
        case .pedals:
            let c = (j.legL.tip + j.legR.tip) * 0.5
            disc(c, axis: .left, radius: 0.13, width: 0.03)
        }
    }
}
