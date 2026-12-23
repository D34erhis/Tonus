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
        for e in library.all {
            let motion = ExerciseMotion.motion(for: e)
            var previous: Joints?
            let steps = 40
            for i in 0 ... steps {
                let j = Joints(motion.pose(at: motion.duration * Double(i) / Double(steps)))
                for (chain, upper, lower) in [(j.armL, Body.upperArm, Body.forearm), (j.armR, Body.upperArm, Body.forearm), (j.legL, Body.thigh, Body.shank), (j.legR, Body.thigh, Body.shank)] {
                    XCTAssertEqual((chain.mid - chain.root).length, upper, accuracy: 0.002, e.id)
                    XCTAssertEqual((chain.end - chain.mid).length, lower, accuracy: 0.002, e.id)
                    XCTAssertGreaterThan(chain.mid.y, -0.02, "\(e.id): Gelenk im Boden")
                    XCTAssertGreaterThan(chain.end.y, -0.04, "\(e.id): Hand oder Fuß im Boden")
                }
                XCTAssertGreaterThan(j.hip.y, 0.05, e.id)
                if let previous {
                    let jump = max((j.armL.end - previous.armL.end).length, (j.legR.end - previous.legR.end).length, (j.hip - previous.hip).length)
                    XCTAssertLessThan(jump, 0.42, "\(e.id): Sprung in der Bewegung bei \(i)")
                }
                previous = j
            }
        }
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
