# Lager Simulator

Ein 3D-Spiel mit **Lagerbau** und **First-Person-Modus**, gebaut mit **Godot 4.8** (GDScript).

## Vision
Simulator eines Zentrallagers: Ware kommt rein, wird gepackt und geht wieder raus. Man baut das
Lager nach und nach aus und erledigt die Aufträge selbst - kommissionieren, Stapler, BT und
Fahrrad fahren. Das Besondere: ein nahtloser Übergang von der Planung aus der Vogelperspektive
in die dritte Person und die Ich-Perspektive.

## Stand
Spielbarer Prototyp mit einem kompletten Ablauf:
1. Leere Palette mit dem BT vom Stapel „Leerpaletten" holen (rückwärts einfahren, R).
2. Absteigen, Kisten laut Auftrag aus den Regalen auf die Palette packen (E).
3. In der Bahn des Auftrags (WA 1 oder WA 2) absetzen (F) - es gibt Geld.
4. In der Planung (Tab) Ware nachbestellen, Regale und Fahrzeuge kaufen, die Halle erweitern.
5. Lieferungen aus dem Wareneingang mit dem Stapler ins Regal stellen (1/2/3 fährt die Ebene an).

Rundherum:
- Ausbauten im Laden (U), Lagerstufen, Ziele, Meilensteine und endlose Aufgaben
- Kaufberater im Laden: Jede Karte sagt, nach welcher Zeit sich der Ausbau geschätzt lohnt; der beste Kauf ist grün markiert und schon angewählt
- Großer BT: fährt schneller und trägt drei Paletten hintereinander, zum Nachstellen der Ware
- Abrechnung am Tor: Beim eigenhändigen Verladen zählen Lohn, Serie und Eilauftrag sichtbar zur Summe hoch
- Einlager-Tour: Die nächste Palette innerhalb von 35 Sekunden bringt das 1,5-Fache, jede weitere das Doppelte
- Schilder in der Planung: Über jedem Ausgang steht, wie viele Aufträge dort warten und was sie bringen
- Rücklicht, Bremslicht und weißes Licht beim Zurücksetzen an allen Fahrzeugen, nachts kräftige Scheinwerfer
- Blauer Warnpunkt: Er eilt dem fahrenden Stapler auf dem Boden voraus, vorwärts wie rückwärts
- Rückfahrhilfe: Linien am Boden zeigen beim Zurücksetzen den Weg und werden rot, wo man anstößt
- Personal, das Aufträge allein packt, und Verdienst auch in Abwesenheit
- Umzug an fünf Standorte mit eigener Kulisse; Sterne erhöhen den Erlös dauerhaft
- Spielstand speichert sich selbst, Lkw- und Straßenverkehr, Gamepad
- Prüfplatz neben dem Wareneingang: Schichten als Wareneingangsprüfer, ein Spiel im Spiel (siehe unten)

## Steuerung
| | |
|---|---|
| WASD, Maus | gehen / fahren, umsehen |
| Mausrad | stufenlos von Ich-Perspektive bis Vogelperspektive |
| V / Tab | Ich ↔ dritte Person / Planung von oben |
| E | einsteigen, absteigen, Kiste nehmen, Kiste abstellen |
| R / F | Gabel heben (aufnehmen) / senken (absetzen) |
| 1 2 3 | Stapler: Gabel auf Regalebene |
| Leertaste | springen, im Fahrzeug bremsen |
| U | Laden mit Ausbauten, Meilensteinen und Umzug |
| Strg+Z | in der Planung: letzten Kauf oder Abriss zurücknehmen |
| F1 | Tastenhilfe zeigen oder einklappen; sie klappt von selbst ein, wenn man eine Weile unterwegs war |
| H / M | Wegweiser / Ton an und aus |
| F3 | Grafik: Hoch, Mittel, Niedrig |
| Esc | Maus freigeben |

## Prüfplatz
Am Pult „Warenprüfung" neben dem Wareneingang beginnt mit E eine Schicht von dreieinhalb Minuten.
Lieferungen rollen aus der Luke auf die Waage. Rechts steht das Prüfprotokoll: was bestellt war und
was der Lieferschein behauptet. Was wirklich da ist, zeigen die Palette, die Anzeige der Waage und
der Palettenschein.

| | |
|---|---|
| 1 bis 7 | Zeile im Protokoll anstreichen, die nicht stimmt (Gamepad: Steuerkreuz) |
| E | angesehene Kiste sperren: verdorben, fremde Ware, Schmuggel |
| F | freigeben, wenn alles stimmt |
| R | reklamieren, wenn etwas angestrichen oder gesperrt ist |

Richtige Urteile, gefundene Fehler, Tempo und Serien bringen Punkte, Fehlgriffe kosten welche.
Ab Rang 2 eilt manche Lieferung (Tempo zählt dreifach), und jede Schicht hat ein eigenes Ziel mit Bonus.
Zum Feierabend gibt es Sterne und Lohn. Punkte zählen für die Laufbahn: Sechs Ränge vom Prüfer in
Ausbildung bis zum Prüfmeister schalten weitere Prüfungen frei, erst Gewicht und fremde Ware, dann
Haltbarkeit, Charge und Herkunft, den Durchleuchter für Schmuggelware und die Kühlkette.
Danach geht es mit Meistergraden weiter: mehr Fehler je Lieferung, mehr Lohn. Bilder: `entwuerfe/pruefplatz`.

## Entwicklung
- Engine: Godot 4.8 (`forward_plus`).
- Einmalig nach dem Klonen importieren: `godot --headless --path . --import`
- Tests: `godot --headless --audio-driver Dummy --fixed-fps 60 --path . -s res://tests/run_tests.gd`
- Screenshots: `godot --path . --audio-driver Dummy --screen 1 -s res://tools/screenshot.gd -- entwuerfe/<ordner>`
- Einzelne Tests: hinten `-- <Teil des Namens>` anhängen
- Spielszenen fotografieren: `godot --path . --audio-driver Dummy --screen 1 -s res://tools/tour.gd -- entwuerfe/<ordner>`
- Prüfplatz fotografieren: `godot --path . --audio-driver Dummy --screen 1 -s res://tools/inspection_tour.gd -- entwuerfe/<ordner> [Rang]`
- Fotos der Standorte für Umzug und Startbild: `godot --path . --audio-driver Dummy --screen 1 --resolution 1280x720 -s res://tools/postcards.gd -- assets/sites`
- Haupt-Branch: `main` (PR + Squash-Merge, grüne CI „tests").

Ein neuer Test ist eine Methode `test_*` in `tests/<name>_test.gd` (`extends TestCase`).
Engine-Fehler und Warnungen machen einen Test ebenfalls rot.

## Ordner
- `assets/textures/HERKUNFT.md` nennt Quelle und Lizenz der Texturen
- `scenes/` Szenen, `scripts/` Spiel-Code, `assets/` Modelle, Texturen, Töne
- `tests/` Test-Runner und Tests, `tools/` Entwickler-Werkzeuge
- `entwuerfe/` Screenshots und Entwürfe (wird von Godot nicht importiert)
