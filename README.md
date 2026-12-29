# Pick’n Pack

Ein 3D-Spiel mit **Lagerbau** und **First-Person-Modus**, gebaut mit **Godot 4.8** (GDScript).

## Vision
Simulator eines Zentrallagers: Ware kommt rein, wird gepackt und geht wieder raus. Man baut das
Lager nach und nach aus und erledigt die Aufträge selbst - kommissionieren, Stapler, BT und
Fahrrad fahren. Das Besondere: ein nahtloser Übergang von der Planung aus der Vogelperspektive
in die dritte Person und die Ich-Perspektive.

## Stand
Spielbarer Prototyp mit einem kompletten Ablauf:
1. Leere Palette mit dem BT vom Stapel „Leerpaletten" holen (rückwärts einfahren, R).
2. Mit dem BT die Obstreihen in Schlangenlinie abfahren, absteigen und Kisten laut Auftrag auf die Palette packen (E, bis zu vier auf einen Griff). Zettel und Wegweiser folgen dem Weg.
3. In der Bahn des Auftrags (WA 1 oder WA 2) absetzen (F) - es gibt Geld.
4. In der Planung (Tab) Ware nachbestellen, Bodenreihen und Fahrzeuge kaufen, die Halle erweitern.
5. Lieferungen aus dem Wareneingang mit BT oder Stapler auf freie Plätze in den Reihen stellen.

