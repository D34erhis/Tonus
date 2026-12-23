import Foundation

public struct Vec3: Hashable, Sendable {
    public var x: Double, y: Double, z: Double
    public init(_ x: Double, _ y: Double, _ z: Double) { self.x = x; self.y = y; self.z = z }

    static let zero = Vec3(0, 0, 0), up = Vec3(0, 1, 0), down = Vec3(0, -1, 0), forward = Vec3(0, 0, 1), back = Vec3(0, 0, -1), left = Vec3(1, 0, 0), right = Vec3(-1, 0, 0)

    static func + (a: Vec3, b: Vec3) -> Vec3 { Vec3(a.x + b.x, a.y + b.y, a.z + b.z) }
    static func - (a: Vec3, b: Vec3) -> Vec3 { Vec3(a.x - b.x, a.y - b.y, a.z - b.z) }
    static func * (a: Vec3, k: Double) -> Vec3 { Vec3(a.x * k, a.y * k, a.z * k) }
    static prefix func - (a: Vec3) -> Vec3 { Vec3(-a.x, -a.y, -a.z) }
    func dot(_ b: Vec3) -> Double { x * b.x + y * b.y + z * b.z }
    func cross(_ b: Vec3) -> Vec3 { Vec3(y * b.z - z * b.y, z * b.x - x * b.z, x * b.y - y * b.x) }
    var length: Double { dot(self).squareRoot() }
    var unit: Vec3 { let l = length; return l > 1e-9 ? self * (1 / l) : .zero }
    func mix(_ b: Vec3, _ t: Double) -> Vec3 { self + (b - self) * t }
    var mirrored: Vec3 { Vec3(-x, y, z) }

    /// Gleichmäßige Drehung zwischen zwei Richtungen.
    func slerp(_ b: Vec3, _ t: Double) -> Vec3 {
        let a = unit, c = b.unit
        let cosine = max(-1, min(1, a.dot(c)))
        if cosine > 0.9995 { return a.mix(c, t).unit }
        if cosine < -0.999 {
            // Genau entgegengesetzt: über eine senkrechte Achse drehen.
            let side = abs(a.y) < 0.9 ? a.cross(.up).unit : a.cross(.left).unit
            return (a * cos(.pi * t) + side.cross(a) * sin(.pi * t)).unit
        }
        let angle = acos(cosine)
        return (a * (sin((1 - t) * angle) / sin(angle)) + c * (sin(t * angle) / sin(angle))).unit
    }
}

/// Drehmatrix, spaltenweise.
struct Rotation: Sendable {
    var x: Vec3, y: Vec3, z: Vec3

    /// Winkel in Grad. `pitch` neigt nach vorn, `yaw` dreht nach links, `roll` neigt nach rechts (−x).
    init(pitch: Double = 0, yaw: Double = 0, roll: Double = 0) {
        let p = pitch * .pi / 180, w = yaw * .pi / 180, r = roll * .pi / 180
        func turn(_ v: Vec3) -> Vec3 {
            var v = Vec3(v.x * cos(r) - v.y * sin(r), v.x * sin(r) + v.y * cos(r), v.z)
            v = Vec3(v.x, v.y * cos(p) - v.z * sin(p), v.y * sin(p) + v.z * cos(p))
            return Vec3(v.x * cos(w) + v.z * sin(w), v.y, -v.x * sin(w) + v.z * cos(w))
        }
        x = turn(.left); y = turn(.up); z = turn(.forward)
    }

    init(x: Vec3, y: Vec3, z: Vec3) { self.x = x; self.y = y; self.z = z }

    static func * (r: Rotation, v: Vec3) -> Vec3 { r.x * v.x + r.y * v.y + r.z * v.z }
    static func * (a: Rotation, b: Rotation) -> Rotation { Rotation(x: a * b.x, y: a * b.y, z: a * b.z) }
}

struct Angles: Sendable {
    var pitch = 0.0, yaw = 0.0, roll = 0.0
    init(_ pitch: Double = 0, yaw: Double = 0, roll: Double = 0) { self.pitch = pitch; self.yaw = yaw; self.roll = roll }
    var rotation: Rotation { Rotation(pitch: pitch, yaw: yaw, roll: roll) }
    func mix(_ b: Angles, _ t: Double) -> Angles { Angles(pitch + (b.pitch - pitch) * t, yaw: yaw + (b.yaw - yaw) * t, roll: roll + (b.roll - roll) * t) }
    var mirrored: Angles { Angles(pitch, yaw: -yaw, roll: -roll) }
}

