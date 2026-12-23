import Foundation

public enum BackupError: Error, Equatable, LocalizedError {
    case notABackup, newerVersion

    public var errorDescription: String? {
        switch self {
        case .notABackup: L("Diese Datei ist keine Tonus-Sicherung.")
        case .newerVersion: L("Diese Sicherung stammt aus einer neueren App-Version. Bitte aktualisiere zuerst die App.")
        }
    }
}

/// Lesbare JSON-Sicherung aller Daten. Dient als Export, Wiederherstellung und Abgleichsdatei.
public enum Backup {
    static let format = "tonus.backup"
    static let version = 1

    public static func encode(_ records: [DocumentRecord], createdAt: Date = Date()) throws -> Data {
        let documents: [[String: Any]] = try records.map { record in
            var entry: [String: Any] = ["kind": record.kind, "id": record.id, "updated": record.updated]
            if let day = record.day { entry["day"] = day }
            if record.isDeleted {
                entry["deleted"] = true
            } else {
                entry["body"] = try JSONSerialization.jsonObject(with: record.body)
            }
            return entry
        }
        let root: [String: Any] = ["format": format, "version": version, "createdAt": createdAt.timeIntervalSince1970, "documents": documents]
        return try JSONSerialization.data(withJSONObject: root, options: [.sortedKeys, .withoutEscapingSlashes])
    }

    public static func decode(_ data: Data) throws -> [DocumentRecord] {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any], root["format"] as? String == format,
              let documents = root["documents"] as? [[String: Any]] else { throw BackupError.notABackup }
        guard (root["version"] as? NSNumber)?.intValue ?? 0 <= version else { throw BackupError.newerVersion }
        return try documents.compactMap { entry in
            guard let kind = entry["kind"] as? String, let id = entry["id"] as? String, let updated = (entry["updated"] as? NSNumber)?.doubleValue else { return nil }
            let deleted = (entry["deleted"] as? NSNumber)?.boolValue ?? false
            guard deleted || entry["body"] != nil else { return nil }
            let body = deleted ? Data() : try JSONSerialization.data(withJSONObject: entry["body"] as Any, options: [.sortedKeys, .withoutEscapingSlashes])
            return DocumentRecord(kind: kind, id: id, day: (entry["day"] as? NSNumber)?.intValue, updated: updated, isDeleted: deleted, body: body)
        }
    }

    // MARK: CSV (für Tabellenprogramme)

    static func csv(_ rows: [[String]]) -> Data {
        let text = rows.map { row in
            row.map { field in
                field.contains(where: { ";\"\n\r".contains($0) }) ? "\"" + field.replacingOccurrences(of: "\"", with: "\"\"") + "\"" : field
            }.joined(separator: ";")
        }.joined(separator: "\r\n")
        // Mit BOM, damit Excel Umlaute richtig erkennt.
        return Data([0xEF, 0xBB, 0xBF]) + Data(text.utf8)
    }

    private static func plain(_ value: Double?) -> String {
        guard let value else { return "" }
        return Fmt.number(value, digits: 2).replacingOccurrences(of: ".", with: "").replacingOccurrences(of: "−", with: "-")
    }

    public static func workoutsCSV(_ workouts: [WorkoutLog], library: ExerciseLibrary) -> Data {
        var rows = [["Datum", "Training", "Übung", "Satz", "Art", "Gewicht (kg)", "Wiederholungen", "Sekunden", "Reserve", "Notiz"]]
        for workout in workouts.sorted(by: { $0.startedAt < $1.startedAt }) {
            for exercise in workout.exercises {
                for (i, set) in exercise.sets.filter(\.isDone).enumerated() {
                    rows.append([workout.day.description, workout.title, library[exercise.exerciseID]?.name ?? exercise.exerciseID, "\(i + 1)",
                                 set.kind == .warmup ? "Aufwärmen" : "Arbeit", plain(set.weight), set.reps.map(String.init) ?? "",
                                 set.seconds.map(String.init) ?? "", set.reserve.map(String.init) ?? "", exercise.note ?? ""])
                }
            }
        }
        return csv(rows)
    }

    public static func diaryCSV(_ entries: [DiaryEntry], meals: [MealSlot]) -> Data {
        let nutrients = Nutrient.allCases
        var rows = [["Datum", "Mahlzeit", "Lebensmittel", "Marke", "Menge", "Einheit"] + nutrients.map { "\($0.title) (\($0.unit.rawValue))" }]
        for entry in entries.sorted(by: { ($0.day, $0.createdAt) < ($1.day, $1.createdAt) }) {
            let values = entry.nutrients
            rows.append([entry.day.description, meals.first { $0.id == entry.mealID }?.name ?? entry.mealID, entry.food.name, entry.food.brand ?? "",
                         plain(entry.amount), entry.food.unit] + nutrients.map { plain(values[$0]) })
        }
        return csv(rows)
    }
}
