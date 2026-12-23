# Architektur

## Überblick

```
Tonus (App)                          TonusCore (Swift-Paket, nur Foundation + SQLite)
┌───────────────────────────┐        ┌──────────────────────────────────────────┐
│ Features  SwiftUI-Ansichten│  nutzt │ Model         Profil, Übung, Plan, Training,│
│ Design    Farben, Schrift, │ ─────▶ │               Lebensmittel, Einstellungen  │
│           Karte, Diagramme │        │ Persistence   Dokumentenspeicher, Sicherung│
│ App       AppModel,        │        │ Coach         Regeln, Modell, Pläne, Rat   │
│           NutritionStore   │        │ Nutrition     Katalog, Tag, Rückblick, OFF │
│ Services  Health, Kamera,  │        │ Progress      Statistik, Umfang, Aktivität │
│           Vision, Sync,    │        │ Anatomy       Körperkarte, Trefferprüfung  │
│           Mitteilungen     │        │ Motion        3D-Figur und Bewegungen      │
└───────────────────────────┘        └──────────────────────────────────────────┘
```

* **Fachlogik hat keine Oberfläche und keine Apple-Bibliotheken.** Sie läuft unter Linux und ist dort getestet.
* `AppModel` hält den Zustand (`@Observable`, Hauptthread), schreibt sofort in die Datenbank und lässt den Coach neu rechnen.
* `NutritionStore` ist der Teilzustand für Tagebuch, Katalog, Rezepte und Fotos.
* `ActiveWorkout` steuert ein laufendes Training. Jeder Satz wird gespeichert, ein Absturz verliert nichts.
* Dienste kapseln je ein System-Framework. Fällt eines aus, bleibt der Rest nutzbar.

## Speicher

`DocumentStore` legt JSON-Dokumente mit Art, Kennung, Tag und Änderungszeit in SQLite ab. Gründe gegen SwiftData: Der Kern
soll ohne Apple-Bibliotheken testbar sein, Sicherung und Abgleich brauchen eine klare Änderungszeit je Dokument, und
Löschungen müssen als Marke erhalten bleiben. Unlesbare Dokumente werden übersprungen und gemeldet, nie gelöscht.

* Dateischutz `completeUnlessOpen`: iOS verschlüsselt die Datenbank, solange das iPhone gesperrt ist.
* Die Sicherung ist eine JSON-Datei, auf Wunsch mit AES-256-GCM und PBKDF2 (310.000 Runden) verschlüsselt.
* Der Abgleich führt pro Dokument die neueste Fassung zusammen. Er braucht keinen iCloud-Container und deshalb kein
  bezahltes Entwicklerkonto. Die Abgleichsdatei selbst ist nicht zusätzlich verschlüsselt, das steht so auch in der App.

## Oberfläche

* Grundfarben sind Magnesiaweiß oder Schwarz mit Tinte. Farbe trägt immer Bedeutung und stammt von genormten
  Hantelscheiben: Rot = Training und Eiweiß, Blau = Erholung, Wasser und Fett, Gelb = Energie und Kohlenhydrate,
  Grün = geschafft und Ballaststoffe.
* Titel und Zahlen stehen in der breiten SF Pro. `FittingTitle` verhindert, dass lange deutsche Wörter zerfallen.
* Die beladene Hantel ist die Datengrafik der App: Nährstoffe, Trainingswoche, Einführung und Scheibenrechner.
* Körperkarte und Übungsfigur sind eigene Vektorgrafik, gezeichnet mit `Canvas`. Es gibt keine Bilddateien von Übungen.
* Meldungen und Fehler liegen in einem eigenen Fenster (`OverlayWindow`), damit sie auch über geöffneten Blättern erscheinen.

## Tests

| Ebene | Ort | Läuft auf |
|---|---|---|
| Fachlogik | `Packages/TonusCore/Tests` | Linux, macOS |
| App-Schicht | `TonusTests` | Linux mit Nachbildungen, iOS-Simulator |
| Verschlüsselung, Bildbegriffe | `TonusTests` (nur iOS) | iOS-Simulator |
| Bildertour: jeder Bildschirm hell, dunkel und mit großer Schrift | `ScreenTourTests` | iOS-Simulator |
| Wege durch die App | `TonusUITests` | iOS-Simulator |

`tools/Vorschau` bildet die benutzten Teile von SwiftUI und anderen Apple-Bibliotheken nach. Damit lassen sich ohne Mac
Typen prüfen, Tests ausführen und Bildschirme zeichnen. Signaturen und Darstellung dort sind selbst geschrieben. Ein
fehlerfreier Lauf ist ein starkes Indiz, aber kein Beweis, dass Xcode die App baut.

Die Liste der Bildschirme (`TonusTests/Screens.swift`) nutzen beide: die gezeichnete Vorschau und die Bildertour. Die
Bilder der Tour liegen nach jedem Lauf im Artefakt *simulator-ergebnisse*, `manifest.json` darin nennt ihre Namen.

## Erweitern

* **Übung ergänzen:** Zeile in `tools/data/exercises_meta.txt`, Text in `tools/data/exercise_texts/`, Bewegung in
  `Motion/`, dann `tools/build_exercises.py`. Tests melden, wenn etwas fehlt.
* **Sprache ergänzen:** Texte der App stehen als deutsche Schlüssel im Code und werden von Xcode in
  `Localizable.xcstrings` gesammelt. Der Kern nutzt `L("…")` mit eigenem Bundle. Übungstexte und Lebensmittelnamen liegen
  als Daten vor und brauchen eine eigene Fassung je Sprache.
* **Neue Einstellung:** Feld in `AppSettings`, `UserProfile` oder `LocalState` mit Vorgabewert. `DocumentStore.load`
  ergänzt fehlende Felder und übergeht unverständliche, alte und neue Fassungen bleiben also lesbar.
* **Neues Feld in Training, Plan, Tagebuch oder Rezept:** immer optional anlegen. Der Test `testFormatOneStaysReadable`
  liest eine eingefrorene Sicherung der ersten Fassung und schlägt an, wenn das vergessen wird.
