# Spezifikation Übungstexte (App „Tonus“)

Stammdaten aller Übungen: `/home/claude/Tonus/tools/data/exercises_meta.txt` (Spaltenerklärung im Kopf). Du schreibst nur die Texte.

## Ausgabe: JSON-Objekt, Schlüssel = Übungs-ID
```json
{
  "push_up": {
    "aka": ["Push-up", "Liegestütze"],
    "summary": "Kräftigt Brust, Trizeps und vordere Schulter und schult die Rumpfspannung. Lässt sich überall machen und leicht abstufen.",
    "steps": [
      "Stütze die Hände etwas breiter als schulterbreit auf, die Finger zeigen nach vorn.",
      "Spanne Bauch und Gesäß an, sodass Kopf, Rücken und Beine eine Linie bilden.",
      "Senke die Brust kontrolliert ab, die Ellbogen zeigen schräg nach hinten.",
      "Drücke dich vom Boden weg, bis die Arme fast gestreckt sind."
    ],
    "cue": "Der Körper bleibt ein Brett.",
    "breathing": "Beim Absenken einatmen, beim Hochdrücken ausatmen.",
    "mistakes": [
      {"error": "Die Hüfte hängt durch.", "fix": "Gesäß anspannen und das Becken leicht aufrichten."},
      {"error": "Die Ellbogen stehen weit nach außen.", "fix": "Oberarme etwa 45 Grad zum Körper führen."}
    ],
    "safety": ["Bei Druck im Handgelenk auf den Fäusten oder auf Griffen stützen."]
  }
}
```

## Regeln
- `aka`: 1–4 gebräuchliche andere Namen (deutsch/englisch), wie jemand suchen würde. Nicht den Hauptnamen wiederholen.
- `summary`: 1–2 Sätze, höchstens 190 Zeichen: was die Übung trainiert und wofür sie sich eignet. Muskeln müssen zu den Stammdaten passen (primär/sekundär).
- `steps`: 3–5 Schritte, je höchstens 150 Zeichen, in der Reihenfolge Ausgangsposition → Bewegung → Rückweg. Bei einseitigen Übungen (Spalte einseitig = 1) endet der letzte Schritt mit dem Seitenwechsel.
- `cue`: ein einprägsamer Merksatz, höchstens 60 Zeichen.
- `breathing`: ein Satz, höchstens 100 Zeichen. Bei Halte- und Ausdauerübungen: ruhig weiteratmen o. ä.
- `mistakes`: 2–4 typische Technikfehler mit konkreter Korrektur, je Feld höchstens 100 Zeichen.
- `safety`: 1–2 Hinweise, je höchstens 140 Zeichen, spezifisch für diese Übung (Ablage/Sicherung, Gelenk, Gewichtswahl, freier Platz, Gerät richtig einstellen). Bei schweren freien Übungen: Sicherungsablagen oder Hilfsperson; Verschlüsse an der Hantel.
- Ansprache „du“, einfache, präzise Sätze, korrektes Deutsch mit Umlauten. Keine Anglizismen, wo es ein geläufiges deutsches Wort gibt. Keine Gedankenstriche, keine Emojis, keine Ausrufezeichen.
- Fachlich korrekt nach anerkannten Trainingsstandards. Keine Heilversprechen, nichts zu Fettverbrennung, Kalorien, Aussehen oder Idealfiguren. Schmerz ist nie ein Ziel; bei Schmerzen abbrechen.
- Die App wird auch von Jugendlichen genutzt: Technik vor Gewicht, keine Maximalversuche empfehlen.
- Kein Text wird aus dem Internet kopiert, alles selbst formulieren.

## Prüfung
Vor Abschluss mit einem kleinen Python-Skript prüfen: gültiges JSON, alle zugewiesenen IDs vorhanden, Feldlängen eingehalten, keine doppelten Schritte. Fehler beheben.
