import Foundation

extension MotionLibrary {
    // MARK: Drücken

    private static func benchPress(_ y: Double = benchLie, incline: Double = 0, width: Double = 0.36, props: [Prop], spread: Double = 0.55, neutral: Bool = false, yaw: Double = -62) -> M {
        let base = supine(y, incline: incline) { if y < 0.3 { $0.legs(at(0.17, 0.075, 0.62, 0.2, 1, 0.3)) } }
        let j = Joints(base)
        let front = j.chestR.z
        // Oben gestreckt über der Schulter, unten knapp über der Brust.
        let top = j.chest + Vec3(0, 0.525, 0) + front * 0.0
        let low = j.chest + front * (y < 0.3 ? 0.20 : 0.135) - j.chestR.y * 0.085
        let a = base.with { $0.arms(.at(top + Vec3(width * 0.62, 0, 0), pole: Vec3(1, -0.4, 0.5))) }
        let b = base.with { $0.arms(.at(low + Vec3(width, 0, 0), pole: Vec3(spread, -1, 0.35))) }
        return loop(a, b, props, yaw: yaw, there: 1.5, back: 1.0)
    }

    private static func fly(_ incline: Double = 0) -> M {
        let base = supine(benchLie, incline: incline)
        let a = base.with { $0.arms(dir((-0.02, 1, 0), (-0.22, 1, 0.02))) }
        let b = base.with { $0.arms(dir((1, -0.02, 0.12), (0.72, 0.68, 0.1))) }
        return loop(a, b, bench(incline: incline) + [.dumbbells(.along)], yaw: -28, there: 1.6, back: 1.2)
    }

    private static func pushUp(top: Double = 0.575, bottom: Double = 0.19, hands: Vec3 = Vec3(0.24, 0.065, 0), pivot: Vec3 = Vec3(0, 0.10, -1.24), knees: Bool = false, pole: Vec3 = Vec3(0.8, 0, -1), props: [Prop] = [], yaw: Double = -68) -> M {
        let a = plank(shoulder: top, pivot: pivot, onKnees: knees) { $0.arms(.at(hands, pole: pole)) }
        let b = plank(shoulder: bottom, pivot: pivot, onKnees: knees) { $0.arms(.at(hands, pole: pole)) }
        return loop(a, b, props, yaw: yaw, there: 1.4, back: 1.0)
    }

    private static func dips(lean: Double) -> M {
        func p(_ y: Double, _ tilt: Double) -> Pose {
            var p = Pose()
            let up = Rotation(pitch: tilt).y
            p.hip = Vec3(0, y, lean * 0.004) - up * Body.spine
            p.pelvis.pitch = tilt; p.head = -tilt * 0.4
            p.arms(at(0.27, 1.17, 0.02, 0.35, 0.1, -1)); p.legs(dir((0, -1, 0.12), (0, -0.25, -1))); p.feet(nil)
            return p
        }
        return loop(p(1.70, lean * 0.6), p(1.385, lean), [.rails(y: 1.12, gap: 0.27, from: -0.35, to: 0.45)], yaw: -60, there: 1.4, back: 1.1)
    }

    /// Drücken über Kopf im Stehen oder Sitzen.
    private static func overhead(_ base: Pose, low: Vec3, high: Vec3, props: [Prop], pole: Vec3 = Vec3(0.7, -1, 0.35), yaw: Double = -38) -> M {
        loop(base.with { $0.arms(.chest(low, pole: pole)) }, base.with { $0.arms(.chest(high, pole: pole)) }, props, yaw: yaw, there: 1.0, back: 1.5)
    }

    // MARK: Arme im Stehen

    private static func armSwing(_ a: Limb, _ b: Limb, _ props: [Prop], yaw: Double = -50) -> M { armSwing(stand(), a, b, props, yaw: yaw) }

    private static func armSwing(_ base: Pose, _ a: Limb, _ b: Limb, _ props: [Prop], yaw: Double = -50) -> M {
        loop(base.with { $0.arms(a) }, base.with { $0.arms(b) }, props, yaw: yaw, there: 1.0, back: 1.4)
    }

    private static let curlDown = dir((0.08, -1, 0.02), (0.06, -1, 0.14)), curlUp = dir((0.08, -1, 0.10), (0.02, 0.86, 0.62))

