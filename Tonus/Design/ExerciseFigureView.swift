import SwiftUI
import TonusCore

/// Bewegte 3D-Figur. Waagerecht ziehen dreht sie, die arbeitenden Muskeln sind hervorgehoben.
struct ExerciseFigureView: View {
    let exercise: Exercise
    var isPlaying = true
    var allowsRotation = true

    private let motion: ExerciseMotion
    @State private var turn = 0.0
    @State private var drag: Drag?
    @State private var start = Date()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(exercise: Exercise, isPlaying: Bool = true, allowsRotation: Bool = true) {
        self.exercise = exercise
        self.isPlaying = isPlaying
        self.allowsRotation = allowsRotation
        motion = ExerciseMotion.motion(for: exercise)
    }

    var body: some View {
        Group {
            if reduceMotion {
                // Statt Bewegung: Ausgangs- und Endposition nebeneinander.
                HStack(spacing: 0) {
                    FigureCanvas(motion: motion, exercise: exercise, time: motion.startPoint, turn: turn)
                    FigureCanvas(motion: motion, exercise: exercise, time: motion.turningPoint, turn: turn)
                }
            } else {
                TimelineView(.animation(minimumInterval: 1 / 60, paused: !isPlaying)) { timeline in
                    FigureCanvas(motion: motion, exercise: exercise, time: timeline.date.timeIntervalSince(start) + motion.startPoint, turn: turn)
                }
            }
        }
        .contentShape(.rect)
        // Gleichzeitig, damit die Seite auch dann rollt, wenn der Finger auf der Figur beginnt.
        .simultaneousGesture(rotation, including: allowsRotation ? .all : .subviews)
        .accessibilityElement()
        .accessibilityLabel("Bewegung: \(exercise.name)")
        .accessibilityHint(exercise.cue)
    }

    private var rotation: some Gesture {
        DragGesture(minimumDistance: 12).onChanged { value in
            // Neue Berührung: Die erste Richtung entscheidet zwischen Drehen und Blättern.
            if drag?.start != value.startLocation {
                drag = Drag(start: value.startLocation, turn: abs(value.translation.width) > abs(value.translation.height) ? turn : nil)
            }
            if let base = drag?.turn { turn = base + value.translation.width * 0.6 }
        }
    }

    private struct Drag {
        let start: CGPoint
        /// Drehung zu Beginn; nil, wenn der Finger nach oben oder unten wandert.
        let turn: Double?
    }
}

/// Standbild am Umkehrpunkt, für Listen.
struct ExerciseThumbnail: View {
    let exercise: Exercise

    var body: some View {
        let motion = ExerciseMotion.motion(for: exercise)
        FigureCanvas(motion: motion, exercise: exercise, time: motion.turningPoint, turn: 0, fitsPose: true)
            .clipped()
            .accessibilityHidden(true)
    }
}

private struct FigureCanvas: View {
    let motion: ExerciseMotion
    let exercise: Exercise
    let time: Double
    let turn: Double
    /// Bildausschnitt nach der gezeigten Haltung statt nach der ganzen Bewegung.
    var fitsPose = false

    var body: some View {
        Canvas { context, size in
            let shapes = motion.shapes(at: time, yaw: motion.yaw + turn, primary: Set(exercise.primary), secondary: Set(exercise.secondary))
            let view = fitsPose ? Self.frame(of: shapes) : CGRect(x: -motion.halfWidth, y: -motion.halfHeight, width: motion.halfWidth * 2, height: motion.halfHeight * 2)
            let scale = min(size.width / view.width, size.height / view.height)
            context.translateBy(x: size.width / 2, y: size.height / 2)
            context.scaleBy(x: scale, y: scale)
            context.translateBy(x: -view.midX, y: -view.midY)
            let gap = max(0.009, 0.8 / scale)
            for shape in shapes {
                guard let first = shape.points.first else { continue }
                var path = Path()
                path.move(to: CGPoint(x: first.x, y: first.y))
                for p in shape.points.dropFirst() { path.addLine(to: CGPoint(x: p.x, y: p.y)) }
                let color = Self.color(shape.tone)
                if let width = shape.lineWidth {
                    context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round))
                } else {
                    path.closeSubpath()
                    context.fill(path, with: .color(color))
                    if shape.isOutlined { context.stroke(path, with: .color(Palette.background), style: StrokeStyle(lineWidth: gap, lineJoin: .round)) }
                }
            }
        }
    }

    /// Körper samt nahem Gerät. Hohe Türme und lange Seile dürfen angeschnitten werden.
    private static func frame(of shapes: [FigureShape]) -> CGRect {
        func bounds(_ include: (FigureTone) -> Bool) -> CGRect {
            let points = shapes.filter { include($0.tone) }.flatMap(\.points)
            guard let first = points.first else { return .null }
            var box = CGRect(x: first.x, y: first.y, width: 0, height: 0)
            for point in points { box = box.union(CGRect(x: point.x, y: point.y, width: 0, height: 0)) }
            return box
        }
        let body = bounds { [.body, .muscle, .secondary, .primary].contains($0) }
        guard !body.isNull else { return CGRect(x: -1, y: -1, width: 2, height: 2) }
        let reach = max(body.width, body.height) * 0.3
        let near = bounds { $0 != .floor }.intersection(body.insetBy(dx: -reach, dy: -reach))
        return near.insetBy(dx: -0.05, dy: -0.05)
    }

    private static func color(_ tone: FigureTone) -> Color {
        switch tone {
        case .body: Palette.figureBody
        case .muscle: Palette.muscle
        case .secondary: Palette.redSoft
        case .primary: Palette.red
        case .gearLight: Palette.gearLight
        case .gear: Palette.gear
        case .gearDark: Palette.gearDark
        case .cable: Palette.cable
        case .floor: Palette.floor
        }
    }
}

extension Palette {
    static let figureBody = dynamic(0xD3D7D5, 0x282D31)
    static let gearLight = dynamic(0x8C9497, 0x8A9298)
    static let gear = dynamic(0x5F676B, 0x6B7378)
    static let gearDark = dynamic(0x3E4548, 0x4A5156)
    static let cable = dynamic(0x2B3134, 0xC9CFD2)
    static let floor = dynamic(0xE8EAE7, 0x14171A)
}
