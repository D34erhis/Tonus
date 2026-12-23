import SwiftUI
import TonusCore
import UIKit

/// Farben. Die Oberfläche bleibt einfarbig wie Eisen und Magnesia; Farbe trägt immer Bedeutung
/// und stammt von den genormten Hantelscheiben: 25 kg rot, 20 kg blau, 15 kg gelb, 10 kg grün.
enum Palette {
    static let background = dynamic(0xF6F7F5, 0x000000)
    static let surface = dynamic(0xFFFFFF, 0x14171A)
    static let control = dynamic(0xE9ECE8, 0x22272A)
    static let line = dynamic(0xDADEDA, 0x2B3135)
    static let ink = dynamic(0x13181A, 0xF2F5F3)
    static let inkSecondary = dynamic(0x586165, 0xA2ABAF)
    static let inkTertiary = dynamic(0x868F93, 0x727B80)
    static let onInk = dynamic(0xFFFFFF, 0x000000)

    /// Arbeitende Muskeln, Training, Eiweiß.
    static let red = dynamic(0xD8301F, 0xE8432F)
    /// Erholung, Schlaf, Wasser, Fett.
    static let blue = dynamic(0x1F62D0, 0x4A86EE)
    /// Energie, Kohlenhydrate.
    static let yellow = dynamic(0xE3A000, 0xE9AE2C)
    /// Geschafft, Ballaststoffe.
    static let green = dynamic(0x1E9150, 0x23A562)

    static let redSoft = dynamic(0xE99A90, 0x8E3F38)

    // Körperkarte und Figur
    static let body = dynamic(0xDDE0DE, 0x1F2427)
    static let bodyDetail = dynamic(0xCCD1CF, 0x2C3236)
    static let muscle = dynamic(0xAAB1B1, 0x434A50)

    static func dynamic(_ light: UInt32, _ dark: UInt32) -> Color {
        Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? UIColor(hex: dark) : UIColor(hex: light) })
    }
}

extension UIColor {
    convenience init(hex: UInt32) {
        self.init(red: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }
}

/// Schrift: die breite SF Pro wie die gegossenen Ziffern auf Hantelscheiben, für Titel und Zahlen.
extension Font {
    static let screenTitle = Font.system(.largeTitle, weight: .heavy).width(.expanded)
    static let blockTitle = Font.system(.title3, weight: .bold).width(.expanded)
    static let heroTitle = Font.system(.title, weight: .heavy).width(.expanded)
    static let figureLarge = Font.system(.largeTitle, weight: .heavy).width(.expanded).monospacedDigit()
    static let figureMedium = Font.system(.title2, weight: .bold).width(.expanded).monospacedDigit()
    static let figureSmall = Font.system(.headline, weight: .bold).width(.expanded).monospacedDigit()
}

enum Space {
    static let page: CGFloat = 20
    static let block: CGFloat = 36
    static let row: CGFloat = 14
}

@MainActor
enum Haptics {
    static func tap() { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
    /// Wie eine Scheibe, die auf die Hantel rutscht.
    static func plate() { UIImpactFeedbackGenerator(style: .rigid).impactOccurred(intensity: 0.9) }
    static func success() { UINotificationFeedbackGenerator().notificationOccurred(.success) }
    static func warning() { UINotificationFeedbackGenerator().notificationOccurred(.warning) }
}

extension Muscle {
    static let displayOrder: [Muscle] = allCases
}

extension FoodCategory {
    var symbol: String {
        switch self {
        case .obst: "apple.logo"
        case .gemuese: "carrot"
        case .kartoffeln: "oval.portrait"
        case .brot: "birthday.cake"
        case .getreide: "laurel.leading"
        case .milch: "mug"
        case .kaese: "triangle"
        case .ei: "oval"
        case .fleisch, .wurst: "fork.knife"
        case .fisch: "fish"
        case .huelsenfruechte: "circle.grid.2x1"
        case .nuesse: "circle.hexagongrid"
        case .fette: "drop"
        case .suess: "birthday.cake"
        case .snacks: "popcorn"
        case .gerichte: "fork.knife"
        case .suppen: "mug"
        case .sossen: "drop.halffull"
        case .getraenke: "waterbottle"
        case .fruehstueck: "sun.horizon"
        case .pflanzlich: "leaf"
        case .gewuerze: "sparkles"
        case .sonstiges: "takeoutbag.and.cup.and.straw"
        }
    }
}