Rundherum:
- Ausbauten im Laden (U), Lagerstufen, Ziele, Meilensteine und endlose Aufgaben
- Ladeanzeige über jedem Ausgangstor: je Palette im Lkw ein Feld. Ist er voll, gibt es 10 % Prämie auf den Lohn der Ladung
- Pickzettel am Klemmbrett des BT: hakt gepackte Ware ab, zeigt Falsches in Rot, dazu Tor und Lohn. Solange man ihn vor sich hat, verschwindet die Karte oben rechts
- Bildschirme an den Fahrzeugen: Packfortschritt am BT, Ladung am Großen BT, Gabelhöhe mit Regalebenen am Stapler
- Fahrrad aus der Ich-Ansicht: Lenker und Hände im Bild, am Lenker ein Wegweiser mit Pfeil und Entfernung
- Personal: weicht einander und dir aus und trinkt in der Pause Kaffee
- Ware suchen: Zeigt man in der Planung auf eine Ware, leuchten die Reihen auf, in denen sie liegt, mit Stückzahl; volle sind orange
- Aufstieg in die nächste Lagerstufe: Konfettikanonen, eine goldene Welle durch die Halle, die Belegschaft jubelt, und das Banner nennt den neuen Bonus
- Kaufberater im Laden: Jede Karte sagt, nach welcher Zeit sich der Ausbau geschätzt lohnt; der beste Kauf ist grün markiert und schon angewählt
- Der Laden zeigt je Spalte, was frei ist, und die nächste gesperrte Karte; der Rest kommt mit der Lagerstufe
- Obst und Gemüse stehen auf Paletten in Reihen am Boden, nie im Regal. Darüber hängen die Platznummern, dazwischen fährt der BT hindurch
- Jeder Auftrag füllt eine ganze Palette: sieben Lagen, samt Holz 1,82 m hoch
- Lagerart je Ware: `"store"` in `scripts/warehouse/goods.gd` steht auf `&"boden"` oder `&"regal"`. Regale gibt es zu kaufen, sobald eine Ware hineingehört
- Lagen, Kisten je Griff, Gangbreite, Sorten und Löhne: benannte Werte in `scripts/game/balance.gd`
- Die Planung beginnt mit Bodenreihe, BT und Ware; nach dem ersten Auftrag kommen die übrigen Kacheln dazu
- Zielhilfe am Stapler: Pfeile an der Gabel zeigen, wohin die Last muss; ein Haken heißt Punktlandung
- Großer BT: fährt schneller und trägt drei Paletten hintereinander, zum Nachstellen der Ware
- Abrechnung am Tor: Beim eigenhändigen Verladen zählen Lohn, Serie und Eilauftrag sichtbar zur Summe hoch
- Einlager-Tour: Die nächste Palette innerhalb von 35 Sekunden bringt das 1,5-Fache, jede weitere das Doppelte
- Schilder in der Planung: Wo an einem Ausgang Aufträge warten oder ein Lkw lädt, stehen Zeichen und Betrag. Reihen und Regale zeigen einen Balken je Platz; Worte, Zahlen und Verdienst je Ausgang kommen mit F1
- Rücklicht, Bremslicht und weißes Licht beim Zurücksetzen an allen Fahrzeugen, nachts kräftige Scheinwerfer
- Blauer Warnpunkt: Er eilt dem fahrenden Stapler auf dem Boden voraus, vorwärts wie rückwärts
- Rückfahrhilfe: Eine leuchtende Spur am Boden zeigt beim Zurücksetzen den Weg und wird rot, wo man anstößt; der Bildschirm nennt den Platz hinter dem Heck
- Regenschauer ziehen durch: nasser Hof mit Tropfenringen, graues Licht, danach trocknet es ab; solange es schüttet, zahlt jeder Auftrag 25 % mehr, und Räder und Sohlen tragen das Wasser in die Halle
- Vier Zeichen führen durch den ersten Auftrag: BT, Palette, Kiste, Lkw. Der Wegweiser zeigt dieselben Zeichen, dazu Bild und Zahl der Ware, und die Taste, wenn sie dran ist
- Personal lässt sich anspornen: hingehen und E, oder in der Planung anklicken; es arbeitet dann 25 s doppelt so schnell
- Ab und zu liegen verlorene Päckchen in der Halle: einsammeln bringt Finderlohn, mit dem Fahrrad doppelt; jede dritte Runde liegt auf dem Hof
- Tafeln über den Toren sagen, wie viele Paletten bis zur Prämie für den vollen Lkw fehlen und wann er unterwegs ist
- Bestellte Ware zeigt am Boden ihren Platz und zählt herunter, bis der Lkw sie bringt
- Beim Bauen steht an der Vorschau, warum etwas nicht passt; Flächen, die frei bleiben müssen, sind schraffiert
- Ein Rahmen zeigt beim Packen die Kiste, um die es geht: grün, wenn der Auftrag sie braucht, rot, wenn nicht
- Kisten am Boden: überall abstellen und großzügig wieder aufheben, gehalten sammelt E mehrere ein; vom Fahrzeug aus kommt Bestelltes gleich auf die eigene Palette
- Bedienhilfen, einzeln abschaltbar: großzügiges Greifen, Lenkhilfe beim Einfahren mit leerer Gabel, Antippen statt Halten, ruhiges Bild. E bremst das Fahrzeug und steigt ab
- Weiterspielen genau dort, wo man stand oder saß
- Titelbild mit Weiterspielen, Neu anfangen (der alte Stand bleibt als `spielstand.dat.vorher` liegen), Einstellungen und Beenden
- Ruhiges Bild beim Laufen und Fahren (Ich-Ansicht und dritte Person): Ziel und Laden blenden aus und kommen wieder, sobald sich dort etwas tut (F1 holt sie zurück)
- Luftbild: Hallendach mit Dachbahnen, Lichtkuppeln, Lüftungsgeräten und Laufsteg; Solarmodule lassen dafür Platz; Schatten bis zum Horizont, Äcker mit Furchen, Saatreihen und Fahrgassen
- Personal, das Aufträge allein packt, und Verdienst auch in Abwesenheit (bis zu 8 Stunden, mit halber Kraft)
- Umzug an fünf Standorte mit eigener Kulisse; Sterne erhöhen den Erlös dauerhaft; je mehr man hat, desto mehr Umsatz braucht der nächste
- Spielstand speichert sich selbst, Lkw- und Straßenverkehr, Gamepad

## Steuerung
| | |
|---|---|
| WASD, Maus | gehen / fahren, umsehen |
| Mausrad | stufenlos von Ich-Perspektive bis Vogelperspektive |
| V / Tab | Ich ↔ dritte Person / Planung von oben |
| E | einsteigen, absteigen, Kiste nehmen, Kiste abstellen |
| R / F | Gabel heben (aufnehmen) / senken (absetzen); zu Fuß stellt F die Kiste auf den Boden |
| 1 2 3 | Stapler: Gabel auf Regalebene |
| Leertaste | springen, im Fahrzeug bremsen |
| U | Laden mit Ausbauten, Meilensteinen und Umzug |
| Strg+Z | in der Planung: letzten Kauf oder Abriss zurücknehmen |
| F1 | Hinweise in Worten statt in Zeichen, in der Planung dazu Ziffern auf den Kacheln und Zahlen je Ausgang |
| H / M | Wegweiser / Ton an und aus |
| F3 | Grafik: Hoch, Mittel, Niedrig |
| Esc | Pause: Weiter, Einstellungen (Reiter Ton, Bild, Spielen; wechseln mit Tab, am Gamepad LB und RB), Beenden; in den Einstellungen geht es damit zurück (Gamepad: B). In der Planung legt es zuerst das Werkzeug weg und führt dann zurück in die Halle |
| F11 / F12 | Vollbild / Foto ohne Anzeigen, landet im Bilderordner unter „Pick’n Pack“ |

