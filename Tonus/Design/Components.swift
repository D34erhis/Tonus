import SwiftUI
import TonusCore

// MARK: Knöpfe

/// Hauptaktion eines Bildschirms, höchstens einmal sichtbar.
struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.body, weight: .semibold))
            .frame(maxWidth: .infinity, minHeight: 54)
            .padding(.horizontal, 16)
            .foregroundStyle(Palette.onInk)
            .background(Palette.ink.opacity(isEnabled ? 1 : 0.35), in: .rect(cornerRadius: 16, style: .continuous))
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.snappy(duration: 0.15), value: configuration.isPressed)
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    var fullWidth = true
    /// Neben einem Hauptknopf: gleiche Höhe und Rundung.
    var isBesidePrimary = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.body, weight: .medium))
            .frame(maxWidth: fullWidth ? .infinity : nil, minHeight: isBesidePrimary ? 54 : 46)
            .padding(.horizontal, 16)
            .foregroundStyle(Palette.ink)
            .background(Palette.control, in: .rect(cornerRadius: isBesidePrimary ? 16 : 14, style: .continuous))
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

extension ButtonStyle where Self == PrimaryButtonStyle {
    static var primary: PrimaryButtonStyle { PrimaryButtonStyle() }
}

extension ButtonStyle where Self == SecondaryButtonStyle {
    static var secondary: SecondaryButtonStyle { SecondaryButtonStyle() }
    static var secondaryCompact: SecondaryButtonStyle { SecondaryButtonStyle(fullWidth: false) }
    static func besidePrimary(fullWidth: Bool = false) -> SecondaryButtonStyle { SecondaryButtonStyle(fullWidth: fullWidth, isBesidePrimary: true) }
}

/// Rückmeldung für antippbare Zeilen ohne eigene Fläche.
struct RowButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .contentShape(.rect)
            .opacity(configuration.isPressed ? 0.55 : 1)
    }
}

extension ButtonStyle where Self == RowButtonStyle {
    static var row: RowButtonStyle { RowButtonStyle() }
}

// MARK: Aufbau

/// Abschnitt mit Überschrift. Bewusst ohne Kasten: Weißraum gliedert.
struct Block<Content: View, Accessory: View>: View {
    let title: Text
    @ViewBuilder var accessory: Accessory
    @ViewBuilder var content: Content

    init(_ title: LocalizedStringKey, @ViewBuilder accessory: () -> Accessory, @ViewBuilder content: () -> Content) {
        self.init(text: Text(title), accessory: accessory, content: content)
    }

    /// Für Namen, die der Nutzer selbst vergeben hat.
    init(verbatim title: String, @ViewBuilder accessory: () -> Accessory, @ViewBuilder content: () -> Content) {
        self.init(text: Text(verbatim: title), accessory: accessory, content: content)
    }

    private init(text: Text, accessory: () -> Accessory, content: () -> Content) {
        title = text
        self.accessory = accessory()
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                title.font(.blockTitle).foregroundStyle(Palette.ink)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 12)
                accessory.font(.subheadline).foregroundStyle(Palette.inkSecondary)
            }
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

extension Block where Accessory == EmptyView {
    init(_ title: LocalizedStringKey, @ViewBuilder content: () -> Content) {
        self.init(title, accessory: { EmptyView() }, content: content)
    }

    init(verbatim title: String, @ViewBuilder content: () -> Content) {
        self.init(verbatim: title, accessory: { EmptyView() }, content: content)
    }
}

extension Text {
    /// Für Sätze, die über mehrere Zeilen laufen. Texte mit bekannter Sprache trennt iOS am Zeilenende nach Silben, rechnet
    /// den Trennstrich aber nicht in die Breite ein. Dann passt der Text nicht in seine eigene Fläche und endet mit „…“.
    /// Fertig übersetzter Text ohne Sprachangabe wird nicht getrennt und ist immer vollständig zu sehen.
    init(unhyphenated key: String.LocalizationValue) { self.init(verbatim: String(localized: key)) }
}

/// Erklärung unter einem Listenabschnitt.
struct SectionNote: View {
    private let text: Text

    init(_ key: String.LocalizationValue) { text = Text(unhyphenated: key) }
    init(verbatim string: String) { text = Text(verbatim: string) }

