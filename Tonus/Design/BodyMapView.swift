import SwiftUI
import TonusCore

extension Path {
    init(_ vector: VectorPath) {
        self.init()
        for element in vector.elements {
            switch element {
            case let .move(p): move(to: CGPoint(x: p.x, y: p.y))
            case let .line(p): addLine(to: CGPoint(x: p.x, y: p.y))
            case let .curve(a, b, c): addCurve(to: CGPoint(x: c.x, y: c.y), control1: CGPoint(x: a.x, y: a.y), control2: CGPoint(x: b.x, y: b.y))
            case .close: closeSubpath()
            }
        }
    }
}

/// Einmal aufgebaute Pfade der Körperkarte.
@MainActor
final class BodyArtwork {
    struct Part: Identifiable { let id: Int; let muscle: Muscle?; let isDetail: Bool; let outline: Path; let fibers: Path }
    struct Side { let base: Path; let parts: [Part] }

    static let shared: BodyArtwork? = (try? BodyMap.bundled()).map(BodyArtwork.init)

    let map: BodyMap
    private let sides: [BodySide: Side]
    let mainSides: [Muscle: BodySide]
    var aspect: CGFloat { map.width / map.height }

    init(_ map: BodyMap) {
        self.map = map
        mainSides = Dictionary(uniqueKeysWithValues: Muscle.allCases.compactMap { muscle in map.mainSide(of: muscle).map { (muscle, $0) } })
        sides = Dictionary(uniqueKeysWithValues: BodySide.allCases.map { side in
            (side, Side(base: Path(map[side].base), parts: map[side].parts.enumerated().map { i, part in
                var fibers = Path()
                part.fibers.forEach { fibers.addPath(Path($0)) }
                return Part(id: i, muscle: part.muscle, isDetail: part.isDetail, outline: Path(part.outline), fibers: fibers)
            }))
        })
    }

    subscript(side: BodySide) -> Side { sides[side]! }
}

/// Form in Kartenkoordinaten, passend auf die Fläche skaliert.
private struct ScaledShape: Shape {
    let path: Path
    let width: Double

    func path(in rect: CGRect) -> Path {
        path.applying(CGAffineTransform(scaleX: rect.width / width, y: rect.width / width))
    }
}

/// Anatomische Karte zum Antippen. Ausgewählte Muskeln leuchten in Scheibenrot.
struct BodyMapPicker: View {
    @Binding var selection: Set<Muscle>
    let side: BodySide
    var onTap: ((Muscle) -> Void)?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if let art = BodyArtwork.shared {
            GeometryReader { proxy in
                let scale = proxy.size.width / art.map.width
                ZStack {
                    ScaledShape(path: art[side].base, width: art.map.width).fill(Palette.body, style: FillStyle(eoFill: true))
                    ForEach(art[side].parts) { part in
                        let isOn = part.muscle.map(selection.contains) ?? false
                        ScaledShape(path: part.outline, width: art.map.width)
                            .fill(part.muscle == nil ? (part.isDetail ? Palette.bodyDetail : Palette.body) : (isOn ? Palette.red : Palette.muscle))
                        if part.muscle != nil {
                            ScaledShape(path: part.fibers, width: art.map.width)
                                .stroke(Palette.background.opacity(isOn ? 0.4 : 0.34), lineWidth: max(0.5, scale))
                        }
                    }
                }
                .contentShape(.rect)
                .onTapGesture(coordinateSpace: .local) { point in
                    guard let muscle = art.map.muscle(at: Vec2(point.x / scale, point.y / scale), side: side) else { return }
                    withAnimation(reduceMotion ? nil : .snappy(duration: 0.22)) {
                        if selection.contains(muscle) { selection.remove(muscle) } else { selection.insert(muscle) }
                    }
                    Haptics.plate()
                    onTap?(muscle)
                }
            }
            .aspectRatio(art.aspect, contentMode: .fit)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(side == .front ? "Körper von vorn" : "Körper von hinten")
            .accessibilityValue(selection.isEmpty ? "Keine Muskeln ausgewählt" : [Muscle](selection).summary)
            .accessibilityHint("Die Muskeln lassen sich unten auch als Liste auswählen.")
        }
    }
}

/// Kleine, nicht antippbare Karte. `color` bestimmt die Farbe je Muskel (nil = neutral).
struct BodyMapThumbnail: View {
    var sides: [BodySide] = [.front, .back]
    var showsFibers = false
    let color: (Muscle) -> Color?

    init(sides: [BodySide] = [.front, .back], showsFibers: Bool = false, color: @escaping (Muscle) -> Color?) {
        self.sides = sides; self.showsFibers = showsFibers; self.color = color
    }

    init(muscles: Set<Muscle>, secondary: Set<Muscle> = [], sides: [BodySide] = [.front, .back], showsFibers: Bool = false) {
        self.init(sides: sides, showsFibers: showsFibers) { muscles.contains($0) ? Palette.red : (secondary.contains($0) ? Palette.redSoft : nil) }
    }

    var body: some View {
        if let art = BodyArtwork.shared {
            Canvas { context, size in
                let slot = size.width / CGFloat(sides.count)
                let scale = min(slot / art.map.width, size.height / art.map.height)
                for (i, side) in sides.enumerated() {
                    var layer = context
                    layer.translateBy(x: slot * CGFloat(i) + (slot - art.map.width * scale) / 2, y: (size.height - art.map.height * scale) / 2)
                    layer.scaleBy(x: scale, y: scale)
                    layer.fill(art[side].base, with: .color(Palette.body), style: FillStyle(eoFill: true))
                    for part in art[side].parts {
                        guard let muscle = part.muscle else {
                            if part.isDetail { layer.fill(part.outline, with: .color(Palette.bodyDetail)) }
                            continue
                        }
                        layer.fill(part.outline, with: .color(color(muscle) ?? Palette.muscle))
                        if showsFibers { layer.stroke(part.fibers, with: .color(Palette.background.opacity(0.34)), lineWidth: 1) }
                    }
                }
            }
            .aspectRatio(art.aspect * CGFloat(sides.count), contentMode: .fit)
            .accessibilityHidden(true)
        }
    }
}

/// Sinnvolle Seite(n) für eine Auswahl: nur vorn, nur hinten oder beide.
extension Collection where Element == Muscle {
    @MainActor var bestSides: [BodySide] {
        let sides = Set(compactMap { BodyArtwork.shared?.mainSides[$0] })
        return sides.count == 1 ? Array(sides) : [.front, .back]
    }
}
