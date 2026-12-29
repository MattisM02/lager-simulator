# Zusammen spielen

## Bestandsaufnahme
Wo der Zustand liegt und was am einen Spieler hing.

| Teil | Zustand | Problem für mehrere |
| --- | --- | --- |
| `game.gd` | Geld, Aufträge, Fortschritt, Ziele, Lohn | rechnet jedes Bild selbst, darf nur beim Host laufen |
| `store.gd`, `pallet.gd` | Paletten in den Fächern, Kisten je Palette | gut: einfache Listen, Gruppe `pallets` |
| `player.gd` | Kisten in der Hand, Fahrzeug, Blick | Eingabe, Figur und Handgriff in einer Klasse |
| `vehicle.gd` | Lage, Tempo, Gabel, Ladung, Fahrer | liest Tasten, sobald jemand am Steuer sitzt |
| `guide.gd` | rechnet aus der Welt den nächsten Schritt | kannte nur einen Träger und ein Fahrzeug |
| Kamera, HUD, Planung | nur Anzeige | bleibt je Person, Planung ist Sache des Hosts |
| Pause, Titelbild | halten den ganzen Baum an | im Mehrspieler läuft die Welt weiter |
| `spielstand.dat` | gehört zum Lager | nur der Host schreibt, ein Gast nie |

## Aufbau
- **Host führt.** Er tastet die Gruppen zehnmal je Sekunde ab und schickt nur, was sich geändert hat. Fremde Teile müssen dafür nichts melden.
- **Gast läuft selbst.** Eigene Figur und eigenes Fahrzeug ohne Verzögerung. Handgriffe passieren sofort und gehen als Wunsch an den Host. Sagt er nein, gilt sein Stand.
- **Host prüft:** Reichweite, Menge, Besitz, freies Steuer, Tempo. Zu viele oder unbrauchbare Pakete beenden die Leitung. Objekte werden nie gelesen, nur einfache Werte (`net_pack.gd`).
- **Austauschbar:** `Transport` (heute ENet, im Test eine Leitung im Programm) und `Finder` (lokales Netz); online geht es über `RelayTransport` und den Dienst in `dienst/`.
- **Stellwerte** alle in `net_rules.gd`.

## Was wann synchron ist
1. **Runde 1:** Laufen, Tragen, Fahren, Kisten, Paletten, Verladen, Geld, Aufträge, liegende Kisten. Gesperrt für Gäste: Planung, Laden, Ausbau, Leitstand, Personal, Stempeluhr, Scheuersaugmaschine, Scherben und Pfützen, Päckchen.
2. **Runde 2, Lager:** Stapelspiel, Einsturz, Bruch, Scherben und Pfützen, Werfen, Haufen einzeln aufheben, BT auf Ruf für jeden. Der Host rechnet Physik und Einsturz; ein Gast sieht seinen eigenen Wurf gleich und übernimmt danach den Ort vom Host. Auf eine Auftragspalette kommt nie mehr als bestellt, auch wenn zwei im selben Augenblick abstellen. Der Tag und die Besprechung laufen beim Host, Gäste sehen das Ergebnis.
3. **Runde 2, Stimme:** aus der Figur, mit Entfernung und Wänden.
4. **Runde 3:** Dazukommen mitten in der Schicht (in der Pause „Zusammen spielen“ öffnet die laufende Halle), Wiederverbinden, Zeigen mit X, Scheuersaugmaschine für Gäste.
   - Reißt die Leitung, hält der Host den Platz drei Minuten frei: Nummer, Name, Ort, Getragenes, Fahrzeug. Der Gast versucht es 30 s lang von selbst. Ausgewiesen wird er durch einen zufälligen Schlüssel, den nur er und der Host kennen; der Name allein genügt nicht. Wer selbst geht, gibt den Platz frei.
5. **Runde 4:** der Arbeitstag zusammen (`DayTogether`).
   - Einer stempelt für alle ein. Die Besprechung sehen alle, Gäste zeigen auf den Karten ihren Wunsch, der Host entscheidet.
   - Feierabend ist, wenn alle ausgestempelt haben, spätestens 60 s nach dem Ersten. Die Bilanz ist für alle dieselbe.
   - Nach Hause fährt jeder für sich, die ruhige Fahrt zahlt anteilig. Der Tag wechselt, wenn alle fertig sind, spätestens 60 s nach dem Ersten.
   - Laden, Ausbau und Personal: Gäste schlagen vor, der Host sieht den Namen auf der Karte und kauft. In der Pause kann er freien Einkauf erlauben.
   - X auf jemanden grüßt ihn, X auf alles andere zeigt hin.
