// swift-tools-version: 5.10
import PackageDescription

// Prüft Syntax und Typen der App ohne Xcode, gegen nachgebildete Signaturen der Apple-Frameworks.
// Ein Ersatz für den echten Bau ist das nicht: Die Signaturen stammen nicht von Apple.
let stubs = ["CoreGraphics", "UniformTypeIdentifiers", "UIKit", "SwiftUI", "Charts", "PhotosUI", "HealthKit", "CoreMotion", "Vision", "AVFoundation", "LocalAuthentication", "UserNotifications", "ActivityKit", "WidgetKit", "CryptoKit", "CommonCrypto", "Security", "Accessibility", "OSLog"]
let needs: [String: [String]] = ["UIKit": ["CoreGraphics", "UniformTypeIdentifiers"], "SwiftUI": ["UIKit"], "Charts": ["SwiftUI"], "PhotosUI": ["SwiftUI"], "Vision": ["CoreGraphics"], "AVFoundation": ["UIKit"], "WidgetKit": ["SwiftUI", "ActivityKit"]]

let package = Package(
    name: "TypeCheck",
    platforms: [.macOS(.v14)],
    dependencies: [.package(path: "../../Packages/TonusCore")],
    targets: stubs.map { .target(name: $0, dependencies: (needs[$0] ?? []).map { .init(stringLiteral: $0) }, path: "Stubs/\($0)") } + [
        // Eigener Name für den Einstiegspunkt, damit die Tests ihn nicht doppelt vorfinden.
        .target(name: "Tonus", dependencies: stubs.map { .init(stringLiteral: $0) } + [.product(name: "TonusCore", package: "TonusCore")], path: "Sources", exclude: ["App/Resources"], sources: ["App", "Shared", "Shim.swift"], swiftSettings: [.unsafeFlags(["-Xfrontend", "-entry-point-function-name", "-Xfrontend", "tonus_main"])]),
        .target(name: "TonusWidgets", dependencies: ["WidgetKit", "ActivityKit"], path: "Widgets", swiftSettings: [.unsafeFlags(["-Xfrontend", "-entry-point-function-name", "-Xfrontend", "tonus_widgets_main"])]),
        .testTarget(name: "TonusTests", dependencies: ["Tonus"], path: "Tests"),
    ]
)