Das ist die Vorgabe. Im Spiel steht keine Tastenliste: Unter Pause → Einstellungen → Steuerung sind Tastatur, Maus und Gamepad gezeichnet, und dort lässt sich jede Aktion umbelegen (anwählen, neue Taste drücken; was dort schon lag, tauscht). Gespeichert wird bei den Einstellungen.

Eine neue Aktion gehört in `project.godot`, ihr Knopf in `Pad.BUTTONS`, Gruppe, Name, Zeichen und Ort in `Keymap.ACTIONS`. Ohne den letzten Eintrag erscheint sie unter „Anzeige“. Hinweise nennen Tasten über `Ui.key`, dann stimmt die Beschriftung immer.

## Entwicklung
### Mitte ist, was man sieht
Gilt für jede neue Anzeige. Die Bausteine erledigen es, wenn man sie benutzt statt eigene Pixel zu verschieben:
- **Text und Zahlen** sitzen senkrecht nach Versalien und Ziffern, nie nach der Zeile oder nach g und Ü. In Labels und Knöpfen macht das `Ui.font`, beim Zeichnen `Ui.write`. So hüpft nichts, wenn sich eine Zahl ändert.
- **Einzelne Zeichen** auf Tasten und Abzeichen: `Ui.key` und `Ui.write_sign`, waagerecht nach der sichtbaren Form.
- **Gezeichnete Zeichen**: `Glyph` und `GlyphSprite` rücken jedes Motiv selbst in die optische Mitte. Neue Zeichen dort eintragen, nicht von Hand ausgleichen; was davon zu sehen ist, sagt `seen()`.
- **Gruppen** aus Zeichen, Text und Balken stehen als Ganzes in der Mitte, mit gleichem Abstand dazwischen.
- Danach den Prüfbogen laufen lassen und die vergrößerten Bilder ansehen. Die Messung ersetzt das Hinsehen nicht.

