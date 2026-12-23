import CoreGraphics
import Foundation
import TonusCore
import UIKit
import Vision

/// Früheres Foto samt bestätigter Lebensmittel: Daran erkennt die App ähnliche Mahlzeiten wieder.
struct PhotoMemory: StoredDocument, Identifiable {
    static let kind = "photo"
    var id = UUID()
    var day: DayKey
    /// Bildmerkmale, kein Foto.
    var features: Data
    var items: [RecipeIngredient]

    var documentID: String { id.uuidString }
    var documentDay: DayKey? { day }
}

struct FoodPhotoResult {
    /// Ähnliche, früher bestätigte Mahlzeit.
    var remembered: PhotoMemory?
    var matches: [PhotoFoodMapper.Match]
    var features: Data?
}

/// Bild- und Texterkennung vollständig auf dem iPhone, ohne Internet.
enum FoodVision {
    static func analyze(_ image: UIImage, mapper: PhotoFoodMapper, memories: [PhotoMemory]) async -> FoodPhotoResult {
        await Task.detached(priority: .userInitiated) {
            guard let cg = image.scaledDown(to: 1400).cgImage else { return FoodPhotoResult(matches: []) }
            let full = CGRect(x: 0, y: 0, width: 1, height: 1)
            // Gesamtbild, auffällige Objekte und überlappende Ausschnitte für mehrere Lebensmittel auf einem Teller.
            var areas = [full, CGRect(x: 0.2, y: 0.2, width: 0.6, height: 0.6)]
            areas += salientAreas(cg)
            for x in [0.0, 0.45] { for y in [0.0, 0.45] { areas.append(CGRect(x: x, y: y, width: 0.55, height: 0.55)) } }
            let regions = areas.compactMap { area -> PhotoFoodMapper.Region? in
                guard let crop = crop(cg, area) else { return nil }
                return PhotoFoodMapper.Region(area: area.width * area.height, labels: classify(crop, allowed: mapper.labels))
            }
            let print = featurePrint(cg)
            let similar = print.flatMap { current in
                memories.compactMap { memory -> (PhotoMemory, Float)? in
                    guard let old = decode(memory.features) else { return nil }
                    var distance = Float.infinity
                    guard (try? current.computeDistance(&distance, to: old)) != nil else { return nil }
                    return (memory, distance)
                }.min { $0.1 < $1.1 }
            }
            let remembered = similar.flatMap { $0.1 < 0.55 ? $0.0 : nil }
            return FoodPhotoResult(remembered: remembered, matches: mapper.matches(in: regions), features: print.flatMap(encode))
        }.value
    }

    private static func classify(_ image: CGImage, allowed: Set<String>) -> [(label: String, confidence: Double)] {
        let request = VNClassifyImageRequest()
        try? VNImageRequestHandler(cgImage: image).perform([request])
        return (request.results ?? []).filter { $0.confidence > 0.08 && allowed.contains($0.identifier) }.map { ($0.identifier, Double($0.confidence)) }
    }

    private static func salientAreas(_ image: CGImage) -> [CGRect] {
        let request = VNGenerateObjectnessBasedSaliencyImageRequest()
        try? VNImageRequestHandler(cgImage: image).perform([request])
        // Vision zählt y von unten, CGImage von oben.
        return (request.results?.first?.salientObjects ?? []).prefix(3).map { box in
            let b = box.boundingBox.insetBy(dx: -0.04, dy: -0.04)
            return CGRect(x: b.minX, y: 1 - b.maxY, width: b.width, height: b.height).intersection(CGRect(x: 0, y: 0, width: 1, height: 1))
        }.filter { $0.width > 0.15 && $0.height > 0.15 }
    }

    private static func crop(_ image: CGImage, _ area: CGRect) -> CGImage? {
        if area.width >= 1, area.height >= 1 { return image }
        return image.cropping(to: CGRect(x: area.minX * CGFloat(image.width), y: area.minY * CGFloat(image.height), width: area.width * CGFloat(image.width), height: area.height * CGFloat(image.height)))
    }

    private static func featurePrint(_ image: CGImage) -> VNFeaturePrintObservation? {
        let request = VNGenerateImageFeaturePrintRequest()
        try? VNImageRequestHandler(cgImage: image).perform([request])
        return request.results?.first
    }

    private static func encode(_ observation: VNFeaturePrintObservation) -> Data? { try? NSKeyedArchiver.archivedData(withRootObject: observation, requiringSecureCoding: true) }
    private static func decode(_ data: Data) -> VNFeaturePrintObservation? { try? NSKeyedUnarchiver.unarchivedObject(ofClass: VNFeaturePrintObservation.self, from: data) }

    /// Liest Text zeilenweise von oben nach unten, nebeneinanderliegende Spalten bleiben in einer Zeile.
    static func readLines(_ image: UIImage) async -> [String] {
        await Task.detached(priority: .userInitiated) {
            guard let cg = image.scaledDown(to: 2400).cgImage else { return [] }
            let request = VNRecognizeTextRequest()
            request.recognitionLevel = .accurate
            request.recognitionLanguages = ["de-DE", "en-US"]
            request.usesLanguageCorrection = false
            try? VNImageRequestHandler(cgImage: cg).perform([request])
            let words = (request.results ?? []).compactMap { item in item.topCandidates(1).first.map { (text: $0.string, box: item.boundingBox) } }.sorted { $0.box.midY > $1.box.midY }
            var rows: [[(text: String, box: CGRect)]] = []
            for word in words {
                if let last = rows.last, let first = last.first, abs(first.box.midY - word.box.midY) < max(first.box.height, word.box.height) * 0.5 { rows[rows.count - 1].append(word) } else { rows.append([word]) }
            }
            return rows.map { $0.sorted { $0.box.minX < $1.box.minX }.map(\.text).joined(separator: "  ") }
        }.value
    }
}

extension UIImage {
    /// Richtet das Bild auf und verkleinert es auf höchstens `side` Pixel Kantenlänge.
    func scaledDown(to side: CGFloat) -> UIImage {
        let pixels = CGSize(width: size.width * scale, height: size.height * scale)
        let factor = min(1, side / max(pixels.width, pixels.height, 1))
        let target = CGSize(width: (pixels.width * factor).rounded(), height: (pixels.height * factor).rounded())
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        return UIGraphicsImageRenderer(size: target, format: format).image { _ in draw(in: CGRect(origin: .zero, size: target)) }
    }
}
