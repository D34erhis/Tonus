// swift-tools-version: 5.10
import PackageDescription

// Entwicklungswerkzeug (nicht Teil der App): druckt Pläne und rendert Körperkarte und Übungsfigur als SVG.
let package = Package(
    name: "Preview",
    platforms: [.macOS(.v14)],
    dependencies: [.package(path: "../../Packages/TonusCore")],
    targets: [.executableTarget(name: "preview", dependencies: ["TonusCore"])]
)
