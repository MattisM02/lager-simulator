# Pick’n Pack

Ein 3D-Spiel mit **Lagerbau** und **First-Person-Modus**, gebaut mit **Godot 4.8** (GDScript).

## Vision
Simulator eines Zentrallagers: Ware kommt rein, wird gepackt und geht wieder raus. Man baut das
Lager nach und nach aus und erledigt die Aufträge selbst - kommissionieren, Stapler, Ameise und
Fahrrad fahren. Das Besondere: ein nahtloser Übergang von der Planung aus der Vogelperspektive
in die dritte Person und die Ich-Perspektive.

## Stand
Spielbarer Prototyp mit einem kompletten Ablauf:
1. Leere Palette mit der Ameise vom Stapel „Leerpaletten" holen (rückwärts einfahren, R). Ein zweiter Stapel steht quer zwischen den Warenausgängen: nach dem Verladen kurz ausfahren und gerade zurücksetzen.
2. Mit der Ameise die Obstreihen in Schlangenlinie abfahren, absteigen und Kisten laut Auftrag auf die Palette packen (E, immer genau eine Einheit in der Hand; E vor ihrer Palette legt sie zurück). Zettel und Wegweiser folgen dem Weg.
3. In der Bahn des Auftrags (WA 1 oder WA 2) absetzen (F) - es gibt Geld.
4. In der Planung (Tab) Ware nachbestellen, Bodenreihen und Fahrzeuge kaufen, die Halle erweitern.
5. Lieferungen aus dem Wareneingang mit Ameise oder Stapler auf freie Plätze in den Reihen stellen.

Ein Tag im Lager: Um kurz vor sechs steht man am Auto, geht über die Außentreppe hinein, zieht sich um (E am gelben Spind) und
stempelt ein. Erst dann laufen Aufträge, Fristen und Personal. Um 15 Uhr ist Feierabend: Angefangenes fertig machen, ausstempeln,
nach Hause fahren (knapp eine Minute am Steuer, wer ruhig fährt, bekommt 2 % des Tages dazu), Tagesbilanz. Wege am Morgen und Abend überspringt gedrückt gehaltenes Enter (Pad: A). Die Uhr steht oben rechts.

