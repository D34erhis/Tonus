// Prüft die Fotoerkennung an echten Bildern. Nur auf einem Mac, mit Internet:
//   swiftc -O tools/fotoprobe.swift -o fotoprobe && ./fotoprobe
// Ergebnis: ergebnis/proben.json (Begriffe je Ausschnitt), ergebnis/begriffe.txt (alle Begriffe), kleine Vorschaubilder.
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers
import Vision

struct Region: Codable { let area: Double; let labels: [String: Double] }
struct Probe: Codable { let query: String; let title: String; let page: String; let license: String; let thumb: String; let regions: [Region] }

let queries = ["spaghetti bolognese", "pizza margherita", "döner kebab", "wiener schnitzel", "muesli bowl", "porridge", "scrambled eggs", "fried egg toast", "cheese sandwich", "Käsebrot", "Wurstbrot", "Brötchen", "bananas", "strawberries bowl", "boiled potatoes", "potato salad",
               "beef steak", "grilled chicken breast", "chicken rice broccoli", "lasagne", "maultaschen", "bratwurst sauerkraut", "Kartoffelpüree", "falafel", "burrito", "vegetable stir fry", "fruit salad", "yogurt berries", "ice cream sundae", "chocolate cake slice",
               "apple pie slice", "chocolate bar", "glass of milk", "orange juice glass", "beer glass", "cappuccino", "croissant", "waffles", "greek salad", "fried rice", "ramen", "tomato soup", "avocado toast", "smoothie bowl", "quark", "cheese platter", "fish and chips", "grilled salmon plate",
               "meatballs", "goulash", "roast chicken", "spaetzle", "tofu dish", "lentil soup", "boiled egg", "carrots", "cucumber", "grapes", "popcorn", "potato chips"]

func get(_ url: URL) async throws -> Data {
    var request = URLRequest(url: url)
    request.setValue("TonusFotoprobe/1.0 (https://github.com/D34erhis/Tonus)", forHTTPHeaderField: "User-Agent")
    for attempt in 0 ..< 6 {
        let (data, response) = try await URLSession.shared.data(for: request)
        let http = response as? HTTPURLResponse
        if http?.statusCode == 200 { return data }
        let wait = http?.value(forHTTPHeaderField: "Retry-After").flatMap(Double.init) ?? Double(4 * (attempt + 1))
        print("  Status", http?.statusCode ?? 0, "warte", wait)
        try await Task.sleep(for: .seconds(min(wait, 60)))
    }
    throw URLError(.badServerResponse)
}

func crop(_ image: CGImage, _ area: CGRect) -> CGImage? {
    if area.width >= 1, area.height >= 1 { return image }
    let w = CGFloat(image.width), h = CGFloat(image.height)
    return image.cropping(to: CGRect(x: area.minX * w, y: area.minY * h, width: area.width * w, height: area.height * h))
}

func classify(_ image: CGImage) -> [String: Double] {
    let request = VNClassifyImageRequest()
    try? VNImageRequestHandler(cgImage: image).perform([request])
    return Dictionary((request.results ?? []).filter { $0.confidence > 0.08 }.map { ($0.identifier, (Double($0.confidence) * 1000).rounded() / 1000) }, uniquingKeysWith: max)
}

func salientAreas(_ image: CGImage) -> [CGRect] {
    let request = VNGenerateObjectnessBasedSaliencyImageRequest()
    try? VNImageRequestHandler(cgImage: image).perform([request])
    return (request.results?.first?.salientObjects ?? []).prefix(3).map { box in
        let b = box.boundingBox.insetBy(dx: -0.04, dy: -0.04)
        return CGRect(x: b.minX, y: 1 - b.maxY, width: b.width, height: b.height).intersection(CGRect(x: 0, y: 0, width: 1, height: 1))
    }.filter { $0.width > 0.15 && $0.height > 0.15 }
}

func regions(_ image: CGImage) -> [Region] {
    var areas = [CGRect(x: 0, y: 0, width: 1, height: 1), CGRect(x: 0.2, y: 0.2, width: 0.6, height: 0.6)]
    areas += salientAreas(image)
    for x in [0.0, 0.45] { for y in [0.0, 0.45] { areas.append(CGRect(x: x, y: y, width: 0.55, height: 0.55)) } }
    return areas.compactMap { area in crop(image, area).map { Region(area: area.width * area.height, labels: classify($0)) } }
}

func save(_ image: CGImage, side: CGFloat, to url: URL) {
    let factor = min(1, side / CGFloat(max(image.width, image.height)))
    let w = Int(CGFloat(image.width) * factor), h = Int(CGFloat(image.height) * factor)
    guard let context = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return }
    context.interpolationQuality = .high
    context.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
    guard let small = context.makeImage(), let target = CGImageDestinationCreateWithURL(url as CFURL, UTType.jpeg.identifier as CFString, 1, nil) else { return }
    CGImageDestinationAddImage(target, small, nil)
    CGImageDestinationFinalize(target)
}

let folder = URL(fileURLWithPath: "ergebnis")
try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
let identifiers = try VNClassifyImageRequest().supportedIdentifiers().sorted()
try identifiers.joined(separator: "\n").write(to: folder.appendingPathComponent("begriffe.txt"), atomically: true, encoding: .utf8)
print(identifiers.count, "Begriffe")

var probes: [Probe] = []
for query in queries {
    var address = URLComponents(string: "https://commons.wikimedia.org/w/api.php")!
    address.queryItems = ["action": "query", "format": "json", "generator": "search", "gsrnamespace": "6", "gsrlimit": "10", "gsrsearch": query + " filetype:bitmap", "prop": "imageinfo", "iiprop": "url|mime|extmetadata", "iiurlwidth": "1024"].map { URLQueryItem(name: $0.key, value: $0.value) }
    var found: [String: [String: Any]]?
    for attempt in 0 ..< 6 {
        guard let data = try? await get(address.url!), let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { break }
        found = (json["query"] as? [String: Any])?["pages"] as? [String: [String: Any]]
        if found != nil { break }
        if attempt < 2 { print("  Antwort:", String(String(decoding: data, as: UTF8.self).prefix(220))) }
        try? await Task.sleep(for: .seconds(4 * (attempt + 1)))
    }
    guard let pages = found else { print("keine Treffer:", query); continue }
    let sorted = pages.values.sorted { ($0["index"] as? Int ?? 99) < ($1["index"] as? Int ?? 99) }
    try? await Task.sleep(for: .seconds(1))
    var taken = 0
    for page in sorted where taken < 2 {
        guard let info = (page["imageinfo"] as? [[String: Any]])?.first, info["mime"] as? String == "image/jpeg", let text = info["thumburl"] as? String, let url = URL(string: text) else { continue }
        guard let picture = try? await get(url), let source = CGImageSourceCreateWithData(picture as CFData, nil), let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { continue }
        let name = String(format: "%03d.jpg", probes.count)
        save(image, side: 360, to: folder.appendingPathComponent(name))
        let license = ((info["extmetadata"] as? [String: Any])?["LicenseShortName"] as? [String: Any])?["value"] as? String ?? "?"
        probes.append(Probe(query: query, title: page["title"] as? String ?? "", page: info["descriptionurl"] as? String ?? "", license: license, thumb: name, regions: regions(image)))
        taken += 1
        try? await Task.sleep(for: .milliseconds(900))
    }
    print(query, taken)
}
let encoder = JSONEncoder()
encoder.outputFormatting = [.sortedKeys]
try encoder.encode(probes).write(to: folder.appendingPathComponent("proben.json"))
print(probes.count, "Fotos ausgewertet")
