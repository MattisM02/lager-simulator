# Schriftkonzept für Pick’n Pack

Noch nichts im Spiel umgestellt. Zuerst `0_auswahl.jpg` ansehen, dann die drei Richtungen.

**Empfehlung: A Schilderwerk.** Passt zum Logo, kostet keinen Platz und behebt die verwechselbaren Zeichen.

## Drei Richtungen

| | Titel | Oberfläche und Zahlen | Halle | Warum | Haken |
|---|---|---|---|---|---|
| **A Schilderwerk** | Barlow Black | Asap | Barlow Semi Condensed Bold | Das Logo ist aus Barlow gezeichnet, Asap hat dieselben runden Ecken. | Am wenigsten auffällig |
| **B Kistendruck** | Bungee | Atkinson Hyperlegible Next | Bungee | Dick und frech wie der Aufdruck auf einer Obstkiste. | 8 % breiter, Null mit Strich macht Beträge unruhig |
| **C Lieferschein** | Saira Stencil One | Chivo, Zahlen und Knöpfe Chivo Mono | Saira Stencil One | Schablone auf Beton, Zahlen wie aus dem Belegdrucker. | Am breitesten, viele Karten bräuchten mehr Platz |

## Bestand

- Oberfläche: 1 Familie (Barlow, 2 Schnitte), **10 Größen**: 13, 14, 15, 16, 18, 20, 24, 26, 32, 40.
  Neun von zehn Texten stehen in 13, 14 oder 15: drei Stufen, die niemand unterscheidet. Überflüssig: 13, 15, 18, 24, 32, 40.
- Halle, Tafeln, Fahrzeugbildschirme: keine Schrift gesetzt, es erscheint Godots Ersatzschrift (Open Sans). **49 verschiedene Höhen** von 13 mm bis 7,5 m.
- Klemmbrett, Verpackungen, Logo und Trailer: Barlow.
- Zeilenhöhe: nirgends festgelegt, es gilt die der Schrift. Sperrung: nur kleine Großbuchstaben, 1 Punkt.
- Barlow: 1, l und I sind kaum zu unterscheiden, der Pfeil → fehlt und kommt aus einer Ersatzschrift.
- Fenster 960 × 540: Größe 13 wird knapp 10 Bildpunkte hoch, zu klein.
- Fernseher in Full HD: 13 bis 15 werden 20 bis 23 Bildpunkte. Microsoft empfiehlt dort mindestens 26, am PC 18
  ([Richtlinie 101](https://learn.microsoft.com/en-us/xbox/accessibility/xbox-accessibility-guidelines/101)).
- Gesperrte Karten (`Ui.FAINT`): Kontrast 2,6 zu 1, zu blass.
- „lohnt nach 12 min“ füllt sein Schild im Laden schon heute bis zum Rand.

## Regeln für A, Oberfläche

| Stufe | Größe | Schnitt | Zeile | Aufgabe |
|---|---|---|---|---|
| Groß | 36 | Barlow Black | 1,1 | Tagesgewinn, Begrüßung |
| Titel | 26 | Barlow Black | 1,1 | Überschrift einer Seite |
| Zahl | 20 | Asap Bold | 1,2 | Geld, Zeit |
| Text | 16 | Asap Bold oder Medium | 1,3 | Knöpfe, Namen |
| Klein | 14 | Asap Medium oder Bold | 1,3 | Nebentext, nie kleiner |

- Geld rechtsbündig in Listen, Ziffern gleich breit. Deutsch „1.500 €“, Englisch „€1,500“.
- Zeit immer zweistellig „06:00“. Nichts springt beim Zählen.
- Großbuchstaben nur für kurze Bereichsnamen, dort 1 Punkt gesperrt. Sonst keine Sperrung.
- Kleinste Höhe: 960 × 540 12 px (Oberfläche × 1,15), Full HD 21 px, Fernseher 26 px (× 1,25).
- Kontrast: Text mindestens 7 zu 1, Nebentext und Gesperrtes mindestens 4,5 zu 1.
- Deutsch ist im Schnitt 8 % länger als Englisch, jeder zehnte Text um die Hälfte. Felder nach dem deutschen Text bauen, 30 % Luft,
  dann zweite Zeile, dann kürzeres Wort. Nie verkleinern, nie abschneiden.
- Mitte nach Versalhöhe (Barlow und Asap beide 0,70), einzelne Zeichen nach ihrer sichtbaren Form.

## Regeln für A, Halle

- Höhe = Leseabstand geteilt durch 50. Sechs Stufen: 3, 6, 15, 30, 55, 100 cm. Ausnahmen: Schrift auf Dach und Fassade,
  Zeilen auf Fahrzeugbildschirmen (13 mm, Fahrer sitzt davor).
- Boden: GROSS, höchstens zwei Wörter, dunkel auf Gelb oder weiß auf Beton, abgenutzt durch den Shader, nicht durch die Schrift.
- Tafeln und Schilder: GROSS, eine Zeile, weiß auf Blau. Kein O und kein I in Stellplatznummern, dort sind sie von 0 und 1 kaum zu unterscheiden.
- Bildschirme: Asap, Groß und Klein gemischt, höchstens eine große Zahl.
- Kisten und Etiketten: Barlow, Markenname und Inhalt, mehr nicht.

## Zeichen

`6_zeichenvergleich.png`. Alle Schriften können ä ö ü ß € ×. Ziffern gleicher Breite haben Asap, Atkinson, Chivo und Barlow.
Bungee hat sie nicht und bleibt deshalb Titeln und Schildern vorbehalten. Pfeil → nur in Asap und Bungee; in B und C käme er wie heute aus einer Ersatzschrift.

## Umstellung

1. `scripts/ui/ui.gd`: Dateien in `font()`, Versalhöhe `CAPS`, Größen, neue Titelschrift. Deckt Oberfläche und Klemmbrett ab.
2. `scripts/lib/geo.gd`, `sign_text()`: eine Zeile setzt die Hallenschrift für alle 64 Aufrufe in 29 Dateien.
   `vehicle_screen.gd` bekommt dort die Oberflächenschrift.
3. Nacharbeit: 13 und 15 auf 14 und 16 heben und Karten nachmessen, `plan_marks.gd` und `crew.gd` messen Text selbst,
   49 Höhen auf sechs Stufen bringen, Faktor für kleines Fenster und Fernseher als Einstellung.
4. Kistenaufdrucke, Logo und Trailer bleiben bei A unverändert. Bei B und C müssten Kisten und Trailer neu erzeugt werden.

Schritte 1 und 2 sind bei A klein; die meiste Arbeit steckt in Schritt 3. B und C brauchen zusätzlich breitere Karten.

## Herkunft

Alle Schriften aus [google/fonts](https://github.com/google/fonts/tree/main/ofl), SIL Open Font License 1.1, Lizenzen neben den Dateien in `schriften/`.
Mitliefern erlaubt, Lizenztext muss dabei sein. Keine davon ist uns als Hausschrift einer Logistikmarke bekannt; rechtlich geprüft ist das nicht.

Bilder: echte Spielbilder aus der Testversion (ec1ffa5), Schrift nur für die Aufnahme getauscht mit `tools/type_trial.gd`.
Zu breite Schilder wurden dabei verkleinert (B bis zu 28 %, C bis zu 17 %), Text in der Oberfläche nicht.
