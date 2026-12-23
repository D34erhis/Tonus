# So arbeitet der Coach

Der Coach ist kein Sprachmodell. Er ist ein nachvollziehbares Rechenmodell im Paket `TonusCore` und wird nach jeder
Änderung vollständig aus dem Trainingsprotokoll neu berechnet. Es gibt keinen versteckten Lernzustand: Wer ein Training
löscht, bekommt danach genau die Einschätzung, die ohne dieses Training entstanden wäre.

**Warum kein Sprachmodell?** Apples lokales Sprachmodell (Foundation Models) läuft erst ab iPhone 15 Pro, nicht auf dem
iPhone 15. Cloud-Modelle kosten Geld oder verlangen Schlüssel und würden Gesundheitsdaten weitergeben. Beides schließt
der Auftrag aus. Freie Wünsche („25 Minuten, nur Kurzhanteln, Schulter zwickt“) wertet `WishParser` mit Regeln aus.

## Bausteine

| Datei | Aufgabe |
|---|---|
| `TrainingRules` | Obergrenzen nach Alter und Level: Tage, Wiederholungen, Reserve, Wochensätze, größte Steigerung |
| `CoachModel` | Leistungsfähigkeit je Übung, Belastung und Erholung je Muskel, Vorlieben, Tagesform |
| `LoadAdvisor` | Gewicht und Wiederholungen für die nächste Einheit, Aufwärmsätze |
| `PlanGenerator`, `SessionBuilder` | Wochenpläne und einzelne Einheiten |
| `PlanAdvisor` | Vorschläge: tauschen, kürzen, weniger Tage, leichte Woche, Level anheben |
| `WishParser` | Versteht einfache deutsche Sätze |

## Leistungsfähigkeit

* Gewichtsübungen: `Gewicht × (1 + min(Wdh. + Reserve, 20) / 30)` nach Epley, ergänzt um die angegebene Reserve.
* Körpergewicht: Wiederholungen plus Reserve, Zusatzgewicht erhöht den Wert. Halteübungen: Sekunden.
* Aus den zwei besten Sätzen je Einheit entsteht eine Beobachtung. Ein Kalman-Filter auf logarithmischer Skala
  verrechnet sie mit der bisherigen Schätzung. Fehlt die Reserve, gilt die Beobachtung als ungenauer.
* Der Trend ist die mittlere Steigung aller Punktpaare (Theil-Sen) und damit robust gegen Ausreißer.
  Er erscheint erst ab vier Einheiten über mindestens zwei Wochen.

## Steigerung

Doppelte Progression: erst mehr Wiederholungen im Zielbereich, dann mehr Gewicht um den kleinsten verfügbaren Schritt.
Unter 18 muss das obere Ziel zweimal bestätigt sein. Zurück geht es bei Beschwerden, unsicherer Technik, schlechter
Tagesform, verfehltem Zielbereich und nach Pausen ab drei Wochen.

## Belastung und Erholung

Jeder Arbeitssatz erzeugt einen Reiz (Hauptmuskel 1, Hilfsmuskel 0,45, abhängig von Übungstyp und Reserve), der mit
einer Halbwertszeit von etwa 23 bis 30 Stunden abklingt. Ab 60 Jahren gilt der Faktor 1,25. Schneidet jemand trotz
Restbelastung schwächer oder stärker ab als erwartet, passt sich der persönliche Faktor in kleinen Schritten an
(Grenzen 0,75 bis 1,5).

Die Halbwertszeiten sind Annahmen dieses Modells, keine Messwerte und nicht aus einer einzelnen Studie abgeleitet.
Die App zeigt darum nur drei Stufen („Bereit“, „Erholt sich noch“, „Zuletzt stark belastet“), Spannen in Tagen und den
Hinweis, dass es eine Schätzung ist.

## Einheiten für gewählte Muskeln

Zuerst kommen Übungen, die die Auswahl direkt trainieren, dann der Ausgleich, dann Übungen, bei denen sie mithilft. Ein
Muskel bekommt an einem Tag höchstens etwa 60 Prozent seines Wochenumfangs, der Rumpf und mithelfende Muskeln bis zu
90 Prozent. Diese Anteile sind Festlegungen dieser App. Füllt die Auswahl die gewünschte Zeit nicht oder fehlt für einen
Muskel jede passende Übung, sagt die App das, statt die Einheit mit unpassenden Übungen zu verlängern.

## Trainingsarten

* Kraft: schwerere Bereiche, längere Pausen, mehr Langhantel. Muskelaufbau: mittlere Bereiche.
* Kraftausdauer: mehr Wiederholungen, kürzere Pausen. Eigenes Körpergewicht: Übungen ohne Gewichte haben Vorrang.
* Kondition: zum Schluss drei Sätze einer Konditionsübung, wenn die Zeit reicht.
* Beweglichkeit: zum Schluss zwei bis drei Dehnübungen für die Muskeln, die am meisten gearbeitet haben. Ist sie der
  einzige Wunsch, bekommt die Hälfte der Tage eigene Einheiten für Ausdauer und Beweglichkeit.

