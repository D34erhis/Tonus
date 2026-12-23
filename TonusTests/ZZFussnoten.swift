#if os(iOS)
import SwiftUI
@testable import Tonus
import UIKit
import XCTest

/// Vorübergehend: welche Schreibweise iOS in Listenfußnoten nicht kürzt.
@MainActor
final class ZZFussnoten: XCTestCase {
    private struct Messung: Layout {
        let name: String
        func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
            let size = subviews[0].sizeThatFits(proposal)
            print("INFO Fußnote \(name) Vorschlag \(proposal.width ?? -1) × \(proposal.height ?? -1) ergibt \(size.width) × \(size.height)")
            return size
        }
        func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
            print("INFO Fußnote \(name) Platz \(bounds.width) × \(bounds.height)")
            subviews[0].place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
        }
    }

    func testVarianten() async throws {
        let t = "Wählst du nur Brust, kommt zum Beispiel eine Ruderübung dazu, damit die Belastung ausgewogen bleibt."
        let form = NavigationStack {
            Form {
                Section { Text("A schlicht") } footer: { Text(t) }
                Section { Text("B fixedSize") } footer: { Text(t).fixedSize(horizontal: false, vertical: true) }
                Section { Text("C SectionNote") } footer: { SectionNote(verbatim: t) }
                Section { Text("D gemessen") } footer: { Messung(name: "D") { Text(t) } }
                Section { Text("E voller Rahmen") } footer: { Text(t).frame(maxWidth: .infinity, alignment: .leading) }
                Section { Text("F Rand") } footer: { Text(t).padding(.trailing, 32) }
                Section { Text("G lineLimit") } footer: { Text(t).lineLimit(1 ... 12) }
                Section { Text("H ohne Silbentrennung") } footer: { Text(t).environment(\.locale, Locale(identifier: "en_US")) }
            }
            .navigationTitle("Fußnoten")
        }
        let window = UIWindow(windowScene: try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first))
        window.windowLevel = .alert + 1
        window.frame = UIScreen.main.bounds
        window.rootViewController = UIHostingController(rootView: form)
        window.makeKeyAndVisible()
        try await Task.sleep(for: .seconds(2))
        for (i, direct) in [false, true].enumerated() {
            let picture = UIGraphicsImageRenderer(bounds: window.bounds).image { context in
                if direct { window.layer.render(in: context.cgContext) } else { _ = window.drawHierarchy(in: window.bounds, afterScreenUpdates: true) }
            }
            let attachment = XCTAttachment(image: picture)
            attachment.name = "Probe Fußnoten \(i)"
            attachment.lifetime = .keepAlways
            add(attachment)
        }
        window.isHidden = true
    }
}
#endif
