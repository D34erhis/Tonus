import Foundation

public struct ExerciseFilter: Equatable, Sendable {
    public var text = ""
    public var muscles: Set<Muscle> = []
    public var difficulties: Set<Difficulty> = []
    public var equipment: Set<Equipment> = []
    public var types: Set<ExerciseType> = []
    public var regions: Set<BodyRegion> = []
    /// Nur Übungen, die mit dieser Ausrüstung möglich sind.
    public var availableWith: Set<Equipment>?
    public var onlyFavorites = false

    public init() {}

    public var activeCount: Int {
        muscles.count + difficulties.count + equipment.count + types.count + regions.count + (availableWith == nil ? 0 : 1) + (onlyFavorites ? 1 : 0)
    }
}

public struct ExerciseLibrary: Sendable {
    public let all: [Exercise]
    private let byID: [String: Exercise]
    private let searchText: [String: String]

    public init(_ exercises: [Exercise]) {
        all = exercises
        byID = Dictionary(exercises.map { ($0.id, $0) }, uniquingKeysWith: { _, new in new })
        searchText = Dictionary(exercises.map { ($0.id, ([$0.name] + $0.aka + $0.primary.map(\.title) + [$0.equipmentTitle]).joined(separator: " ").searchFolded) }, uniquingKeysWith: { _, new in new })
    }

    /// Mitgelieferte Datenbank.
    public static func bundled() throws -> ExerciseLibrary {
        guard let url = Bundle.module.url(forResource: "exercises", withExtension: "json") else { throw CocoaError(.fileNoSuchFile) }
        return ExerciseLibrary(try JSONDecoder().decode([Exercise].self, from: Data(contentsOf: url)))
    }

    public func adding(_ custom: [Exercise]) -> ExerciseLibrary {
        custom.isEmpty ? self : ExerciseLibrary(all.filter { $0.isCustom != true } + custom)
    }

    public subscript(id: String) -> Exercise? { byID[id] }

    public func search(_ filter: ExerciseFilter, favorites: Set<String> = []) -> [Exercise] {
        let words = filter.text.searchFolded.split(separator: " ").map(String.init)
        var hits: [(exercise: Exercise, score: Int)] = []
        for exercise in all {
            if !filter.muscles.isEmpty, filter.muscles.isDisjoint(with: exercise.allMuscles) { continue }
            if !filter.difficulties.isEmpty, !filter.difficulties.contains(exercise.difficulty) { continue }
            if !filter.equipment.isEmpty, filter.equipment.isDisjoint(with: exercise.allEquipment) { continue }
            if !filter.types.isEmpty, !filter.types.contains(exercise.type) { continue }
            if !filter.regions.isEmpty, !filter.regions.contains(exercise.region) { continue }
            if let owned = filter.availableWith, !exercise.isAvailable(with: owned) { continue }
            if filter.onlyFavorites, !favorites.contains(exercise.id) { continue }
            var score = 0
            if !words.isEmpty {
                let haystack = searchText[exercise.id] ?? ""
                let name = exercise.name.searchFolded
                guard words.allSatisfy({ haystack.contains($0) }) else { continue }
                if name.hasPrefix(words[0]) { score += 8 }
                if words.allSatisfy({ name.contains($0) }) { score += 6 }
                score -= name.count / 12
            }
            if !filter.muscles.isDisjoint(with: exercise.primary) { score += 5 }
            if favorites.contains(exercise.id) { score += 1 }
            hits.append((exercise, score))
        }
        return hits.sorted { ($1.score, $0.exercise.name) < ($0.score, $1.exercise.name) }.map(\.exercise)
    }

    /// Ähnliche Übungen, passend zu Ausrüstung und Einschränkungen, die ähnlichsten zuerst.
    public func alternatives(for exercise: Exercise, profile: UserProfile?, limit: Int = 6) -> [Exercise] {
        let scored: [(Exercise, Double)] = all.compactMap { other in
            guard other.id != exercise.id, other.type != .cardio || exercise.type == .cardio else { return nil }
            if let profile {
                guard Suitability.isAllowed(other, for: profile) else { return nil }
            }
            let shared = Set(other.primary).intersection(exercise.primary).count
            let siblings = Set(other.primary.map(\.group)).intersection(exercise.primary.map(\.group)).count
            guard shared > 0 || (other.pattern == exercise.pattern && siblings > 0) else { return nil }
            var score = Double(shared) * 4 + Double(siblings)
            if other.pattern == exercise.pattern { score += 5 }
            if other.type == exercise.type { score += 2 }
            score += Double(Set(other.secondary).intersection(exercise.secondary).count) * 0.6
            score -= Double(abs(other.difficulty.rawValue - exercise.difficulty.rawValue)) * 0.8
            if other.id == exercise.easier || other.id == exercise.harder { score += 1.5 }
            return (other, score)
        }
        return scored.sorted { ($1.1, $0.0.name) < ($0.1, $1.0.name) }.prefix(limit).map(\.0)
    }
}

/// Prüft, ob eine Übung zu Ausrüstung, Alter, Einschränkungen und Ausschlüssen passt.
public enum Suitability {
    public static func isAllowed(_ exercise: Exercise, for profile: UserProfile) -> Bool {
        guard exercise.isAvailable(with: profile.equipment), !profile.avoidedExercises.contains(exercise.id) else { return false }
        if profile.limitations.contains(where: { exercise.stressLevel($0) >= 2 }) { return false }
        if profile.isMinor, exercise.youth == .later { return false }
        if profile.ageBand == .child, exercise.youth == .technique { return false }
        if profile.ageBand == .senior, exercise.type == .plyo { return false }
        return true
    }
}
