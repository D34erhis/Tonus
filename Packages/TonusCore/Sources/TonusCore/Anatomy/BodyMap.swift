import Foundation

public struct Vec2: Hashable, Sendable {
    public var x: Double
    public var y: Double
    public init(_ x: Double, _ y: Double) { self.x = x; self.y = y }
}

/// Einfacher Vektorpfad (Bewegen, Linie, Bézier, Schließen), unabhängig von der Oberfläche.
public struct VectorPath: Sendable {
    public enum Element: Sendable { case move(Vec2), line(Vec2), curve(Vec2, Vec2, Vec2), close }

    public let elements: [Element]

    /// Liest absolute SVG-Befehle M, L, C und Z.
    public init(svg: String) {
        var elements: [Element] = []
        var command: Character = "M"
        var numbers: [Double] = []
        var token = ""
        func flushToken() { if !token.isEmpty { numbers.append(Double(token) ?? 0); token = "" } }
        func flushCommand() {
            flushToken()
            var i = 0
            func point() -> Vec2 { defer { i += 2 }; return Vec2(numbers[i], numbers[i + 1]) }
            switch command {
            case "M": while i + 1 < numbers.count { elements.append(.move(point())) }
            case "L": while i + 1 < numbers.count { elements.append(.line(point())) }
            case "C": while i + 5 < numbers.count { elements.append(.curve(point(), point(), point())) }
            default: break
            }
            numbers.removeAll(keepingCapacity: true)
        }
        for ch in svg {
            switch ch {
            case "M", "L", "C": flushCommand(); command = ch
            case "Z": flushCommand(); elements.append(.close); command = "Z"
            case " ", ",": flushToken()
            default: token.append(ch)
            }
        }
        flushCommand()
        self.elements = elements
    }

    /// Eckpunkte des ersten geschlossenen Zugs, Kurven fein unterteilt.
    public var polygon: [Vec2] {
        var points: [Vec2] = []
        for element in elements {
            switch element {
            case let .move(p), let .line(p): points.append(p)
            case let .curve(a, b, c):
                guard let s = points.last else { continue }
                for i in 1 ... 8 {
                    let t = Double(i) / 8, u = 1 - t
                    points.append(Vec2(u * u * u * s.x + 3 * u * u * t * a.x + 3 * u * t * t * b.x + t * t * t * c.x,
                                       u * u * u * s.y + 3 * u * u * t * a.y + 3 * u * t * t * b.y + t * t * t * c.y))
                }
            case .close: return points
            }
        }
        return points
    }
}

public enum BodySide: String, CaseIterable, Sendable, Identifiable {
    case front, back

    public var id: String { rawValue }
    public var title: String { self == .front ? L("Vorne") : L("Hinten") }
}

/// Eigene anatomische Darstellung mit wählbaren Muskelregionen (erzeugt mit tools/build_bodymap.py).
public struct BodyMap: Sendable {
    public struct Part: Sendable {
        /// nil bei neutralen Details wie Knie und Ellbogen.
        public let muscle: Muscle?
        /// Neutrale Fläche, die sich leicht vom Körper abhebt.
        public let isDetail: Bool
        public let outline: VectorPath
        public let fibers: [VectorPath]
        let polygon: [Vec2]
    }

    public struct Side: Sendable {
        public let base: VectorPath
        public let parts: [Part]
    }

    public let width: Double
    public let height: Double
    public let front: Side
    public let back: Side

    public static func bundled() throws -> BodyMap {
        struct File: Decodable {
            struct Part: Decodable { let m: String; let d: String; let f: [String] }
            struct Side: Decodable { let base: String; let parts: [Part] }
            let width: Double, height: Double
            let front: Side, back: Side
        }
        guard let url = Bundle.module.url(forResource: "bodymap", withExtension: "json") else { throw CocoaError(.fileNoSuchFile) }
        let file = try JSONDecoder().decode(File.self, from: Data(contentsOf: url))
        func side(_ side: File.Side) -> Side {
            Side(base: VectorPath(svg: side.base), parts: side.parts.map { part in
                let outline = VectorPath(svg: part.d)
                return Part(muscle: Muscle(rawValue: part.m), isDetail: part.m.hasPrefix("d:"), outline: outline, fibers: part.f.map(VectorPath.init(svg:)), polygon: outline.polygon)
            })
        }
        return BodyMap(width: file.width, height: file.height, front: side(file.front), back: side(file.back))
    }

    public subscript(side: BodySide) -> Side { side == .front ? front : back }

    /// Muskeln, die auf dieser Seite zu sehen sind.
    public func muscles(on side: BodySide) -> Set<Muscle> { Set(self[side].parts.compactMap(\.muscle)) }

    /// Seite, auf der ein Muskel am größten zu sehen ist.
    public func mainSide(of muscle: Muscle) -> BodySide? {
        func area(_ side: BodySide) -> Double { self[side].parts.filter { $0.muscle == muscle }.reduce(0) { $0 + Self.area($1.polygon) } }
        let a = area(.front), b = area(.back)
        return a == 0 && b == 0 ? nil : (a >= b ? .front : .back)
    }

    static func area(_ polygon: [Vec2]) -> Double {
        guard var last = polygon.last else { return 0 }
        var sum = 0.0
        for point in polygon { sum += last.x * point.y - point.x * last.y; last = point }
        return abs(sum) / 2
    }

    /// Muskel unter dem Finger. Knapp danebengetippt zählt der nächste innerhalb von `tolerance`.
    public func muscle(at point: Vec2, side: BodySide, tolerance: Double = 14) -> Muscle? {
        var best: (Muscle, Double)?
        for part in self[side].parts {
            guard let muscle = part.muscle else { continue }
            if Self.contains(part.polygon, point) { return muscle }
            let distance = Self.distance(part.polygon, point)
            if distance <= tolerance, distance < best?.1 ?? .infinity { best = (muscle, distance) }
        }
        return best?.0
    }

    static func contains(_ polygon: [Vec2], _ p: Vec2) -> Bool {
        var inside = false
        var j = polygon.count - 1
        for i in polygon.indices {
            let a = polygon[i], b = polygon[j]
            if (a.y > p.y) != (b.y > p.y), p.x < (b.x - a.x) * (p.y - a.y) / (b.y - a.y) + a.x { inside.toggle() }
            j = i
        }
        return inside
    }

    static func distance(_ polygon: [Vec2], _ p: Vec2) -> Double {
        var best = Double.infinity
        var j = polygon.count - 1
        for i in polygon.indices {
            let a = polygon[j], b = polygon[i]
            let dx = b.x - a.x, dy = b.y - a.y
            let t = max(0, min(1, ((p.x - a.x) * dx + (p.y - a.y) * dy) / max(dx * dx + dy * dy, 1e-9)))
            best = min(best, hypot(p.x - a.x - t * dx, p.y - a.y - t * dy))
            j = i
        }
        return best
    }
}