/// Stellung eines Arms oder Beins.
enum Limb: Sendable {
    /// Handgelenk oder Knöchel an einem festen Punkt im Raum; Ellbogen oder Knie zeigen in Richtung `pole`.
    case at(Vec3, pole: Vec3)
    /// Wie `at`, aber relativ zu Schultermitte und Brustkorb: Die Hand bewegt sich mit dem Oberkörper.
    case chest(Vec3, pole: Vec3)
    /// Richtungen von Ober- und Unterarm (oder Ober- und Unterschenkel) im Raum.
    case dir(Vec3, Vec3)

    var mirrored: Limb {
        switch self {
        case let .at(p, pole): .at(p.mirrored, pole: pole.mirrored)
        case let .chest(p, pole): .chest(p.mirrored, pole: pole.mirrored)
        case let .dir(a, b): .dir(a.mirrored, b.mirrored)
        }
    }

    func mix(_ other: Limb, _ t: Double) -> Limb {
        switch (self, other) {
        case let (.at(a, p), .at(b, q)): .at(a.mix(b, t), pole: p.mix(q, t))
        case let (.chest(a, p), .chest(b, q)): .chest(a.mix(b, t), pole: p.mix(q, t))
        case let (.dir(a, p), .dir(b, q)): .dir(a.slerp(b, t), p.slerp(q, t))
        default: t < 0.5 ? self : other
        }
    }
}

/// Körperhaltung. Die Figur blickt in Richtung +z, +x ist ihre linke Seite, Maße in Metern.
struct Pose: Sendable {
    var hip = Vec3(0, 0.93, 0)
    var pelvis = Angles()
    /// Beugung des Brustkorbs gegenüber dem Becken.
    var spine = Angles()
    /// Kopfneigung gegenüber dem Brustkorb, positiv = nach unten blicken.
    var head = 0.0
    /// Schultern hochgezogen (+) oder heruntergezogen (−), in Metern.
    var shrug = 0.0
    var armL = Limb.dir(Vec3(0.12, -1, 0.02), Vec3(0.06, -1, 0.12)), armR = Limb.dir(Vec3(-0.12, -1, 0.02), Vec3(-0.06, -1, 0.12))
    var legL = Limb.at(Vec3(0.11, 0.075, 0), pole: .forward), legR = Limb.at(Vec3(-0.11, 0.075, 0), pole: .forward)
    /// Fußneigung in Grad gegenüber dem Boden: positiv = Ferse hoch. nil = Fuß steht im rechten Winkel zum Unterschenkel.
    var footL: Double? = 0, footR: Double? = 0
    /// Fuß nach außen gedreht.
    var toeOut = 8.0

    func with(_ change: (inout Pose) -> Void) -> Pose { var copy = self; change(&copy); return copy }

    /// Setzt beide Arme spiegelbildlich (Angabe für die linke Seite, x > 0).
    mutating func arms(_ limb: Limb) { armL = limb; armR = limb.mirrored }
    mutating func legs(_ limb: Limb) { legL = limb; legR = limb.mirrored }
    mutating func feet(_ angle: Double?) { footL = angle; footR = angle }

    func mix(_ b: Pose, _ t: Double) -> Pose {
        func angle(_ a: Double?, _ b: Double?) -> Double? { if let a, let b { return a + (b - a) * t }; return t < 0.5 ? a : b }
        var r = Pose()
        r.hip = hip.mix(b.hip, t); r.pelvis = pelvis.mix(b.pelvis, t); r.spine = spine.mix(b.spine, t)
        r.head = head + (b.head - head) * t; r.shrug = shrug + (b.shrug - shrug) * t; r.toeOut = toeOut + (b.toeOut - toeOut) * t
        r.armL = armL.mix(b.armL, t); r.armR = armR.mix(b.armR, t); r.legL = legL.mix(b.legL, t); r.legR = legR.mix(b.legR, t)
        r.footL = angle(footL, b.footL); r.footR = angle(footR, b.footR)
        return r
    }
}

enum Body {
    static let hipWidth = 0.092, thigh = 0.43, shank = 0.42, foot = 0.17
    static let spine = 0.47, shoulderWidth = 0.178, upperArm = 0.285, forearm = 0.255, hand = 0.075
}