## Aktivität

`ActivityLevel` ordnet Schritte und aktive Minuten der letzten Tage grob ein. Die Schrittgrenzen (5.000, 7.500, 12.500)
folgen Tudor-Locke und gelten nur für Erwachsene, unter 18 zeigt die App daher nur Mittelwerte und die Empfehlung der WHO.
Die Einordnung verändert weder Trainingspläne noch Nährwerte. Die Schlafdauer aus Apple Health fließt
neben den eigenen Angaben in die Tagesform ein.

## Leitplanken

| Gruppe | Krafttage | Wdh. ab | Reserve | größte Steigerung |
|---|---|---|---|---|
| unter 14 | 3 | 10 | 3 | 5 % |
| 14 bis 17 | 4 | 8 | 3 | 5 % |
| Erwachsene, Einstieg | 4 | 8 | 3 | 8 % |
| Erwachsene, fortgeschritten / erfahren | 5 / 6 | 4 | 2 | 8 % |
| ab 60 | 3 bis 4 | 8 | 2 bis 3 | 8 % |

Die Trainingszeit begrenzt das gewählte Level (`planningLevel`): unter sechs Monaten plant der Coach wie beim Einstieg,
unter zwei Jahren höchstens wie bei „Fortgeschritten“. Die Einteilung folgt der ACSM-Stellungnahme von 2009.

Die Körpergröße wirkt an zwei Stellen: Unter 1,55 m und über 1,95 m bevorzugt der Plan Kabel, Hanteln und
Körpergewicht, weil viele Maschinen dafür nicht gebaut sind (Grenzen sind eine Annahme dieser App). Bei Aufstiegen und
Kniebeugen zur Bank nennt die Übung eine passende Höhe. Grundlage ist die mittlere Kniehöhe von 28,5 % der Körpergröße.

Übungen, die für Jugendliche ungeeignet sind (`youth: later`), kommen unter 18 nie in einen automatischen Plan. Es gibt
keine Maximalversuche, keine Kalorienziele und keine Abnehmpläne.

## Fachliche Quellen

* American College of Sports Medicine Position Stand: *Resistance Training Prescription for Muscle Function,
  Hypertrophy, and Physical Performance in Healthy Adults: An Overview of Reviews.* Med Sci Sports Exerc, April 2026.
  <https://pmc.ncbi.nlm.nih.gov/articles/PMC12965823>. Daraus: jede große Muskelgruppe mindestens zweimal pro Woche, für
  Muskelaufbau rund 10 Sätze pro Woche, wichtiger als Feinheiten ist Regelmäßigkeit.
* American College of Sports Medicine: *Progression models in resistance training for healthy adults.*
  Med Sci Sports Exerc 2009;41(3):687–708. doi:10.1249/MSS.0b013e3181915670. Daraus: fortgeschritten ab etwa sechs
  Monaten regelmäßigem Training, erfahren nach Jahren.
* Drillis R, Contini R: *Body Segment Parameters.* New York University, 1966. Daraus: mittlere Kniehöhe.
* Lloyd RS et al.: *Position statement on youth resistance training: the 2014 International Consensus.*
  Br J Sports Med 2014;48(7):498–505. doi:10.1136/bjsports-2013-092952
* Fragala MS et al.: *Resistance Training for Older Adults: Position Statement From the NSCA.*
  J Strength Cond Res 2019;33(8):2019–2052. doi:10.1519/JSC.0000000000003230
* Schoenfeld BJ, Ogborn D, Krieger JW: *Dose-response relationship between weekly resistance training volume and
  increases in muscle mass.* J Sports Sci 2017;35(11):1073–1082. doi:10.1080/02640414.2016.1210197
* Zourdos MC et al.: *Novel Resistance Training-Specific RPE Scale Measuring Repetitions in Reserve.*
  J Strength Cond Res 2016;30(1):267–275. doi:10.1519/JSC.0000000000001049
* Bull FC et al.: *World Health Organization 2020 guidelines on physical activity and sedentary behaviour.*
  Br J Sports Med 2020;54(24):1451–1462. doi:10.1136/bjsports-2020-102955
* Tudor-Locke C, Hatano Y, Pangrazi RP, Kang M: *Revisiting “how many steps are enough?”*
  Med Sci Sports Exerc 2008;40(7 Suppl):S537–S543.
* Helms ER et al.: *Application of the Repetitions in Reserve-Based RPE Scale for Resistance Training.*
  Strength Cond J 2016;38(4):42–49.

Die konkreten Zahlen in `TrainingRules` sind eigene, vorsichtig gewählte Umsetzungen dieser Empfehlungen.