6. **Runde 5:** Planung und Arbeit für alle.
   - Gäste schlagen in der Planung vor (bauen, versetzen, abreißen, Ware, Halle), ebenso den Anruf am Leitstand und die Ansage über Funk. Umriss und Schild stehen in der Farbe der Person da, der Host nimmt an oder lehnt ab. Bei freiem Einkauf geschieht es sofort (`PlansTogether`).
   - Päckchen sammelt ein, wer darüber läuft oder fährt.
   - Beginnt der nächste Tag, während jemand noch fährt, steht 20 s vorher die Restzeit da. 7 s vorher endet die Fahrt mit Bilanz, der gefahrene Teil zählt für den Bonus.
   - Mehr Leute, mehr Aufträge: `HANDS_*` in `balance.gd`. Jeder hat einen BT, notfalls einen geliehenen (`LoanJacks`, Miete `HANDS_JACK_RENT`, zurzeit 0), und der Wegweiser führt jeden zu einem eigenen Auftrag.
   - Beim Host bleiben: Umzug, Bestellung zurücknehmen, Personal anspornen.
7. **Runde 7, vorbereitet:** kommt, wenn die Zweige in der Testversion stehen.
   - Verschobene Paletten: Wer schiebt, zeigt es sofort selbst und schickt die neue Lage. Der Host prüft Nähe, Tempo und freien Platz und setzt sie mit `Shoving.move()`. Kurz nach dem Schieben gilt die eigene Lage, sonst zittert sie.
   - Was beim Rempeln oder in der Kurve fällt, entscheidet nur der Host (`ForkContact.ram`), beim Gast wackelt es bloß. Heruntergefallenes läuft wie bisher über `collapsed`.
   - Schief aufgenommen: Die Lage auf der Gabel gehört zum Ort der Palette. Fahrzeuge heißen im Netz nach `key`, nicht nach dem gezeigten Namen.
   - Ausrollen: Steigt ein Gast in Fahrt ab, lässt der Host das Fahrzeug mit `roll_out()` ausrollen, alle sehen es gleiten.
   - Haltung: Stehen, Ducken, Rutschen reisen mit der Bewegung. Die Tempoprüfung kennt Rutschen und die neuen Ausbauten.
   - Türen: Nur das Öffnen wird gemeldet (Nummer der Tür, von wo), zufallen lässt sie jeder selbst.
   - Isabella: Ort, Drehung und Gabel aus `Stower.shared()`, ihre Palette über den Abgleich der Paletten.
   - Hände, Daumen, Pedale, Kurbel und Hupe: `wish`, `steer` und `lifting` je Fahrzeug mitschicken. Neue Geräte „Hand-Ameise“ und „Lange Ameise“ (zwei Paletten), Zuordnung nach `key`.
   - Rundgang mit Matze: nur allein. `NetSession.attach()` ruft `game.day.tour.stand_down()`, nach dem Ende der Runde `tour.alone = true`.
   - Ausbaubaum: Vorschläge wie bisher. Ist eins von beiden gekauft, verschwindet der Vorschlag für das andere.
   - Packen: Entnehmen läuft beim Host über `Pallet.take_piece()` und `take_seen()`, Drehung und Höhe der getragenen Last reisen mit der Haltung. `Stack.mend()` darf beim Gast nichts anders legen als beim Host, dafür ein Test.
8. Umzug zusammen, weitere Gesten, Belohnung je Person.

## Stimme
- **Weg:** Mikrofon → 16 kHz, ein Kanal → Pausen weg → ADPCM mit 4 Bit → Paket je 20 ms → Host → nur an alle bis 27 m → Puffer → Figur.
- **Hören:** bis 2 m voll, dann 5 dB weniger je Verdopplung, ab 25 m Ruhe. Eine Wand nimmt 14 dB und die Höhen, ein Regal knapp ein Drittel davon.
- **Mikrofon:** nach jedem Start und in jeder Runde aus, auch nach dem Wiederverbinden. Die Aufnahme ist im Projekt gesperrt und wird erst mit dem Einschalten im Spiel erlaubt. Gespeichert wird nur, welches Gerät gewählt ist.
- **Gemessen** (`tools/voice_measure.gd`, erzeugter Ton): 8,8 kB/s je Sprecher und Hörer, 11,6 mit allen Köpfen, in Pausen nichts. Rechenzeit 0,1 ms je 20 ms Sprache auf jeder Seite.

