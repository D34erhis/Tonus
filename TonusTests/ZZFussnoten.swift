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

    /// Sucht Breiten, bei denen der Text in seiner eigenen gemessenen Breite mehr Zeilen braucht.
    private struct Suche: Layout {
        let name: String
        func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
            for (i, sub) in subviews.enumerated() {
                var bad: [String] = [], count = 0
                for width in stride(from: 240.0, through: 361.0, by: 0.5) {
                    count += 1
                    let a = sub.sizeThatFits(ProposedViewSize(width: width, height: nil)), b = sub.sizeThatFits(ProposedViewSize(width: a.width, height: nil))
                    if b.height > a.height + 1 { bad.append("\(width)→\(a.width)") }
                }
                print("INFO Umbruch \(name) \(i): \(bad.count) von \(count) Breiten: \(bad.prefix(6).joined(separator: ", "))")
            }
            return CGSize(width: 300, height: 20)
        }
        func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) { for sub in subviews { sub.place(at: bounds.origin, proposal: .init(width: 300, height: nil)) } }
    }

    private static let key: LocalizedStringKey = "Wählst du nur Brust, kommt zum Beispiel eine Ruderübung dazu, damit die Belastung ausgewogen bleibt."

    private func show<V: View>(_ view: V, _ name: String) async throws {
        let window = UIWindow(windowScene: try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first))
        window.windowLevel = .alert + 1
        window.frame = UIScreen.main.bounds
        window.rootViewController = UIHostingController(rootView: view)
        window.makeKeyAndVisible()
        try await Task.sleep(for: .seconds(2))
        let attachment = XCTAttachment(image: UIGraphicsImageRenderer(bounds: window.bounds).image { _ in _ = window.drawHierarchy(in: window.bounds, afterScreenUpdates: true) })
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        window.isHidden = true
    }

    func testVarianten() async throws {
        let key = Self.key
        try await show(NavigationStack {
            Form {
                Section { Text("A schlicht") } footer: { Text(key) }
                Section { Text("B fixedSize") } footer: { Text(key).fixedSize(horizontal: false, vertical: true) }
                Section { Text("C SectionNote") } footer: { SectionNote("Wählst du nur Brust, kommt zum Beispiel eine Ruderübung dazu, damit die Belastung ausgewogen bleibt.") }
                Section { Text("D kleiner erlaubt") } footer: { Text(key).minimumScaleFactor(0.9) }
                Section { Text("E Satzsprache Englisch") } footer: { Text(key).typesettingLanguage(Locale.Language(languageCode: .english)) }
                Section { Text("F gemessen") } footer: { Messung(name: "F") { Text(key) } }
            }
            .navigationTitle("Fußnoten")
        }, "Probe Fußnoten")
        try await show(VStack {
            Suche(name: "Fußnote") {
                Text(key).font(.footnote)
                Text("Gewählte Muskeln bekommen etwas mehr Sätze.").font(.footnote)
                Text("Alles ist freiwillig. Das Alter sorgt für passende Belastung, die Größe für passende Geräte und Höhen. Größe und Gewicht zusammen ergeben den Eiweiß-Referenzwert, aber nie ein Kalorienziel. Vitamine und Mineralstoffe haben bei Frauen und Männern teils andere Referenzwerte.").font(.footnote)
                Text("Dann meldet sich Tonus auch bei gesperrtem iPhone, wenn es weitergeht. iOS fragt dich danach nach der Erlaubnis für Mitteilungen.")
            }
        }, "Probe Umbruch")
    }
}
#endif
