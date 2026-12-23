import SwiftUI
import TonusCore

/// Erklärt offen, nach welchen Regeln der Coach entscheidet.
struct CoachInfoView: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        let rules = TrainingRules(app.profile)
        ScrollView {
            VStack(alignment: .leading, spacing: Space.block) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("So rechnet der Coach").font(.screenTitle).fixedSize(horizontal: false, vertical: true)
                    Text(unhyphenated: "Der Coach ist ein lernendes Rechenmodell auf deinem iPhone, kein Mensch und kein Chatbot. Er berechnet alles aus deinem Protokoll und deinen Angaben. Deshalb nennt er immer einen Grund.").foregroundStyle(Palette.inkSecondary)
                }
                section("Gewicht und Wiederholungen", [
                    "Aus Gewicht, Wiederholungen und Reserve schätzt er nach jeder Einheit, wie leistungsfähig du bei einer Übung bist. Einzelne gute oder schlechte Tage verschieben die Schätzung nur ein wenig.",
                    "Erst schaffst du mehr Wiederholungen im Zielbereich, dann steigt das Gewicht um den kleinsten Schritt, höchstens um \(Fmt.number(rules.maxLoadIncrease * 100, digits: 0)) %.",
                    "Zu schwer, unsicher in der Technik oder länger pausiert: Das Gewicht geht etwas zurück.",
                ])
                section("Erholung", [
                    "Jeder Satz belastet Haupt- und Hilfsmuskeln. Diese Belastung klingt über Stunden und Tage ab, bei großen Muskeln langsamer.",
                    "Schneidest du kurz nach einer Einheit schwächer ab als erwartet, rechnet er für diesen Muskel künftig mit mehr Zeit, sonst mit weniger.",
                    "Das bleibt eine grobe Einordnung. Wie weit ein Muskel wirklich erholt ist, kann keine App messen. Dein Gefühl zählt mehr.",
                ])
                section("Pläne", [
                    "Jede Einheit hat Plätze für Bewegungen wie Drücken, Ziehen oder Kniebeugen. Für jeden Platz gewinnt die Übung, die am besten zu Ausrüstung, Level, Einschränkungen und Vorlieben passt. Übungen, die du oft tauschst, schlägt er seltener vor.",
                    "Für dein Profil gelten höchstens \(rules.maxStrengthDays) Krafteinheiten pro Woche, mindestens \(rules.minReps) Wiederholungen und \(rules.reserve) Wiederholungen in Reserve.",
                ] + (app.profile.isMinor ? ["Unter 18 plant er moderate Gewichte, Technik zuerst, keine Maximalversuche und keine Abnehmziele."] : []))
                section("Grenzen", [
                    "Der Coach ersetzt keine Trainerin, keinen Arzt und keine Physiotherapie. Bei Schmerzen, Schwindel oder Vorerkrankungen hol dir bitte fachlichen Rat, bevor du weitertrainierst.",
                ])
                section("Fachliche Grundlage", [
                    "American College of Sports Medicine: Position Stand zum Krafttraining gesunder Erwachsener, 2026",
                    "Lloyd und andere: International Consensus on Youth Resistance Training, 2014",
                    "National Strength and Conditioning Association: Krafttraining im Alter, 2019",
                    "Schoenfeld, Ogborn und Krieger: Wochenumfang und Muskelaufbau, 2017",
                    "Zourdos und andere: Wiederholungen in Reserve, 2016",
                    "Weltgesundheitsorganisation: Leitlinien zu körperlicher Aktivität, 2020",
                    "Tudor-Locke und andere: Einteilung nach Schritten pro Tag, 2008",
                ])
            }
            .padding(Space.page)
        }
        .page()
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func section(_ title: LocalizedStringKey, _ lines: [String]) -> some View {
        Block(title) {
            VStack(alignment: .leading, spacing: 12) { ForEach(lines, id: \.self) { Text($0).fixedSize(horizontal: false, vertical: true) } }
        }
    }
}

/// Herkunft und Lizenzen aller mitgelieferten Daten.
struct SourcesView: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        SettingsPage(title: "Quellen und Lizenzen") {
            source("Lebensmittel", "Max Rubner-Institut (2025): Bundeslebensmittelschlüssel (BLS), Version 4.0, Deutsche Nährstoffdatenbank, Karlsruhe. Lizenz CC BY 4.0. Namen teils gekürzt, Portionen und Suchbegriffe ergänzt.",
                   [("Datensatz (DOI)", "https://doi.org/10.25826/Data20251217-134202-0"), ("Lizenz CC BY 4.0", "https://creativecommons.org/licenses/by/4.0/deed.de")])
            source("Produkte mit Barcode", "Open Food Facts und Mitwirkende. Auszug der in Deutschland verkauften Produkte, gefiltert auf plausible Werte. Open Database License (ODbL) 1.0, Inhalte unter der Database Contents License. Angaben stammen von Freiwilligen und können Fehler enthalten.",
                   [("Open Food Facts", "https://de.openfoodfacts.org"), ("Lizenz ODbL 1.0", "https://opendatacommons.org/licenses/odbl/1-0/")])
            source("Referenzwerte", "\(app.nutrition.references.source). Zahlenwerte zur Orientierung übernommen.", [("Referenzwerte der DGE", app.nutrition.references.url)])
            source("Übungen, Körperkarte und Figur", "Texte, Zeichnungen und Bewegungen sind eigens für Tonus entstanden. Es wurden keine fremden Bilder oder Videos verwendet.", [])
            source("Zeichen der Lebensmittelgruppen", "Teils eigene Zeichnungen, teils aus Lucide:\n\n\(Self.lucideLicense)", [("Lucide", "https://lucide.dev")])
        }
    }

    /// Die Lizenz verlangt den Wortlaut, deshalb nicht übersetzt.
    private static let lucideLicense = """
    ISC License
    Copyright (c) 2026 Lucide Icons and Contributors

    Permission to use, copy, modify, and/or distribute this software for any purpose with or without fee is hereby granted, provided that the above copyright notice and this permission notice appear in all copies.

    THE SOFTWARE IS PROVIDED "AS IS" AND THE AUTHOR DISCLAIMS ALL WARRANTIES WITH REGARD TO THIS SOFTWARE INCLUDING ALL IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS. IN NO EVENT SHALL THE AUTHOR BE LIABLE FOR ANY SPECIAL, DIRECT, INDIRECT, OR CONSEQUENTIAL DAMAGES OR ANY DAMAGES WHATSOEVER RESULTING FROM LOSS OF USE, DATA OR PROFITS, WHETHER IN AN ACTION OF CONTRACT, NEGLIGENCE OR OTHER TORTIOUS ACTION, ARISING OUT OF OR IN CONNECTION WITH THE USE OR PERFORMANCE OF THIS SOFTWARE.
    """

    private func source(_ title: LocalizedStringKey, _ text: String, _ links: [(String, String)]) -> some View {
        Section {
            Text(text).font(.subheadline)
            ForEach(links, id: \.1) { link in if let url = URL(string: link.1) { Link(link.0, destination: url) } }
        } header: { Text(title) }
    }
}