| Leitung | überbrückt | Verzögerung ohne Laufzeit |
| --- | --- | --- |
| ohne Verlust, 30 ms Schwankung | 0 % | rund 125 ms |
| 5 % Verlust, 30 ms Schwankung | 5,3 % | rund 145 ms |
| 10 % Verlust, 50 ms Schwankung | 11 % | rund 160 ms |

- **Vorschlag Opus:** braucht etwa ein Drittel der Daten und verträgt Verlust besser, lohnt sich fürs Internet. Erweiterung [TwoVoIP](https://github.com/goatchurchprime/two-voip-godot-4) (MIT, gepflegt, mit Opus und RNNoise unter BSD). Nur `voice_codec.gd` würde getauscht. Nicht eingebaut.

Gezählt wird an Empfang, Puffer und Lautsprecher (`VoiceStream.ledger()`), jedes Paket ist einem Verbleib zugeordnet.

**Runde 4:** Geräte holen den Ton unterschiedlich grob ab, WASAPI hier höchstens 32 ms auf einmal, der stumme Treiber von Godot 96 ms. Fest 50 ms Vorrat reichten für den zweiten nicht, ein Fünftel ging verloren. `SpeakerPace` misst das größte Stück, hält es samt `VOICE_RESERVE` bereit (höchstens `VOICE_PIECE_MOST`) und legt gleichmäßig nach. Mit 96-ms-Stücken werden so 99 % der angekommenen Pakete gespielt, nachgebildet hält es bis 200 ms. Echte Funkkopfhörer sind nicht gemessen.

## Probe auf zwei Rechnern
1. Beide Rechner ins selbe Heimnetz, auf beide dieselbe Fassung des Spiels.
2. Rechner A: „Zusammen spielen“, „Hosten“.
3. Fragt die Windows-Firewall, „Private Netzwerke“ ankreuzen und zulassen. Die Frage kann auf beiden Rechnern kommen.
4. Rechner B: „Zusammen spielen“, „Beitreten“, sechs Ziffern eintippen.
5. A: „Los geht's“. Zum Reden auf beiden Pause, Einstellungen, Stimme, „Sprechtaste“ wählen und T halten.
6. Kopfhörer aufsetzen, sonst hört jeder sich selbst über den anderen. Findet B die Runde nicht, steht das Netz in Windows meist auf „Öffentlich“.

## Übers Internet: Weiterleitung bei Cloudflare
Host und Gäste verbinden sich beide zum Dienst in `dienst/` (Worker und Durable Objects), er reicht nur weiter. Kein Port am Router, keiner sieht die Adresse des anderen. Preise nachgesehen am 28.12.2026.

- **Warum nicht direkt (WebRTC mit TURN):** bräuchte eine Erweiterung für Godot und trotzdem einen Dienst für den Code. Lohnt sich erst, wenn das Tageskontingent nicht reicht oder die Stimme bei schlechter Leitung zu sehr stockt.
- **Kosten:** kostenloser Plan, 100.000 Anfragen am Tag, 20 ankommende Nachrichten zählen als eine. Ist es aufgebraucht, gibt es Fehler statt einer Rechnung. Der Dienst hört vorher selbst auf, bei 1 Mio. Nachrichten.
- **Verbrauch:** Das Spiel bündelt alles, höchstens 12 Nachrichten je Sekunde und Person. Gemessen zu zweit rund 14 je Sekunde zusammen.
- **Schutz:** höchstens 40 Runden zugleich, begrenzte Versuche je Anschluss, Größe und Menge begrenzt, leere Runden enden nach 30 Minuten. Nichts wird gespeichert oder mitgeschrieben, außer dem Zähler für den Tag.
- **Schwäche:** läuft über TCP. Geht ein Paket verloren, stockt kurz alles; der Puffer der Stimme fängt nur einen Teil auf.

Quellen: [Preise Durable Objects](https://developers.cloudflare.com/durable-objects/platform/pricing/), [Grenzen Workers](https://developers.cloudflare.com/workers/platform/limits/)
