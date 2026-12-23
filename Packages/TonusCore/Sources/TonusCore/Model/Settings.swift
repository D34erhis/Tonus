import Foundation

public enum DashboardCard: String, CaseIterable, Codable, Sendable, Identifiable {
    case session, week, coach, nutrition, activity, recovery, progress

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .session: L("Heutiges Training")
        case .week: L("Woche")
        case .coach: L("Coach")
        case .nutrition: L("Ernährung")
        case .activity: L("Aktivität und Schlaf")
        case .recovery: L("Erholung")
        case .progress: L("Fortschritt")
        }
    }
}

public enum Appearance: String, CaseIterable, Codable, Sendable, Identifiable {
    case system, light, dark

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .system: L("Wie iPhone")
        case .light: L("Hell")
        case .dark: L("Dunkel")
        }
    }
}

/// Einstellungen, die gesichert und zwischen Geräten abgeglichen werden.
public struct AppSettings: Codable, Equatable, Sendable {
    public var onboardingDone = false
    public var appearance: Appearance = .system
    public var cards: [DashboardCard] = DashboardCard.allCases
    public var hiddenCards: Set<DashboardCard> = []
    public var meals: [MealSlot] = MealSlot.defaults
    /// Kleinste Steigerung je Hantelart in kg.
    public var barbellStep: Double = 2.5
    public var dumbbellStep: Double = 2
    public var machineStep: Double = 5
    public var barWeight: Double = 20
    public var plates: [Double] = [25, 20, 15, 10, 5, 2.5, 1.25]
    public var autoRest = true
    public var restSound = true
    public var keepAwake = true
    public var asksReadiness = true
    /// Ergänzt Gegenspieler, damit ein Plan nicht einseitig wird.
    public var balancesPlan = true
    /// Barcodes und Suchbegriffe dürfen an Open Food Facts gehen; nil = noch nicht gefragt.
    public var onlineProducts: Bool?
    /// Energieangaben in der Ernährung anzeigen.
    public var showsEnergy = true
    public var glassMilliliters: Double = 250
    /// Erinnerung an Trainingstagen, Minuten seit Mitternacht.
    public var reminderMinute: Int?
    public var customExercises: [Exercise] = []
    public var favoriteExercises: Set<String> = []
    public var favoriteFoods: [FoodItem] = []
    /// Verworfene Vorschläge des Coaches mit Datum.
    public var dismissed: [String: DayKey] = [:]

    public init() {}

    public var visibleCards: [DashboardCard] { cards.filter { !hiddenCards.contains($0) } }
    public var visibleMeals: [MealSlot] { meals.filter { !$0.isHidden } }
}

/// Nur auf diesem Gerät gültig, nie Teil von Sicherung oder Abgleich.
public struct LocalState: Codable, Equatable, Sendable {
    public var healthConnected = false
    public var writesWorkouts = false
    /// Schritte vom Bewegungssensor statt aus Apple Health.
    public var usesStepSensor: Bool?
    public var appLock = false
    public var syncBookmark: Data?
    public var syncFolderName: String?
    public var lastSync: Date?
    public var lastBackup: Date?

    public init() {}
}