Rundherum:
- Ausbauten im Laden (U), Lagerstufen, Ziele, Meilensteine und endlose Aufgaben
- Ladeanzeige über jedem Ausgangstor: je Palette im Lkw ein Feld. Ist er voll, gibt es 10 % Prämie auf den Lohn der Ladung
- Pickzettel am Klemmbrett der Ameise: hakt gepackte Ware ab, zeigt Falsches in Rot, dazu Tor und Lohn. Solange man ihn vor sich hat, verschwindet die Karte oben rechts
- Bildschirme an den Fahrzeugen: Packfortschritt an der Ameise, Ladung am BT, Gabelhöhe mit Regalebenen am Stapler
- Fahrrad aus der Ich-Ansicht: Lenker und Hände im Bild, am Lenker ein Wegweiser mit Pfeil und Entfernung
- Personal: weicht einander und dir aus und trinkt in der Pause Kaffee
- Ware suchen: Zeigt man in der Planung auf eine Ware, leuchten die Reihen auf, in denen sie liegt, mit Stückzahl; volle sind orange
- Aufstieg in die nächste Lagerstufe: Konfettikanonen, eine goldene Welle durch die Halle, die Belegschaft jubelt, und das Banner nennt den neuen Bonus
- Kaufberater im Laden: Jede Karte sagt, nach welcher Zeit sich der Ausbau geschätzt lohnt; der beste Kauf ist grün markiert und schon angewählt
- Der Laden zeigt je Spalte, was frei ist, und die nächste gesperrte Karte; der Rest kommt mit der Lagerstufe
- Obst und Gemüse stehen auf Paletten in Reihen am Boden, nie im Regal. Darüber hängen die Platznummern, dazwischen fährt die Ameise hindurch
- Jeder Auftrag füllt eine ganze Palette: sieben Lagen, samt Holz 1,82 m hoch
- Regalware: 63 Artikel, jeder in seiner eigenen Verpackung, liegt im Regal und kommt mit der Lagerstufe ins Sortiment (`scripts/warehouse/packs.gd`). Ein Auftrag ist entweder Obst oder Regalware, das Zeichen auf der Karte sagt es
- Regalware stapelt man selbst: Vorschau in Grün, Gelb oder Rot mit eigener Form, Q dreht, E setzt, mit leeren Händen nimmt E sie wieder. Es zählen Auflage, Belastbarkeit, Schwerpunkt und Überstand; die ersten drei Paletten sind nachsichtig
- Schlechte Stapel neigen sich und knarzen, dann fällt nur, was betroffen ist. Heiles hebt man auf, Bruch und Scherben kommen in den Müllbehälter, die Lache saugt die Scheuersaugmaschine auf. Der Auftrag bleibt immer erfüllbar
- Vor dem Sturz pocht ein roter Rahmen um die Stelle, an der es liegt. Wer entlastet oder beim Fahren langsamer wird, rettet den Stapel
- Volle, ebene Lagen bringen Trinkgeld, ein dichter, heiler Stapel eine Prämie, im Verband etwas mehr; Eingedrücktes kostet
- Aufträge mischen mit der Lagerstufe mehr Formen und Sorten und weniger Gleiches
- Lagerart je Ware: `"store"` in `scripts/warehouse/goods.gd` steht auf `&"boden"` oder `&"regal"`. Regale gibt es zu kaufen, sobald eine Ware hineingehört
- Lagen, Kisten je bestellter Lage, Gangbreite, Sorten und Löhne: benannte Werte in `scripts/game/balance.gd`
- Die Planung beginnt mit Bodenreihe, Ameise und Ware; nach dem ersten Auftrag kommen die übrigen Kacheln dazu
- Zielhilfe am Stapler: Pfeile an der Gabel zeigen, wohin die Last muss; ein Haken heißt Punktlandung
- BT: Quersitz-Niederhubwagen, Rumpf rund 2 m hoch und 1 m breit. Man sitzt auf 1,8 m quer zur Fahrtrichtung; er fährt schneller und trägt drei Paletten hintereinander, zum Nachstellen der Ware. Wechselt die Fahrtrichtung, geht der Blick einmal mit (Einstellung „In Paletten einfahren: Lenkhilfe“). „Ameise rufen“ holt ihn nicht
- Abrechnung am Tor: Beim eigenhändigen Verladen zählen Lohn, Serie und Eilauftrag sichtbar zur Summe hoch
- Paletten sind fest: Die Gabel fährt nur gerade von der kurzen Seite hinein und hebt erst, wenn sie tief genug steckt. Langsam dagegen schiebt sie weg, leer leicht, voll zäh; schnell ist ein Rempler. Leere schiebt man auch zu Fuß
- Von der Ameise springt man in voller Fahrt ab, sie rollt höchstens 2 m weiter. Stapler und BT bremsen erst
- Einlager-Tour: Die nächste Palette innerhalb von 35 Sekunden bringt das 1,5-Fache, jede weitere das Doppelte
- Schilder in der Planung: Wo an einem Ausgang Aufträge warten oder ein Lkw lädt, stehen Zeichen und Betrag. Reihen und Regale zeigen einen Balken je Platz; Worte, Zahlen und Verdienst je Ausgang kommen mit F1
- Rücklicht, Bremslicht und weißes Licht beim Zurücksetzen an allen Fahrzeugen, nachts kräftige Scheinwerfer
- Rückfahrhilfe: Bei Ameise und BT zeigt eine leuchtende Spur am Boden beim Zurücksetzen den Weg und wird rot, wo man anstößt; der Bildschirm nennt den Platz hinter dem Heck
- Regenschauer ziehen durch: nasser Hof mit Tropfenringen, graues Licht, danach trocknet es ab; solange es schüttet, zahlt jeder Auftrag 25 % mehr, und Räder und Sohlen tragen das Wasser in die Halle
- Vier Zeichen führen durch den ersten Auftrag: Ameise, Palette, Kiste, Lkw. Der Wegweiser zeigt dieselben Zeichen, dazu Bild und Zahl der Ware, und die Taste, wenn sie dran ist
- Personal lässt sich anspornen: hingehen und E, oder in der Planung anklicken; es arbeitet dann 25 s doppelt so schnell
- Ab und zu liegen verlorene Päckchen in der Halle: einsammeln bringt Finderlohn, mit dem Fahrrad doppelt; jede dritte Runde liegt auf dem Hof
- Bestellte Ware zeigt am Boden ihren Platz und zählt herunter, bis der Lkw sie bringt
- Beim Bauen steht an der Vorschau, warum etwas nicht passt; Flächen, die frei bleiben müssen, sind schraffiert
- Ein Rahmen zeigt beim Packen die Kiste, um die es geht: grün, wenn der Auftrag sie braucht, rot, wenn nicht
- Kisten am Boden: überall abstellen und wieder aufheben, je Druck auf E das eine Teil, das man ansieht; vom Fahrzeug aus kommt Bestelltes gleich auf die eigene Palette
- Werfen: Kisten fliegen je nach Gewicht 2 bis 4 m. Sauber auf dem nächsten Platz der Palette gelandet zählen sie, hart aufgeprallt gehen sie kaputt; Mitarbeiter treten zur Seite Schweres holt langsamer aus, Punkte zeigen nur den Anfang der Bahn (Zielhilfe aus: keine), Anlauf trägt weiter. Je nach Aufprall ist die Packung verbeult, aufgerissen oder geplatzt.
- Fahren: Unter Last fährt alles träger, in vollem Einschlag wird jedes Fahrzeug von selbst langsamer. Kurzes Gegenlenken und Rückwärtsfahren kosten kein Tempo. Werte (`curve`, `LOAD_…`) in `balance.gd`; `CURVE_SLOW` stellt alle Fahrzeuge zugleich: 0 weite Bögen, 0.5 Zwischenstufe, 1 voll
- Gamepad: Voller Ausschlag dreht nach kurzer Zeit schneller, der Griff daneben und das Einrasten beim Stapeln reichen etwas weiter (`BOOST` in `pad.gd`, `…_PAD` in `assist.gd`)
- Aufräumen: Stück für Stück, Heiles in die Hände, Kaputtes in den Sack an der Hüfte; der ist schnell voll und wird am Behälter mit einem Griff leer. Zeichen darüber sagen, was wohin gehört, und was hinter Regalen landet, rutscht heraus
- Falsch Gepacktes kommt mit einem Griff wieder heraus, auch wenn es unten im Stapel steckt
- Ameise auf Ruf: Ausbau ab Lagerstufe 7, 12 und 17 (1.200, 5.000, 25.000 €), sobald der Tragegurt voll ausgebaut ist. Die zuletzt gefahrene Ameise kommt samt Palette; in der letzten Stufe fährt sie beim Packen mit und mit leeren Händen schon zur nächsten Ware voraus. Das ist Bequemlichkeit: Man steigt seltener auf, der Auftrag dauert gleich lang
- Bedienhilfen, einzeln abschaltbar: großzügiges Greifen, Lenkhilfe beim Einfahren mit leerer Gabel, Antippen statt Halten, ruhiges Bild. E bremst das Fahrzeug und steigt ab
- Weiterspielen genau dort, wo man stand oder saß
- Titelbild mit Weiterspielen, Neu anfangen (der alte Stand bleibt als `spielstand.dat.vorher` liegen), Einstellungen und Beenden
- Ruhiges Bild beim Laufen und Fahren (Ich-Ansicht und dritte Person): Ziel und Laden blenden aus und kommen wieder, sobald sich dort etwas tut (F1 holt sie zurück)
- Luftbild: Hallendach mit Dachbahnen, Lichtkuppeln, Lüftungsgeräten und Laufsteg; Solarmodule lassen dafür Platz; Schatten bis zum Horizont, Äcker mit Furchen, Saatreihen und Fahrgassen
- Personal, das Aufträge allein packt. Verdient wird nur, während das Spiel läuft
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
| Q | Packung drehen, beim Fahrzeug die oberste wieder nehmen |
| T | Ameise rufen und wieder anhalten (Ausbau) |
| C | Ducken, solange gehalten; beim Rennen rutschen |
| Rechte Maustaste | Oberste Kiste werfen: kurz legt sie vor die Füße, länger halten wirft weiter (Gamepad: Steuerkreuz rechts) |
| 1 2 3 | Stapler: Gabel auf Regalebene |
| Leertaste | springen, im Fahrzeug bremsen |
| G | Hupe von Ameise und Stapler (Gamepad: LB und RB zusammen) |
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
- Fahrzeuge vergleichen (Tempo, Anfahren, Bremsweg, Kreis, leer und schwer): `godot --headless --audio-driver Dummy --fixed-fps 60 --path . -s res://tools/measure_driving.gd` (mit `-- lenken`: Kurven je Einschlag)
- Einzelne Tests: hinten `-- <Teil des Namens>` anhängen
- Spielszenen fotografieren: `godot --path . --audio-driver Dummy --screen 1 -s res://tools/tour.gd -- entwuerfe/<ordner>`
- Grafik vergleichen: `godot --path . --audio-driver Dummy --screen 1 --resolution 1920x1080 -s res://tools/gallery.gd -- entwuerfe/<ordner>` zeigt ein volles Lager aus festen Blickwinkeln und misst je Bild Draw Calls, Dreiecke und Grafikzeit (`stufe=0..2`, `standort=0..4`, `regen=1`, `uhr=7.5`, `wolken=0.75`, `nur=halle,hof`)
- Neue Regalware: Eintrag in der Datei ihrer Abteilung unter `scripts/goods/` (Felder stehen oben in `scripts/warehouse/packs.gd`), Name in `translations/en/waren.po`, dann `godot --path . --audio-driver Dummy --screen 1 -s res://tools/pack_prints.gd` (malt nur Geändertes). `tests/wares_test.gd` prüft Maße, Palette, Preis, Namen und Bild; `tools/case_show.gd` zeigt alle Umkartons, `tools/goods_measure.gd` misst Laden und Speicher, `tools/goods_worth.gd` prüft, ob neue Ware die Wirtschaft verschiebt. Obst steht in `scripts/goods/obst.gd`
- Fotos der Standorte für Umzug und Startbild: `godot --path . --audio-driver Dummy --screen 1 --resolution 1280x720 -s res://tools/postcards.gd -- assets/sites`
- Leistung messen: `godot --path . --audio-driver Dummy --screen 1 --fixed-fps 60 -s res://tools/benchmark.gd` – ohne VSync durch die anspruchsvollsten Szenen eines vollen Lagers. Hinten `-- halle regen` nur einzelne Szenen, `-- mittel 1080p` andere Einstellungen. „Eigen“ ist die Rechenzeit des Spiels selbst (Skript, Physik, Zeichnen), ohne fremde Last
- Zwei Fassungen vergleichen: abwechselnd je mehrere Läufe mit `-- werte=alt1.csv` schreiben, dann `godot --headless --path . -s res://tools/benchmark_compare.gd -- alt=alt1.csv,alt2.csv neu=neu1.csv,neu2.csv`. Mit festem Bildschritt zeigt jeder Lauf dieselben Bilder; je Bild zählt der schnellste, so fallen Störungen anderer Programme heraus; daneben steht der Median der einzelnen Läufe ohne diese Bereinigung
- Eigene Szene messen: eine Datei in `tools/benchmark_scenes/` genügt, siehe `tools/benchmark_scene.gd`
- Geräusche: Lautstärke, Reichweite und Streuung stehen in den zwei Tabellen oben in `scripts/lib/noises.gd`. Ein Geräusch austauschen: Datei in `assets/sounds` ersetzen; eine Variante mehr: die nächste Nummer dazulegen. Neu bauen mit `python tools/make_sounds.py <Ordner>`
- Mischung: `scripts/lib/sound_mix.gd`. `GROUPS` sagt, wie schnell etwas mit der Entfernung leiser wird, `WALL_DB` und `RACK_SHARE`, was Wand und Regal wegnehmen, `VITAL` und `DUCK`, was die Umgebung kurz zurückdrängt. Neue Geräusche in `MEMBERS` eintragen, sonst gelten sie als „arbeit“.
- 5.1 und 7.1: Godot folgt der Lautsprecher-Einstellung von Windows. Den Basskanal speist es immer mit dem vollen, ungefilterten Signal; deshalb senkt ein Filter auf dem Gesamtbus dort den Bass. Kanäle nachmessen: `tools/speaker_check.gd`.
- Fertig, aber noch nicht eingebaut. Kurzes mit `Noises.play(Knoten, &"name", Ort, dB, Tonhöhe)`, Schleifen mit `Noises.loop` und `Noises.set_level`; ohne Angabe bleiben dB und Tonhöhe weg:

