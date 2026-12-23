import Foundation

extension MotionLibrary {
    private static let goblet = rel(0.055, -0.13, 0.22, 0.5, -1, 0.1)
    private static let onBack = rel(0.34, 0.0, -0.05, 0.3, -1, -0.5)
    private static let reachForward = dir((0.06, -0.1, 1), (-0.04, 0.0, 1))
    private static let sides = dir((0.12, -1, 0.02), (0.03, -1, 0.06))

    private static func squatLoop(_ arms: Limb, _ low: Limb? = nil, depth: Double = 1, width: Double = 0.17, lean: Double = 36, props: [Prop] = [], yaw: Double = -58) -> M {
        loop(squat(0, width: width) { $0.arms(arms) }, squat(depth, width: width, lean: lean) { $0.arms(low ?? arms) }, props, yaw: yaw, there: 1.6, back: 1.1)
    }

    private static func lungeLoop(_ arms: Limb, front: Double = 0.36, rear: Double = -0.44, props: [Prop] = [], yaw: Double = -62) -> M {
        loop(lunge(0, front: front, rear: rear) { $0.arms(arms) }, lunge(1, front: front, rear: rear) { $0.arms(arms) }, props, yaw: yaw, there: 1.5, back: 1.1)
    }

    /// Ausfallschritt aus dem Stand mit Schritt nach vorn oder hinten.
    private static func stepLunge(_ arms: Limb, forward: Bool, props: [Prop] = []) -> M {
        let a = stand(0.10) { $0.arms(arms) }
        let mid = stand(0.10) { $0.arms(arms); $0.hip = Vec3(0, 0.90, forward ? 0.12 : -0.05); if forward { $0.legL = at(0.10, 0.22, 0.25, 0.1, 0, 1) } else { $0.legR = at(-0.10, 0.25, -0.35, -0.1, 0, 1); $0.footR = 45 } }
        let b = lunge(1, front: forward ? 0.66 : 0.02, rear: forward ? -0.12 : -0.78) { $0.arms(arms); $0.hip.z = forward ? 0.28 : -0.36 }
        return M([.init(pose: a, travel: 0.5, hold: 0.3), .init(pose: mid, travel: 0.4, hold: 0), .init(pose: b, travel: 0.8, hold: 0.25), .init(pose: mid, travel: 0.7, hold: 0)], props: props, yaw: -62)
    }

    private static func hingeLoop(_ arms: Limb, _ low: Limb, depth: Double = 1, width: Double = 0.12, knee: Double = 0.07, props: [Prop], yaw: Double = -112) -> M {
        loop(hinge(0, width: width) { $0.arms(arms) }, hinge(depth, width: width, knee: knee) { $0.arms(low) }, props, yaw: yaw, there: 1.6, back: 1.1)
    }

    private static let barHang = dir((0.10, -1, 0.10), (0.02, -1, 0.10)), barLow = dir((0.09, -1, 0.06), (0.02, -1, 0.02))

    /// Schultern erhöht, Hüfte senkt und hebt sich.
    private static func thrust(low: Double, high: Double, shoulder: Double, props: [Prop], single: Bool = false, arms: Limb = dir((0.5, -0.1, -0.2), (0.3, 0, 0.9))) -> M {
        func p(_ y: Double) -> Pose {
            var p = Pose()
            let s = Vec3(0, shoulder, -0.32)
            let dz = (Body.spine * Body.spine - (y - shoulder) * (y - shoulder)).squareRoot()
            p.hip = Vec3(0, y, s.z + dz)
            p.pelvis.pitch = -90 + asin((y - shoulder) / Body.spine) * -180 / .pi
            p.legs(at(0.14, 0.075, p.hip.z > 0.12 ? 0.60 : 0.60, 0.1, 1, 0.2)); p.arms(arms); p.head = 22
            if single { p.legR = dir((-0.02, y > shoulder * 0.9 ? 0.35 : 0.8, 1), (0, 0.35, 1)); p.footR = nil }
            return p
        }
        return loop(p(low), p(high), props, yaw: -72, there: 1.0, back: 1.4, holdA: 0.2, holdB: 0.6)
    }

