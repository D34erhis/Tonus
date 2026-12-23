import Charts
import SwiftUI
import TonusCore

/// Säulen je Tag oder Woche. Berühren zeigt den genauen Wert.
struct ColumnChart: View {
    struct Column: Identifiable, Equatable {
        let id: Int
        /// Kurz unter der Achse, z. B. „12. Okt.“ oder „Mo“.
        let label: String
        /// Ausführlich in der Kopfzeile, z. B. „Woche ab 12. Okt.“
        let title: String
        let value: Double?
    }

    let columns: [Column]
    let unit: LocalizedStringKey
    var tint: Color = Palette.red
    /// Waagerechte Orientierungslinie mit Beschriftung.
    var guide: (value: Double, label: String)?
    /// Jede wievielte Beschriftung erscheint.
    var labelStride = 1
    var height: CGFloat = 170
    let format: (Double) -> String

    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var touched: String?

    private var shown: Column? { touched.flatMap { key in columns.first { String($0.id) == key } } ?? columns.last }

    /// Säule zu einem Achsenwert, falls sie eine Beschriftung bekommt.
    private func labelled(_ key: String?) -> Column? {
        // Sehr große Schrift braucht den doppelten Abstand.
        let stride = typeSize.isAccessibilitySize ? labelStride * 2 : labelStride
        guard let index = columns.firstIndex(where: { String($0.id) == key }), (columns.count - 1 - index) % stride == 0 else { return nil }
        return columns[index]
    }

    /// Am rechten Rand ist mittig kein Platz, iOS würde die letzte Beschriftung kürzen.
    private func anchor(of column: Column) -> UnitPoint { labelStride > 1 && column.id == columns.last?.id ? .topTrailing : .top }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let shown {
                VStack(alignment: .leading, spacing: 1) {
                    Text(shown.value.map(format) ?? "–").font(.figureMedium).contentTransition(.numericText())
                    Text(shown.title).font(.footnote).foregroundStyle(Palette.inkSecondary)
                }
                .accessibilityElement(children: .combine)
            }
            Chart {
                ForEach(columns) { column in
                    BarMark(x: .value("Zeitraum", String(column.id)), y: .value("Wert", column.value ?? 0), width: .ratio(columns.count > 12 ? 0.6 : 0.5))
                        .cornerRadius(4)
                        .foregroundStyle(tint.opacity(column == shown ? 1 : 0.42))
                        .accessibilityLabel(column.title)
                        .accessibilityValue(column.value.map(format) ?? "Keine Daten")
                }
                if let guide {
                    RuleMark(y: .value("Orientierung", guide.value))
                        .foregroundStyle(Palette.inkSecondary)
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 4]))
                        .annotation(position: .top, alignment: .trailing, spacing: 2) { Text(guide.label).font(.caption2).foregroundStyle(Palette.inkSecondary) }
                }
            }
            .chartXSelection(value: $touched)
            .chartXAxis {
                AxisMarks { value in
                    if let column = labelled(value.as(String.self)) {
                        AxisValueLabel(anchor: anchor(of: column)) { AxisText(column.label) }
                    }
                }
            }
            .chartYAxis {
                AxisMarks(position: .trailing, values: .automatic(desiredCount: 3)) { value in
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5)).foregroundStyle(Palette.line)
                    AxisValueLabel { if let number = value.as(Double.self) { AxisText(Fmt.number(number)) } }
                }
            }
            .frame(height: height)
            Text(unit).font(.caption).foregroundStyle(Palette.inkTertiary)
        }
    }
}

/// Beschriftung an einer Achse, Zahlen immer deutsch und nie gekürzt.
private struct AxisText: View {
    let text: String

    init(_ text: String) { self.text = text }

    var body: some View { Text(text).font(.caption2).foregroundStyle(Palette.inkSecondary).fixedSize() }
}

