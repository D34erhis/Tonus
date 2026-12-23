import SwiftUI
import TonusCore

/// Scheibe auf einer Hantel, von der Seite gesehen.
struct Plate: Identifiable, Equatable {
    let id: String
    let color: Color
    /// Breite in relativen Einheiten.
    var thickness: Double
    /// Höhe im Verhältnis zur größten Scheibe.
    var height: Double
    var label: String?
}

/// Beladene Langhantel. Zeigt in der Ernährung die Hauptnährstoffe und im Training das Gewicht.
struct LoadedBar: View {
    let plates: [Plate]
    /// Breite einer Seite in relativen Einheiten, ab der die Hülse voll ist.
    var capacity: Double
    var minimumThickness: CGFloat = 5

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { proxy in
            let w = proxy.size.width, h = proxy.size.height
            let collar: CGFloat = w * 0.16, sleeve = (w - collar * 2) / 2 - 10
            let total = plates.reduce(0) { $0 + $1.thickness }
            let unit = sleeve / max(capacity, total)
            ZStack {
                // Stange, Hülsen und Bunde
                Capsule().fill(Palette.gearLight).frame(width: w, height: h * 0.075)
                Rectangle().fill(Palette.gearLight).frame(width: collar * 2, height: h * 0.045)
                HStack(spacing: collar * 2 - 7) {
                    RoundedRectangle(cornerRadius: 2).fill(Palette.gear).frame(width: 7, height: h * 0.24)
                    RoundedRectangle(cornerRadius: 2).fill(Palette.gear).frame(width: 7, height: h * 0.24)
                }
                HStack(spacing: collar * 2 + 9) {
                    side(unit: unit, height: h, mirrored: true).frame(width: sleeve, alignment: .trailing)
                    side(unit: unit, height: h, mirrored: false).frame(width: sleeve, alignment: .leading)
                }
            }
            .frame(width: w, height: h)
        }
        .animation(reduceMotion ? nil : .spring(duration: 0.5, bounce: 0.22), value: plates)
        .accessibilityHidden(true)
    }

    private func side(unit: CGFloat, height: CGFloat, mirrored: Bool) -> some View {
        HStack(spacing: 2) {
            ForEach(mirrored ? plates.reversed() : plates) { plate in
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(plate.color)
                    .overlay {
                        if let label = plate.label {
                            Text(label).font(.system(size: 10, weight: .heavy).width(.expanded)).foregroundStyle(.white)
                                .fixedSize().rotationEffect(.degrees(-90))
                        }
                    }
                    .frame(width: max(minimumThickness, plate.thickness * unit - 2), height: height * plate.height)
                    .transition(.move(edge: mirrored ? .leading : .trailing).combined(with: .opacity))
            }
        }
        .frame(height: height)
    }
}

/// Hauptnährstoffe eines Tages oder Lebensmittels als beladene Hantel mit beschrifteten Werten.
struct MacroBar: View {
    let profile: NutrientProfile
    /// Gramm je Seite, bei denen die Hantel voll wirkt (Tag: etwa 420 g).
    var capacity: Double = 430
    var height: CGFloat = 84

    static let macros: [(nutrient: Nutrient, color: Color, height: Double)] = [
        (.protein, Palette.red, 1), (.fat, Palette.blue, 0.92), (.carbs, Palette.yellow, 0.84), (.fiber, Palette.green, 0.66),
    ]

    var body: some View {
        VStack(spacing: 14) {
            LoadedBar(plates: Self.macros.compactMap { macro in
                let grams = profile.amount(macro.nutrient)
                return grams > 0.05 ? Plate(id: macro.nutrient.rawValue, color: macro.color, thickness: grams, height: macro.height) : nil
            }, capacity: capacity)
            .frame(height: height)
            HStack(alignment: .top, spacing: 10) {
                ForEach(Self.macros, id: \.nutrient) { macro in
                    VStack(alignment: .leading, spacing: 3) {
                        RoundedRectangle(cornerRadius: 1.5).fill(macro.color).frame(width: 18, height: 4)
                        Text(grams(macro.nutrient)).font(.figureSmall).lineLimit(1).minimumScaleFactor(0.6)
                            .contentTransition(.numericText())
                        Text(macro.nutrient.title).font(.caption).foregroundStyle(Palette.inkSecondary).lineLimit(1).minimumScaleFactor(0.7)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }

    private func grams(_ nutrient: Nutrient) -> String {
        guard let value = profile[nutrient] else { return "–" }
        return Fmt.number(value, digits: value < 10 ? 1 : 0) + " g"
    }
}

/// Gewicht als Scheiben auf der Langhantel (eine Seite je Hülse).
struct WeightPlatesView: View {
    let total: Double
    let bar: Double
    let available: [Double]

    var body: some View {
        let result = PlateCalculator.perSide(total: total, bar: bar, available: available)
        VStack(spacing: 8) {
            LoadedBar(plates: result.plates.enumerated().map { i, kg in
                Plate(id: "\(i)", color: Self.color(kg), thickness: Self.thickness(kg), height: Self.height(kg), label: kg >= 5 ? Fmt.number(kg, digits: 2) : nil)
            }, capacity: 9, minimumThickness: 7)
            .frame(height: 74)
            Text(text(result)).font(.footnote).foregroundStyle(Palette.inkSecondary)
        }
        .accessibilityElement(children: .combine)
    }

    private func text(_ result: (plates: [Double], rest: Double)) -> String {
        if total < bar { return String(localized: "Leichter als die Stange (\(Fmt.kg(bar)))") }
        if result.plates.isEmpty { return String(localized: "Nur die Stange (\(Fmt.kg(bar)))") }
        let list = result.plates.map { Fmt.number($0, digits: 2) }.joined(separator: " + ")
        let rest = result.rest > 0 ? String(localized: ", \(Fmt.kg(result.rest)) fehlen") : ""
        return String(localized: "Je Seite \(list) kg") + rest
    }

    static func color(_ kg: Double) -> Color {
        switch kg {
        case 25...: Palette.red
        case 20..<25: Palette.blue
        case 15..<20: Palette.yellow
        case 10..<15: Palette.green
        case 5..<10: Palette.gearLight
        default: Palette.gear
        }
    }

    private static func thickness(_ kg: Double) -> Double { kg >= 25 ? 2 : (kg >= 20 ? 1.8 : (kg >= 15 ? 1.6 : (kg >= 10 ? 1.4 : (kg >= 5 ? 1.1 : 0.7)))) }
    private static func height(_ kg: Double) -> Double { kg >= 10 ? 1 : (kg >= 5 ? 0.62 : (kg >= 2.5 ? 0.48 : 0.4)) }
}