- Engine: Godot 4.8 (`forward_plus`).
- Einmalig nach dem Klonen importieren: `godot --headless --path . --import`
- Tests: `godot --headless --audio-driver Dummy --fixed-fps 60 --path . -s res://tests/run_tests.gd`
- Windows-Fassung (braucht die Exportvorlagen von Godot 4.8): Ordner `builds/windows` anlegen, dann `godot --headless --path . --export-release Windows`
- Screenshots: `godot --path . --audio-driver Dummy --screen 1 -s res://tools/screenshot.gd -- entwuerfe/<ordner>`
- Der erste Auftrag in Bildern: `godot --path . --audio-driver Dummy --screen 1 -s res://tools/first_steps.gd -- <ordner>`
- Seltene Anzeigen in Bildern (Wegweiser, Stapler, Planung, Laden, Pause, Steuerung): dasselbe mit `res://tools/ui_scenes.gd`, kleines Fenster mit `--resolution 960x540`, `en` hinter dem Ordner macht sie auf Englisch
- Prüfbogen der Oberfläche: misst jeden Baustein in allen Zuständen und vier Auflösungen gegen seine optische Mitte und vergrößert ihn mit Fadenkreuz: `godot --path . --audio-driver Dummy --screen 1 -s res://tools/ui_proof.gd -- <ordner>`
- Den ersten Auftrag nur nach den Anzeigen spielen lassen, mit Protokoll jeder Anzeige: `godot --path . --audio-driver Dummy --screen 1 --fixed-fps 60 -s res://tools/play_first_order.gd -- <ordner> [pad]`
- Bedienhilfen messen (Sekunden und Tastendrücke mit und ohne): `godot --headless --audio-driver Dummy --fixed-fps 60 --path . -s res://tools/measure_handling.gd`
- Einzelne Tests: hinten `-- <Teil des Namens>` anhängen
- Spielszenen fotografieren: `godot --path . --audio-driver Dummy --screen 1 -s res://tools/tour.gd -- entwuerfe/<ordner>`
- Grafik vergleichen: `godot --path . --audio-driver Dummy --screen 1 --resolution 1920x1080 -s res://tools/gallery.gd -- entwuerfe/<ordner>` zeigt ein volles Lager aus festen Blickwinkeln und misst je Bild Draw Calls, Dreiecke und Grafikzeit (`stufe=0..2`, `standort=0..4`, `regen=1`, `nur=halle,hof`)
- Fotos der Standorte für Umzug und Startbild: `godot --path . --audio-driver Dummy --screen 1 --resolution 1280x720 -s res://tools/postcards.gd -- assets/sites`
- Leistung messen: `godot --path . --audio-driver Dummy --screen 1 --fixed-fps 60 -s res://tools/benchmark.gd` – ohne VSync durch die anspruchsvollsten Szenen eines vollen Lagers. Hinten `-- halle regen` nur einzelne Szenen, `-- mittel 1080p` andere Einstellungen. „Eigen“ ist die Rechenzeit des Spiels selbst (Skript, Physik, Zeichnen), ohne fremde Last
- Zwei Fassungen vergleichen: abwechselnd je mehrere Läufe mit `-- werte=alt1.csv` schreiben, dann `godot --headless --path . -s res://tools/benchmark_compare.gd -- alt=alt1.csv,alt2.csv neu=neu1.csv,neu2.csv`. Mit festem Bildschritt zeigt jeder Lauf dieselben Bilder; je Bild zählt der schnellste, so fallen Störungen anderer Programme heraus
- Haupt-Branch: `main` (PR + Squash-Merge, grüne CI „tests").
- Das Spiel hieß früher „Lager Simulator“. Spielstand und Einstellungen liegen weiter in dessen Ordner (`custom_user_dir_name` in `project.godot`); nicht umbenennen, sonst sind sie weg
- Logo neu zeichnen: `python tools/logo.py assets/fonts/Barlow-Bold.ttf <Ordner>` (SVG, braucht `fonttools`)

Ein neuer Test ist eine Methode `test_*` in `tests/<name>_test.gd` (`extends TestCase`).
Engine-Fehler und Warnungen machen einen Test ebenfalls rot.

## Gameplay einstellen
Tempo, Preise, Löhne, Auftragsraten und Ausbauten stehen alle in `scripts/game/balance.gd`: Zahl ändern, Spiel neu starten.
Reichweite, Zielkegel, Puffer und Lenkhilfe stehen in `scripts/player/assist.gd`.
Ziele und Aufgaben stehen oben in `scripts/game/progress.gd`, Ein- und Verkaufspreise der Waren in `scripts/warehouse/goods.gd`.
Manche Tests prüfen den heutigen Spielverlauf und können nach einer Änderung andere Zahlen erwarten.

## Abwechslung und Langzeitkurve
- Aufträge haben manchmal eine Besonderheit (Zeichen auf der Auftragskarte): **Stapelfolge** (Reihenfolge von unten), **Zerbrechlich** (sanft bremsen, weite Kurven), **Doppelfuhre** (zwei Paletten kurz nacheinander), **Abholfenster** (verladen, solange der Abholer da ist). Gelingt sie, zahlt der Auftrag mehr; sonst gibt es den normalen Lohn. Wer sie oft schafft, bekommt sie schwerer, später mehrere zugleich. Verlangt wird höchstens Stufe 3; darüber ist Kür (goldener Zuschlag): Wer schneller oder ruhiger ist, bekommt mehr, sonst bleibt der normale Zuschlag. `QUIRK_MUST` und `BRAVURA_AFTER` in `balance.gd`
- Jeder Tag kann eine eigene Regel haben (Zeichen oben rechts), etwa Erntetag, Großkunde oder Betriebsausflug.
- Alles steht als Tabelle in `scripts/game/variety.gd`: `QUIRKS`, `PAIRS`, `DAYS`. Eine neue Zeile ist neuer Inhalt; nur eine ganz neue Art Besonderheit braucht dazu eine Prüfung in `quirk.gd`. Häufigkeit, Tageslänge und Schwellen: Abschnitt „Abwechslung“ in `balance.gd`
- „Zu Gast“ ist ein Tag mit der Eigenheit eines anderen Standorts (`guest` in `DAYS`)
- Geworfene Kisten: Trifft eine hart auf eine Palette, muss nur `pallet.jolted = true` gesetzt werden, dann ist „Zerbrechlich“ verspielt wie nach einem Anstoßen
- Jeder Standort arbeitet anders (`PLACES` in derselben Datei): Hafen mit vielen Sorten und Stapelfolge, Güterbahnhof mit drei Aufträgen auf einmal zum selben Tor, Flughafen mit Abholfenstern und mehr Eile, Autobahnkreuz mit empfindlicher Ware
- Fristen von Doppelfuhre und Abholfenster: `PAIR_TIMES` und `WINDOW_TIMES` in `balance.gd`, dahinter das Ziel `DEADLINE_EASY`/`DEADLINE_HARD`
- Anschluss an den Arbeitstag, in `Game._ready` nach `_announce_variety()`: `progress.variety.clocked = false` und bei `day.began` einmal `progress.variety.next_day(wahl)`. Zur Wahl steht `progress.variety.offers(progress.variety.day + 1)`; ohne Wahl gilt der erste Vorschlag. Fällt die Wahl erst in der Besprechung: `begin_day(progress.variety.day, wahl)`. `quirk_watch.run_clocks(delta)` gehört in `_run_shift`, dann ruhen alle Fristen vor und nach der Schicht
- Kurve ausrechnen, ohne zu spielen: `godot --headless --path . -s res://tools/curve.gd -- stunden=50 liste`. Zeigt je Spielertyp Einkommen, Käufe, Neues und die längste Strecke ohne Neues; Annahmen oben in `tools/curve_model.gd`
- Den Bot mit Besonderheiten spielen lassen: `tools/play_first_order.gd -- <ordner> auftraege=10 saat=1 besonders typ=normal tag=zwilling`; Bilder der Anzeige: `tools/quirk_pictures.gd -- <ordner>`
- Den Bot Stunden am Stück spielen lassen, mit Einkaufen, Ausbauen, Personal und Umzug: `tools/play_long.gd -- <ordner> stunden=4 typ=normal saat=1`. Er kauft nach derselben Regel wie die Rechnung; was nachgestellt ist, steht oben in der Datei
- Stürzt Godot ohne jede Meldung ab: `tools/crash_trap.py` startet es unter Aufsicht und schreibt ein Abbild (nur Windows, Aufruf oben in der Datei)
- Konzept für die Zeit danach: `entwuerfe/langzeit.md`

### Deutsch und Englisch

- Im Code steht Deutsch, der deutsche Text ist der Schlüssel. `label.text = "Regal bauen"` übersetzt sich selbst, mehr ist nicht zu tun.
- Zusammengesetztes: `tr("Auftrag #%d verladen: +%s") % [nummer, Ui.euro(lohn)]`, Mehrzahl `tr_n("%d Kiste", "%d Kisten", n) % n`; in statischen Funktionen `Words.of(…)` und `Words.many(…)`. Sätze nie mit `+` zusammenstecken.
- Geld, Zahlen und Dauer immer über `Ui.euro`, `Ui.number`, `Ui.times`, `Ui.duration` oder `Words.decimal`. Gemalte Schilder in der Halle bleiben deutsch.
- Das Englische steht in `translations/en/`, je Bereich eine Datei. Wer etwas Neues baut, legt `translations/en/<bereich>.po` an, geladen wird sie von selbst.
- `godot --headless --path . -s res://tools/words.gd` listet, was noch fehlt, fertig zum Einfügen. Fehlt etwas, sind die Tests rot.

Begriffe, damit alles gleich heißt:

| Deutsch | Englisch | Deutsch | Englisch |
| --- | --- | --- | --- |
| BT / Großer BT | pallet jack / long pallet jack | Auftrag / Eilauftrag | order / rush order |
| Gabelstapler | forklift | Kommissionierer | order picker |
| Regal / Fach | rack / slot | Personal | staff |
| Gang | aisle | Erlös / Lohn | revenue / pay |
| Kiste / Ware | crate / goods | Umsatz | sales |
| Wareneingang (WE) | goods in | verladen | load |
| Warenausgang (WA) | dispatch | einlagern | store |
| Pickzettel | pick list | Punktlandung | spot on |
| Lagerstufe | warehouse level | Serie | streak |
| Bodenreihe / volle Reihen | floor row / full rows | Stapelfolge / Zerbrechlich | stacking order / fragile |
| Doppelfuhre / Abholfenster | double load / pickup window | Abholer | driver |
| Ausbauten | upgrades | Umzug | move |

„WE 1“ und „WA 2“ bleiben in beiden Sprachen, denn so steht es an den Toren.

## Ordner
- `assets/textures/HERKUNFT.md` nennt Quelle und Lizenz der Texturen
- `assets/fonts/HERKUNFT.md` nennt Quelle und Lizenz der Schriften: Asap für Text und Zahlen, Barlow für Überschriften und Halle, beide OFL. Schriften und Größen stehen an einer Stelle in `scripts/ui/ui.gd`
- `scenes/` Szenen, `scripts/` Spiel-Code, `assets/` Modelle, Texturen, Töne
- `tests/` Test-Runner und Tests, `tools/` Entwickler-Werkzeuge
- `entwuerfe/` Screenshots und Entwürfe (wird von Godot nicht importiert)