    var body: some View { text.fixedSize(horizontal: false, vertical: true) }
}

struct Hairline: View {
    @Environment(\.displayScale) private var displayScale

    var body: some View { Rectangle().fill(Palette.line).frame(height: 1 / max(1, displayScale)).accessibilityHidden(true) }
}

/// Überschrift, die lange deutsche Wörter nicht zerreißt: Die Schrift schrumpft nur so weit,
/// bis das längste Wort in die Zeile passt. Folgt der Textgröße des Systems.
struct FittingTitle: View {
    let text: String
    /// Größe bei Standardeinstellung.
    var size: CGFloat = 34
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var width: CGFloat = 353

    init(_ text: String, size: CGFloat = 34) { self.text = text; self.size = size }

    var body: some View {
        Text(text)
            .font(.system(size: fitted, weight: .heavy).width(.expanded))
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(GeometryReader { proxy in Color.clear.onChange(of: proxy.size.width, initial: true) { _, new in width = new } })
            .accessibilityAddTraits(.isHeader)
    }

    private var fitted: CGFloat {
        let scaled = UIFontMetrics(forTextStyle: .largeTitle).scaledValue(for: size, compatibleWith: UITraitCollection(preferredContentSizeCategory: UIContentSizeCategory(typeSize)))
        let font = UIFont.systemFont(ofSize: scaled, weight: .heavy, width: .expanded)
        let longest = text.split(whereSeparator: { $0 == " " || $0 == "\n" }).map { NSAttributedString(string: String($0), attributes: [.font: font]).size().width }.max() ?? 0
        return longest > width && width > 0 ? max(17, (scaled * width / longest).rounded(.down)) : scaled
    }
}

/// Fläche für ein hervorgehobenes Objekt.
struct Panel: ViewModifier {
    var radius: CGFloat = 24
    var padding: CGFloat = 18

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Palette.surface, in: .rect(cornerRadius: radius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(Palette.line, lineWidth: 0.5))
    }
}

extension View {
    func panel(radius: CGFloat = 24, padding: CGFloat = 18) -> some View { modifier(Panel(radius: radius, padding: padding)) }

    /// Standardhintergrund eines Bildschirms.
    func page() -> some View { background(Palette.background.ignoresSafeArea()) }

    /// Große Leiste am unteren Rand mit der Hauptaktion. Sie ersetzt auf Unterseiten die Reiterleiste,
    /// damit nie zwei Leisten übereinanderliegen.
    func bottomBar<Bar: View>(@ViewBuilder _ bar: () -> Bar) -> some View {
        let content = bar()
        return safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 10) { content }
                .padding(.horizontal, Space.page)
                .padding(.top, 12)
                .padding(.bottom, 8)
                .frame(maxWidth: .infinity)
                .background { EdgeFade(edge: .bottom) }
        }
        .toolbar(.hidden, for: .tabBar)
    }

    /// Reiter ohne Navigationsleiste: Der Titel steht im Inhalt, die Statusleiste bleibt beim Scrollen lesbar.
    func rootPage(_ title: LocalizedStringKey) -> some View {
        page()
            .navigationTitle(title)
            .toolbar(.hidden, for: .navigationBar)
            .overlay(alignment: .top) { EdgeFade(edge: .top).frame(height: 0) }
    }
}

/// Seitenfarbe mit weichem Übergang: Der Inhalt läuft am Rand aus, statt an einer Kante zu enden.
struct EdgeFade: View {
    let edge: VerticalEdge
    private static let length: CGFloat = 22

    var body: some View {
        let colors = [Palette.background, Palette.background.opacity(0)]
        VStack(spacing: 0) {
            if edge == .top { Palette.background }
            LinearGradient(colors: edge == .top ? colors : colors.reversed(), startPoint: .top, endPoint: .bottom)
                .frame(height: Self.length)
                .allowsHitTesting(false)
            if edge == .bottom { Palette.background }
        }
        .padding(edge == .top ? .bottom : .top, -Self.length)
        .ignoresSafeArea(edges: edge == .top ? .top : .bottom)
        .accessibilityHidden(true)
    }
}

