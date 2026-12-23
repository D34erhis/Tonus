import Foundation

extension MotionLibrary {
    private static let headHands = rel(0.13, 0.13, -0.02, 1, 0.1, -0.1)

    /// Unterarmstütz auf dem Boden.
    private static func forearmPlank(knees: Bool = false) -> Pose {
        plank(shoulder: 0.335, pivot: knees ? Vec3(0, 0.055, -0.86) : Vec3(0, 0.10, -1.28), onKnees: knees) { $0.arms(dir((0.0, -1, 0.0), (-0.12, -0.02, 1))) }
    }

    private static func sidePlank(knees: Bool) -> Pose {
        sideLying(0.30) { p in
            // Körperlinie steigt von den Füßen (oder Knien) zur Schulter.
            let slope = knees ? 29.0 : 18.5
            p.pelvis.roll = 90 - slope; p.hip = Vec3(0, knees ? 0.285 : 0.36, 0)
            p.armR = dir((0, -1, 0), (0.1, 0, 1)); p.armL = dir((0.15, 1, 0), (0.05, 1, 0))
            let a = slope * .pi / 180
            p.legL = knees ? dir((cos(a), -sin(a) + 0.12, 0.15), (0.35, -0.12, -1)) : dir((cos(a), -sin(a), 0), (cos(a), -sin(a), 0))
            p.legR = knees ? dir((cos(a), -sin(a) + 0.12, 0.15), (0.35, 0, -1)) : dir((cos(a), -sin(a) + 0.08, 0), (cos(a), -sin(a) + 0.10, 0))
        }
    }

    /// Rückenlage auf dem Boden mit aufgestellten Füßen.
    private static func floorSupine(_ change: (inout Pose) -> Void = { _ in }) -> Pose { supine(floorLie) { $0.legs(at(0.13, 0.075, 0.58, 0.1, 1, 0.2)); change(&$0) } }

    /// Rumpf rollt sich auf: `curl` in Grad.
    private static func crunched(_ curl: Double, _ change: (inout Pose) -> Void = { _ in }) -> Pose { floorSupine { $0.spine.pitch = curl; $0.head = curl * 0.35; $0.arms(headHands); change(&$0) } }

    private static func walkPose(_ phase: Double, stride: Double, lift: Double, bounce: Double, arms swing: Double, bend: Double, lean: Double) -> Pose {
        func foot(_ t: Double) -> (Vec3, Double) {
            let u = (t - t.rounded(.down))
            if u < 0.5 { return (Vec3(0, 0.075, stride * (1 - 4 * u) / 1), 0) }
            let v = (u - 0.5) * 2
            return (Vec3(0, 0.075 + lift * sin(v * .pi), -stride + 2 * stride * v), 35 * sin(v * .pi) * (v < 0.6 ? 1 : 0.2))
        }
        var p = Pose()
        let (l, al) = foot(phase), (r, ar) = foot(phase + 0.5)
        p.hip = Vec3(0, 0.90 + bounce * cos(phase * 4 * .pi), 0); p.pelvis.pitch = lean; p.toeOut = 4
        p.legL = at(0.08, l.y, l.z, 0.05, 0, 1); p.legR = at(-0.08, r.y, r.z, -0.05, 0, 1); p.footL = al; p.footR = ar
        let s = sin((phase - 0.0) * 2 * .pi + .pi / 2) * swing
        func arm(_ k: Double, _ side: Double) -> Limb { .dir(Vec3(0.12 * side, -1, k), Vec3(0.02 * side, -1 + bend, k + bend * 1.6)) }
        p.armL = arm(-s, 1); p.armR = arm(s, -1)
        return p
    }

    private static func gait(stride: Double, lift: Double, bounce: Double, swing: Double, bend: Double, lean: Double, time: Double, yaw: Double = -70, props: [Prop] = [], _ change: @escaping (inout Pose) -> Void = { _ in }) -> M {
        cycle((0 ..< 8).map { i in walkPose(Double(i) / 8, stride: stride, lift: lift, bounce: bounce, arms: swing, bend: bend, lean: lean).with(change) }, props, yaw: yaw, step: time / 8)
    }

