// swift-tools-version: 5.10
import PackageDescription

// Entwickeln ohne Mac: prüft Syntax und Typen, führt die Tests der App-Schicht aus und zeichnet
// Bildschirme als SVG. Grundlage ist eine kleine eigene Nachbildung der benutzten SwiftUI-Teile.
// Ein Ersatz für den echten Bau ist das nicht: Signaturen und Darstellung stammen nicht von Apple.
let stubs = ["CoreGraphics", "UniformTypeIdentifiers", "UIKit", "SwiftUI", "Charts", "PhotosUI", "HealthKit", "CoreMotion", "Vision", "AVFoundation", "LocalAuthentication", "UserNotifications", "ActivityKit", "WidgetKit", "CryptoKit", "CommonCrypto", "Security", "Accessibility", "OSLog"]
let needs: [String: [String]] = ["UIKit": ["CoreGraphics", "UniformTypeIdentifiers"], "SwiftUI": ["UIKit"], "Charts": ["SwiftUI"], "PhotosUI": ["SwiftUI"], "Vision": ["CoreGraphics"], "AVFoundation": ["UIKit"], "WidgetKit": ["SwiftUI", "ActivityKit"]]

let package = Package(
    name: "Vorschau",
    platforms: [.macOS(.v14)],
    dependencies: [.package(path: "../../Packages/TonusCore")],
    targets: stubs.map { .target(name: $0, dependencies: (needs[$0] ?? []).map { .init(stringLiteral: $0) }, path: "Stubs/\($0)") } + [
        // Eigener Name für den Einstiegspunkt, damit die Tests ihn nicht doppelt vorfinden.
        .target(name: "Tonus", dependencies: stubs.map { .init(stringLiteral: $0) } + [.product(name: "TonusCore", package: "TonusCore")], path: "Sources", exclude: ["App/Resources"], sources: ["App", "Shared", "Shim.swift"], swiftSettings: [.unsafeFlags(["-Xfrontend", "-entry-point-function-name", "-Xfrontend", "tonus_main"])]),
        .target(name: "TonusWidgets", dependencies: ["WidgetKit", "ActivityKit"], path: "Widgets", swiftSettings: [.unsafeFlags(["-Xfrontend", "-entry-point-function-name", "-Xfrontend", "tonus_widgets_main"])]),
        .executableTarget(name: "vorschau", dependencies: ["Tonus"], path: "Renderer"),
        .testTarget(name: "TonusTests", dependencies: ["Tonus"], path: "Tests"),
    ]
)