/// Kopf eines Reiters. Scrollt mit und steht auf allen Reitern auf gleicher Höhe.
struct TabTitle: View {
    let title: LocalizedStringKey

    init(_ title: LocalizedStringKey) { self.title = title }

    var body: some View {
        Text(title).font(.screenTitle).foregroundStyle(Palette.ink)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
    }
}

// MARK: Bausteine

struct Chip: View {
    let title: String
    var symbol: String?
    var isOn: Bool
    var action: () -> Void

    var body: some View {
        Button {
            Haptics.tap()
            action()
        } label: {
            HStack(spacing: 6) {
                if let symbol { Image(systemName: symbol).imageScale(.small) }
                Text(title)
            }
            .font(.system(.subheadline, weight: isOn ? .semibold : .regular))
            .padding(.horizontal, 14)
            .frame(minHeight: 42)
            .foregroundStyle(isOn ? Palette.onInk : Palette.ink)
            .background(isOn ? Palette.ink : Palette.control, in: .capsule)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

/// Ordnet Elemente fortlaufend an und bricht in neue Zeilen um.
struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(width: proposal.width ?? .infinity, subviews: subviews)
        var widest: CGFloat = 0
        for row in rows {
            var width = spacing * CGFloat(max(0, row.items.count - 1))
            for item in row.items { width += item.size.width }
            widest = max(widest, width)
        }
        let height: CGFloat = rows.last.map { $0.y + $0.height } ?? 0
        return CGSize(width: min(widest, proposal.width ?? widest), height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for row in arrange(width: bounds.width, subviews: subviews) {
            var x = bounds.minX
            for item in row.items {
                subviews[item.index].place(at: CGPoint(x: x, y: bounds.minY + row.y), proposal: ProposedViewSize(item.size))
                x += item.size.width + spacing
            }
        }
    }

    private struct Row { var y: CGFloat; var height: CGFloat = 0; var items: [(index: Int, size: CGSize)] = [] }

    private func arrange(width: CGFloat, subviews: Subviews) -> [Row] {
        var rows = [Row(y: 0)]
        var x: CGFloat = 0
        for index in subviews.indices {
            var size = subviews[index].sizeThatFits(.unspecified)
            size.width = min(size.width, width)
            // Halber Punkt Spielraum: Beim Anordnen ist die Breite gerundet, sonst bricht die längste Zeile doch noch um.
            if x > 0, x + size.width > width + 0.5 {
                let last = rows[rows.count - 1]
                rows.append(Row(y: last.y + last.height + spacing))
                x = 0
            }
            rows[rows.count - 1].items.append((index, size))
            rows[rows.count - 1].height = max(rows[rows.count - 1].height, size.height)
            x += size.width + spacing
        }
        return rows
    }
}

/// Zahl mit Bezeichnung darunter.
struct Figure: View {
    let value: String
    let label: LocalizedStringKey
    var tint: Color = Palette.ink

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).font(.figureMedium).foregroundStyle(tint).lineLimit(1).minimumScaleFactor(0.6)
                .contentTransition(.numericText())
            Text(label).font(.footnote).foregroundStyle(Palette.inkSecondary).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// Leerer Zustand mit einer klaren nächsten Handlung.
struct EmptyHint: View {
    let title: LocalizedStringKey
    let text: String.LocalizationValue
    var actionTitle: LocalizedStringKey?
    var action: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.system(.body, weight: .semibold))
            Text(unhyphenated: text).font(.subheadline).foregroundStyle(Palette.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
            if let actionTitle, let action {
                Button(actionTitle, action: action).buttonStyle(.secondaryCompact).padding(.top, 4)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Zeile mit Titel, Erklärung und Pfeil.
struct LinkRow: View {
    let title: String
    var detail: String?
    var symbol: String?
    var value: String?

    var body: some View {
        HStack(spacing: 14) {
            if let symbol {
                Image(systemName: symbol).font(.body).foregroundStyle(Palette.ink).frame(width: 26)
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.body).foregroundStyle(Palette.ink)
                if let detail { Text(detail).font(.footnote).foregroundStyle(Palette.inkSecondary).lineLimit(2) }
            }
            Spacer(minLength: 8)
            if let value { Text(value).font(.subheadline).foregroundStyle(Palette.inkSecondary) }
            Image(systemName: "chevron.right").font(.system(.footnote, weight: .semibold)).foregroundStyle(Palette.inkTertiary)
                .accessibilityHidden(true)
        }
        .padding(.vertical, 10)
        .contentShape(.rect)
    }
}

/// Plus und Minus mit Wiederholung bei langem Druck.
struct StepButtons: View {
    var onStep: (Int) -> Void

    var body: some View {
        HStack(spacing: 8) {
            button("minus", -1, label: "Weniger")
            button("plus", 1, label: "Mehr")
        }
    }

    private func button(_ symbol: String, _ direction: Int, label: LocalizedStringKey) -> some View {
        Button {
            Haptics.tap()
            onStep(direction)
        } label: {
            Image(systemName: symbol).font(.system(.body, weight: .bold))
                .frame(width: 46, height: 46)
                .background(Palette.control, in: .circle)
                .foregroundStyle(Palette.ink)
        }
        .buttonRepeatBehavior(.enabled)
        .accessibilityLabel(label)
    }
}

/// Zahl eingeben: Tippen öffnet die Tastatur, Komma und Punkt werden verstanden.
struct NumberField: View {
    let placeholder: String
    @Binding var value: Double?
    var digits = 1
    var alignment: TextAlignment = .trailing
    /// Ziffernblöcke haben keine Taste zum Schließen. Formulare mit eigener Leiste über der Tastatur lassen diese weg.
    var hasDoneKey = true

    @State private var text = ""
    @FocusState private var focused: Bool

    var body: some View {
        TextField(placeholder, text: $text)
            .keyboardType(digits == 0 ? .numberPad : .decimalPad)
            .multilineTextAlignment(alignment)
            .focused($focused)
            .onAppear { text = render(value) }
            .onChange(of: value) { _, new in if !focused || (new != nil && Self.parse(text) != new) { text = render(new) } }
            .onChange(of: text) { _, new in if focused { value = Self.parse(new) } }
            .onChange(of: focused) { _, now in if !now { text = render(value) } }
            .toolbar {
                if focused, hasDoneKey {
                    ToolbarItemGroup(placement: .keyboard) {
                        Spacer()
                        Button("Fertig") { focused = false }.font(.system(.body, weight: .semibold))
                    }
                }
            }
    }

    private func render(_ value: Double?) -> String { value.map { Fmt.number($0, digits: digits).replacingOccurrences(of: ".", with: "") } ?? "" }

    static func parse(_ text: String) -> Double? {
        Double(text.replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespaces)).flatMap { $0.isFinite && $0 >= 0 ? $0 : nil }
    }
}

@MainActor
enum Keyboard {
    static func dismiss() {
        #if canImport(ObjectiveC)
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        #endif
    }

    /// Markiert eine angetippte Zahl ganz, damit die erste neue Ziffer sie ersetzt.
    static func selectNumber(in object: Any?) {
        #if canImport(ObjectiveC)
        guard let field = object as? UITextField, field.keyboardType == .decimalPad || field.keyboardType == .numberPad else { return }
        // Erst im nächsten Schritt, sonst setzt das Antippen die Schreibmarke danach wieder um.
        Task { field.selectedTextRange = field.textRange(from: field.beginningOfDocument, to: field.endOfDocument) }
        #endif
    }
}

/// Kurze Mitteilung am unteren Rand.
struct Toast: Equatable {
    /// Unterscheidet zwei gleichlautende Mitteilungen nacheinander.
    let id = UUID()
    let text: String
}

/// Schmaler Fortschrittsbalken in einer Scheibenfarbe.
struct Meter: View {
    let share: Double
    var tint: Color = Palette.ink
    var height: CGFloat = 6
    /// Bereich, der als angemessen gilt (Anteile), wird hinterlegt.
    var band: ClosedRange<Double>?

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            ZStack(alignment: .leading) {
                Capsule().fill(Palette.control)
                if let band {
                    Capsule().fill(tint.opacity(0.22))
                        .frame(width: width * min(1, band.upperBound - band.lowerBound))
                        .offset(x: width * min(1, band.lowerBound))
                }
                Capsule().fill(tint).frame(width: max(share > 0 ? height : 0, width * min(1, max(0, share))))
            }
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }
}