/// Verlauf eines Werts über die Zeit.
struct SeriesChart: View {
    let points: [SeriesPoint]
    var tint: Color = Palette.red
    var height: CGFloat = 200
    let format: (Double) -> String

    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var touched: Date?

    private var shown: SeriesPoint? {
        guard let touched else { return points.last }
        return points.min { abs($0.day.date().timeIntervalSince(touched)) < abs($1.day.date().timeIntervalSince(touched)) }
    }

    /// Bis zu vier gleichmäßig verteilte Tage. Die äußeren Beschriftungen stehen bündig nach innen.
    private var ticks: [Date] {
        guard let first = points.first?.day, let last = points.last?.day, first < last else { return points.prefix(1).map { $0.day.date() } }
        let days = first.days(until: last), count = min(typeSize.isAccessibilitySize ? 2 : 4, days + 1)
        return (0 ..< count).map { first.adding(days: days * $0 / (count - 1)).date() }
    }

    private func anchor(of index: Int) -> UnitPoint {
        if index == 0 { return .topLeading }
        return index == ticks.count - 1 ? .topTrailing : .top
    }

    /// Achse mit etwas Luft, bewusst nicht ab null: Es geht um die Veränderung.
    private var domain: ClosedRange<Double> {
        let values = points.map(\.value)
        let low = values.min() ?? 0, high = values.max() ?? 1
        let margin = max((high - low) * 0.25, high * 0.05, 0.5)
        return max(0, low - margin) ... high + margin
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let shown {
                VStack(alignment: .leading, spacing: 1) {
                    Text(format(shown.value)).font(.figureLarge).contentTransition(.numericText())
                    Text(DateText.year(shown.day)).font(.footnote).foregroundStyle(Palette.inkSecondary)
                }
                .accessibilityElement(children: .combine)
            }
            Chart {
                ForEach(points) { point in
                    LineMark(x: .value("Tag", point.day.date()), y: .value("Wert", point.value))
                        .interpolationMethod(.monotone)
                        .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                        .foregroundStyle(tint)
                }
                if let shown {
                    if touched != nil { RuleMark(x: .value("Tag", shown.day.date())).foregroundStyle(Palette.line).lineStyle(StrokeStyle(lineWidth: 1)) }
                    PointMark(x: .value("Tag", shown.day.date()), y: .value("Wert", shown.value))
                        .symbol {
                            Circle().fill(tint).frame(width: 10, height: 10).overlay(Circle().stroke(Palette.background, lineWidth: 2))
                        }
                }
            }
            .chartXSelection(value: $touched)
            .chartYScale(domain: domain)
            // Luft an den Seiten, damit der letzte Punkt nicht an die Zahlen der Achse stößt.
            .chartXScale(range: .plotDimension(padding: 8))
            .chartXAxis {
                AxisMarks(values: ticks) { value in
                    if let date = value.as(Date.self) {
                        AxisValueLabel(anchor: anchor(of: value.index)) { AxisText(DateText.short(DayKey(date))) }
                    }
                }
            }
            .chartYAxis {
                AxisMarks(position: .trailing, values: .automatic(desiredCount: 4)) { value in
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5)).foregroundStyle(Palette.line)
                    AxisValueLabel { if let number = value.as(Double.self) { AxisText(Fmt.number(number)) } }
                }
            }
            .frame(height: height)
        }
    }
}

/// Sätze je Muskel und Woche mit hinterlegtem Orientierungsbereich. Zeigt zuerst die größten Werte.
struct MuscleSetsChart: View {
    let sets: [Muscle: Double]
    let rules: TrainingRules
    /// Auch Muskeln ohne Sätze zeigen.
    var includesEmpty = false
    var limit = 8
    @State private var showsAll = false