    static func core(_ id: String) -> M? {
        switch id {
        // MARK: Stabil halten
        case "plank": return hold(forearmPlank(), yaw: -66)
        case "plank_knee": return hold(forearmPlank(knees: true), yaw: -66)
        case "plank_side": return hold(sidePlank(knees: false), yaw: -12)
        case "plank_side_knee": return hold(sidePlank(knees: true), yaw: -12)
        case "plank_shoulder_tap":
            let base = plank(shoulder: 0.575) { $0.arms(at(0.19, 0.065, 0, 0.5, 0, -1)); $0.legL = at(0.18, 0.1, -1.24, 0, -1, 0.2); $0.legR = at(-0.18, 0.1, -1.24, 0, -1, 0.2) }
            return cycle([base, base.with { $0.armR = at(0.10, 0.50, 0.12, -0.6, -0.8, 0.3) }, base, base.with { $0.armL = at(-0.10, 0.50, 0.12, 0.6, -0.8, 0.3) }], yaw: -34, step: 0.6, hold: 0.3)
        case "bear_hold": return hold(quadruped { $0.hip = Vec3(0, 0.55, -0.24); $0.pelvis.pitch = 90; $0.legs(dir((0, -1, 0.10), (0, -0.02, -1))); $0.feet(42) }, yaw: -62)
        case "bird_dog":
            return loop(quadruped(), quadruped { $0.armL = dir((0.1, 0.08, 1), (0, 0.05, 1)); $0.legR = dir((-0.02, 0.02, -1), (0, 0.02, -1)) }, yaw: -62, there: 1.3, back: 1.3, holdB: 0.8)
        case "dead_bug":
            let base = floorSupine { $0.arms(dir((0.02, 1, 0), (0, 1, 0))); $0.legs(dir((0.05, 1, 0.12), (0, 0.02, 1))); $0.feet(nil) }
            return cycle([base, base.with { $0.armR = dir((-0.08, 0.12, -1), (0, 0.08, -1)); $0.legL = dir((0.05, 0.12, 1), (0, 0.06, 1)) }, base, base.with { $0.armL = dir((0.08, 0.12, -1), (0, 0.08, -1)); $0.legR = dir((-0.05, 0.12, 1), (0, 0.06, 1)) }], yaw: -62, step: 1.0, hold: 0.3)
        case "breathing_90_90":
            let a = floorSupine { $0.legs(at(0.11, 0.50, 0.62, 0, 1, 0.2)); $0.feet(nil); $0.armL = dir((0.6, -0.1, 1), (-0.75, 0.45, 0.4)); $0.armR = dir((-0.7, -0.1, 0.4), (0.8, 0.4, 0.3)) }
            return loop(a, a.with { $0.spine.pitch = -4 }, [.box(Vec3(0, 0.20, 0.72), Vec3(0.7, 0.40, 0.5))], yaw: -68, there: 2.6, back: 3.4)
        case "hollow_hold": return hold(supine(floorLie) { $0.spine.pitch = 20; $0.head = 12; $0.legs(dir((0.03, 0.30, 1), (0, 0.28, 1))); $0.feet(nil); $0.arms(dir((0.12, 0.55, -1), (0.0, 0.5, -1))) }, yaw: -72)
        case "ab_wheel":
            func p(_ z: Double, _ y: Double, _ hand: Double) -> Pose {
                var p = Pose(); let knee = Vec3(0, 0.055, -0.45), d = Vec3(0, y, z) - knee
                let tilt = atan2(d.z, d.y); p.hip = knee + Vec3(0, cos(tilt), sin(tilt)) * (Body.thigh + 0.01)
                p.legs(.dir(Vec3(0.03, -cos(tilt), -sin(tilt)), Vec3(0, -0.02, -1))); p.feet(nil)
                p.pelvis.pitch = min(100, tilt * 180 / .pi + (hand < 0.4 ? 60 : 16)); p.arms(at(0.10, 0.12, hand, 0.4, 0.5, -0.6)); p.head = -10; return p
            }
            return loop(p(-0.30, 0.45, 0.12), p(-0.02, 0.24, 0.92), [.roller(.hands)], yaw: -70, there: 2.0, back: 1.5)

        // MARK: Beugen
        case "crunch": return loop(crunched(0), crunched(34), yaw: -66)
        case "bicycle_crunch":
            func p(_ s: Double) -> Pose { crunched(30) { $0.spine.yaw = s * 26; $0.legL = s > 0 ? dir((0.05, 0.35, 1), (0, 0.15, 1)) : dir((0.05, 0.95, -0.05), (0, -0.1, 1)); $0.legR = s > 0 ? dir((-0.05, 0.95, -0.05), (0, -0.1, 1)) : dir((-0.05, 0.35, 1), (0, 0.15, 1)); $0.feet(nil) } }
            return cycle([p(1), p(-1)], yaw: -56, step: 0.85, hold: 0.15)
        case "heel_tap":
            func p(_ s: Double) -> Pose { floorSupine { $0.spine = Angles(16, roll: s * 15); $0.head = 6; $0.arms(dir((0.32, 0.0, 1), (0.05, 0.0, 1))) } }
            return cycle([p(1), p(-1)], yaw: -34, step: 0.7, hold: 0.2)
        case "reverse_crunch":
            let base = floorSupine { $0.arms(dir((0.3, -0.05, 1), (0.05, -0.02, 1))); $0.legs(dir((0.05, 0.9, 0.35), (0, -0.25, 1))); $0.feet(nil) }
            return loop(base, base.with { $0.hip = Vec3(0, 0.21, 0.06); $0.pelvis.pitch = -52; $0.spine.pitch = -46; $0.legs(dir((0.05, 0.75, -0.75), (0, 0.55, 0.8))) }, yaw: -68)
        case "leg_raise_lying":
            let base = floorSupine { $0.arms(dir((0.3, -0.05, 1), (0.05, -0.02, 1))); $0.feet(nil) }
            return loop(base.with { $0.legs(dir((0.03, 0.12, 1), (0, 0.10, 1))) }, base.with { $0.legs(dir((0.03, 1, 0.12), (0, 1, 0.08))) }, yaw: -70, there: 1.3, back: 1.7)
        case "v_up":
            return loop(supine(floorLie) { $0.legs(dir((0.03, 0.06, 1), (0, 0.05, 1))); $0.feet(nil); $0.arms(dir((0.1, 0.15, -1), (0, 0.1, -1))) }, supine(floorLie) { $0.pelvis.pitch = -46; $0.spine.pitch = 22; $0.legs(dir((0.03, 0.85, 0.75), (0, 0.85, 0.75))); $0.feet(nil); $0.arms(dir((0.05, 0.3, 1), (0, 0.42, 1))); $0.head = 6 }, yaw: -72)
        case "knee_raise_hanging": return loop(hang(1.72, width: 0.24), hang(1.72, width: 0.24) { $0.pelvis.pitch = -12; $0.hip.z = 0.05; $0.spine.pitch = 18; $0.legs(dir((0.05, 0.45, 1), (0, -1, 0.1))) }, [.bar(2.28, 0, half: 0.72)], yaw: -60)
        case "leg_raise_hanging": return loop(hang(1.72, width: 0.24) { $0.legs(dir((0.03, -1, 0.03), (0, -1, 0))) }, hang(1.72, width: 0.24) { $0.pelvis.pitch = -14; $0.hip.z = 0.05; $0.spine.pitch = 18; $0.legs(dir((0.03, 0.12, 1), (0, 0.10, 1))) }, [.bar(2.28, 0, half: 0.72)], yaw: -64, there: 1.2, back: 1.7)
        case "cable_crunch":
            func p(_ c: Double) -> Pose { var p = Pose(); p.hip = Vec3(0, 0.47, -0.05 - c * 0.002); p.pelvis.pitch = 14 + c * 0.35; p.spine.pitch = c; p.head = 12; p.legs(dir((0.05, -1, 0.02), (0.02, -0.06, -1))); p.feet(nil); p.arms(rel(0.09, 0.13, 0.10, 0.6, -0.8, 0.6)); return p }
            return loop(p(4), p(58), [.tower(Vec3(0, 2.1, 0.75)), .cable(from: Vec3(0, 2.0, 0.6), to: .hands)], yaw: -70)
        case "ab_machine": return loop(seated(lean: -4) { $0.arms(rel(0.15, 0.03, 0.12, 0.6, -1, 0.2)) }, seated(lean: 8) { $0.spine.pitch = 34; $0.arms(rel(0.15, 0.03, 0.12, 0.6, -1, 0.2)) }, stool + [.lever(Vec3(0.25, 1.35, -0.3), .handL), .lever(Vec3(-0.25, 1.35, -0.3), .handR), .frame(Vec3(0.25, 0, -0.32), Vec3(0.25, 1.35, -0.3)), .frame(Vec3(-0.25, 0, -0.32), Vec3(-0.25, 1.35, -0.3))], yaw: -64)

        // MARK: Drehen und seitlich
        case "russian_twist":
            func p(_ s: Double) -> Pose { var p = Pose(); p.hip = Vec3(0, floorLie, 0); p.pelvis.pitch = -34; p.spine = Angles(8, yaw: s * 38); p.head = 14; p.legs(at(0.09, 0.16, 0.66, 0, 1, 0.2)); p.arms(rel(0.03, -0.28, 0.34, 1, -0.4, 0)); return p }
            return cycle([p(1), p(-1)], yaw: -42, step: 0.9, hold: 0.2)
        case "pallof_press":
            let base = stand(0.16) { $0.hip.y = 0.90 }
            return loop(base.with { $0.arms(rel(0.03, -0.13, 0.17, 1, -0.7, -0.2)) }, base.with { $0.arms(rel(0.03, -0.10, 0.52, 1, -0.7, -0.2)) }, [.tower(Vec3(-1.05, 2.0, 0.2)), .cable(from: Vec3(-0.97, 1.25, 0.22), to: .hands)], yaw: -26, holdB: 0.8)
        case "woodchop_cable":
            let a = stand(0.24) { $0.pelvis.yaw = -14; $0.spine.yaw = -26; $0.arms(at(0.04, 1.82, 0.32, 1, -0.4, 0)); $0.armL = at(-0.32, 1.80, 0.28, 0.4, -1, 0.3); $0.armR = at(-0.40, 1.80, 0.24, -0.6, -1, 0) }
            let b = stand(0.24) { $0.hip.y = 0.84; $0.pelvis = Angles(16, yaw: 16); $0.spine = Angles(6, yaw: 26); $0.armL = at(0.40, 0.78, 0.34, 0.8, 0.3, -0.5); $0.armR = at(0.32, 0.78, 0.38, -0.4, -0.2, 0.5) }
            return loop(a, b, [.tower(Vec3(-1.05, 2.1, 0.2)), .cable(from: Vec3(-0.97, 2.02, 0.2), to: .hands)], yaw: -22)
        case "side_bend_dumbbell": return loop(stand(0.13) { $0.spine.roll = -16; $0.armL = dir((0.02, -1, 0.02), (0.02, -1, 0.05)); $0.armR = rel(-0.12, 0.13, 0.0, -1, 0.1, 0) }, stand(0.13) { $0.spine.roll = 8; $0.armL = dir((0.12, -1, 0.02), (0.05, -1, 0.05)); $0.armR = rel(-0.12, 0.13, 0.0, -1, 0.1, 0) }, [.dumbbell(.handL, .along)], yaw: -12)
        case "superman": return loop(prone { $0.arms(dir((0.2, 0, 1), (0.05, 0, 1))) }, prone { $0.pelvis.pitch = 88; $0.spine.pitch = -20; $0.arms(dir((0.2, 0.12, 1), (0.05, 0.12, 1))); $0.legs(dir((0.06, 0.2, -1), (0.02, 0.22, -1))) }, yaw: -112, holdB: 0.8)
        case "back_extension":
            func p(_ lean: Double) -> Pose { var p = Pose(); p.hip = Vec3(0, 0.88, 0); p.pelvis.pitch = lean; p.legs(at(0.09, 0.26, -0.58, 0, -0.2, 1)); p.feet(-40); p.arms(rel(0.06, -0.12, 0.12, 1, -0.5, 0)); p.head = -6; return p }
            return loop(p(112), p(46), [.pad(Vec3(0, 0.72, 0.06), Vec3(0.42, 0.10, 0.30), -44), .frame(Vec3(0, 0.05, 0.1), Vec3(0, 0.68, 0.08)), .frame(Vec3(0, 0.05, 0.35), Vec3(0, 0.12, -0.75)), .box(Vec3(0, 0.17, -0.66), Vec3(0.4, 0.05, 0.3))], yaw: -112, there: 1.1, back: 1.5)

        // MARK: Tragen und Kondition
        case "farmers_walk": return gait(stride: 0.20, lift: 0.09, bounce: 0.012, swing: 0, bend: 0, lean: 2, time: 1.5, props: [.dumbbells(.along)])
        case "suitcase_carry": return gait(stride: 0.20, lift: 0.09, bounce: 0.012, swing: 0, bend: 0, lean: 2, time: 1.5, yaw: -40, props: [.dumbbell(.handR, .along)])
        case "walking": return gait(stride: 0.27, lift: 0.11, bounce: 0.014, swing: 0.55, bend: 0.25, lean: 3, time: 1.15)
        case "running": return gait(stride: 0.38, lift: 0.36, bounce: 0.03, swing: 0.85, bend: 1.05, lean: 9, time: 0.78)
        case "cross_trainer": return gait(stride: 0.24, lift: 0.14, bounce: 0.01, swing: 0.6, bend: 0.85, lean: 4, time: 1.5, props: [.disc(Vec3(0, 0.32, 0.72)), .frame(Vec3(0.24, 0.1, 0.62), Vec3(0.24, 1.45, 0.42)), .frame(Vec3(-0.24, 0.1, 0.62), Vec3(-0.24, 1.45, 0.42)), .box(Vec3(0, 0.03, 0.1), Vec3(0.5, 0.05, 1.5))]) { $0.hip.y += 0.06; $0.legL = shift($0.legL, 0.06); $0.legR = shift($0.legR, 0.06) }
        case "cycling":
            let poses: [Pose] = (0 ..< 8).map { i in
                let t = Double(i) / 8 * 2 * .pi
                var p = Pose(); p.hip = Vec3(0, 0.98, -0.26); p.pelvis.pitch = 40; p.head = -22
                p.legL = at(0.09, 0.34 + 0.16 * cos(t), 0.10 + 0.16 * sin(t), 0.1, 0.3, 1); p.legR = at(-0.09, 0.34 - 0.16 * cos(t), 0.10 - 0.16 * sin(t), -0.1, 0.3, 1); p.feet(12)
                p.arms(at(0.20, 1.06, 0.42, 0.6, -0.8, -0.2)); return p
            }
            return cycle(poses, [.disc(Vec3(0, 0.34, 0.62)), .frame(Vec3(0, 0.05, -0.2), Vec3(0, 0.80, -0.26)), .frame(Vec3(0, 0.34, 0.60), Vec3(0, 1.05, 0.44)), .frame(Vec3(0, 0.05, -0.35), Vec3(0, 0.05, 0.75)), .box(Vec3(0, 0.84, -0.27), Vec3(0.2, 0.06, 0.26)), .shortBar(.hands, half: 0.24), .pedals], yaw: -72, step: 0.11)
        case "rowing_ergometer":
            func p(_ z: Double, _ lean: Double, _ arms: Limb) -> Pose { var p = Pose(); p.hip = Vec3(0, 0.40, z); p.pelvis.pitch = lean; p.head = -lean * 0.4; p.legs(at(0.10, 0.24, 0.62, 0.1, 1, 0)); p.feet(-30); p.arms(arms); return p }
            let front = p(0.12, 28, dir((0.05, -0.25, 1), (-0.08, -0.05, 1))), drive = p(-0.20, 14, dir((0.05, -0.45, 1), (-0.08, -0.1, 1))), back = p(-0.24, -20, dir((0.25, -0.8, -0.55), (-0.15, 0.1, 1)))
            return M([.init(pose: front, travel: 0.6, hold: 0.1), .init(pose: drive, travel: 0.6, hold: 0), .init(pose: back, travel: 0.35, hold: 0.1), .init(pose: drive, travel: 0.45, hold: 0)], props: [.box(Vec3(0, 0.20, 0.0), Vec3(0.10, 0.06, 1.7)), .box(Vec3(0, 0.27, -0.1), Vec3(0.30, 0.06, 0.6)), .disc(Vec3(0, 0.36, 0.95)), .shortBar(.hands, half: 0.24), .cable(from: Vec3(0, 0.55, 0.92), to: .hands)], yaw: -74)
        case "mountain_climber":
            let base = plank(shoulder: 0.575) { $0.arms(at(0.18, 0.065, 0, 0.5, 0, -1)); $0.hip.y += 0.12; $0.pelvis.pitch += 9 }
            let inward = dir((0, -0.55, 0.85), (0, -0.2, -1)), passing = dir((0.02, -1, -0.12), (0, 0.1, -1)), long = dir((0.02, -0.42, -1), (0, -0.42, -1))
            func p(_ l: Limb, _ r: Limb) -> Pose { base.with { $0.legL = l; $0.legR = r.mirrored; $0.feet(nil) } }
            return cycle([p(long, inward), p(passing, passing), p(inward, long), p(passing, passing)], yaw: -66, step: 0.24, hold: 0.03)
        case "burpee":
            let up = stand(0.13) { $0.hip.y = 1.10; $0.legs(at(0.12, 0.25, 0, 0.2, 0, 1)); $0.feet(50); $0.arms(dir((0.15, 1, 0.1), (0, 1, 0))) }
            let low = squat(1.0, width: 0.17, lean: 62) { $0.hip = Vec3(0, 0.38, -0.34); $0.arms(at(0.18, 0.065, 0.36, 0.4, 0, -1)) }
            let flat = plank(shoulder: 0.575, pivot: Vec3(0, 0.10, -0.88)) { $0.arms(at(0.18, 0.065, 0.36, 0.5, 0, -1)) }
            return M([.init(pose: stand(0.15), travel: 0.35, hold: 0.1), .init(pose: low, travel: 0.55, hold: 0.05), .init(pose: flat, travel: 0.4, hold: 0.15), .init(pose: low, travel: 0.4, hold: 0.05), .init(pose: up, travel: 0.45, hold: 0.05)], yaw: -64)
        case "jumping_jack":
            return loop(stand(0.07) { $0.arms(dir((0.1, -1, 0.02), (0.05, -1, 0.05))) }, stand(0.34) { $0.hip.y = 0.88; $0.arms(dir((0.55, 1, 0), (0.12, 1, 0))) }, yaw: -8, there: 0.42, back: 0.42, holdA: 0.05, holdB: 0.05)
        case "high_knees":
            let base = stand(0.09) { $0.hip.y = 0.95 }
            return cycle([base.with { $0.legR = dir((-0.03, 0.05, 1), (0, -1, -0.05)); $0.armL = dir((0.1, -0.7, 0.7), (0, 0.7, 0.8)); $0.armR = dir((-0.1, -0.8, -0.6), (0, -0.2, 1)) }, base.with { $0.legL = dir((0.03, 0.05, 1), (0, -1, -0.05)); $0.armR = dir((-0.1, -0.7, 0.7), (0, 0.7, 0.8)); $0.armL = dir((0.1, -0.8, -0.6), (0, -0.2, 1)) }], yaw: -58, step: 0.3, hold: 0.03)
        case "skater_jump":
            func p(_ s: Double) -> Pose {
                let q = stand { $0.hip = Vec3(0.40, 0.72, -0.08); $0.pelvis = Angles(30, roll: -6); $0.legL = at(0.42, 0.075, 0.02, 0.2, 0, 1); $0.legR = at(0.12, 0.20, -0.42, -0.3, 0, 1); $0.footR = 40; $0.armL = dir((0.3, -0.8, -0.5), (0.1, -0.4, 0.8)); $0.armR = dir((0.2, -0.9, 0.6), (0.6, -0.4, 0.6)) }
                return s > 0 ? q : Pose().with { m in m = q; m.hip = q.hip.mirrored; m.pelvis = q.pelvis.mirrored; m.legL = q.legR.mirrored; m.legR = q.legL.mirrored; m.footL = q.footR; m.footR = q.footL; m.armL = q.armR.mirrored; m.armR = q.armL.mirrored }
            }
            let air = stand(0.2) { $0.hip.y = 1.0; $0.legs(at(0.16, 0.2, -0.05, 0.2, 0, 1)); $0.feet(40) }
            return M([.init(pose: p(1), travel: 0.3, hold: 0.3), .init(pose: air, travel: 0.28, hold: 0), .init(pose: p(-1), travel: 0.3, hold: 0.3), .init(pose: air, travel: 0.28, hold: 0)], yaw: -10)
        case "thruster_dumbbell":
            let rack = rel(0.22, 0.06, 0.10, 0.6, -1, 0.3)
            return M([.init(pose: squat(1) { $0.arms(rack) }, travel: 1.2, hold: 0.15), .init(pose: stand(0.17) { $0.arms(rack) }, travel: 0.7, hold: 0), .init(pose: stand(0.17) { $0.arms(rel(0.2, 0.53, 0.02, 0.6, -1, 0.3)) }, travel: 0.45, hold: 0.25), .init(pose: stand(0.17) { $0.arms(rack) }, travel: 0.6, hold: 0)], props: [.dumbbells(.across)], yaw: -48)

        // MARK: Beweglichkeit
        case "cat_cow": return loop(quadruped { $0.spine.pitch = -20; $0.pelvis.pitch = 98; $0.head = -20 }, quadruped { $0.spine.pitch = 34; $0.pelvis.pitch = 66; $0.hip.y = 0.50; $0.head = 30 }, yaw: -72, there: 1.9, back: 1.9)
        case "worlds_greatest_stretch":
            let base = lunge(0.9, front: 0.40, rear: -0.52, lean: 62) { $0.hip.y = 0.46; $0.armR = at(-0.12, 0.07, 0.42, -0.4, 0, -1); $0.head = -10 }
            return loop(base.with { $0.armL = at(0.12, 0.20, 0.36, 0.6, 0.2, -1) }, base.with { $0.spine.yaw = 38; $0.armL = dir((0.75, 0.75, -0.2), (0.45, 0.95, -0.2)); $0.head = -20 }, yaw: -36, there: 1.5, back: 1.5, holdB: 0.7)
        case "hip_flexor_stretch": return loop(lunge(0.95, front: 0.40, rear: -0.52, lean: 0) { $0.hip = Vec3(0, 0.50, -0.06); $0.legR = dir((-0.02, -0.9, -0.35), (0, -0.05, -1)); $0.footR = nil; $0.arms(rel(0.13, -0.42, 0.05, 1, -0.2, -0.5)) }, lunge(0.95, front: 0.40, rear: -0.52, lean: -5) { $0.hip = Vec3(0, 0.46, 0.06); $0.legR = dir((-0.02, -0.82, -0.52), (0, -0.05, -1)); $0.footR = nil; $0.arms(rel(0.13, -0.42, 0.05, 1, -0.2, -0.5)) }, yaw: -66, there: 1.8, back: 1.8, holdB: 1.6)
        case "hamstring_stretch":
            func p(_ lean: Double) -> Pose { var p = Pose(); p.hip = Vec3(0, 0.84, -0.16); p.pelvis.pitch = lean; p.head = -lean * 0.3; p.legL = at(0.09, 0.075, 0.44, 0, 0, 1); p.footL = -28; p.legR = at(-0.12, 0.075, -0.12, -0.2, 0, 1); p.arms(at(0.10, 0.60, 0.16, 0.8, 0, -1)); return p }
            return loop(p(28), p(56), yaw: -70, there: 1.8, back: 1.8, holdB: 1.8)
        case "quad_stretch": return hold(stand(0.08) { $0.legR = dir((-0.02, -1, -0.02), (0, 0.98, -0.32)); $0.footR = nil; $0.armR = at(-0.14, 0.86, -0.24, -0.4, 0, -1); $0.armL = dir((0.7, -0.2, 0.7), (0.3, 0.1, 1)) }, yaw: -72)
        case "calf_stretch":
            func p(_ z: Double) -> Pose { lunge(0.35, front: 0.22, rear: -0.62, lean: 16) { $0.hip = Vec3(0, 0.80, z); $0.legR = at(-0.10, 0.075, -0.62, 0, 0, 1); $0.footR = 0; $0.arms(at(0.20, 1.30, 0.56, 0.6, -1, -0.2)) } }
            return loop(p(-0.10), p(-0.02), [.wall(z: 0.65)], yaw: -74, there: 1.8, back: 1.8, holdB: 1.6)
        case "glute_stretch":
            let base = floorSupine { $0.legL = dir((0.05, 0.75, 0.55), (0, -0.15, 1)); $0.legR = dir((-0.55, 0.62, 0.55), (0.95, 0.15, 0.3)); $0.feet(nil); $0.arms(at(0.10, 0.42, 0.42, 0.8, -0.2, -0.4)) }
            return loop(base, base.with { $0.legL = dir((0.05, 0.92, 0.22), (0, -0.05, 1)); $0.legR = dir((-0.55, 0.78, 0.2), (0.95, 0.1, 0.25)); $0.arms(at(0.10, 0.48, 0.28, 0.8, -0.2, -0.4)) }, yaw: -52, there: 1.8, back: 1.8, holdB: 1.6)
        case "adductor_stretch":
            func p(_ lean: Double) -> Pose { var p = Pose(); p.hip = Vec3(0, floorLie, 0); p.pelvis.pitch = lean; p.legs(dir((0.92, 0.08 - lean * 0.002, 0.42), (-0.95, -0.12, 0.28))); p.feet(20); p.arms(at(0.06, 0.13, 0.36, 1, 0.2, -0.3)); p.head = 4; return p }
            return loop(p(6), p(22), yaw: -26, there: 1.8, back: 1.8, holdB: 1.6)
        case "chest_stretch": return loop(stand { $0.pelvis.yaw = 0; $0.armL = dir((0.95, 0.05, 0.15), (0.05, 1, 0.05)); $0.legR = at(-0.11, 0.075, -0.2, 0, 0, 1) }, stand { $0.hip.z = 0.06; $0.pelvis.yaw = -18; $0.armL = dir((0.8, 0.05, -0.42), (0.05, 1, 0.05)); $0.legR = at(-0.11, 0.075, -0.2, 0, 0, 1) }, [.box(Vec3(0.56, 1.05, 0.08), Vec3(0.10, 2.1, 0.12))], yaw: -34, there: 1.8, back: 1.8, holdB: 1.6)
        case "lat_stretch":
            func p(_ z: Double, _ y: Double) -> Pose { var p = Pose(); p.hip = Vec3(0, y, z); p.pelvis.pitch = 104; p.head = 6; p.legs(dir((0.35, -0.55, 0.85), (-0.1, -0.05, -1))); p.feet(nil); p.arms(dir((0.12, -0.25, 1), (0, -0.12, 1))); return p }
            return loop(p(-0.42, 0.36), p(-0.52, 0.31), yaw: -74, there: 2.0, back: 2.0, holdB: 1.4)
        case "thoracic_rotation":
            let base = quadruped()
            return loop(base.with { $0.spine = Angles(4, yaw: 0, roll: 0); $0.armL = rel(0.13, 0.13, 0.0, 0.3, -0.2, 1) }, base.with { $0.spine = Angles(-4, yaw: 42); $0.armL = rel(0.13, 0.13, 0.0, 1, 0.1, -0.1) }, yaw: -40, there: 1.4, back: 1.4, holdB: 0.5)
        case "arm_circles":
            return cycle((0 ..< 8).map { i in let t = Double(i) / 8 * 2 * .pi; return stand { $0.arms(dir((0.55, cos(t), -sin(t)), (0.45, cos(t), -sin(t)))) } }, yaw: -50, step: 0.26)
        case "shoulder_pass_through": return loop(stand { $0.arms(dir((0.45, -1, 0.35), (0.35, -1, 0.35))) }, stand { $0.arms(dir((0.75, 0.75, -0.75), (0.65, 0.5, -0.85))) }, [.band(.handL, .handR)], yaw: -58, there: 1.7, back: 1.7)
        case "leg_swings":
            let base = stand(0.08) { $0.armR = at(-0.42, 1.10, 0.05, -0.2, -1, -0.3) }
            return loop(base.with { $0.legL = dir((0.03, -0.75, -0.66), (0, -0.62, -0.78)); $0.footL = nil }, base.with { $0.legL = dir((0.03, -0.62, 0.78), (0, -0.55, 0.84)); $0.footL = nil }, [.frame(Vec3(-0.46, 0, 0.05), Vec3(-0.46, 1.10, 0.05))], yaw: -58, there: 0.7, back: 0.7, holdA: 0.05, holdB: 0.05)
        case "ankle_mobility":
            func p(_ z: Double) -> Pose { lunge(0.9, front: 0.34, rear: -0.46, lean: 6) { $0.hip = Vec3(0, 0.48, z); $0.legR = dir((-0.02, -0.95, -0.2), (0, -0.05, -1)); $0.footR = nil; $0.arms(at(0.12, 0.66, 0.46 + z, 0.7, 0, -1)) } }
            return loop(p(-0.08), p(0.10), [.wall(z: 0.86)], yaw: -72, there: 1.2, back: 1.2)
        case "deep_squat_hold": return hold(squat(1.35, width: 0.22, lean: 28) { $0.hip.y = 0.33; $0.hip.z = -0.24; $0.toeOut = 26; $0.arms(rel(0.03, -0.20, 0.26, 1, -0.4, 0)) }, yaw: -46)
        case "inchworm":
            let fold = Pose().with { p in p.hip = Vec3(0, 0.90, -0.30); p.pelvis.pitch = 150; p.legs(at(0.10, 0.075, -0.28, 0.1, 0, 1)); p.arms(at(0.16, 0.10, 0.10, 0.5, 0, -1)); p.head = 10 }
            let half = Pose().with { p in p.hip = Vec3(0, 0.80, -0.22); p.pelvis.pitch = 128; p.legs(at(0.10, 0.10, -0.42, 0.1, 0, 1)); p.feet(30); p.arms(at(0.17, 0.08, 0.48, 0.5, 0, -1)) }
            let out = plank(shoulder: 0.575, pivot: Vec3(0, 0.10, -0.42)) { $0.arms(at(0.18, 0.065, 0.84, 0.5, 0, -1)) }
            return M([.init(pose: stand(0.10) { $0.hip.z = -0.28; $0.legs(at(0.10, 0.075, -0.28, 0.1, 0, 1)) }, travel: 1.0, hold: 0.3), .init(pose: fold, travel: 1.0, hold: 0.1), .init(pose: half, travel: 0.7, hold: 0), .init(pose: out, travel: 0.7, hold: 0.4), .init(pose: half, travel: 0.7, hold: 0), .init(pose: fold, travel: 0.7, hold: 0.1)], yaw: -72)
        default: return nil
        }
    }

    private static func shift(_ limb: Limb, _ dy: Double) -> Limb { if case let .at(p, pole) = limb { .at(p + Vec3(0, dy, 0), pole: pole) } else { limb } }
}
