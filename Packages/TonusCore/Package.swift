// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "TonusCore",
    defaultLocalization: "de",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "TonusCore", targets: ["TonusCore"]),
    ],
    targets: [
        // Nur für Linux (Tests, Vorschau-Werkzeug); auf Apple-Plattformen liefert das System SQLite3.
        .systemLibrary(name: "CSQLite", providers: [.apt(["libsqlite3-dev"])]),
        .target(
            name: "TonusCore",
            dependencies: [.target(name: "CSQLite", condition: .when(platforms: [.linux]))],
            resources: [.process("Resources")]
        ),
        .testTarget(name: "TonusCoreTests", dependencies: ["TonusCore"], exclude: ["Fixtures"]),
    ]
)