    var body: some View {
        let muscles = TrainingVolume.muscles.filter { (sets[$0] ?? 0) >= 0.25 || (includesEmpty && ![.wrists, .deepCore, .hipFlexors].contains($0)) }.sorted { (sets[$0] ?? 0) > (sets[$1] ?? 0) }
        let shown = showsAll ? muscles : Array(muscles.prefix(limit))
        let scale = max(muscles.map { max(sets[$0] ?? 0, Double(rules.weeklySets(for: $0).upperBound)) }.max() ?? 1, 1)
        VStack(alignment: .leading, spacing: 12) {
            ForEach(shown) { row($0, scale: scale) }
            if muscles.count > limit {
                Button(showsAll ? "Weniger anzeigen" : "Alle \(muscles.count) Muskeln anzeigen") { withAnimation(.snappy) { showsAll.toggle() } }
                    .font(.system(.subheadline, weight: .medium)).foregroundStyle(Palette.ink).frame(minHeight: 44)
            }
            Text(unhyphenated: "Der helle Bereich zeigt, was für dein Level üblich ist. Mehr Umfang passt in längere oder zusätzliche Einheiten, Fortschritte machst du auch mit weniger.").font(.footnote).foregroundStyle(Palette.inkSecondary)
        }
    }

    private func row(_ muscle: Muscle, scale: Double) -> some View {
        let count = sets[muscle] ?? 0, range = rules.weeklySets(for: muscle)
        return HStack(spacing: 12) {
            Text(TrainingVolume.title(muscle)).font(.subheadline).lineLimit(1).minimumScaleFactor(0.8).frame(width: 128, alignment: .leading)
            Meter(share: count / scale, tint: Palette.red, height: 8, band: Double(range.lowerBound) / scale ... Double(range.upperBound) / scale)
            Text(Fmt.number(count, digits: 1)).font(.system(.subheadline, weight: .semibold)).monospacedDigit().frame(width: 38, alignment: .trailing)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(TrainingVolume.title(muscle))
        .accessibilityValue("\(Fmt.number(count)) Sätze, üblich sind \(range.lowerBound) bis \(range.upperBound)")
    }
}

/// Trainingswoche als beladene Stange: jede Einheit legt eine Scheibe auf.
struct WeekBar: View {
    struct Day: Identifiable, Equatable {
        enum State: Equatable {
            /// Anteil am größten Trainingstag der Woche, 0 bis 1.
            case trained(Double)
            case planned
            case free
        }

        let number: Int
        let state: State
        let isToday: Bool
        var id: Int { number }
    }

    let days: [Day]

    var body: some View {
        VStack(spacing: 8) {
            ZStack {
                Capsule().fill(Palette.gearLight.opacity(0.7)).frame(height: 5)
                HStack(spacing: 0) {
                    ForEach(days) { day in
                        plate(day).frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
            }
            .frame(height: 64)
            HStack(spacing: 0) {
                ForEach(days) { day in
                    Text(DateText.weekday(day.number)).font(.system(.footnote, weight: day.isToday ? .bold : .regular))
                        .foregroundStyle(day.isToday ? Palette.ink : Palette.inkSecondary)
                        .frame(maxWidth: .infinity)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Trainingswoche")
        .accessibilityValue(days.compactMap { day in
            switch day.state {
            case .trained: "\(DateText.weekdayName(day.number)) trainiert"
            case .planned: "\(DateText.weekdayName(day.number)) geplant"
            case .free: nil
            }
        }.joined(separator: ", "))
    }

    @ViewBuilder
    private func plate(_ day: Day) -> some View {
        switch day.state {
        case let .trained(share):
            RoundedRectangle(cornerRadius: 5, style: .continuous).fill(Palette.red).frame(width: 15, height: 30 + 34 * share)
        case .planned:
            RoundedRectangle(cornerRadius: 5, style: .continuous).fill(Palette.background)
                .overlay(RoundedRectangle(cornerRadius: 5, style: .continuous).strokeBorder(Palette.inkTertiary, style: StrokeStyle(lineWidth: 1.5, dash: [3, 3])))
                .frame(width: 15, height: 44)
        case .free: Color.clear
        }
    }
}