    static func upper(_ id: String) -> M? {
        switch id {
        case "bench_press_barbell": return benchPress(props: bench() + [.barbell(.hands)])
        case "bench_press_dumbbell": return benchPress(props: bench() + [.dumbbells(.across)])
        case "bench_press_smith": return benchPress(props: bench() + [.barbell(.hands, half: 0.8), .frame(Vec3(0.82, 0, -0.27), Vec3(0.82, 1.6, -0.27)), .frame(Vec3(-0.82, 0, -0.27), Vec3(-0.82, 1.6, -0.27))])
        case "incline_press_barbell": return benchPress(incline: 32, props: bench(incline: 32) + [.barbell(.hands)])
        case "incline_press_dumbbell": return benchPress(incline: 32, props: bench(incline: 32) + [.dumbbells(.across)])
        case "decline_press_dumbbell": return benchPress(0.66, incline: -14, props: [.pad(Vec3(0, 0.44, -0.12), Vec3(0.28, 0.07, 1.1), -14), .frame(Vec3(0, 0, 0.25), Vec3(0, 0.45, 0.25)), .frame(Vec3(0, 0, -0.5), Vec3(0, 0.3, -0.5)), .dumbbells(.across)])
        case "floor_press_dumbbell": return benchPress(floorLie, width: 0.34, props: [.dumbbells(.across)], spread: 0.8, yaw: -60)
        case "close_grip_bench_press": return benchPress(width: 0.19, props: bench() + [.barbell(.hands)], spread: 0.15)
        case "chest_press_machine", "incline_press_machine":
            let up = id.hasPrefix("incline") ? 0.2 : 0.0
            let base = seated()
            return loop(base.with { $0.arms(rel(0.30, -0.11, 0.14, 0.9, -0.35, -0.6)) }, base.with { $0.arms(rel(0.24, -0.08 + up * 1.4, 0.50 - up * 0.25, 0.9, -0.35, -0.6)) },
                        chair + [.lever(Vec3(0.34, 0.62, -0.22), .handL), .lever(Vec3(-0.34, 0.62, -0.22), .handR)], yaw: -52)
        case "push_up": return pushUp()
        case "push_up_knee": return pushUp(top: 0.56, bottom: 0.18, pivot: Vec3(0, 0.055, -0.76), knees: true)
        case "push_up_incline": return pushUp(top: 0.99, bottom: 0.64, hands: Vec3(0.24, 0.525, 0.02), pivot: Vec3(0, 0.10, -1.02), props: [.box(Vec3(0, 0.23, 0.14), Vec3(0.9, 0.46, 0.34))])
        case "push_up_decline": return pushUp(top: 0.575, bottom: 0.20, pivot: Vec3(0, 0.55, -1.33), props: [.box(Vec3(0, 0.225, -1.42), Vec3(0.6, 0.45, 0.36))])
        case "push_up_diamond": return pushUp(hands: Vec3(0.055, 0.065, 0.02), pole: Vec3(0.35, 0, -1))
        case "push_up_band": return pushUp(props: [.band(.handL, .chest), .band(.handR, .chest)])
        case "push_up_wall":
            func p(_ z: Double) -> Pose {
                let ankle = Vec3(0, 0.075, -0.28), shoulder = Vec3(0, 0, z)
                let total = Body.thigh + Body.shank + 0.01 + Body.spine
                let tilt = asin(min(0.9, (shoulder.z - ankle.z) / total))
                var p = Pose()
                p.hip = ankle + Vec3(0, cos(tilt), sin(tilt)) * (Body.thigh + Body.shank + 0.005)
                p.pelvis.pitch = tilt * 180 / .pi; p.legs(at(0.09, 0.075, -0.28, 0, 0, 1)); p.arms(at(0.25, 1.30, 0.60, 0.7, -1, -0.2))
                return p
            }
            return loop(p(0.09), p(0.36), [.wall(z: 0.69)], yaw: -72)
        case "push_up_archer":
            let a = plank(shoulder: 0.53) { $0.armL = at(0.45, 0.065, 0, 0.5, 0, -1); $0.armR = at(-0.45, 0.065, 0, -0.5, 0, -1) }
            let b = plank(shoulder: 0.21) { $0.hip.x = 0.2; $0.armL = at(0.45, 0.065, 0, 0.6, 0, -1); $0.armR = at(-0.45, 0.065, 0, -0.2, 0, -1) }
            return loop(a, b, yaw: -25, there: 1.4, back: 1.1)
        case "fly_dumbbell": return fly()
        case "fly_incline_dumbbell": return fly(32)
        case "cable_fly", "cable_fly_low", "cable_fly_high":
            let base = stand(0.12) { $0.pelvis.pitch = 10; $0.legL = at(0.11, 0.075, 0.18, 0.1, 0, 1); $0.legR = at(-0.11, 0.12, -0.2, -0.1, 0, 1); $0.footR = 30; $0.hip = Vec3(0, 0.90, 0) }
            let (h, from, to): (Double, Limb, Limb) = switch id {
            case "cable_fly_low": (0.12, dir((0.75, -0.7, -0.05), (0.72, -0.6, 0.3)), dir((0.12, -0.08, 1), (-0.22, 0.25, 1)))
            case "cable_fly_high": (2.1, dir((0.95, 0.15, 0.0), (0.72, 0.5, 0.35)), dir((0.2, -0.75, 0.62), (-0.28, -0.75, 0.6)))
            default: (1.25, dir((1, -0.12, 0.05), (0.85, -0.02, 0.45)), dir((0.32, -0.18, 1), (-0.38, 0, 1)))
            }
            return armSwing(base, from, to, [.tower(Vec3(1.05, 2.1, -0.15)), .tower(Vec3(-1.05, 2.1, -0.15)), .cable(from: Vec3(1.0, h, -0.12), to: .handL), .cable(from: Vec3(-1.0, h, -0.12), to: .handR)], yaw: -24)
        case "pec_deck": return armSwing(seated(), dir((1, -0.06, -0.12), (0.45, 0.35, 1)), dir((0.30, -0.06, 1), (-0.36, 0.32, 1)), chair + [.lever(Vec3(0.2, 1.75, -0.2), .handL), .lever(Vec3(-0.2, 1.75, -0.2), .handR)], yaw: -30)
        case "reverse_pec_deck": return armSwing(seated(lean: 6), dir((0.18, 0.0, 1), (-0.04, 0.0, 1)), dir((1, 0.0, -0.2), (0.96, 0.0, -0.12)), stool + [.pad(Vec3(0, 0.92, 0.24), Vec3(0.26, 0.5, 0.06), 0), .frame(Vec3(0, 0, 0.3), Vec3(0, 0.8, 0.3)), .lever(Vec3(0.12, 1.75, 0.3), .handL), .lever(Vec3(-0.12, 1.75, 0.3), .handR)], yaw: -142)
        case "dips_chest": return dips(lean: 30)
        case "dips_triceps": return dips(lean: 8)
        case "dips_assisted":
            func p(_ y: Double) -> Pose { var p = Pose(); p.hip = Vec3(0, y - Body.spine, 0); p.pelvis.pitch = 8; p.arms(at(0.27, 1.17, 0.02, 0.35, 0.1, -1)); p.legs(dir((0, -1, 0.05), (0, -0.06, -1))); p.feet(nil); return p }
            return loop(p(1.70), p(1.40), [.rails(y: 1.12, gap: 0.27, from: -0.3, to: 0.42), .band(.point(Vec3(0.27, 1.12, 0.2)), .knees), .band(.point(Vec3(-0.27, 1.12, 0.2)), .knees)], yaw: -60)
        case "pullover_dumbbell":
            let base = supine(benchLie)
            return loop(base.with { $0.arms(dir((-0.2, 1, 0.1), (-0.42, 1, 0.0))) }, base.with { $0.arms(dir((-0.12, 0.28, -1), (-0.42, 0.05, -1))) }, bench() + [.dumbbell(.hands, .vertical)], yaw: -72, there: 1.6, back: 1.2)

        case "overhead_press_barbell": return overhead(stand(), low: Vec3(0.27, 0.02, 0.15), high: Vec3(0.25, 0.53, 0.02), props: [.barbell(.hands)])
        case "overhead_press_dumbbell": return overhead(seated(), low: Vec3(0.34, 0.08, 0.02), high: Vec3(0.21, 0.53, 0.02), props: chair + [.dumbbells(.across)], pole: Vec3(1, -1, 0.1), yaw: -26)
        case "overhead_press_standing_dumbbell": return overhead(stand(), low: Vec3(0.34, 0.07, 0.03), high: Vec3(0.21, 0.53, 0.02), props: [.dumbbells(.across)], pole: Vec3(1, -1, 0.1), yaw: -26)
        case "overhead_press_band": return overhead(stand(0.14), low: Vec3(0.29, 0.06, 0.08), high: Vec3(0.22, 0.52, 0.02), props: [.band(.footL, .handL), .band(.footR, .handR)], pole: Vec3(0.8, -1, 0.2), yaw: -30)
        case "arnold_press": return overhead(seated(), low: Vec3(0.11, 0.04, 0.24), high: Vec3(0.21, 0.53, 0.02), props: chair + [.dumbbells(.across)], pole: Vec3(0.6, -1, 0.4), yaw: -34)
        case "shoulder_press_machine": return overhead(seated(), low: Vec3(0.33, 0.05, 0.08), high: Vec3(0.24, 0.50, 0.05), props: chair + [.lever(Vec3(0.36, 1.0, -0.25), .handL), .lever(Vec3(-0.36, 1.0, -0.25), .handR)], pole: Vec3(1, -1, 0.1), yaw: -34)
        case "landmine_press":
            let base = lunge(0.05, front: 0.22, rear: -0.28, lean: 9)
            return loop(base.with { $0.armR = rel(-0.18, -0.02, 0.16, -0.5, -1, -0.3) }, base.with { $0.armR = rel(-0.10, 0.27, 0.42, -0.5, -1, -0.3) }, [.lever(Vec3(-0.1, 0.02, 1.35), .handR), .cable(from: Vec3(-0.1, 0.02, 1.35), to: .handR)], yaw: -60)
        case "kettlebell_press":
            let base = stand(0.13)
            return loop(base.with { $0.armR = rel(-0.2, 0.02, 0.13, -0.6, -1, 0.1) }, base.with { $0.armR = rel(-0.19, 0.53, 0.0, -0.6, -1, 0.1) }, [.kettlebell(.handR)], yaw: -34)
        case "pike_push_up", "handstand_push_up":
            if id == "handstand_push_up" {
                func p(_ y: Double) -> Pose { var p = Pose(); p.pelvis.pitch = 180; p.hip = Vec3(0, y + Body.spine, 0.02); p.legs(dir((0.02, 1, 0.02), (0, 1, 0.05))); p.feet(nil); p.arms(at(0.26, 0.07, 0.03, 1, 0.15, 0.4)); p.head = 10; return p }
                return loop(p(0.60), p(0.33), [.wall(z: 0.20)], yaw: -118, there: 1.5, back: 1.2)
            }
            func p(_ y: Double, _ z: Double) -> Pose {
                var p = Pose(); p.hip = Vec3(0, 0.86, -0.36); p.pelvis.pitch = 128; p.head = 14
                let d = Vec3(0, y, z) - p.hip
                p.pelvis.pitch = atan2(d.z, d.y) * 180 / .pi
                p.legs(at(0.09, 0.11, -0.66, 0, 0, 1)); p.feet(50); p.arms(at(0.23, 0.065, 0.16, 0.8, 0.2, -0.8)); return p
            }
            return loop(p(0.52, -0.04), p(0.30, 0.10), yaw: -72, there: 1.4, back: 1.1)
        case "handstand_hold":
            var p = Pose(); p.pelvis.pitch = 180; p.hip = Vec3(0, 0.60 + Body.spine, 0.02); p.legs(dir((0.02, 1, 0.02), (0, 1, 0.05))); p.feet(nil); p.arms(at(0.2, 0.07, 0.02, 1, 0, 0)); p.head = -8
            return hold(p, [.wall(z: 0.20)], yaw: -118)

        // MARK: Schulter
        case "overhead_press_towel": return armSwing(dir((0.75, -0.72, 0.10), (0.10, 0.92, 0.42)), dir((0.42, 1, 0.12), (0.12, 1, 0.08)), [.towel(.handL, .handR)], yaw: -28)
        case "lateral_raise_dumbbell": return armSwing(dir((0.14, -1, 0.05), (0.06, -1, 0.16)), dir((1, -0.06, 0.12), (1, -0.02, 0.3)), [.dumbbells(.along)], yaw: -16)
        case "lateral_raise_band": return armSwing(stand(0.09), dir((0.14, -1, 0.05), (0.06, -1, 0.16)), dir((1, -0.06, 0.12), (1, -0.02, 0.3)), [.band(.feet, .handL), .band(.feet, .handR)], yaw: -16)
        case "lateral_raise_doorway": return hold(stand(0.10) { $0.arms(dir((0.42, -1, 0.02), (0.36, -1, 0.12))) }, [.frame(Vec3(0.44, 0, 0), Vec3(0.44, 2.05, 0)), .frame(Vec3(-0.44, 0, 0), Vec3(-0.44, 2.05, 0)), .frame(Vec3(-0.44, 2.05, 0), Vec3(0.44, 2.05, 0))], yaw: -20)
        case "lateral_raise_machine": return armSwing(seated(), dir((0.22, -1, 0.05), (0.05, -0.35, 1)), dir((1, -0.04, 0.05), (0.18, 0.0, 1)), chair, yaw: -20)
        case "lateral_raise_cable":
            let base = stand()
            return loop(base.with { $0.armL = dir((0.05, -1, 0.08), (-0.25, -1, 0.25)) }, base.with { $0.armL = dir((1, -0.05, 0.1), (1, 0, 0.25)) }, [.tower(Vec3(-0.75, 2.0, 0.05)), .cable(from: Vec3(-0.68, 0.12, 0.08), to: .handL)], yaw: -14)
        case "front_raise_dumbbell": return armSwing(dir((0.06, -1, 0.06), (0.0, -1, 0.14)), dir((0.02, 0.02, 1), (0, 0.1, 1)), [.dumbbells(.across)], yaw: -62)
        case "rear_delt_fly_dumbbell": return armSwing(hinge(0.86), dir((0.05, -1, 0.02), (-0.12, -1, 0.05)), dir((1, 0.12, -0.05), (0.95, -0.25, 0.05)), [.dumbbells(.along)], yaw: -146)
        case "rear_delt_fly_cable": return armSwing(stand(), dir((-0.25, 0.02, 1), (-0.5, 0.02, 0.9)), dir((1, -0.02, 0.05), (1, 0, 0.12)), [.tower(Vec3(0.7, 2.1, 0.95)), .tower(Vec3(-0.7, 2.1, 0.95)), .cable(from: Vec3(-0.66, 1.42, 0.9), to: .handL), .cable(from: Vec3(0.66, 1.42, 0.9), to: .handR)], yaw: -146)
        case "face_pull": return armSwing(stand { $0.pelvis.pitch = -4; $0.legR = at(-0.11, 0.075, -0.14, 0, 0, 1) }, dir((0.1, 0.05, 1), (-0.12, 0.05, 1)), dir((1, 0.05, 0.12), (-0.1, 0.55, 0.62)), [.tower(Vec3(0, 2.1, 1.15)), .cable(from: Vec3(0, 1.55, 1.08), to: .handL), .cable(from: Vec3(0, 1.55, 1.08), to: .handR)], yaw: -140)
        case "band_pull_apart": return armSwing(dir((0.12, 0.0, 1), (0.02, 0.0, 1)), dir((1, 0.0, 0.05), (1, 0.0, 0.1)), [.band(.handL, .handR)], yaw: -146)
        case "upright_row_dumbbell": return armSwing(dir((0.08, -1, 0.06), (-0.12, -1, 0.14)), dir((1, 0.0, 0.18), (-0.45, -0.85, 0.3)), [.dumbbells(.across)], yaw: -22)
        case "external_rotation_band":
            let base = stand()
            return loop(base.with { $0.armL = dir((0.06, -1, 0), (-0.62, 0, 0.8)) }, base.with { $0.armL = dir((0.06, -1, 0), (0.75, 0, 0.62)) }, [.tower(Vec3(-0.85, 1.4, 0.2)), .band(.point(Vec3(-0.78, 1.12, 0.2)), .handL)], yaw: -24)
        case "external_rotation_dumbbell":
            let base = sideLying { $0.legL = dir((0.75, -0.02, 0.65), (0.6, -0.05, -0.8)); $0.legR = dir((0.75, -0.05, 0.65), (0.6, -0.02, -0.8)) }
            return loop(base.with { $0.armL = dir((0.98, 0.1, 0.0), (0.1, -0.42, 0.9)) }, base.with { $0.armL = dir((0.98, 0.1, 0.0), (0.1, 0.85, 0.5)) }, [.dumbbell(.handL, .along)], yaw: -18)
        case "prone_y_raise": return loop(prone { $0.arms(dir((0.5, -0.05, 1), (0.45, -0.1, 1))) }, prone { $0.spine.pitch = -7; $0.arms(dir((0.5, 0.28, 1), (0.45, 0.28, 1))) }, yaw: -125)
        case "snow_angel_prone": return loop(prone { $0.spine.pitch = -6; $0.arms(dir((0.35, 0.18, -1), (0.2, 0.16, -1))) }, prone { $0.spine.pitch = -6; $0.arms(dir((0.45, 0.22, 1), (0.25, 0.22, 1))) }, yaw: -135, there: 1.8, back: 1.8)
        case "shrug_dumbbell", "shrug_barbell":
            let bar = id == "shrug_barbell"
            let hang = bar ? dir((0.1, -1, 0.12), (0.02, -1, 0.12)) : dir((0.1, -1, 0.02), (0.03, -1, 0.06))
            return loop(stand { $0.arms(hang) }, stand { $0.arms(hang); $0.shrug = 0.055 }, [bar ? .barbell(.hands) : .dumbbells(.along)], yaw: -140)

        // MARK: Ziehen
        case "pull_up": return loop(hang(1.72, width: 0.36), hang(2.04, width: 0.36, z: -0.10, lean: -8), [.bar(2.28, 0, half: 0.72)], yaw: -142)
        case "chin_up": return loop(hang(1.71, width: 0.19, pole: Vec3(0.3, -1, 0.6)), hang(2.06, width: 0.19, z: -0.12, lean: -8, pole: Vec3(0.3, -1, 0.6)), [.bar(2.28, 0, half: 0.72)], yaw: -138)
        case "pull_up_assisted": return loop(hang(1.72, width: 0.32) { $0.legs(dir((0, -1, 0.2), (0, -0.1, -1))) }, hang(2.04, width: 0.32, z: -0.08, lean: -6) { $0.legs(dir((0, -1, 0.2), (0, -0.1, -1))) }, [.bar(2.28, 0, half: 0.72), .band(.point(Vec3(0, 2.28, 0)), .knees)], yaw: -140)
        case "pull_up_negative": return loop(hang(2.04, width: 0.30, z: -0.10, lean: -8), hang(1.71, width: 0.30), [.bar(2.28, 0, half: 0.72)], yaw: -140, there: 3.4, back: 0.7)
        case "dead_hang": return hold(hang(1.72, width: 0.24), [.bar(2.28, 0, half: 0.72)], yaw: -140)
        case "scapular_pull_up": return loop(hang(1.70, width: 0.28) { $0.shrug = 0.03 }, hang(1.755, width: 0.28, lean: -4) { $0.shrug = -0.03 }, [.bar(2.28, 0, half: 0.72)], yaw: -142)
        case "lat_pulldown", "lat_pulldown_close":
            let w = id.hasSuffix("close") ? 0.10 : 0.40
            let a = seated { $0.arms(.at(Vec3(w, 1.55, 0.08), pole: Vec3(1, -1, 0.3))) }
            let b = seated(lean: -14) { $0.arms(.at(Vec3(w * 1.05, 1.10, 0.10), pole: Vec3(1, -1, id.hasSuffix("close") ? 0.1 : 0.2))) }
            return loop(a, b, stool + [.shortBar(.hands, half: w + 0.12), .cable(from: Vec3(0, 2.15, 0.12), to: .hands), .tower(Vec3(0, 2.15, 0.75)), .frame(Vec3(0, 2.2, 0.75), Vec3(0, 2.2, 0.1)), .pad(Vec3(0, 0.66, 0.3), Vec3(0.5, 0.1, 0.1), 0)], yaw: -142)
        case "lat_pulldown_band":
            var base = Pose(); base.hip = Vec3(0, 0.50, 0); base.legs(dir((0.05, -1, 0), (0.05, -0.08, -1))); base.feet(nil); base.pelvis.pitch = 8
            return loop(base.with { $0.arms(dir((0.3, 1, 0.5), (0.05, 1, 0.35))) }, base.with { $0.arms(dir((0.75, -0.75, -0.05), (0.02, 0.9, 0.45))) }, [.bar(2.0, 0.55, half: 0.6), .band(.point(Vec3(0, 2.0, 0.55)), .handL), .band(.point(Vec3(0, 2.0, 0.55)), .handR)], yaw: -140)
        case "lat_pulldown_towel": return armSwing(dir((0.42, 1, 0.12), (0.12, 1, 0.08)), dir((0.75, -0.72, 0.05), (0.10, 0.92, 0.42)), [.towel(.handL, .handR)], yaw: -148)
        case "straight_arm_pulldown": return armSwing(stand { $0.pelvis.pitch = 18; $0.hip = Vec3(0, 0.90, -0.06) }, dir((0.08, 0.42, 1), (0, 0.45, 1)), dir((0.06, -1, 0.10), (0, -1, 0.10)), [.shortBar(.hands, half: 0.22), .tower(Vec3(0, 2.1, 1.0)), .cable(from: Vec3(0, 2.05, 0.92), to: .hands)], yaw: -118)
        case "row_barbell": return armSwing(hinge(0.68), dir((0.10, -1, 0.02), (0.02, -1, 0.02)), dir((0.42, 0.10, -1), (-0.12, -1, 0.12)), [.barbell(.hands)], yaw: -128)
        case "row_t_bar": return armSwing(hinge(0.66, width: 0.2), dir((0.02, -1, 0.05), (-0.18, -1, 0.05)), dir((0.32, 0.10, -1), (-0.35, -0.95, 0.25)), [.shortBar(.hands, half: 0.14), .lever(Vec3(0, 0.03, -1.2), .hands), .cable(from: Vec3(0, 0.03, -1.2), to: .hands)], yaw: -125)
        case "row_dumbbell":
            var base = hinge(0.9, knee: 0.16)
            base.hip = Vec3(0, 0.83, -0.12); base.pelvis.pitch = 80; base.legL = dir((0.08, -1, 0.12), (0, -0.05, -1)); base.footL = nil
            base.legR = at(-0.14, 0.075, -0.05, -0.2, 0, 1); base.armL = at(0.16, 0.53, 0.32, 0.5, 0, -1)
            return loop(base.with { $0.armR = dir((-0.03, -1, 0.05), (0, -1, 0.05)) }, base.with { $0.armR = dir((-0.16, 0.14, -1), (0, -1, 0.05)) }, [.pad(Vec3(0.16, 0.42, 0.05), Vec3(0.26, 0.07, 1.1), 0), .frame(Vec3(0.16, 0, 0.45), Vec3(0.16, 0.38, 0.45)), .frame(Vec3(0.16, 0, -0.35), Vec3(0.16, 0.38, -0.35)), .dumbbell(.handR, .along)], yaw: -120)
        case "row_chest_supported":
            var base = Pose(); base.hip = Vec3(0, 0.66, -0.22); base.pelvis.pitch = 52; base.head = -22; base.legs(at(0.17, 0.10, -0.66, 0.1, -0.3, 1)); base.feet(40)
            return armSwing(base, dir((0.05, -1, 0.05), (0, -1, 0.05)), dir((0.32, 0.05, -1), (-0.05, -1, 0.1)), [.pad(Vec3(0, 0.71, 0.06), Vec3(0.26, 0.07, 0.72), -38), .frame(Vec3(0, 0, 0.12), Vec3(0, 0.70, 0.12)), .frame(Vec3(0, 0, -0.18), Vec3(0, 0.5, -0.18)), .dumbbells(.along)], yaw: -126)
        case "row_cable":
            let a = seated(0.47, lean: 12) { $0.legs(at(0.13, 0.22, 0.72, 0.1, 1, 0)); $0.feet(-55); $0.arms(dir((0.05, -0.18, 1), (-0.12, -0.12, 1))) }
            let b = seated(0.47, lean: -5) { $0.legs(at(0.13, 0.22, 0.72, 0.1, 1, 0)); $0.feet(-55); $0.arms(dir((0.22, -0.75, -0.65), (-0.2, 0.05, 1))) }
            return loop(a, b, [.pad(Vec3(0, 0.34, 0.1), Vec3(0.3, 0.07, 0.8), 0), .box(Vec3(0, 0.2, 0.92), Vec3(0.5, 0.36, 0.05)), .shortBar(.hands, half: 0.08), .tower(Vec3(0, 1.0, 1.2)), .cable(from: Vec3(0, 0.62, 1.12), to: .hands)], yaw: -128)
        case "row_machine":
            return loop(seated(lean: 4) { $0.arms(dir((0.10, -0.16, 1), (0.0, -0.05, 1))) }, seated { $0.arms(dir((0.4, -0.62, -0.7), (-0.1, 0.05, 1))) }, stool + [.pad(Vec3(0, 0.90, 0.23), Vec3(0.24, 0.42, 0.06), 0), .frame(Vec3(0, 0, 0.3), Vec3(0, 0.8, 0.3)), .lever(Vec3(0.24, 0.25, 0.75), .handL), .lever(Vec3(-0.24, 0.25, 0.75), .handR)], yaw: -132)
        case "row_inverted":
            func p(_ y: Double) -> Pose {
                let ankle = Vec3(0, 0.09, 1.12), legs = Body.thigh + Body.shank + 0.01, total = legs + Body.spine
                let b = asin((y - ankle.y) / total)
                var p = Pose(); p.hip = ankle + Vec3(0, sin(b), -cos(b)) * legs
                p.pelvis.pitch = -90 + b * 180 / .pi; p.legs(at(0.08, 0.09, 1.12, 0, 1, 0)); p.feet(-75); p.arms(at(0.30, 0.955, -0.12, 1, -0.6, 0)); p.head = 4
                return p
            }
            return loop(p(0.44), p(0.82), [.bar(1.0, -0.12, half: 0.7)], yaw: -64)
        case "row_band": return armSwing(seated(0.11) { $0.legs(at(0.09, 0.09, 0.86, 0, 1, 0)); $0.feet(-85) }, dir((0.05, -0.35, 1), (-0.03, -0.2, 1)), dir((0.22, -0.72, -0.7), (-0.08, -0.05, 1)), [.band(.footL, .handL), .band(.footR, .handR)], yaw: -128)
        case "row_prone": return loop(prone { $0.spine.pitch = -6; $0.arms(dir((0.3, 0.1, 1), (0.1, 0.1, 1))) }, prone { $0.spine.pitch = -9; $0.arms(dir((0.75, 0.35, -0.65), (0.05, 0.05, 1))) }, yaw: -128)
        case "renegade_row":
            let base = plank(shoulder: 0.61) { $0.arms(at(0.17, 0.12, 0, 0.5, 0, -1)); $0.legL = at(0.2, 0.1, -1.24, 0, -1, 0.2); $0.legR = at(-0.2, 0.1, -1.24, 0, -1, 0.2) }
            return loop(base, base.with { $0.armR = at(-0.22, 0.50, -0.2, -0.3, 0.6, -1) }, [.dumbbells(.along)], yaw: -118)

        // MARK: Bizeps und Trizeps
        case "curl_barbell": return armSwing(curlDown, curlUp, [.barbell(.hands, plates: 0.13, half: 0.62)])
        case "curl_ez", "curl_reverse": return armSwing(curlDown, curlUp, [.barbell(.hands, plates: 0.12, half: 0.5)])
        case "curl_dumbbell": return armSwing(curlDown, curlUp, [.dumbbells(.across)], yaw: -42)
        case "curl_hammer": return armSwing(curlDown, curlUp, [.dumbbells(.hammer)], yaw: -42)
        case "curl_band": return armSwing(curlDown, curlUp, [.band(.footL, .handL), .band(.footR, .handR)], yaw: -42)
        case "curl_towel":
            func p(_ lift: Double, _ arms: Limb) -> Pose { stand(0.09) { $0.legR = at(-0.10, 0.34 + lift, 0.36, -0.1, 0.6, 1); $0.footR = -8; $0.arms(arms) } }
            return loop(p(0, dir((0.06, -1, 0.10), (-0.10, -0.62, 0.8))), p(0.14, dir((0.06, -1, 0.10), (-0.08, 0.72, 0.72))), [.wall(z: -0.24), .towel(.footR, .handL), .towel(.footR, .handR)], yaw: -26, there: 1.4, back: 1.6)
        case "curl_cable": return armSwing(curlDown, curlUp, [.shortBar(.hands, half: 0.2), .tower(Vec3(0, 2.0, 0.85)), .cable(from: Vec3(0, 0.12, 0.76), to: .hands)], yaw: -62)
        case "curl_incline":
            let base = supine(benchLie, incline: 58)
            return armSwing(base, dir((0.12, -1, -0.12), (0.06, -1, 0.0)), dir((0.12, -1, 0.02), (0.02, 0.72, 0.75)), bench(incline: 58) + [.dumbbells(.across)], yaw: -58)
        case "curl_concentration":
            let base = seated(lean: 40) { $0.legs(at(0.24, 0.075, 0.40, 0.35, 1, 0.6)); $0.armL = at(0.24, 0.54, 0.3, 0.6, 0.5, -0.5); $0.head = 10 }
            return loop(base.with { $0.armR = dir((0.1, -1, 0.28), (0.2, -1, 0.05)) }, base.with { $0.armR = dir((0.1, -1, 0.28), (0.18, 0.75, 0.32)) }, stool + [.dumbbell(.handR, .across)], yaw: -48)
        case "curl_preacher", "curl_machine":
            let base = seated(lean: 14)
            let gear: [Prop] = id == "curl_machine" ? [.lever(Vec3(0.24, 0.86, 0.28), .handL), .lever(Vec3(-0.24, 0.86, 0.28), .handR)] : [.barbell(.hands, plates: 0.12, half: 0.5)]
            return armSwing(base, dir((0.0, -0.62, 0.78), (0, -0.55, 0.85)), dir((0.0, -0.62, 0.78), (0, 0.98, 0.1)), stool + [.pad(Vec3(0, 0.78, 0.36), Vec3(0.52, 0.06, 0.42), 42), .frame(Vec3(0, 0, 0.42), Vec3(0, 0.72, 0.42))] + gear, yaw: -62)
        case "triceps_pushdown": return armSwing(stand { $0.pelvis.pitch = 8 }, dir((0.06, -1, 0.1), (-0.08, 0.35, 1)), dir((0.06, -1, 0.06), (0.02, -1, 0.1)), [.shortBar(.hands, half: 0.16), .tower(Vec3(0, 2.1, 0.8)), .cable(from: Vec3(0, 2.05, 0.62), to: .hands)], yaw: -118)
        case "triceps_band": return armSwing(stand { $0.pelvis.pitch = 8 }, dir((0.06, -1, 0.1), (-0.08, 0.35, 1)), dir((0.06, -1, 0.06), (0.02, -1, 0.1)), [.bar(2.1, 0.5, half: 0.6), .band(.point(Vec3(0, 2.1, 0.5)), .handL), .band(.point(Vec3(0, 2.1, 0.5)), .handR)], yaw: -118)
        case "triceps_wall":
            func p(_ lean: Double) -> Pose {
                let ankle = Vec3(0, 0.075, -0.55), legs = Body.thigh + Body.shank + 0.005
                var p = Pose()
                p.hip = ankle + Vec3(0, cos(lean * .pi / 180), sin(lean * .pi / 180)) * legs
                p.pelvis.pitch = lean; p.legs(at(0.09, 0.075, -0.55, 0, 0, 1)); p.arms(at(0.17, 1.38, 0.64, 0.05, -1, 0.35)); p.head = -14
                return p
            }
            return loop(p(38), p(27.5), [.wall(z: 0.75)], yaw: -72, there: 1.2, back: 1.5)
        case "triceps_overhead_cable": return armSwing(lunge(0.05, front: 0.24, rear: -0.26, lean: 16), dir((0.12, 1, 0.45), (-0.1, -0.35, -1)), dir((0.10, 0.9, 0.7), (0, 0.75, 0.8)), [.tower(Vec3(0, 2.1, -0.95)), .cable(from: Vec3(0, 1.25, -0.86), to: .hands), .shortBar(.hands, half: 0.12)], yaw: -112)
        case "triceps_overhead_dumbbell": return armSwing(dir((0.06, 1, 0.12), (-0.28, -0.72, -0.7)), dir((0.02, 1, 0.06), (-0.14, 1, 0.0)), [.dumbbell(.hands, .vertical)], yaw: -112)
        case "triceps_skullcrusher": return armSwing(supine(benchLie), dir((0, 1, -0.12), (0, 1, -0.05)), dir((0.02, 1, -0.2), (-0.02, -0.35, -0.95)), bench() + [.barbell(.hands, plates: 0.12, half: 0.5)], yaw: -68)
        case "triceps_kickback": return armSwing(hinge(0.84), dir((0.1, 0.08, -1), (0, -1, 0.15)), dir((0.1, 0.12, -1), (0, 0.1, -1)), [.dumbbells(.along)], yaw: -78)
        case "triceps_bench_dip":
            func p(_ y: Double) -> Pose { var p = Pose(); p.hip = Vec3(0, y, 0.12); p.pelvis.pitch = -6; p.legs(at(0.12, 0.075, 0.66, 0, 1, 0.3)); p.arms(at(0.2, 0.50, -0.08, 0.2, 0, -1)); return p }
            return loop(p(0.555), p(0.30), [.box(Vec3(0, 0.22, -0.24), Vec3(0.9, 0.44, 0.34))], yaw: -62)
        case "wrist_curl", "wrist_extension":
            // Unterarme liegen auf, nur die Hand bewegt sich: dargestellt über die Hantelhöhe.
            let base = seated(lean: 26)
            return armSwing(base, dir((0.02, -0.72, 0.68), (0, -0.16, 1)), dir((0.02, -0.72, 0.68), (0, 0.20, 1)), stool + [.dumbbells(.across)], yaw: -60)
        case "towel_wring":
            let high = rel(0.13, -0.20, 0.33, 0.6, -1, -0.3), low = rel(0.13, -0.32, 0.33, 0.6, -1, -0.3)
            return loop(stand { $0.armL = high; $0.armR = low.mirrored }, stand { $0.armL = low; $0.armR = high.mirrored }, [.towel(.handL, .handR)], yaw: -28, there: 1.0, back: 1.0, holdA: 0.3)
        case "wrist_rocks": return loop(quadruped(), quadruped { $0.hip = $0.hip + Vec3(0, -0.01, 0.12) }, yaw: -68, there: 1.4, back: 1.4)
        default: return nil
        }
    }
}