/// Gelenkpunkte im Raum.
struct Joints: Sendable {
    struct ArmChain: Sendable { var root, mid, end, tip: Vec3 }

    var hip: Vec3, chest: Vec3
    var pelvisR: Rotation, chestR: Rotation, headR: Rotation
    var armL: ArmChain, armR: ArmChain, legL: ArmChain, legR: ArmChain

    init(_ pose: Pose) {
        let hip = pose.hip
        let pelvisR = pose.pelvis.rotation
        let chestR = pelvisR * pose.spine.rotation
        // Wirbelsäule als weicher Bogen: halbe Strecke in Beckenrichtung, halbe in Brustrichtung.
        let chest = hip + pelvisR.y * (Body.spine * 0.5) + chestR.y * (Body.spine * 0.5)

        func arm(_ limb: Limb, side: Double) -> ArmChain {
            let root = chest + chestR * Vec3(side * Body.shoulderWidth, pose.shrug, 0)
            var chain = Self.solve(limb, root: root, upper: Body.upperArm, lower: Body.forearm, chest: chest, chestR: chestR)
            chain.tip = chain.end + (chain.end - chain.mid).unit * Body.hand
            return chain
        }
        // Blickrichtung des Beckens auf dem Boden, auch im Liegen eindeutig.
        var ahead = pelvisR.x.cross(.up)
        ahead = ahead.length > 0.3 ? ahead.unit : .forward
        func leg(_ limb: Limb, side: Double, foot: Double?) -> ArmChain {
            let root = hip + pelvisR * Vec3(side * Body.hipWidth, -0.01, 0)
            var chain = Self.solve(limb, root: root, upper: Body.thigh, lower: Body.shank, chest: chest, chestR: chestR)
            let shin = (chain.end - chain.mid).unit
            if let foot {
                let a = foot * .pi / 180, out = pose.toeOut * .pi / 180
                let flat = (ahead * cos(out) + Vec3(ahead.z, 0, -ahead.x) * (sin(out) * side)).unit
                chain.tip = chain.end + (flat * cos(a) + .down * sin(a)) * Body.foot + .down * (0.045 * cos(a))
            } else {
                let knee = chain.mid - (chain.root + chain.end) * 0.5
                let front = knee.length > 0.02 ? (knee - shin * knee.dot(shin)).unit : (pelvisR.z - shin * pelvisR.z.dot(shin)).unit
                chain.tip = chain.end + front * (Body.foot * 0.9) + shin * 0.05
            }
            return chain
        }
        self.hip = hip; self.chest = chest; self.pelvisR = pelvisR; self.chestR = chestR
        headR = chestR * Rotation(pitch: pose.head)
        armL = arm(pose.armL, side: 1); armR = arm(pose.armR, side: -1)
        legL = leg(pose.legL, side: 1, foot: pose.footL); legR = leg(pose.legR, side: -1, foot: pose.footR)
    }

    private static func solve(_ limb: Limb, root: Vec3, upper: Double, lower: Double, chest: Vec3, chestR: Rotation) -> ArmChain {
        switch limb {
        case let .dir(a, b):
            let mid = root + a.unit * upper
            let end = mid + b.unit * lower
            return ArmChain(root: root, mid: mid, end: end, tip: end)
        case let .at(target, pole): return reach(root, target, pole, upper, lower)
        case let .chest(target, pole): return reach(root, chest + chestR * target, chestR * pole, upper, lower)
        }
    }

    /// Zwei-Knochen-Lösung: Längen bleiben gleich, das Zwischengelenk zeigt in Richtung `pole`.
    private static func reach(_ root: Vec3, _ target: Vec3, _ pole: Vec3, _ upper: Double, _ lower: Double) -> ArmChain {
        let delta = target - root
        let distance = min(max(delta.length, abs(upper - lower) + 0.01), upper + lower - 0.0015)
        let direction = delta.unit
        let cosine = (upper * upper + distance * distance - lower * lower) / (2 * upper * distance)
        let sine = max(0, 1 - cosine * cosine).squareRoot()
        var side = pole - direction * pole.dot(direction)
        side = side.length > 1e-4 ? side.unit : direction.cross(.left).unit
        let mid = root + direction * (upper * cosine) + side * (upper * sine)
        let end = root + direction * distance
        return ArmChain(root: root, mid: mid, end: end, tip: end)
    }
}
