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

#if os(iOS)
import Vision

/// Die Fotoerkennung ordnet Begriffe von Apple den Lebensmitteln zu. Hier zeigt sich, ob es sie wirklich gibt.
final class PhotoLabelTests: XCTestCase {
    func testMappedLabelsExistInVision() throws {
        let known = Set(try VNClassifyImageRequest().supportedIdentifiers())
        let mapped = try PhotoFoodMapper.bundled().labels
        let missing = mapped.subtracting(known).sorted()
        print("INFO Vision kennt \(known.count) Begriffe, \(mapped.count - missing.count) von \(mapped.count) zugeordneten sind dabei. Unbekannt: \(missing.joined(separator: ", "))")
        XCTAssertGreaterThan(Double(mapped.count - missing.count), Double(mapped.count) * 0.6)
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