| Geräusch | Wohin damit |
| --- | --- |
| `bottles_break` | mehrere Flaschen auf einmal, statt vieler `Spills.smash` beim Einsturz |
| `slide`, `slide_wet`, `duck` | zu Fuß rutschen, trocken und auf nassem Boden: Schleifen mit `Noises.loop`, `set_level` folgt dem Tempo; `duck` einmal beim Hinhocken |
| Paletten: `pallet_*`, `fork_enter`, `fork_bump` | über `PalletNoises`, die Füllung liest es selbst: `push(Palette, Tempo)` in jedem Physikschritt, solange sie rutscht; `enter`, `bump`, `ram(Palette, Ort, Tempo)`, `lift(Palette)`, `set_down(Palette, Tempo)` je einmal |
| WC und Umkleide: `tap`, `hand_dryer`, `wc_fan` | Schleifen; die Orte der Lüfter nur in `HallSounds.fans` eintragen; dazu je einmal `tap_turn`, `flush`, `soap`, `paper_towel`, `hanger`, und `hand_dryer_stop` in dem Moment, in dem die Schleife endet |
| `step_tile`, `step_concrete`, `stair` | Flächen mit `Noises.lay(Quelle, &"step_tile", [Rect2, …])` belegen, Betontreppen mit `&"step_concrete"`; jede Quelle ersetzt nur ihre eigenen, danach kommen die Schritte von selbst; `stair` ist die Treppe aus Gitterrost |
| `dock_plate`, `dock_plate_big` | Überladebrücken in `VehicleSounds.bridges` eintragen, den Rest macht `VehicleSounds` |
| Skilltree: `ui_pick`, `ui_learn`, `ui_branch` | `play(&"pick")`, `play(&"learn")`, `play(&"branch")` an `Sounds`; `branch` ersetzt `learn`, wenn der Kauf einen Zweig öffnet |
| Räume: `light_switch`, `cubicle_bolt`, `coffee`, `water_cooler`, `vending` | `Noises.play` am Ort; Lichtschalter Tonhöhe 0.94 beim Ausschalten, Riegel 1.08 beim Öffnen |
| Lenken: `hand_grip`, `thumb_spring`, `thumb_click`, `fork_button`, `bt_pedal` | `Noises.play(vehicle, id, Hand)`; Pedal loslassen mit -4 dB und Tonhöhe 1.12 |
| Kurbel des BT `crank`, Ausrollen ohne Fahrer | von selbst in `VehicleSounds`, nach der Änderung von `steer` und nach dem Absteigen |
| Kippelnde Ladung `load_sway` | `vehicle.sounds.sway` je Bild auf 0..1 setzen, fallende Kisten über `PackNoises` |
| Mitarbeiter: `staff_grab`, `staff_put`, `step_load` | `Noises.play`; `step_load` zusätzlich zum Schritt, wenn jemand trägt |
| Aufträge: `ui_ready`, `ui_payout`, `ui_payout_less` | `pallet_ready(number)` und `order_done(clean)` an `Sounds` |
| Hand-Ameise `hj_*`, `tiller_grab`, `tiller_up`; lange Ameise `tj_*` | von selbst in `VehicleSounds`, erkannt am Klassennamen `HandJack` und `TwinJack`; die Schritte neben der Hand-Ameise auch |
| Sprung `jump`, Landung `land`, `land_wood`, `land_metal`, `land_heavy`, `land_load` | `Noises.play` beim Absprung, `LandNoises.land(player, fall, load)` beim Aufkommen |
| Matze: `matze_grumble`, `matze_throat`, `matze_sigh`, `matze_keys`, `matze_tap` | je einmal an seinem Kopf, seinem Gürtel oder seinem Fuß |
| Türen: `handle_*`, `swing_*`, `shut_*`, `door_closer` | `DoorNoises.open(Tür, Art, Ort)` beim Drücken der Klinke, `DoorNoises.shut(Tür, Art, Ort, Wucht)`, wenn das Blatt anliegt; `door_closer` ist eine Schleife, solange die Tür langsam zufällt |
| `passage` | offener Durchgang in die Halle: seine Mitte in `HallSounds.passages` eintragen, den Rest macht `HallSounds` |
| BT: `bt_*` | spielt `VehicleSounds` für jedes `LongJack` von selbst aus Tempo, Last, Hub und Fahrer; Lautstärke in der Tabelle `Noises`, in Fahrt 9 bis 10 dB über der Ameise |
| Packungen: `put_*`, `drop_*`, `slide_*`, `creak`, `wobble`, `collapse` | nie einzeln, immer über `PackNoises`: `hit(Knoten, Ware, Ort, Tempo)` bei jedem Aufsetzen oder Aufprall (0,5 = sanft abgesetzt, ab 1,6 m/s hart; Gewicht kommt aus dem Sortiment), `slide(…)` und `wobble(Knoten, Ort, 0…1)` in jedem Bild, solange es rutscht oder wankt, `collapse(Knoten, Ort, Waren)` einmal je Einsturz (`false` dahinter, wenn jede Packung ihren Aufprall selbst meldet) |
| `layer_full` | eine Lage ist voll |
| `sweep` | Besenstrich beim Zusammenkehren |
| `bin_throw`, `bin_glass` | Karton oder Scherben in die Tonne |
| `jack_answer` | `Summon._answer`, statt `horn`; ohne −13 dB, Absage mit Tonhöhe 0,7 |
| `jack_drive` | Schleife an der Ameise, solange `vehicle.pilot` gesetzt ist, statt `motor`; Tonhöhe und Pegel mit dem Tempo |
| `jack_stop` | die gerufene Ameise ist da und hält |
| `clank` | Gabelklick unter der Palette in `Vehicle` (Einrasten), statt `wood`: −14 dB, Tonhöhe 1,4 |
| `pallet_up` | `Vehicle.grab`, statt `wood`: −4 dB |
| `door_open`, `door_close` | `SwingDoor` geht auf, fällt zu (Holz, Stahl mit Tonhöhe 0,85) |
| `glass_door` | `SwingDoor` mit `Kind.GLASS` |
| `locker_open`, `locker_close`, `clothes` | `Day._change`: Spind auf, Umziehen, am Ende zu |
| `punch_clock` | `Entrance.punch`, beim Kommen und Gehen |
| `stair` | Schritte auf der Metalltreppe, statt `step` |
| `coffee` | Automat in der Kantine |
| `canteen` | Schleife in der Kantine |
| `lights_on` | morgens vor dem ersten Schritt in die Halle, unter der Decke |
| `meeting` | Schleife in der Mitte des Kreises, solange das Team wartet und redet; während der Ansage aus |
| `agree` | nach der Ansage einmal, nach 0,6 s noch einmal leiser. Danach `meeting` 4 s lang ausblenden und alle losgehen lassen, ihre Schritte kommen von selbst. Kein Klatschen, kein Ruf |
| `shift_bell` | Beginn und Ende der Pause, hoch an der Hallenwand |
| `office` | Schleife im Büro oben; der Hallenklang ist darin schon gedämpft enthalten |
| `typing`, `chair` | am Schreibtisch, ab und zu; `chair` beim Hinsetzen und Aufstehen |
| `keys`, `car_door`, `car_start` | Feierabend am Auto, in dieser Reihenfolge |
| `car_inside` | Heimfahrt, ohne Ort (`HallSounds._flat`) |
| `blinker` | Heimfahrt, 3 s vor dem Abbiegen |
| `rain_car`, `wipers` | Heimfahrt bei Regen |

