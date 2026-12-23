# Projektstand

Stand: 23. Dezember 2026. Diese Datei reicht, um das Projekt in einer neuen Sitzung ohne Vorwissen fortzusetzen.

## Kurz

Die App ist vollständig programmiert, wird bei jedem Hochladen nach `main` auf GitHub mit Xcode 26.3 gebaut und dort im
Simulator (iPhone 15, iOS 26) getestet. Die installierbare Datei entsteht im selben Lauf. **Auf einem echten iPhone lief
sie noch nicht**, das kann nur der Besitzer prüfen.

Das Repository ist öffentlich, weil Mac-Läufer dort kostenlos sind.

## Geprüft und nicht geprüft

| Was | Wie geprüft | Ergebnis |
|---|---|---|
| Kern: Coach, Pläne, Ernährung, Suche, Statistik, Speicher, Sicherung, Abgleich, Fotozuordnung | `swift test` in `Packages/TonusCore`, Linux | 67 Tests, 0 Fehler |
| App-Schicht: Training mitschreiben, Tagebuch, Vorschläge, Löschen, Wiederherstellen, Abgleich über eine Datei | `TonusTests`, Linux mit Nachbildungen und Simulator | 24 Tests, 0 Fehler |
| Verschlüsselte Sicherung, Bildbegriffe, Live-Aktivität, Bildertour | `TonusTests`, nur Simulator | 7 Tests, 0 Fehler |
| Wege durch die App: Einführung, Plan, Wunsch, Muskelauswahl, Training, Eintippen, Tagebuch, Barcode-Nummer, eigenes Lebensmittel, Onlinesuche, Löschen, alle Reiter | `TonusUITests`, Simulator | 14 Tests, 0 Fehler |
| Aussehen aller Bildschirme, hell und dunkel, die wichtigsten auch mit großer Schrift | Bildertour im Simulator, von Hand durchgesehen | in Ordnung |
| Bau und Archiv für das iPhone | Xcode 26.3 auf GitHub | erfolgreich, keine Warnungen im eigenen Code |
| Fotoerkennung | 108 freie Fotos auf einem Mac mit derselben Bilderkennung ausgewertet | Hauptgericht bei 69 dabei, bei 18 teilweise, bei 21 daneben ([Einzelheiten](docs/DATENQUELLEN.md)) |
| Start mit drei Jahren Trainingsdaten (469 Trainings) | Messung unter Linux, unoptimiert | 0,4 Sekunden |
| Abruf bei Open Food Facts | echte Anfrage im Simulator, Auswertung mit Beispieldaten getestet | Produkt gefunden |
| Live-Aktivität | Bilder von Sperrbildschirm und Dynamic Island aus dem Simulator | zählt die Pause herunter |
| Kamera, Barcode scannen, Texterkennung, Apple Health, Bewegungssensor, Mitteilungen, Face ID, iCloud-Ordner | – | **nur auf dem iPhone prüfbar, noch nicht gelaufen** |

## Nächste Schritte

1. IPA installieren und auf dem iPhone durchgehen: Barcode, Foto, Nährwerttabelle, Health, Pausenmitteilung,
   Live-Aktivität, App-Sperre, Abgleich, Onlinesuche.
2. Wünsche und Fehler aus der Benutzung einarbeiten.
3. Der Zweig `pruefung/fotos` stammt aus der Abstimmung der Fotoerkennung und kann gelöscht werden.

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
  geprüft werden. Gekochte Eier, Lasagne, Fisch und Hähnchen erkennt sie oft nicht. Aus bestätigten Fotos erkennt die
  App ähnliche Mahlzeiten wieder.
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
