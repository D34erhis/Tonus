import Foundation
import SwiftUI
@testable import Tonus
import TonusCore

// Aufruf: vorschau <Zielordner> <Metriken.json> <Symbole.json> <Datenbankordner> [Filter] [dunkel] [höhe=852]

let arguments = CommandLine.arguments
let target = URL(fileURLWithPath: arguments[1])
let filter = arguments.count > 5 ? arguments[5] : ""
let isDark = arguments.contains("dunkel")
let height = arguments.first { $0.hasPrefix("höhe=") }.flatMap { Double($0.dropFirst(5)) }

@MainActor
func run() async throws {
    let metrics = try JSONSerialization.jsonObject(with: Data(contentsOf: URL(fileURLWithPath: arguments[2]))) as! [String: [String: Double]]
    _Runtime.metrics = metrics.mapValues { table in Dictionary(uniqueKeysWithValues: table.map { (Character($0.key), CGFloat($0.value)) }) }
    _Runtime.icons = try JSONDecoder().decode([String: String].self, from: Data(contentsOf: URL(fileURLWithPath: arguments[3])))
    let assets = URL(fileURLWithPath: arguments[4]).deletingLastPathComponent().appendingPathComponent("Tonus/Resources/Assets.xcassets")
    for folder in try FileManager.default.contentsOfDirectory(at: assets, includingPropertiesForKeys: nil) where folder.pathExtension == "imageset" {
        guard let file = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil).first(where: { $0.pathExtension == "svg" }) else { continue }
        let text = try String(contentsOf: file, encoding: .utf8)
        guard let start = text.firstIndex(of: ">"), let end = text.range(of: "</svg>") else { continue }
        _Runtime.icons[folder.deletingPathExtension().lastPathComponent] = String(text[text.index(after: start) ..< end.lowerBound])
    }
    UIFont.measure = { _Runtime.measure($0, .system(size: $1, weight: .heavy).width(.expanded)) }
    PreviewData.databases = URL(fileURLWithPath: arguments[4])
    try FileManager.default.createDirectory(at: target, withIntermediateDirectories: true)
    for screen in try await Screens.all() where filter.isEmpty || filter.split(separator: ",").contains(where: { screen.name.hasPrefix($0) }) {
        var env = _Env()
        env.values.colorScheme = isDark ? .dark : .light
        env.setObject(screen.app)
        env.tintForPreview(Palette.ink)
        let size = CGSize(width: 393, height: height ?? screen.height)
        let svg = await _Runtime.render(screen.make, env: env, size: size)
        let background = Palette.background._paint("fill", env)
        let text = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"393\" height=\"\(Int(size.height))\" viewBox=\"0 0 393 \(Int(size.height))\"><defs>\(svg.defs.joined())</defs><rect width=\"100%\" height=\"100%\" \(background)/>\(svg.out.joined(separator: "\n"))</svg>"
        try text.write(to: target.appendingPathComponent(screen.name + (isDark ? "-dunkel" : "") + ".svg"), atomically: true, encoding: .utf8)
        print(screen.name, svg.out.count)
    }
}

try await run()
