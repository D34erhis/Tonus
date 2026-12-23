# Datenquellen

## Lebensmittel: `Data/foods.sqlite`

* Quelle: Max Rubner-Institut (2025): Bundeslebensmittelschlüssel (BLS), Version 4.0, Deutsche Nährstoffdatenbank,
  Karlsruhe. DOI [10.25826/Data20251217-134202-0](https://doi.org/10.25826/Data20251217-134202-0), CC BY 4.0.
* 7.142 Einträge. 830 davon haben von Hand gekürzte Alltagsnamen, Suchbegriffe, Portionen und einen Rang für die Suche
  (`tools/data/foods/*.json`). Die übrigen bekommen Portionen nach Regeln (`portion_rules.json`).
* „Spuren“ und Werte unter der Nachweisgrenze zählen als 0. Fehlende Angaben bleiben fehlend und werden in der App als
  Lücke gezählt, nicht als 0.
* Gegenprobe: Bei 7.082 von 7.142 Einträgen weicht die Energie höchstens 6 % oder 8 kcal von der Summe aus Eiweiß, Fett,
  Kohlenhydraten, Ballaststoffen und Alkohol ab. Die übrigen 60 enthalten vor allem organische Säuren oder Malz, deren
  Energie in dieser einfachen Rechnung fehlt (zum Beispiel Essig und Zitronensäure).

## Produkte: `Data/products.sqlite`

* Quelle: Gesamtexport von [Open Food Facts](https://de.openfoodfacts.org), ODbL 1.0, Inhalte unter der Database Contents License.
* 232.879 in Deutschland verkaufte Produkte mit gültiger EAN, Namen und plausiblen Nährwerten. Aussortiert wurden unter
  anderem falsche Prüfziffern, unmögliche Summen und Tierfutter (`tools/off_filter.awk`, `tools/off_clean.py`).
* Vitamine und Mineralstoffe sind bei Produkten selten angegeben und deshalb nicht enthalten.
* Online-Nachschlagen ist freiwillig und fragt vorher um Erlaubnis. Benutzt werden nur dokumentierte Schnittstellen:
  `world.openfoodfacts.org/api/v2/product/{barcode}.json` und `search.openfoodfacts.org/search`.

## Referenzwerte: `reference_values.json`

Deutsche und Österreichische Gesellschaft für Ernährung: Referenzwerte für die Nährstoffzufuhr, 3. Auflage 2025. Einzelne
Zahlenwerte nach Alter, Bezugsgruppe und Art des Werts (Empfehlung, Schätzwert, Richtwert). Die App zeigt sie als
Orientierung, nie als Ziel.

Eiweiß in Gramm pro Tag stammt aus [derselben Quelle](https://www.dge.de/wissenschaft/referenzwerte/protein/). Sind
Gewicht und Größe eingetragen, rechnet die App bei Erwachsenen wie die DGE: im Normalgewicht mit dem eigenen Gewicht,
sonst mit dem Gewicht, das bei dieser Größe einem BMI von 22 entspricht
([Fragen und Antworten der DGE](https://www.dge.de/fileadmin/dok/gesunde-ernaehrung/faq/DGE-FAQ-Protein-2021.pdf), Frage 7).

## Fotoerkennung: `photo_labels.json`

233 der 1303 Bildbegriffe von Apples `VNClassifyImageRequest` (vollständige Liste: `tools/data/vision_begriffe.txt`), von
Hand Lebensmitteln, üblichen Mengen und ähnlich aussehenden Gerichten zugeordnet (`tools/build_photo_labels.py`). Dass
alle Begriffe in der aktuellen iOS-Fassung vorkommen, prüft `PhotoLabelTests` im Simulator.

`PhotoFoodMapper` wertet die Begriffe aus: Unterbegriff vor Oberbegriff (Croissant statt Brot), Gericht vor Zutat
(Cheeseburger statt Käse, Salat und Brot), nur eins von zwei zum Verwechseln ähnlichen Dingen (Kaffee oder Tee).

Abgestimmt ist das an echten Fotos: `tools/fotoprobe.swift` lädt auf einem Mac frei lizenzierte Bilder von Wikimedia
Commons und wertet sie genauso aus wie die App. Stand 23. Dezember 2026, von Hand durchgesehen: Bei 69 von 108 Fotos stand
das Hauptgericht in den Vorschlägen, bei 18 fehlte ein Teil oder es war erst unter „Genauer wählen“ zu finden, bei 21 lag
die Erkennung daneben. Schwach ist sie bei gekochten Eiern, Lasagne, Fisch und Hähnchen. Mengen erkennt sie nicht.

## Übungen, Körperkarte, Bewegungen

Eigene Texte (`tools/data/exercise_texts`), eigene Stammdaten (`exercises_meta.txt`), eigene Zeichnung
(`tools/build_bodymap.py`) und eigene Bewegungen (`Motion/`). Fachliche Grundlagen des Coaches: [COACH.md](COACH.md).

## Neu erzeugen

```bash
python3 tools/bls_read.py BLS_4_0.xlsx bls_full.csv
zcat en.openfoodfacts.org.products.csv.gz | awk -f tools/off_filter.awk > off_de.tsv
python3 tools/off_clean.py                      # liest off_de.tsv, schreibt off_clean.pkl
python3 tools/build_food_db.py bls_full.csv off_clean.pkl Data
python3 tools/build_exercises.py
python3 tools/build_bodymap.py
python3 tools/build_photo_labels.py
```