- Tageszeit: `HallSounds.daytime` auf `morgen`, `betrieb`, `pause` oder `feierabend` setzen, der Klang läuft weich nach. Wie viel Betrieb zu hören ist, folgt der Zahl der Leute.
- Geräusche ohne Ohren prüfen: `python tools/check_sounds.py` findet Knackser, Gleichanteil, Übersteuern, schlechte Schleifennähte, falsche Lautheit und überflüssige Varianten.
- Hörprobe aus dem laufenden Spiel aufnehmen, ohne dass etwas zu hören ist: `godot --headless --audio-driver Dummy --path . -s res://tools/sound_walk.gd -- <Datei.wav>`
- Haupt-Branch: `main` (PR + Squash-Merge, grüne CI „tests").
- Das Spiel hieß früher „Lager Simulator“. Spielstand und Einstellungen liegen weiter in dessen Ordner (`custom_user_dir_name` in `project.godot`); nicht umbenennen, sonst sind sie weg
- Logo neu zeichnen: `python tools/logo.py assets/fonts/Barlow-Bold.ttf <Ordner>` (SVG, braucht `fonttools`)

Ein neuer Test ist eine Methode `test_*` in `tests/<name>_test.gd` (`extends TestCase`).
Engine-Fehler und Warnungen machen einen Test ebenfalls rot.

Arbeitstag: `scripts/day/` (`day.gd` Ablauf, `entrance.gd` Gebäude, `rooms.gd` Einrichtung, `office.gd` Chefbüro, `trophies.gd` Andenken an die Meilensteine, `pinboard.gd` Pinnwand, `meeting.gd` Stehkreis, `swing_door.gd` Türen, `drive.gd` Heimfahrt als Rechnung, `drive_scene.gd` ihre Welt, `drive_stands.gd` Feldweg und Stände, `ui/drive_view.gd` Bild und Tasten; Werte `DRIVE_*`, `incidents.gd` kleine Vorfälle; Werte `INCIDENT_*`),
Anzeige in `scripts/ui/day_view.gd` und `meeting_view.gd`. Eine neue Ansage ist eine Zeile in `briefing.gd` (FOCUS), ein neuer Tag eine in `variety.gd` (DAYS), ein neuer Aushang eine in `pinboard.gd` (NOTES), ein Vorfall eine in `incidents.gd` (LIST), eine Gelegenheit unterwegs eine in `drive.gd` (CHANCES);
Zeiten in `balance.gd` unter „Arbeitstag". Ganze Tage spielt `tools/play_day.gd`, Bilder der Räume macht `tools/day_pictures.gd`, eine Aufnahme aller Raumgeräusche samt Heimfahrt `tools/day_sounds.gd`.

Rundgang mit Matze (erster Tag): `scripts/day/tutorial.gd` hat die Schritte als Tabelle (`STEPS`: wo er steht, worauf er zeigt, wann es weitergeht), `scripts/staff/matze_lines.gd` alle Sätze, `scripts/staff/matze.gd` Aussehen, Sprechblase und Gang. Hauptschalter, Tempo und Geduld: `TUTORIAL*` in `balance.gd`. Er kommt von selbst nur im ersten neuen Spiel (Einstellung `rundgang`), sonst über das Pausemenü. Durchspielen: `tools/play_tutorial.gd`, Bilder der Figur: `tools/matze_show.gd`.

Keni auf der Bank vor dem Eingang: `scripts/staff/keni.gd` (Aussehen in `LOOK`, Bank, Aschenbecher, Zigarette, Gruß), Podest und Stufen in `entrance.gd` (`LANDING`, `FLIGHT`). Er ist ein `Usable` wie Hahn und Lichtschalter, darum sehen Mitspieler sein Nicken. Bilder: `tools/keni_show.gd`.

Wozu ins Büro: Nur am Funkgerät lässt sich die Ansage noch einmal am Tag ändern (`Day.change_focus()`; das neue Ziel zählt ab dann und verlangt so viel, wie vom Tag übrig ist). Auf dem Sideboard steht je Meilenstein ein Stück, das mit der Stufe wächst; E öffnet die Meilensteine. Beides ist freiwillig.

Das Licht folgt der Uhr: `Day` setzt jedes Bild `weather.daylight.minutes`.

Mehrspieler: Tag, Uhr, Ansage und Ziel liegen nur in `Day`. Der Host schickt `day.shared()`, der Gast ruft damit `day.follow()`. Entschieden wird allein beim Host: `open_shift()`, `_stamp_out()`, `go_on()`. Die Heimfahrt fährt jeder für sich (`Drive` ist je Tag für alle gleich). Den Zuschlag zahlt `come_home(calm)`, gemeinsam also nur beim Host; `go_on()` erst, wenn alle zu Hause sind.

## Gameplay einstellen
Tempo, Preise, Löhne, Auftragsraten und Ausbauten stehen alle in `scripts/game/balance.gd`: Zahl ändern, Spiel neu starten.
Stapelregeln (leicht, normal, schwer; umstellen mit `STACK_MODE`), Einrasten, Bruch, Prämien und die Mischung der Aufträge stehen dort unter „Regalware“.
Reichweite, Zielkegel, Puffer und Lenkhilfe stehen in `scripts/player/assist.gd`.
Ziele und Aufgaben stehen oben in `scripts/game/progress.gd`, Ein- und Verkaufspreise der Waren in `scripts/warehouse/goods.gd`.
Manche Tests prüfen den heutigen Spielverlauf und können nach einer Änderung andere Zahlen erwarten.

## Abwechslung und Langzeitkurve
- Aufträge haben manchmal eine Besonderheit (Zeichen auf der Auftragskarte): **Stapelfolge** (Reihenfolge von unten), **Zerbrechlich** (sanft bremsen, weite Kurven), **Doppelfuhre** (zwei Paletten kurz nacheinander), **Abholfenster** (verladen, solange der Abholer da ist). Gelingt sie, zahlt der Auftrag mehr; sonst gibt es den normalen Lohn. Wer sie oft schafft, bekommt sie schwerer, später mehrere zugleich. Verlangt wird höchstens Stufe 3; darüber ist Kür (goldener Zuschlag): Wer schneller oder ruhiger ist, bekommt mehr, sonst bleibt der normale Zuschlag. `QUIRK_MUST` und `BRAVURA_AFTER` in `balance.gd`
- Jeder Tag kann eine eigene Regel haben (Zeichen oben rechts), etwa Erntetag, Großkunde oder Betriebsausflug.
- Alles steht als Tabelle in `scripts/game/variety.gd`: `QUIRKS`, `PAIRS`, `DAYS`. Eine neue Zeile ist neuer Inhalt; nur eine ganz neue Art Besonderheit braucht dazu eine Prüfung in `quirk.gd`. Häufigkeit, Tageslänge und Schwellen: Abschnitt „Abwechslung“ in `balance.gd`
- **Seltene Kunden** kommen ab dem 60. eigenen Auftrag, dann nach je acht: Tabelle `LIST` in `scripts/game/rarities.gd`, eine neue Zeile ist ein neuer Kunde. Gelingt alles zugleich, gibt es einen Stempel (Bronze, Silber, Gold)
- **Tagesrekorde**: Jeder besondere Tag merkt sich das beste Ergebnis; was zählt und wie es heißt, steht in `scripts/game/day_records.gd`. Marken, Lohn und Häufigkeit: `RECORD_*` und `RARE_*` in `balance.gd`. Beides sieht man im Laden unter „Sammlung“
- **Doppeltage**: Ab Tag `TWIN_AFTER` stehen zwei besondere Tage auf einmal zur Wahl, alle `TWIN_EVERY` Tage ein neues Paar (`Variety._twins_for`). Sie heißen im Code wie beide zusammen, etwa `ernte+glas`; `Variety.day_data()` liefert die gemeinsame Zeile.
- **Einlagerer** (`scripts/staff/stower.gd`): räumt den Wareneingang in freie Fächer. Preis und Stufe in `UPGRADES`, Tempo und Geduld in `STOWER`. Bilder: `tools/stower_pictures.gd`.
- Spätestens alle vier Tage (`NEW_DAY_LATEST`) steht ein Tag zur Wahl, den man noch nicht kennt
- „Zu Gast“ ist ein Tag mit der Eigenheit eines anderen Standorts (`guest` in `DAYS`)
- Geworfene Kisten: Trifft eine hart auf eine Palette, muss nur `pallet.jolted = true` gesetzt werden, dann ist „Zerbrechlich“ verspielt wie nach einem Anstoßen
- Jeder Standort arbeitet anders (`PLACES` in derselben Datei): Hafen mit vielen Sorten und Stapelfolge, Güterbahnhof mit drei Aufträgen auf einmal zum selben Tor, Flughafen mit Abholfenstern und mehr Eile, Autobahnkreuz mit empfindlicher Ware
- Fristen von Doppelfuhre und Abholfenster: `PAIR_TIMES` und `WINDOW_TIMES` in `balance.gd`, dahinter das Ziel `DEADLINE_EASY`/`DEADLINE_HARD`
- Der Arbeitstag gibt den Takt vor: `Day.season()` ist der Tag der Langzeitkurve, `Day.open_shift(tag, schwerpunkt)` beginnt ihn nach der Ansage. Alle Fristen laufen nur in der Schicht (`Game._run_shift`).
- Kurve ausrechnen, ohne zu spielen: `godot --headless --path . -s res://tools/curve.gd -- stunden=50 liste`. Zeigt je Spielertyp Einkommen, Käufe, Neues und die längste Strecke ohne Neues; Annahmen oben in `tools/curve_model.gd`
- Mit `saat=2` anderer Zufall, mit `probe=tor3` ein Ausbau, den es noch nicht gibt (`TRIALS`)
- Den Bot mit Besonderheiten spielen lassen: `tools/play_first_order.gd -- <ordner> auftraege=10 saat=1 besonders typ=normal tag=zwilling`; Bilder der Anzeige: `tools/quirk_pictures.gd -- <ordner>`
- Den Bot ganze Arbeitstage lang Stunden am Stück spielen lassen, mit Ansage, Einkaufen, Ausbauen, Personal und Umzug: `tools/play_long.gd -- <ordner> stunden=4 typ=normal saat=1`. Er kauft nach derselben Regel wie die Rechnung; was nachgestellt ist, steht oben in der Datei
- Prüfen, ob das Personal wirklich Ware auf die Paletten bringt: `godot --headless --audio-driver Dummy --fixed-fps 60 --path . -s res://tools/check_packing.gd -- saat=3 sekunden=930 packer=4 spieler=1`. Mit `spieler=1` packt, fährt und bestellt ein Bot daneben mit, sonst steht die Figur still. Meldet Stocken, Hänger, liegen gebliebene Paletten, verschwundene Ware, jedes Greifen des Auffangnetzes und warum ein Packer frei ist. Endet mit BESTANDEN (Code 0) oder den Gründen (Code 1), dauert rund 10 Minuten
- Prüfen, ob das Personal glaubwürdig bleibt: `godot --headless --audio-driver Dummy --fixed-fps 60 --path . -s res://tools/check_crew.gd -- saat=1 schicht=150 liste=20`. Lässt einen Tag mit vollem Team laufen, ein Bot fährt absichtlich dazwischen und parkt in den Gassen. Zählt mit `tools/crew_watch.gd` Körper, Hände und Ware in etwas Festem, Sprünge, rutschende Füße und Kisten aus dem Nichts. Eine Stichprobe davon läuft in `tests/crew_test.gd`. Wie das Personal geht und ausweicht, steht in `scripts/staff/gait.gd`, die Werte in `balance.gd` unter „Personal“ (`CREW_…`)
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
| Ameise / BT | pallet jack / ride-on truck | Auftrag / Eilauftrag | order / rush order |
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
- `assets/textures/HERKUNFT.md` nennt Quelle und Lizenz der Texturen, `assets/sounds/HERKUNFT.md` die der Geräusche
- `assets/fonts/HERKUNFT.md` nennt Quelle und Lizenz der Schriften: Asap für Text und Zahlen, Barlow für Überschriften und Halle, beide OFL. Schriften und Größen stehen an einer Stelle in `scripts/ui/ui.gd`
- `scenes/` Szenen, `scripts/` Spiel-Code, `assets/` Modelle, Texturen, Töne
- `tests/` Test-Runner und Tests, `tools/` Entwickler-Werkzeuge
- `entwuerfe/` Screenshots und Entwürfe (wird von Godot nicht importiert)
