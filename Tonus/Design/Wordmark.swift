import SwiftUI

/// Name der App mit dem Hantelzeichen.
struct Wordmark: View {
    var body: some View {
        VStack(spacing: 10) {
            BarbellMark().aspectRatio(1.18, contentMode: .fit)
            Text("Tonus").font(.system(size: 34, weight: .heavy).width(.expanded)).foregroundStyle(Palette.ink)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Tonus")
    }
}

/// Beladenes Hantelende, entspricht dem App-Symbol (tools/build_icon.py).
struct BarbellMark: View {
    /// x, Breite und Höhe wie im Symbol.
    private static let plates: [(x: CGFloat, width: CGFloat, height: CGFloat, color: Color)] = [
        (92, 122, 300, Palette.green), (226, 132, 436, Palette.yellow), (370, 142, 572, Palette.blue), (524, 152, 708, Palette.red),
    ]

    var body: some View {
        Canvas { context, size in
            let scale = min(size.width / 840, size.height / 708)
            context.translateBy(x: (size.width - 840 * scale) / 2, y: size.height / 2)
            context.scaleBy(x: scale, y: scale)
            context.fill(Path(roundedRect: CGRect(x: 0, y: -42, width: 760, height: 84), cornerRadius: 20), with: .color(Palette.gearLight))
            context.fill(Path(roundedRect: CGRect(x: 740, y: -25, width: 100, height: 50), cornerRadius: 10), with: .color(Palette.gearLight))
            context.fill(Path(roundedRect: CGRect(x: 700, y: -104, width: 62, height: 208), cornerRadius: 18), with: .color(Palette.gear))
            for plate in Self.plates {
                context.fill(Path(roundedRect: CGRect(x: plate.x, y: -plate.height / 2, width: plate.width, height: plate.height), cornerRadius: 34, style: .continuous), with: .color(plate.color))
            }
        }
    }
}
