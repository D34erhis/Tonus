# Projektstand

Stand: 23. Dezember 2026. Diese Datei reicht, um das Projekt in einer neuen Sitzung ohne Vorwissen fortzusetzen.

## Kurz

Die App ist vollständig programmiert. **Sie wurde noch nie mit Xcode gebaut und lief noch auf keinem iPhone und in keinem
Simulator**, weil kein Mac verfügbar war. Alles für den Bau auf GitHub-Läufern liegt bereit.

**Einziger offener Schritt, der den Besitzer braucht:** ein öffentliches GitHub-Repository, in das dieses Projekt
hochgeladen werden darf (öffentlich, weil Mac-Läufer dort kostenlos sind).

## Geprüft und nicht geprüft

| Was | Wie geprüft | Ergebnis |
|---|---|---|
| Kern: Coach, Pläne, Ernährung, Suche, Statistik, Speicher, Sicherung, Abgleich | `swift test` in `Packages/TonusCore`, Linux, Swift 6.2.4 | 57 Tests, 0 Fehler |
| App-Schicht: Training mitschreiben, Tagebuch, Vorschläge, Löschen, Wiederherstellen | `swift test` in `tools/Vorschau`, Apple-Bibliotheken nachgebildet | 21 Tests, 0 Fehler |
| Syntax und Typen aller App- und Widget-Dateien | Übersetzt gegen selbst geschriebene Signaturen | keine Fehler, **ersetzt Xcode nicht** |
| Zwei unabhängige Durchsichten des gesamten App-Codes gegen Apples Dokumentation | gelesen, nicht gebaut | kein Baufehler gefunden, rund 20 Fehler im Ablauf gefunden und behoben |
| Aussehen aller 37 Bildschirme, hell und dunkel | mit eigener Nachbildung gezeichnet und durchgesehen | in Ordnung, **keine echten Screenshots** |
| Rechenzeit | Messung unter Linux (Release): Übungsfigur 0,1 ms je Bild, Lebensmittelsuche 12 bis 46 ms, Datenbank öffnen 70 ms | reicht rechnerisch für 60 Bilder pro Sekunde, **auf dem iPhone nicht gemessen** |
| Projektdatei | mit einem Parser gelesen, alle Verweise vorhanden | in Ordnung, nie in Xcode geöffnet |
| Bau mit Xcode, Simulator, Oberflächentests (7), Tests für Verschlüsselung und Bildbegriffe | – | **noch nicht gelaufen** |
| Kamera, Barcode, Fotoerkennung, Texterkennung, Apple Health, Bewegungssensor, Mitteilungen, Live-Aktivität, Face ID, iCloud-Ordner | – | **nur auf dem iPhone prüfbar, noch nicht gelaufen** |
| Abruf bei Open Food Facts | Adressen und Felder mit der offiziellen Dokumentation verglichen, Auswertung mit Beispieldaten getestet | echter Abruf noch nicht gelaufen |

## Nächste Schritte

1. Repository verbinden, `git push` nach `main`. Der Ablauf `.github/workflows/ios-build.yml` startet von selbst.
2. Fehler aus `xcodebuild.log` beheben, bis alle drei Aufgaben grün sind. Wahrscheinlichste Stellen: abweichende
   Signaturen von HealthKit, Charts, Vision, ActivityKit; Bindung der Unit-Tests an die App.
3. Screenshots aus dem Artefakt *simulator-ergebnisse* ansehen und die Gestaltung am echten Bild nachziehen.
4. `INFO Vision kennt …` im Testprotokoll lesen und `tools/build_photo_labels.py` um passende Begriffe ergänzen.
5. IPA installieren und auf dem iPhone durchgehen: Barcode, Foto, Nährwerttabelle, Health, Pausenmitteilung,
   Live-Aktivität, App-Sperre, Abgleich.

## Entscheidungen

| Thema | Entscheidung | Grund |
|---|---|---|
| Speicher | eigener Dokumentenspeicher auf SQLite statt SwiftData | testbar ohne Mac, Sicherung und Abgleich einfach, Format unter eigener Kontrolle |
| Coach | nachvollziehbares Rechenmodell statt Sprachmodell | iPhone 15 hat kein lokales Apple-Modell, Cloud kostet Geld und gibt Daten weiter |
| Übungsbilder | eigene animierte 3D-Figur | keine fremden Rechte, passt zu jeder Übung, 0 MB Videos |
| Lebensmittel | BLS 4.0 und Auszug aus Open Food Facts in der App | kostenlos, frei lizenziert, ohne Internet nutzbar |
| Abgleich | Datei in einem selbst gewählten Ordner | iCloud-Container braucht ein bezahltes Entwicklerkonto |
| Mindestversion | iOS 17 | Observation, Diagramm-Auswahl; läuft auf dem iPhone 15 ab Werk |
| Fremdpakete | keine | weniger Risiko, nichts lädt nach |

Mehr dazu: [Architektur](docs/ARCHITEKTUR.md), [Coach](docs/COACH.md), [Datenquellen](docs/DATENQUELLEN.md).

## Bekannte Grenzen

* **7 Tage:** Mit kostenloser Apple-ID muss die App wöchentlich neu signiert werden. Das legt Apple fest.
* **Apple Health beim Sideload:** Ob Sideloadly oder AltStore die Health-Berechtigung übernehmen, ist offen. Ersatz ist
  der Bewegungssensor (Schritte und Strecke, 7 Tage). Schlaf und Puls gibt es dann nicht.
* **Fotoerkennung:** erkennt typische Lebensmittel, keine Mengen. Mengen sind übliche Portionen mit Spanne und müssen
  geprüft werden. Aus bestätigten Fotos erkennt die App ähnliche Mahlzeiten wieder.
* **Abgleichsdatei** ist nicht zusätzlich verschlüsselt. Die Sicherung kann ein Passwort bekommen.
* **Freitext** beim Coach versteht Zeit, Muskeln, Geräte und Einschränkungen, führt aber kein Gespräch.
* **Bewegte Last** zählt bei Kurzhanteln das Gewicht einer Hantel, so wie es eingetragen wird.
* **Vitamine und Mineralstoffe** fehlen bei Barcode-Produkten, weil die Quelle sie kaum enthält. Die App zeigt die Lücke an.
* **Sprachen:** Nur Deutsch ist vorhanden, die App ist für weitere vorbereitet.
* Im dunklen Modus liegt das Gelb der Diagramme knapp außerhalb des üblichen Helligkeitsbands. Es ist immer beschriftet.

## Arbeiten am Projekt

```bash
cd Packages/TonusCore && swift test                 # nach jeder Änderung am Kern
cd tools/Vorschau && swift build && swift test      # Typprüfung und Tests der App-Schicht
tools/vorschau.sh "05,13" dunkel                    # einzelne Bildschirme ansehen
```

* Nutzt eine Ansicht eine neue Apple-Schnittstelle, braucht `tools/Vorschau/Stubs` eine passende Signatur. Dort die
  Signatur aus Apples Dokumentation übernehmen, nicht raten.
* Neue Swift-Dateien findet Xcode selbst (synchronisierte Ordner). `tools/build_xcodeproj.py` nur bei neuen Zielen starten.
* Neue Felder in gespeicherten Typen: siehe „Erweitern“ in der Architektur.
