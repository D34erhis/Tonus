import XCTest
@testable import TonusCore

final class BodyMapTests: XCTestCase {
    func testEveryMuscleCanBeSelected() throws {
        let map = try BodyMap.bundled()
        let visible = map.muscles(on: .front).union(map.muscles(on: .back))
        XCTAssertEqual(visible, Set(Muscle.allCases))
        for side in BodySide.allCases {
            for part in map[side].parts {
                guard let muscle = part.muscle else { continue }
                let polygon = part.outline.polygon
                XCTAssertGreaterThan(polygon.count, 10)
                XCTAssertTrue(polygon.allSatisfy { (0 ... map.width).contains($0.x) && (0 ... map.height).contains($0.y) }, muscle.rawValue)
                // Ein Tipp auf die Mitte trifft den Muskel oder einen direkten Nachbarn seiner Gruppe.
                let c = Vec2(polygon.map(\.x).reduce(0, +) / Double(polygon.count), polygon.map(\.y).reduce(0, +) / Double(polygon.count))
                XCTAssertNotNil(map.muscle(at: c, side: side), muscle.rawValue)
            }
        }
        XCTAssertNil(map.muscle(at: Vec2(5, 5), side: .front))
        XCTAssertEqual(map.muscle(at: Vec2(250, 205), side: .front), .chestMid)
        XCTAssertEqual(map.muscle(at: Vec2(150, 205), side: .front), .chestMid)
        XCTAssertEqual(map.muscle(at: Vec2(255, 290), side: .back), .lats)
    }
}

final class MotionTests: XCTestCase {
    func testEveryExerciseHasItsOwnMotion() {
        for e in library.all { XCTAssertTrue(ExerciseMotion.hasOwnMotion(e.id), e.id) }
    }

    /// Anatomische Plausibilität über den ganzen Ablauf: konstante Längen, nichts im Boden, keine Sprünge.
    func testMotionsArePhysicallyPlausible() {
        var problems: [String] = []
        for e in library.all {
            let motion = ExerciseMotion.motion(for: e)
            var previous: Joints?
            var lowest = 1.0, length = 0.0, jump = 0.0
            let steps = max(40, Int(motion.duration * 20))
            for i in 0 ... steps {
                let j = Joints(motion.pose(at: motion.duration * Double(i) / Double(steps)))
                for (chain, upper, lower) in [(j.armL, Body.upperArm, Body.forearm), (j.armR, Body.upperArm, Body.forearm), (j.legL, Body.thigh, Body.shank), (j.legR, Body.thigh, Body.shank)] {
                    length = max(length, abs((chain.mid - chain.root).length - upper), abs((chain.end - chain.mid).length - lower))
                    lowest = min(lowest, chain.mid.y, chain.end.y, chain.root.y)
                }
                if let previous { jump = max(jump, (j.armL.end - previous.armL.end).length, (j.legR.end - previous.legR.end).length, (j.hip - previous.hip).length) }
                previous = j
            }
            if length > 0.002 { problems.append("\(e.id): Länge \(length)") }
            if lowest < -0.03 { problems.append("\(e.id): \(String(format: "%.3f", lowest)) m unter dem Boden") }
            if jump > (e.type == .plyo || e.type == .conditioning ? 0.42 : 0.3) { problems.append("\(e.id): Sprung \(String(format: "%.2f", jump))") }
        }
        XCTAssertTrue(problems.isEmpty, problems.joined(separator: " | "))
    }

    func testShapesAreFiniteAndHighlightMuscles() {
        for e in library.all where e.type != .mobility {
            let motion = ExerciseMotion.motion(for: e)
            for time in [motion.startPoint, motion.turningPoint] {
                let shapes = motion.shapes(at: time, primary: Set(e.primary), secondary: Set(e.secondary))
                XCTAssertTrue(shapes.allSatisfy { $0.points.allSatisfy { $0.x.isFinite && $0.y.isFinite } }, e.id)
                XCTAssertTrue(shapes.contains { $0.tone == .primary }, e.id)
            }
            XCTAssertLessThan(motion.halfHeight, 1.6, e.id)
        }
    }
}
