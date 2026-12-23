# Tonus

Private Fitness- und Ernährungs-App für das iPhone 15 (iOS 17 oder neuer). Deutsch, kostenlos, ohne Konto, ohne Werbung,
ohne eigenen Server. Die wichtigsten Funktionen laufen ohne Internet.

> **Stand:** Gebaut mit Xcode und im iPhone-15-Simulator getestet. Auf einem echten iPhone noch nicht geprüft.
> Einzelheiten stehen in [PROJECT_STATUS.md](PROJECT_STATUS.md).

## Was die App kann

**Training**
* Muskeln auf einer Körperkarte antippen (vorn, hinten oder als Liste) und daraus eine Einheit oder einen Wochenplan machen
* Pläne passend zu Alter, Level, Zeit, Tagen, Ausrüstung, Vorlieben und Einschränkungen, jederzeit änderbar
* 224 Übungen mit Anleitung, Fehlern, Sicherheit, Alternativen und einer drehbaren, animierten Figur
* Training mitschreiben: Gewicht, Wiederholungen, Reserve, Pausenuhr, Scheibenrechner, Supersätze, Live-Aktivität auf dem Sperrbildschirm
* Der Coach lernt aus jedem Satz, begründet jeden Vorschlag und berücksichtigt Erholung, Tagesform und Pausen

**Ernährung**
* 7.142 Lebensmittel mit bis zu 53 Nährwerten und 232.879 Produkte mit Barcode sind in der App gespeichert
* Suche, Barcode, Nährwerttabelle abfotografieren, Mahlzeit fotografieren, eigene Lebensmittel, Rezepte, Vorlagen
* Tagebuch mit eigenen Mahlzeiten, Trinkmenge, Vitaminen und Mineralstoffen neben den Referenzwerten der DGE
* Keine Kalorienziele, keine Defizite, keine guten oder schlechten Lebensmittel

**Übersicht**
* Anpassbare Startseite, Fortschritt je Übung, Bestleistungen, Regelmäßigkeit, Muskelverteilung
* Apple Health oder ersatzweise der Bewegungssensor: Schritte, Strecke, aktive Minuten, Puls, Schlaf
* Verschlüsselte Sicherung, CSV-Export, Abgleich über einen Ordner deiner Wahl (zum Beispiel iCloud Drive), vollständiges Löschen, App-Sperre

## Auf das iPhone bringen

**Ohne Mac.** Bei jedem Hochladen nach `main` baut GitHub die App ([Ablauf](.github/workflows/ios-build.yml)).
1. Auf GitHub unter *Actions* den letzten grünen Lauf öffnen und unten **Tonus-IPA** herunterladen.
2. `Tonus.ipa` mit Sideloadly oder AltStore und der eigenen Apple-ID installieren (unter Windows vorher iTunes und iCloud
   von apple.com, nicht aus dem Microsoft Store). Lehnt das Werkzeug die Datei wegen der Health-Berechtigung ab,
   `Tonus-ohne-Apple-Health.ipa` nehmen. Schritte liest Tonus dann vom Bewegungssensor.
3. Auf dem iPhone unter *Einstellungen, Allgemein, VPN und Geräteverwaltung* dem eigenen Entwicklerprofil vertrauen und
   unter *Datenschutz & Sicherheit* den Entwicklermodus einschalten.

Mit kostenloser Apple-ID läuft die Signatur nach 7 Tagen ab. Danach dieselbe Datei erneut installieren, die Daten bleiben
erhalten, solange die App nicht gelöscht wird.

**Mit Mac.** `Tonus.xcodeproj` in Xcode 16 oder neuer öffnen, beim Ziel *Tonus* und *TonusWidgets* unter *Signing* das
eigene Team wählen, iPhone anschließen, starten. So funktioniert Apple Health auch mit kostenloser Apple-ID.

## Entwickeln

```bash
cd Packages/TonusCore && swift test        # Kern: Coach, Ernährung, Statistik, Datenbank (Linux und macOS)
cd tools/Vorschau && swift test            # App-Schicht mit nachgebildeten Apple-Bibliotheken (Linux)
tools/vorschau.sh "03,16" dunkel           # Bildschirme ohne Mac zeichnen
python3 tools/build_xcodeproj.py           # nur nach Änderungen an Zielen oder Build-Einstellungen
```

| Ordner | Inhalt |
|---|---|
| `Tonus/` | App: Oberfläche (`Features`), Designsystem (`Design`), Systemdienste (`Services`), Zustand (`App`) |
| `TonusWidgets/`, `Shared/` | Live-Aktivität |
| `Packages/TonusCore/` | Fachlogik ohne Oberfläche, vollständig testbar |
| `Data/` | Lebensmittel- und Produktdatenbank (SQLite) |
| `TonusTests/`, `TonusUITests/` | Unit- und Oberflächentests |
| `tools/` | Erzeugt Daten, Icon, Projektdatei und Vorschaubilder |
| `docs/` | [Architektur](docs/ARCHITEKTUR.md), [Coach](docs/COACH.md), [Datenquellen](docs/DATENQUELLEN.md), [Lizenzen](docs/LIZENZEN.md) |

## Hinweis

Tonus ersetzt keine ärztliche Beratung. Der Coach schätzt Belastung und Erholung aus deinem Protokoll. Messen kann er sie nicht.