    static func lower(_ id: String) -> M? {
        switch id {
        // MARK: Kniebeugen
        case "squat_bodyweight": return squatLoop(sides, reachForward)
        case "squat_box": return squatLoop(sides, reachForward, depth: 0.94, props: [.box(Vec3(0, 0.21, -0.40), Vec3(0.6, 0.42, 0.34))])
        case "squat_goblet": return squatLoop(goblet, props: [.dumbbell(.hands, .vertical)])
        case "squat_back_barbell": return squatLoop(onBack, props: [.barbell(.neck)])
        case "squat_smith": return squatLoop(onBack, lean: 26, props: [.barbell(.neck, half: 0.8), .frame(Vec3(0.82, 0, -0.1), Vec3(0.82, 1.9, -0.1)), .frame(Vec3(-0.82, 0, -0.1), Vec3(-0.82, 1.9, -0.1))])
        case "squat_front_barbell": return squatLoop(rel(0.17, 0.045, 0.135, 0.15, 0.15, 1), lean: 22, props: [.barbell(.hands)])
        case "squat_dumbbell": return squatLoop(sides, dir((0.12, -1, 0.12), (0.03, -1, 0.02)), props: [.dumbbells(.along)])
        case "squat_sumo": return squatLoop(dir((-0.08, -1, 0.14), (-0.42, -1, 0.08)), dir((-0.10, -1, 0.16), (-0.42, -1, 0.02)), depth: 0.9, width: 0.33, lean: 22, props: [.kettlebell(.hands)], yaw: -28)
        case "squat_band": return squatLoop(sides, reachForward, props: [.band(.point(Vec3(0.17, 0.42, 0.12)), .point(Vec3(-0.17, 0.42, 0.12)))], yaw: -34)
        case "hack_squat":
            func p(_ d: Double) -> Pose { var p = Pose(); p.hip = Vec3(0, 0.98 - d * 0.40, -0.10 - d * 0.18); p.pelvis.pitch = -22; p.head = 12; p.legs(at(0.16, 0.16, 0.30, 0.3, 0.4, 1)); p.feet(-22); p.arms(rel(0.24, 0.02, 0.10, 0.6, -1, -0.2)); return p }
            return loop(p(0), p(1), [.pad(Vec3(0, 0.98, -0.50), Vec3(0.34, 0.06, 1.0), 68), .box(Vec3(0, 0.08, 0.36), Vec3(0.6, 0.05, 0.34)), .frame(Vec3(0.24, 0.05, 0.4), Vec3(0.24, 1.7, -0.62)), .frame(Vec3(-0.24, 0.05, 0.4), Vec3(-0.24, 1.7, -0.62))], yaw: -66, there: 1.6, back: 1.1)
        case "leg_press":
            func p(_ d: Double) -> Pose { var p = Pose(); p.hip = Vec3(0, 0.36, -0.1); p.pelvis.pitch = -48; p.head = 26; p.legs(at(0.15, 0.80 - d * 0.20, 0.60 - d * 0.24, 0.35, 1, -0.5)); p.feet(-52); p.arms(dir((0.3, -0.8, 0.2), (0.0, -0.4, 0.8))); return p }
            return loop(p(0), p(1), [.pad(Vec3(0, 0.46, -0.40), Vec3(0.36, 0.07, 0.80), 42), .pad(Vec3(0, 0.23, 0.02), Vec3(0.36, 0.07, 0.34), -12), .lever(Vec3(0.2, 0.15, 1.15), .footL), .lever(Vec3(-0.2, 0.15, 1.15), .footR), .shortBar(.feet, half: 0.3)], yaw: -72, there: 1.5, back: 1.1)
        case "squat_jump":
            let low = squat(0.9) { $0.arms(dir((0.15, -0.6, -0.9), (0.05, -0.5, -1))) }
            let air = stand(0.12) { $0.hip.y = 1.16; $0.arms(dir((0.1, 0.9, 0.5), (0, 1, 0.3))); $0.legs(at(0.12, 0.31, -0.02, 0.2, 0, 1)); $0.feet(55) }
            return M([.init(pose: squat(0.05), travel: 0.45, hold: 0.25), .init(pose: low, travel: 0.6, hold: 0.1), .init(pose: air, travel: 0.42, hold: 0.06), .init(pose: squat(0.45), travel: 0.42, hold: 0.05)], yaw: -58)
        case "wall_sit":
            return hold(squat(0) { $0.hip = Vec3(0, 0.50, -0.38); $0.legs(at(0.14, 0.075, 0.05, 0.1, 0.3, 1)); $0.arms(dir((0.15, -1, 0.25), (0, -0.3, 1))) }, [.wall(z: -0.52)], yaw: -66)
        case "squat_cossack", "lunge_lateral":
            let wide = id == "squat_cossack"
            let base = stand(wide ? 0.55 : 0.11) { $0.hip.y = wide ? 0.80 : 0.925; $0.toeOut = 14; $0.arms(goblet) }
            let low = stand(0.55) { $0.hip = Vec3(0.34, wide ? 0.40 : 0.55, -0.14); $0.pelvis.pitch = 32; $0.head = -14; $0.legL = at(0.55, 0.075, 0.02, 0.4, 0.2, 1); $0.legR = at(wide ? -0.55 : -0.30, 0.075, 0.02, -0.2, 0.5, 1); $0.toeOut = 16; $0.arms(goblet) }
            return loop(base, low, yaw: -14, there: 1.5, back: 1.2)
        case "squat_single_leg":
            let a = stand(0.07) { $0.legR = at(-0.10, 0.16, 0.24, 0, 0, 1); $0.arms(reachForward) }
            let b = squat(0.94, width: 0.07) { $0.legR = at(-0.12, 0.22, 0.62, 0, 1, 0.3); $0.footR = -20; $0.arms(reachForward) }
            return loop(a, b, [.box(Vec3(0, 0.21, -0.40), Vec3(0.6, 0.42, 0.34))], yaw: -60, there: 1.7, back: 1.2)

        // MARK: Ausfallschritte
        case "split_squat": return lungeLoop(rel(0.13, -0.42, 0.05, 1, -0.2, -0.5))
        case "split_squat_bulgarian":
            func p(_ d: Double) -> Pose { lunge(d, front: 0.30, lean: 14) { $0.legR = at(-0.10, 0.50, -0.56, 0, -1, 0.4); $0.footR = 88; $0.arms(sides) } }
            return loop(p(0), p(0.92), [.pad(Vec3(-0.05, 0.38, -0.68), Vec3(0.8, 0.08, 0.28), 0), .frame(Vec3(0.2, 0, -0.68), Vec3(0.2, 0.34, -0.68)), .frame(Vec3(-0.3, 0, -0.68), Vec3(-0.3, 0.34, -0.68)), .dumbbells(.along)], yaw: -64, there: 1.6, back: 1.1)
        case "lunge_bodyweight": return stepLunge(sides, forward: true)
        case "lunge_walking": return stepLunge(sides, forward: true, props: [.dumbbells(.along)])
        case "lunge_reverse_dumbbell": return stepLunge(sides, forward: false, props: [.dumbbells(.along)])
        case "step_up", "step_up_dumbbell":
            let a = stand(0.09) { $0.hip = Vec3(0, 0.90, -0.02); $0.pelvis.pitch = 14; $0.legL = at(0.09, 0.475, 0.36, 0.1, 0.3, 1); $0.arms(sides) }
            let b = stand(0.09) { $0.hip = Vec3(0, 1.315, 0.32); $0.legL = at(0.09, 0.475, 0.34, 0.1, 0, 1); $0.legR = at(-0.09, 0.52, 0.30, -0.1, 0, 1); $0.arms(sides) }
            return loop(a, b, [.box(Vec3(0, 0.20, 0.42), Vec3(0.7, 0.40, 0.42))] + (id == "step_up" ? [] : [.dumbbells(.along)]), yaw: -62, there: 1.1, back: 1.4)
        case "leg_extension":
            let base = seated(lean: -8) { $0.arms(dir((0.2, -1, -0.1), (0, -1, 0.3))); $0.feet(nil) }
            return loop(base.with { $0.legs(dir((0.05, -0.05, 1), (0, -1, -0.12))) }, base.with { $0.legs(dir((0.05, -0.05, 1), (0, -0.08, 1))) }, chair + [.shortBar(.feet, half: 0.24), .lever(Vec3(0.26, 0.5, 0.42), .footL), .disc(Vec3(0.3, 0.5, 0.42))], yaw: -62)

        // MARK: Hüftbeuge und Hüftstreckung
        case "deadlift_barbell", "deadlift_sumo":
            let sumo = id == "deadlift_sumo"
            let w = sumo ? 0.36 : 0.13
            let low = Pose().with { p in
                p.hip = Vec3(0, sumo ? 0.56 : 0.60, sumo ? -0.24 : -0.34); p.pelvis.pitch = sumo ? 44 : 56; p.head = -24; p.toeOut = sumo ? 28 : 10
                p.legs(at(w, 0.075, -0.02, sumo ? 0.9 : 0.25, 0, 1)); p.arms(at(sumo ? 0.13 : 0.24, 0.275, 0.05, 0.6, 0, -1))
            }
            let high = stand(w) { $0.hip.y = sumo ? 0.86 : 0.925; $0.toeOut = sumo ? 28 : 10; $0.arms(at(sumo ? 0.13 : 0.22, sumo ? 0.80 : 0.865, 0.11, 0.6, 0, -1)) }
            return loop(low, high, [.barbell(.hands, plates: 0.225)], yaw: sumo ? -36 : -62, there: 1.2, back: 1.5)
        case "deadlift_kettlebell":
            let low = Pose().with { p in p.hip = Vec3(0, 0.62, -0.32); p.pelvis.pitch = 58; p.head = -24; p.legs(at(0.17, 0.075, 0, 0.3, 0, 1)); p.arms(at(0.045, 0.36, 0.02, 0.6, 0, -1)) }
            return loop(low, stand(0.17) { $0.arms(at(0.045, 0.80, 0.13, 0.6, 0, -1)) }, [.kettlebell(.hands)], yaw: -62, there: 1.2, back: 1.5)
        case "deadlift_romanian_barbell": return hingeLoop(barHang, barLow, props: [.barbell(.hands)])
        case "deadlift_romanian_dumbbell": return hingeLoop(barHang, barLow, props: [.dumbbells(.across)])
        case "deadlift_single_leg":
            let a = stand(0.05) { $0.armR = barHang.mirrored; $0.armL = dir((0.35, -1, 0), (0.2, -1, 0.2)) }
            let b = hinge(0.98, width: 0.05) { $0.hip.z = -0.12; $0.legR = dir((-0.03, 0.08, -1), (0, 0.05, -1)); $0.footR = nil; $0.armR = barLow.mirrored; $0.armL = dir((0.9, -0.3, 0.1), (0.7, -0.6, 0.2)) }
            return loop(a, b.with { $0.legR = dir((-0.03, 0.08, -1), (0, 0.05, -1)) }, [.dumbbell(.handR, .across)], yaw: -108, there: 1.6, back: 1.2)
        case "deadlift_single_leg_free":
            let b = hinge(0.98, width: 0.05) { $0.hip.z = -0.12; $0.legR = dir((-0.03, 0.08, -1), (0, 0.05, -1)); $0.footR = nil; $0.arms(dir((0.75, -0.65, 0.1), (0.6, -0.8, 0.15))) }
            return loop(stand(0.05) { $0.arms(sides) }, b, yaw: -108, there: 1.7, back: 1.3)
        case "hip_hinge_drill": return hingeLoop(rel(0.13, -0.42, 0.05, 1, -0.2, -0.5), rel(0.13, -0.42, 0.05, 1, -0.2, -0.5), depth: 0.8, props: [], yaw: -74)
        case "good_morning": return hingeLoop(onBack, onBack, depth: 0.86, width: 0.15, props: [.barbell(.neck, plates: 0.16)], yaw: -104)
        case "kettlebell_swing":
            let low = hinge(0.82, width: 0.2, knee: 0.18) { $0.arms(at(0.045, 0.62, -0.22, 0.5, 0, -1)) }
            let high = stand(0.2) { $0.arms(at(0.045, 1.34, 0.56, 0.5, -1, 0)) }
            return M([.init(pose: low, travel: 0.75, hold: 0.05), .init(pose: high, travel: 0.6, hold: 0.1)], props: [.kettlebell(.hands)], yaw: -66)
        case "cable_pull_through":
            let low = hinge(0.8, width: 0.2, knee: 0.14) { $0.arms(at(0.045, 0.50, -0.24, 0.5, 0, -1)) }
            return loop(low, stand(0.2) { $0.arms(at(0.045, 0.80, 0.08, 0.6, 0, -1)) }, [.tower(Vec3(0, 1.6, -1.35)), .cable(from: Vec3(0, 0.16, -1.26), to: .hands)], yaw: -112, there: 1.1, back: 1.5)
        case "hip_thrust_barbell", "hip_thrust":
            let gear: [Prop] = [.box(Vec3(0, 0.19, -0.50), Vec3(1.0, 0.38, 0.32))] + (id == "hip_thrust" ? [] : [.barbell(.hips)])
            return thrust(low: 0.26, high: 0.50, shoulder: 0.47, props: gear, arms: id == "hip_thrust" ? dir((0.9, -0.1, -0.5), (0.6, 0, 0.5)) : dir((0.5, 0.15, 0.65), (-0.05, 0.05, 1)))
        case "glute_bridge": return thrust(low: 0.115, high: 0.36, shoulder: 0.11, props: [], arms: dir((0.25, -0.08, 1), (0.05, -0.04, 1)))
        case "glute_bridge_long":
            let base = thrust(low: 0.115, high: 0.33, shoulder: 0.11, props: [], arms: dir((0.25, -0.08, 1), (0.05, -0.04, 1)))
            return M(base.keys.map { key in var key = key; key.pose.legs(at(0.14, 0.075, 0.92, 0.1, 1, 0.2)); key.pose.feet(-32); return key }, yaw: -72)
        case "glute_bridge_single": return thrust(low: 0.115, high: 0.36, shoulder: 0.11, props: [], single: true, arms: dir((0.25, -0.08, 1), (0.05, -0.04, 1)))
        case "cable_kickback":
            let base = stand(0.09) { $0.pelvis.pitch = 24; $0.hip = Vec3(0, 0.91, -0.08); $0.arms(at(0.15, 1.12, 0.45, 0.5, -1, -0.3)) }
            return loop(base.with { $0.legR = at(-0.09, 0.12, 0.10, 0, 0, 1) }, base.with { $0.legR = dir((-0.02, -0.72, -0.7), (0, -0.62, -0.8)); $0.footR = 40 }, [.tower(Vec3(0, 2.0, 0.72)), .cable(from: Vec3(0, 0.14, 0.62), to: .ankleR), .shortBar(.hands, half: 0.2)], yaw: -112)
        case "donkey_kick": return loop(quadruped(), quadruped { $0.legR = dir((0, 0.08, -1), (0, 1, -0.1)) }, yaw: -112)
        case "fire_hydrant": return loop(quadruped(), quadruped { $0.legR = dir((-0.95, -0.12, 0.05), (-0.1, -0.1, -1)) }, yaw: -146)
        case "leg_curl_lying":
            let base = prone { $0.hip = Vec3(0, 0.60, -0.1); $0.arms(dir((0.35, -0.6, 0.6), (-0.1, -0.35, 0.9))) }
            return loop(base, base.with { $0.legs(dir((0.05, -0.02, -1), (0, 0.98, -0.12))) }, [.pad(Vec3(0, 0.455, 0.05), Vec3(0.34, 0.08, 1.0), 0), .frame(Vec3(0, 0, 0.35), Vec3(0, 0.42, 0.35)), .frame(Vec3(0, 0, -0.3), Vec3(0, 0.42, -0.3)), .shortBar(.feet, half: 0.24), .lever(Vec3(0.25, 0.52, -0.52), .ankleL)], yaw: -116)
        case "leg_curl_seated":
            let base = seated(lean: -8) { $0.arms(dir((0.2, -1, -0.1), (0, -1, 0.3))); $0.feet(nil) }
            return loop(base.with { $0.legs(dir((0.05, -0.05, 1), (0, -0.10, 1))) }, base.with { $0.legs(dir((0.05, -0.05, 1), (0, -0.95, -0.35))) }, chair + [.lever(Vec3(0.26, 0.5, 0.42), .ankleL), .disc(Vec3(0.3, 0.5, 0.42)), .shortBar(.feet, half: 0.24), .pad(Vec3(0, 0.66, 0.32), Vec3(0.44, 0.07, 0.12), 0)], yaw: -62)
        case "leg_curl_slider":
            let a = supine(0.30) { $0.hip.z = 0.1; $0.pelvis.pitch = -112; $0.legs(at(0.10, 0.06, 0.52, 0, 1, 0.2)); $0.feet(-70); $0.arms(dir((0.4, -0.35, 1), (0.1, -0.05, 1))); $0.head = 20 }
            let b = supine(0.17) { $0.hip.z = 0.1; $0.pelvis.pitch = -97; $0.legs(at(0.10, 0.06, 0.93, 0, 1, 0.2)); $0.feet(-70); $0.arms(dir((0.4, -0.12, 1), (0.1, -0.03, 1))); $0.head = 6 }
            return loop(a, b, yaw: -72, there: 1.6, back: 1.2)
        case "nordic_curl":
            func p(_ tilt: Double) -> Pose {
                var p = Pose(); let r = Rotation(pitch: tilt)
                p.hip = Vec3(0, 0.07, 0) + r.y * (Body.thigh + 0.01); p.pelvis.pitch = tilt; p.legs(.dir(-r.y + Vec3(0.04, 0, 0), Vec3(0, -0.02, -1))); p.feet(nil)
                p.arms(dir((0.2, -0.7, 0.7), (-0.1, 0.55, 0.85))); return p
            }
            return loop(p(2), p(48), [.box(Vec3(0, 0.17, -0.44), Vec3(0.5, 0.06, 0.12))], yaw: -78, there: 2.4, back: 1.4)

        // MARK: Abduktoren, Adduktoren, Hüftbeuger
        case "hip_abduction_machine", "hip_adduction_machine":
            let closed = seated(lean: -8) { $0.legs(dir((0.05, -0.05, 1), (0, -1, 0.1))); $0.arms(dir((0.2, -1, -0.1), (0, -1, 0.3))) }
            let open = seated(lean: -8) { $0.legs(dir((0.62, -0.05, 0.8), (0.05, -1, 0.05))); $0.arms(dir((0.2, -1, -0.1), (0, -1, 0.3))) }
            return id.hasPrefix("hip_abd") ? loop(closed, open, chair, yaw: -14) : loop(open, closed, chair, yaw: -14)
        case "hip_abduction_lying": return loop(sideLying(), sideLying { $0.legL = dir((0.82, 0.58, 0), (0.82, 0.58, 0)) }, yaw: -8)
        case "hip_adduction_lying":
            let base = sideLying { $0.legL = dir((0.62, 0.25, 0.75), (0.25, -1, 0.05)); $0.footL = 0 }
            return loop(base, base.with { $0.legR = dir((1, 0.30, 0), (1, 0.30, 0)) }, yaw: -8)
        case "clamshell":
            let base = sideLying { $0.legL = dir((0.72, 0.0, 0.7), (0.62, 0.0, -0.8)); $0.legR = dir((0.72, -0.04, 0.7), (0.62, -0.02, -0.8)) }
            return loop(base, base.with { $0.legL = dir((0.52, 0.72, 0.45), (0.62, -0.62, -0.6)) }, yaw: -14)
        case "band_lateral_walk":
            func p(_ l: Double, _ r: Double, _ x: Double, lift: Double) -> Pose { squat(0.35) { $0.hip.x = x; $0.legL = at(l, 0.075 + max(0, lift), 0.02, 0.3, 0, 1); $0.legR = at(r, 0.075 + max(0, -lift), 0.02, -0.3, 0, 1); $0.arms(rel(0.13, -0.38, 0.1, 1, -0.2, -0.5)) } }
            return cycle([p(0.15, -0.15, 0, lift: 0), p(0.30, -0.15, 0.03, lift: 0.07), p(0.42, -0.15, 0.13, lift: 0), p(0.42, -0.02, 0.22, lift: -0.07), p(0.42, 0.12, 0.27, lift: 0), p(0.28, 0.12, 0.2, lift: 0.07)], [.band(.ankleL, .ankleR)], yaw: -16, step: 0.38, hold: 0.08)
        case "cable_hip_abduction":
            let base = stand(0.08) { $0.armR = at(-0.45, 1.05, 0.15, -0.3, -1, -0.3); $0.armL = rel(0.13, -0.42, 0.05, 1, -0.2, -0.5) }
            return loop(base.with { $0.legL = at(0.02, 0.10, 0.08, 0.1, 0, 1) }, base.with { $0.legL = dir((0.52, -0.85, 0.02), (0.52, -0.85, 0)) }, [.tower(Vec3(-0.72, 1.9, 0.1)), .cable(from: Vec3(-0.64, 0.12, 0.1), to: .ankleL)], yaw: -10)
        case "cable_hip_adduction":
            let base = stand(0.08) { $0.armR = at(-0.45, 1.05, 0.15, -0.3, -1, -0.3); $0.armL = rel(0.13, -0.42, 0.05, 1, -0.2, -0.5); $0.legL = at(0.10, 0.075, -0.03, 0.1, 0, 1) }
            return loop(base.with { $0.legR = dir((-0.46, -0.88, 0.02), (-0.46, -0.88, 0)) }, base.with { $0.legR = at(0.06, 0.12, 0.12, 0, 0, 1) }, [.tower(Vec3(-0.85, 1.9, 0.05)), .cable(from: Vec3(-0.77, 0.12, 0.05), to: .ankleR)], yaw: -10)
        case "copenhagen_plank":
            // Schulter bleibt über dem Ellbogen, nur die Hüfte hebt sich.
            func p(_ y: Double) -> Pose { sideLying(y) { $0.pelvis.roll = 90 - asin((0.52 - y) / Body.spine) * 180 / .pi; $0.armR = dir((0, -1, 0), (0.1, 0, 1)); $0.armL = dir((0.6, 0.1, 0.3), (0.6, -0.3, 0.2)); $0.legL = at(0.92, 0.51, 0.0, 0, 0.2, 1); $0.legR = dir((0.9, 0.0, 0.25), (0.8, -0.2, 0)) } }
            return loop(p(0.36), p(0.51), [.pad(Vec3(0.94, 0.42, 0), Vec3(0.3, 0.07, 0.9), 0), .frame(Vec3(0.94, 0, 0.3), Vec3(0.94, 0.38, 0.3)), .frame(Vec3(0.94, 0, -0.3), Vec3(0.94, 0.38, -0.3))], yaw: -10, there: 1.2, back: 1.4, holdB: 1.2)
        case "hip_flexor_march": return loop(stand(0.10) { $0.arms(rel(0.13, -0.42, 0.05, 1, -0.2, -0.5)) }, stand(0.10) { $0.legR = dir((-0.04, 0.05, 1), (0, -1, 0.05)); $0.arms(rel(0.13, -0.42, 0.05, 1, -0.2, -0.5)) }, [.band(.footL, .footR)], yaw: -56)
        case "psoas_hold": return hold(stand(0.10) { $0.legR = dir((-0.04, 0.22, 1), (0, -1, 0.05)); $0.arms(rel(0.13, -0.42, 0.05, 1, -0.2, -0.5)) }, yaw: -58)

        // MARK: Waden
        case "calf_raise", "calf_raise_dumbbell":
            let up = stand(0.09) { $0.hip.y = 1.005; $0.legs(at(0.09, 0.155, 0.02, 0.2, 0, 1)); $0.feet(38); $0.arms(sides) }
            return loop(stand(0.09) { $0.arms(sides) }, up, id == "calf_raise" ? [] : [.dumbbells(.along)], yaw: -118, there: 0.9, back: 1.3, holdB: 0.5)
        case "calf_raise_single":
            let bent = dir((-0.02, -1, 0.05), (0, -0.15, -1))
            return loop(stand(0.05) { $0.legR = bent; $0.footR = nil }, stand(0.05) { $0.hip.y = 1.005; $0.legL = at(0.05, 0.155, 0.02, 0.2, 0, 1); $0.footL = 38; $0.legR = bent; $0.footR = nil }, yaw: -118, there: 0.9, back: 1.3, holdB: 0.5)
        case "calf_raise_machine":
            func p(_ y: Double, _ a: Double) -> Pose { stand(0.09) { $0.hip.y = 0.99 + y; $0.legs(at(0.09, 0.14 + y, 0.0, 0.1, 0, 1)); $0.feet(a); $0.arms(rel(0.22, 0.06, 0.12, 0.6, -1, 0)) } }
            return loop(p(-0.035, -14), p(0.075, 36), [.box(Vec3(0, 0.035, 0.12), Vec3(0.5, 0.07, 0.2)), .shortBar(.neck, half: 0.26), .frame(Vec3(0.36, 0, -0.3), Vec3(0.36, 1.9, -0.3)), .frame(Vec3(-0.36, 0, -0.3), Vec3(-0.36, 1.9, -0.3))], yaw: -118, there: 0.9, back: 1.3, holdB: 0.5)
        case "calf_raise_seated":
            func p(_ y: Double, _ a: Double) -> Pose { seated { $0.legs(at(0.10, 0.12 + y, 0.40, 0.05, 1, 0.5)); $0.feet(a); $0.arms(at(0.12, 0.66 + y * 0.8, 0.38, 0.8, 0, -0.6)) } }
            return loop(p(-0.03, -12), p(0.07, 36), stool + [.box(Vec3(0, 0.03, 0.54), Vec3(0.4, 0.06, 0.16)), .pad(Vec3(0, 0.665, 0.36), Vec3(0.4, 0.07, 0.14), 0)], yaw: -66, there: 0.9, back: 1.3, holdB: 0.5)
        case "tibialis_raise":
            let base = stand(0.10) { $0.hip = Vec3(0, 0.90, -0.24); $0.pelvis.pitch = -5; $0.legs(at(0.10, 0.075, 0.02, 0.1, 0, 1)) }
            return loop(base, base.with { $0.feet(-32) }, [.wall(z: -0.42)], yaw: -72)
        default: return nil
        }
    }
}
