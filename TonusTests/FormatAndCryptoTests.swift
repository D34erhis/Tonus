import Foundation
@testable import Tonus
import TonusCore
import XCTest

@MainActor
final class SetTextTests: XCTestCase {
    private func exercise(_ mode: TrackingMode) async throws -> Exercise {
        let library = try ExerciseLibrary.bundled()
        return try XCTUnwrap(library.all.first { $0.tracking == mode })
    }

    func testListGroupsEqualWeights() async throws {
        let bench = try await exercise(.weightReps)
        let sets = [LoggedSet(weight: 60, reps: 10), LoggedSet(weight: 60, reps: 8), LoggedSet(weight: 55, reps: 12)]
        XCTAssertEqual(SetText.list(sets, exercise: bench), "\(Fmt.kg(60)) × 10, 8; \(Fmt.kg(55)) × 12")
    }

    func testListWithoutWeight() async throws {
        let pushUp = try await exercise(.bodyweightReps)
        XCTAssertEqual(SetText.list([LoggedSet(reps: 12), LoggedSet(reps: 10)], exercise: pushUp), "12, 10 Wdh.")
        XCTAssertEqual(SetText.list([], exercise: pushUp), "")
    }
}

/// Abgleich über eine Datei, hier in einem gewöhnlichen Ordner.
@MainActor
final class SyncTests: XCTestCase {
    private var folder: URL!
    private var file: URL { folder.appendingPathComponent(SyncService.fileName) }

    override func setUp() async throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("abgleich-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    override func tearDown() async throws { try? FileManager.default.removeItem(at: folder) }

    func testTwoDevicesShareTheirPlans() async throws {
        let first = try makeModel(), second = try makeModel()
        first.prepareForTests()
        XCTAssertEqual(try SyncService.exchange(store: first.store, file: file), 0)
        XCTAssertGreaterThan(try SyncService.exchange(store: second.store, file: file), 0)
        second.reload()
        XCTAssertEqual(second.plans.map(\.id), first.plans.map(\.id))
        XCTAssertEqual(try SyncService.exchange(store: first.store, file: file), 0, "Ohne Änderungen gibt es nichts zu übernehmen")
    }

    /// Was sich nicht lesen lässt, darf der Abgleich nie überschreiben.
    func testUnreadableFileStaysUntouched() async throws {
        let app = try makeModel()
        app.prepareForTests()
        let damaged = Data("kein Tonus-Abgleich".utf8)
        try damaged.write(to: file)
        XCTAssertThrowsError(try SyncService.exchange(store: app.store, file: file))
        XCTAssertEqual(try Data(contentsOf: file), damaged)
    }

    func testFileWaitingInICloudIsNotReplaced() async throws {
        let app = try makeModel()
        app.prepareForTests()
        try Data().write(to: folder.appendingPathComponent(".\(SyncService.fileName).icloud"))
        XCTAssertThrowsError(try SyncService.exchange(store: app.store, file: file)) { XCTAssertEqual($0 as? SyncError, .notLoaded) }
        XCTAssertFalse(FileManager.default.fileExists(atPath: file.path))
    }
}

#if os(iOS)
import Vision

/// Die Fotoerkennung ordnet Begriffe von Apple den Lebensmitteln zu. Hier zeigt sich, ob es sie wirklich gibt.
final class PhotoLabelTests: XCTestCase {
    func testMappedLabelsExistInVision() throws {
        let known = Set(try VNClassifyImageRequest().supportedIdentifiers())
        let mapped = try PhotoFoodMapper.bundled().labels
        let missing = mapped.subtracting(known).sorted()
        print("INFO Vision kennt \(known.count) Begriffe, davon nicht zugeordnet: \(known.subtracting(mapped).sorted().joined(separator: ","))")
        XCTAssertEqual(missing, [], "Diese Begriffe kennt die Bilderkennung nicht")
    }
}

/// Braucht CommonCrypto und läuft deshalb nur im Simulator oder auf dem iPhone.
final class BackupCryptoTests: XCTestCase {
    private let secret = Data("{\"plan\":\"Ganzkörper\"}".utf8)

    func testRoundTrip() throws {
        let file = try BackupCrypto.encrypt(secret, password: "Hantel 20 kg")
        XCTAssertTrue(BackupCrypto.isEncrypted(file))
        XCTAssertNil(file.range(of: Data("Ganz".utf8)), "Klartext in der verschlüsselten Datei")
        XCTAssertEqual(try BackupCrypto.decrypt(file, password: "Hantel 20 kg"), secret)
    }

    func testSamePasswordGivesDifferentFiles() throws {
        XCTAssertNotEqual(try BackupCrypto.encrypt(secret, password: "a"), try BackupCrypto.encrypt(secret, password: "a"))
    }

    func testWrongPasswordAndDamagedFile() throws {
        var file = try BackupCrypto.encrypt(secret, password: "richtig")
        XCTAssertThrowsError(try BackupCrypto.decrypt(file, password: "falsch"))
        file[file.count - 1] ^= 1
        XCTAssertThrowsError(try BackupCrypto.decrypt(file, password: "richtig"))
        XCTAssertThrowsError(try BackupCrypto.decrypt(Data("TONUSE01".utf8), password: "richtig"))
    }
}
#endif
