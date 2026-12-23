#if os(iOS)
import SwiftUI
@testable import Tonus
import TonusCore
import UIKit
import XCTest

/// Zeichnet jeden Bildschirm im Simulator mit Beispieldaten und hängt die Bilder an das Testergebnis.
/// So fallen Abstürze, leere Flächen und verrutschte Layouts auf, ohne alles von Hand durchzutippen.
@MainActor
final class ScreenTourTests: XCTestCase {
    private var window: UIWindow!

    override func setUp() async throws {
        PreviewData.databases = try XCTUnwrap(Bundle.main.resourceURL)
        window = UIWindow(windowScene: try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first))
        window.windowLevel = .alert + 1
    }

    override func tearDown() async throws {
        window.isHidden = true
        window.rootViewController = nil
        window = nil
    }

    func testEveryScreenInLightAndDark() async throws {
        for screen in try await Screens.all() {
            await tour(screen, "hell", .light, pages: 5)
            await tour(screen, "dunkel", .dark, pages: 1)
        }
    }

    func testMainScreensWithLargeText() async throws {
        let names = ["01-", "03-heute", "04-", "05-muskeln-", "06-", "13-", "14-", "16-", "18-", "24-"]
        window.traitOverrides.preferredContentSizeCategory = .accessibilityMedium
        for screen in try await Screens.all() where names.contains(where: { screen.name.hasPrefix($0) }) && !screen.name.hasSuffix("-leer") {
            await tour(screen, "groß", .light, pages: 2)
        }
    }

    /// Zeigt den Bildschirm in Gerätegröße, blättert nach unten und fotografiert jede Seite.
    private func tour(_ screen: Screen, _ label: String, _ style: UIUserInterfaceStyle, pages: Int) async {
        window.endEditing(true)
        window.frame = UIScreen.main.bounds
        window.overrideUserInterfaceStyle = style
        window.rootViewController = UIHostingController(rootView: screen.make().environment(screen.app).tint(Palette.ink))
        window.makeKeyAndVisible()
        await settle(1.2)
        keep(screen, label, 1)
        guard let scroll = largestScrollView(in: window) else { return }
        let inset = scroll.adjustedContentInset
        let visible = scroll.bounds.height - inset.top - inset.bottom
        let last = scroll.contentSize.height + inset.bottom - scroll.bounds.height
        var page = 1
        while page < pages, scroll.contentOffset.y < last - 8, visible > 100 {
            page += 1
            scroll.setContentOffset(CGPoint(x: 0, y: min(last, scroll.contentOffset.y + visible - 70)), animated: false)
            await settle(0.5)
            keep(screen, label, page)
        }
    }

    private func settle(_ seconds: Double) async { try? await Task.sleep(for: .seconds(seconds)) }

    private func keep(_ screen: Screen, _ label: String, _ page: Int) {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 2
        let picture = UIGraphicsImageRenderer(bounds: window.bounds, format: format).image { _ in _ = window.drawHierarchy(in: window.bounds, afterScreenUpdates: true) }
        XCTAssertGreaterThan(shades(in: picture), 3, "\(screen.name) \(label) \(page) ist leer")
        let attachment = XCTAttachment(image: picture)
        attachment.name = "Tour \(screen.name) \(label) \(page)"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// Zahl unterschiedlicher Farben im verkleinerten Bild. Eine leere Fläche hat nur eine.
    private func shades(in image: UIImage) -> Int {
        let side = 48
        var pixels = [UInt8](repeating: 0, count: side * side * 4)
        guard let cg = image.cgImage, let context = CGContext(data: &pixels, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return 0 }
        context.draw(cg, in: CGRect(x: 0, y: 0, width: side, height: side))
        return Set(stride(from: 0, to: pixels.count, by: 4).map { [pixels[$0] >> 4, pixels[$0 + 1] >> 4, pixels[$0 + 2] >> 4] }).count
    }

    private func largestScrollView(in view: UIView) -> UIScrollView? {
        var best: UIScrollView?
        var open: [UIView] = [view]
        while let next = open.popLast() {
            if let scroll = next as? UIScrollView, scroll.isScrollEnabled, scroll.contentSize.height > scroll.bounds.height * 0.5, scroll.bounds.height * scroll.bounds.width > (best.map { $0.bounds.height * $0.bounds.width } ?? 0) { best = scroll }
            open += next.subviews
        }
        return best
    }
}
#endif
