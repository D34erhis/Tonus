# Spezifikation kuratierte Lebensmittel (App „Tonus“)

Quelle: `/home/claude/work/bls_full.csv` (Bundeslebensmittelschlüssel 4.0, 7.140 Zeilen, Spalten: BLS Code, Lebensmittelbezeichnung, Food name, dann Nährstoffe je 100 g). Mit Python (csv) durchsuchen, nie komplett ausgeben.

Ziel: Wer in der App „Apfel“, „Ei“, „Haferflocken“ oder „Döner“ eintippt, bekommt sofort den passenden Alltagsnamen mit sinnvollen Portionen.

## Ausgabe: JSON-Liste
```json
[
  {"code": "F110100", "name": "Apfel", "aka": ["Äpfel", "Apfel mit Schale"], "cat": "obst", "rank": 5,
   "portions": [["1 mittelgroßer Apfel", 150], ["1 kleiner Apfel", 110], ["1 großer Apfel", 200]]}
]
```
- `code`: muss exakt in der CSV vorkommen und inhaltlich passen (Zubereitung, Fettstufe). Werte kurz auf Plausibilität prüfen (kcal, Eiweiß).
- `name`: kurzer Alltagsname, wie man ihn in einer App erwartet („Haferflocken, zart“, „Reis, gekocht“, „Vollmilch 3,5 %“). Jeder Name nur einmal. Bei Nudeln, Reis, Hülsenfrüchten, Haferflocken usw. den Zustand nennen, wenn er wichtig ist (roh/trocken oder gekocht) und beide Varianten aufnehmen.
- `aka`: 0–6 Suchbegriffe: Plural, Umgangssprache, regionale Namen (Semmel, Schrippe, Karotte/Möhre), englische Namen, bekannte Oberbegriffe. Keine Markennamen.
- `cat`: genau eine von: obst, gemuese, kartoffeln, brot, getreide, milch, kaese, ei, fleisch, wurst, fisch, huelsenfruechte, nuesse, fette, suess, snacks, gerichte, suppen, sossen, getraenke, fruehstueck, pflanzlich, gewuerze
- `rank`: 5 = isst fast jeder ständig, 4 = sehr häufig, 3 = häufig, 2 = gelegentlich, 1 = selten
- `portions`: 1–4 haushaltsübliche Portionen als [Bezeichnung, Gramm] (bei Getränken Milliliter = Gramm). Die typischste zuerst. Realistische Gewichte des essbaren Anteils (Ei M ohne Schale 55 g, Scheibe Mischbrot 45 g, Brötchen 60 g, Banane ohne Schale 120 g, Glas 200 g, Esslöffel Öl 10 g, Teelöffel Zucker 4 g). Keine wertenden Bezeichnungen.
- Neutral bleiben: keine Bewertung von Lebensmitteln als gut, schlecht, gesund oder ungesund.
- Vor Abschluss per Skript prüfen: gültiges JSON, alle Codes vorhanden, keine doppelten Namen, Portionen 1–1500 g, Kategorien gültig.
