# Langzeit: warum man nach 15 und nach 150 Stunden noch spielt

Stand Runde 6, nach dem großen Umbau. **Gerechnet** heißt: `tools/curve.gd` mit den echten Preisen und Löhnen und angenommenen Spielertypen. **Bot** heißt: im echten Spiel gefahren. Ob es Spaß macht, weiß erst ein Mensch.

## Wo das Spiel stand (gerechnet)
| | ruhig | normal | geübt |
|---|---|---|---|
| Alle fünf Standorte gesehen | 3,7 h | 2,4 h | 1,5 h |
| Längste Strecke ohne Neues bis Stunde 15 | 333 min | 543 min | 676 min |
| Verdienst je Minute bei Stunde 15 | 1,7 Mio € | 36 Mio € | 132 Mio € |

Danach wuchsen nur Zahlen. Die Arbeit an der Ameise war in Stunde 100 dieselbe wie in Stunde 1.

Jetzt sind es höchstens rund 55, 51 und 44 Minuten (ruhig, normal, geübt; gerechnet mit ganzen Arbeitstagen samt Umziehen, Ansage und Heimfahrt); der fünfte Standort kommt nach rund 15, 11 und 7 Stunden.

## Die fünf Phasen (gerechnet, Startwerte 1 und 2)
Minuten seit Spielbeginn. Preise stehen in `Balance.ZONES` und `Balance.ROLES`, das Modell in `tools/curve_model.gd`.

| | ruhig | normal | geübt |
|---|---|---|---|
| 2: Gang 1 | 7 | 4 | 2 |
| Ameise, erste Einstellung | 26 | 14 | 7 |
| 3: Stapler- / BT-Fahrer | 46–61 / 65–92 | 32–37 / 37–40 | 15–17 / 23–32 |
| 4: Obst | 41–55 | 20 | 13–15 |
| Gang 2 / Aktuell | 81–98 / 83–91 | 46–54 / 46–54 | 37–38 / 25–28 |
| Kühle | 97–108 | 68–69 | 45–50 |
| 5: Rolltor | 106–117 | 74–76 | 45–52 |
| Zweiter Standort | 163–173 | 113–116 | 73–79 |
| Längste Strecke ohne Neues bis Stunde 15 | 51 | 37–40 | 40–44 |

- **Vorläufig:** Die Tabelle rechnet beim Personal mit 80 s je Auftrag (`Balance.WORK_TIME`). Mit Umkartons sind an einem einzelnen Kommissionierer 168 s je Regalauftrag und 132 s je Obstauftrag gemessen, jeweils bis zum Geld. Mit 145 s gerechnet kommt der zweite Standort nach 189–197 / 130–136 / 80–84 Minuten. Die Preise folgen, wenn der Durchsatz von vier Leuten gemessen ist.
- Ziel für den zweiten Standort: normal rund 2 Stunden, ruhig unter 3. Gedreht wird zuerst am Tempo, dann an „Mehr Kunden“ und den Personalpreisen, zuletzt an den Bereichspreisen.
- Angenommen, nicht gemessen: Je ein Stapler- und ein BT-Fahrer zusammen lagern alle 32 Sekunden eine Palette mehr ein.
- Löhne nehmen höchstens ein Fünftel der Kasse je Tag, der Rest ist erlassen. Niemand gerät in eine Sackgasse.
- Umteilen kostet die Differenz der Einstellungspreise. Sonst wäre jede teure Rolle über eine billige zu haben.
- Verdient wird nur, während das Spiel läuft.

## Was der lange Lauf gezeigt hat (Bot)
Der Bot spielt mit `tools/play_long.gd` Stunden am Stück: bestellt, lagert ein, baut aus, stellt ein, zieht um. Dabei fielen Dinge auf, die keine Rechnung zeigt:
- Ab etwa einer Stunde stand das Personal zur Hälfte still: Eine Sorte fehlte, die anderen belegten alle zwölf Plätze im Wareneingang. Behoben.
- Der Lkw im Wareneingang brachte nur sechs Paletten, jetzt achtzehn, und beide fuhren zugleich weg. Jetzt wird erst einer ganz leer.
- Personal übernahm den Auftrag, dessen Palette man selbst schon halb voll hatte. Behoben.
- Vier letzte Äpfel im Wareneingang galten als Lieferung, und der Auftrag über acht wartete ewig. Behoben, danach schaffte das Personal in der zweiten Stunde deutlich mehr.
- Vier Läufe über fünf Stunden (Halle, Leute, Lkw und Tage echt, Packen und Einlagern nach Zeitplan): kein Hänger, längste Zeit ohne Neues 39 bis 49 Minuten, zweiter Standort nach 2,7 bis 3,1 Stunden. Der Sternpreis ist seitdem von 1,5 auf 1,1 Mio. € gesenkt, also kommt er etwas früher.
- **Ab etwa Stunde 1,2 hängt alles am Einlagern.** Der Wareneingang steht voll, fünf bis sieben Leute sind nur zu 5 bis 40 % beschäftigt und schaffen im Schnitt 24 Aufträge je Schicht. Weitere Kommissionierer bringen dann fast nichts. Die Rechnung nahm vorher 56 an und war damit in den ersten Stunden etwa doppelt so schnell wie das Spiel; jetzt ist sie daran geeicht.
- In der neuen Halle blieb der Bot nach gut einer halben Stunde an den Westtoren hängen. Ein Teil war ein Fehler im Spiel: Beim Wegfahren zog die Gabel die bereitgestellte Palette rund 30 cm mit, und der Auftrag war wieder offen. Behoben. Der Bot richtet sich jetzt nach der Lage der Palette. Beim Wenden im Obstgang schiebt er weiter Ware vom Platz.
- Freie Plätze im Wareneingang (`INBOUND_SPARE`): 2 und 4 im Vergleich, je zwei Läufe. Verdienst bis Stunde 4,5 zusammen 7,4 und 7,9 Mio. €, Personal 837 und 864 Aufträge; zwischen zwei Startwerten schwankt es viel stärker. Kein messbarer Unterschied, es bleibt bei 2.

## Nach Stunde 15: kleine Bausteine
Alle spielen mit dem, was es schon gibt. Kein Baustein bestraft, keiner läuft ab.

| Baustein | Was man tut | Aufwand | Stand |
|---|---|---|---|
| **Seltene Kunden** | Alle acht eigenen Aufträge kommt einer mit Namen (Zoo, Zirkus, Museum …) und verlangt mehreres zugleich. 18 Kunden, je Stempel in Bronze, Silber, Gold | klein | gebaut |
| **Tagesrekorde** | Jeder der 27 besonderen Tage hat einen eigenen Rekord mit drei Marken. Die Ansage am Morgen wird zur Wahl: Welcher Rekord heute? | klein | gebaut |
| Warenkunde zum Anfassen | Ab Stufe 5 einer Ware ein Kniff dazu, etwa „Gurken dürfen als Unterlage“ | mittel | Vorschlag |
| **Doppeltage** | Ab Tag 88 zwei besondere Tage auf einmal. Beide zählen für ihren eigenen Rekord, das Paar hat drei Marken dazu: Dafür muss am selben Tag beides reichen, etwa acht selbst verladen und sechs saubere Fahrten. Alle vier Tage ein neues Paar, in jedem Spiel in anderer Reihenfolge; wer eins auslässt, bekommt es später | klein | gebaut |
| Pinnwand-Wette | Freiwillig am Morgen: „heute ohne Anstoßen“, zahlt am Abend doppelt oder nichts extra | klein | baut der Zweig `arbeitstag` |
| Fotowand im Flur | Jeder Goldstempel hängt ein Bild an die Pinnwand | klein, braucht Bilder | Vorschlag |

Gerechnet, längste Strecke ohne etwas Neues oder Schwereres (Startwert 1, Stempel und Marken nicht mitgezählt), vor und mit Doppeltagen und Einlagerer:

| | ruhig | normal | geübt |
|---|---|---|---|
| Stunde 15 bis 25 | 191 → 55 min | 236 → 49 min | 338 → 44 min |
| Stunde 25 bis 50 | 478 → 55 min | 758 → 49 min | 1125 → 46 min |

Es passen gut 200 Paare zusammen: nur solche, bei denen Verschiedenes zählt. Bei einem neuen alle vier Tage reicht das rechnerisch bis etwa Stunde 190. Ob sich das fünfzigste Paar noch neu anfühlt, sagt die Rechnung nicht; das muss jemand spielen. Einstellen: `TWIN_*` in `balance.gd`.

## Wareneingang als Ausbau
**Der Einlagerer ist gebaut** (`scripts/staff/stower.gd`, Stufe 12, 45.000 €, Fahrwerte `STOWER` in `balance.gd`). Er fährt mit seinem Stapler Paletten in freie Fächer, erst unten, dann neben gleiche Ware. Er lässt stehen, wovor man gerade steht und was dem angefangenen Auftrag sonst fehlt. Die Prämie gibt es weiter nur fürs eigene Einlagern. Sind alle Fächer voll, sagt er es und wartet.

Gemessen in der echten Halle (`play_long.gd ab=1.6 typ=normal gerechnet`, zwei Startwerte, je sechs Schichten mit und ohne): 49 statt 27 Aufträge des Personals je Schicht, 17 Paletten räumt er im Schnitt weg. Der Wareneingang bleibt trotzdem oft voll. Der zweite Standort kommt damit für ruhige Spieler nach 2,6 bis 2,8 Stunden (sechs Startwerte); `STAR_PRICE` bleibt bei 1,1 Mio. €.

Das dritte Tor ist nur gerechnet (`TRIALS` in `tools/curve_model.gd`, Stufe 16, 250.000 €): höchstens +38 % für das Personal, solange der Wareneingang immer leer ist.

## Was andere Spiele lehren
- Zuwachsspiele halten, solange sie nach und nach neue *Möglichkeiten* zeigen. Ein Neuanfang muss sich sofort schneller anfühlen ([Tutsplus](https://code.tutsplus.com/numbers-getting-bigger-what-are-incremental-games-and-why-are-they-fun--cms-23925a), [Wikipedia](https://en.wikipedia.org/wiki/Incremental_game)).
- Arbeitssimulatoren: Kritisiert werden riesige Stückzahlziele („fake longevity“, [Mech Mechanic Simulator](https://www.trueachievements.com/game/Mech-Mechanic-Simulator/reviews)) und immer gleiche Handgriffe in langen Sitzungen ([Ship Graveyard Simulator](https://gamegrin.com/reviews/ship-graveyard-simulator-review)).
- Roguelikes: Slay the Spire schaltet Vielfalt frei, keine Stärke, und stapelt freiwillige Erschwernisse, eine je Stufe ([Analyse](https://saschb2b.github.io/game-mechanics/games/slay-the-spire/ascension)). Dauerhafte Verstärkung wird zur Pflicht und verdeckt das eigene Können ([Game Developer](https://www.gamedeveloper.com/design/the-pitfalls-of-meta-game-design)).

Gelesen wurden Suchauszüge, nicht die ganzen Texte. Belastbare Zahlen zur Spieldauer fanden sich nicht.

## Vier Schichten
| Stunden | Was zieht | Womit |
|---|---|---|
| 0–2 | Entdecken | Fahrzeuge, Ausbauten, zweiter Standort, erste Besonderheiten *(da)* |
| 2–15 | Dazulernen | Besonderheiten in Stufen, 27 besondere Tage (vier davon „Zu Gast“ mit der Regel eines anderen Standorts), Kür über Stufe 3, fünf Standorte *(da)* |
| 15–50 | Beherrschen | **Sonderschichten**: Läufe mit Zufall und Gegenständen *(Vorschlag)* |
| 50+ | Sich messen | Erschwernisse je Lauf, Wochenschicht mit festem Startwert, Meisterbrief je Run-Art *(Vorschlag)* |

## Vier Ansätze im Vergleich
| Ansatz | Dafür | Dagegen | Urteil |
|---|---|---|---|
| Endlosmodus mit schweren Zielen | billig, klar | dieselbe Arbeit mit größeren Zahlen | nur als Schluss eines Laufs |
| **Sonderschichten** (Runs) | jede anders, Können entscheidet, Ende absehbar | neue Regeln, neue Anzeige | **Kern ab Stunde 15** |
| Neuanfang am neuen Standort | gibt es schon | Abwechslung nur, wenn der Ort andere Regeln hat | bleibt; Orte haben jetzt Eigenheiten |
| Variabilität im Alltag | wirkt ab Minute 15, nützt allen anderen | trägt allein nicht hundert Stunden | **zuerst gebaut** |

## Der Kern: Sonderschicht
Man fährt freiwillig in ein fremdes Lager und hilft dort aus. Das eigene Lager steht so lange still, nichts verfällt.

- **Ablauf:** fünf Runden zu etwa vier Minuten. Je Runde ein Ziel (so viele Paletten, so viel Lohn). Zwischen den Runden wählt man einen von drei Gegenständen und einen von zwei Wegen: leichter mit wenig Lohn oder schwerer mit einem besseren Gegenstand.
- **Können:** Alle beginnen gleich. Eigene Ausbauten und Sterne zählen nicht, eigenes Fahren, Packen und Planen schon.
- **Gegenstände** ändern, *wie* man arbeitet: „Lange Gabel“ (zwei Paletten, breite Kurven), „Glatte Reifen“ (schneller, rutscht), „Fester Stapel“ (ein Einsturz frei), „Zweiter Zettel“ (ein Auftrag mehr zur Wahl), „Pfeife“ (die Ameise kommt sofort).
- **Run-Arten:** Nachtschicht (nur Scheinwerfer), Kühlhaus (glatter Boden), Glashütte (alles bricht), Umzug (die Halle wird jede Runde anders), Inventur (Mengen nur einmal sehen).
- **Bleibt danach:** neue Gegenstände, Run-Arten, Lackierungen und Schilder fürs eigene Lager. Nie mehr Stärke.
- **Ab 50 Stunden:** zehn Erschwernisse, die man einzeln zuschaltet; danach „weiter, solange es geht“. Eine Wochenschicht mit gleichem Startwert für alle; wer sie auslässt, verliert nichts und kann sie nachholen.

Das nutzt, was schon da ist: Besonderheiten und Tage sind bereits Tabellen mit gespeichertem Startwert, ein Lauf ist eine Folge davon. Beschlossene Neuerungen passen hinein: Stapeln mit Einsturz und Bruch (Glashütte, „bruchfrei“ als Besonderheit), Aufwischen mit der Scheuersaugmaschine (Runde „Scherbenhaufen“), die Ameise auf Tastendruck (Gegenstand).

## Regeln für alles Weitere
Kein Warten als Inhalt. Keine Käufe mit echtem Geld. Keine Strafe fürs Aufhören, keine täglichen Pflichten, keine ablaufenden Belohnungen. Misslingt etwas Besonderes, gibt es den normalen Lohn.

## Vorschlag für Fassung 8.1 (gerechnet, noch nicht eingebaut)

Vorläufig angenommen. Endgültig erst, wenn `WORK_TIME` neu gemessen ist: nach dem zweiten Leerpalettenstapel und der Pausenecke.

| Wert | neu |
|---|---|
| Ameise | bleibt bei 1.500 € |
| Verträge, Steigerung je Stück | × 1,33 |
| Kommissionierer mit Hand-Ameise | 300 € |
| Kommissionierer | 700 €, × 1,6 |
| Kommissionierer mit langer Ameise | 4.500 € |
| Staplerfahrer, ab Stufe 5 | 1.600 € |
| BT-Fahrer, ab Stufe 6 | 2.600 € |
| `WORK_TIME` | rund 230 s, vorläufig |
| `NEW_DAY_LATEST` | 3 statt 4 |
| `TWIN_EVERY` | 3 statt 4 |
| `TWIN_AFTER` | 70 statt 88 |

Die drei Werte für die besonderen Tage gehören zusammen. Ohne den früheren Start der Doppeltage entsteht um Stunde 16 ein Loch von bis zu 152 Minuten.

| bis Stunde 50, je 5 Startwerte | ruhig | normal | geübt |
|---|---|---|---|
| zweiter Standort, Mittel | 196 min | 124 min | 70 min |
| längste Pause | 42 min | 39 min | 34 min |

**Für später:** Die gut 200 Doppeltage sind damit nach etwa 120 bis 150 Stunden aufgebraucht (überschlagen, vorher rund 200). Bis dahin braucht es Nachschub.

## Nächste Schritte
1. Eine Sonderschicht zum Ausprobieren: eine Run-Art, acht Gegenstände, fünf Runden. Erst wenn die Spaß macht, die übrigen.
2. Standorte mit Eigenheiten: erste Fassung ist da (`Variety.PLACES`); nach dem fünften Standort zwei Eigenheiten zugleich.
3. Doppeltage: erste Fassung ist da; danach drei Eigenheiten zugleich oder ein Paar aus Tag und Schwerpunkt.
4. Mehr Besonderheiten: kurze Wege, punktgenau absetzen, bruchfrei.

## Anhang: die Sonderschicht im Einzelnen (Papier, noch nicht gebaut)
*Vom Nutzer am 28.12. erst einmal zurückgestellt: nicht bauen, bis ein neues Ja kommt.*

**Ein Lauf.** Am Schreibtisch „Sonderschicht“ wählen, das eigene Lager wird gesichert und steht still. Start im fremden Lager mit Ameise, Stapler und Schuhen auf Grundstufe. Runde: Tafel mit drei Aufträgen, vier Minuten Uhr, Ziel in Paletten (2, 2, 3, 3, zuletzt eine Meisterpalette mit allem zugleich). Ziel erreicht: überzählige Zeit wird zu Punkten, dann ein Gegenstand aus dreien und einer von zwei Wegen (leichter: Punkte ×1; schwerer: eine Besonderheit auf jedem Auftrag, Punkte ×1,5 und ein seltener Gegenstand). Ziel verfehlt: der Lauf endet mit den Punkten bis dahin, ohne Verlust. Nach Runde 5: Wertung oder „weiter, solange es geht“. Dauer 20 bis 25 Minuten, Abbruch jederzeit, Zwischenstand nach jeder Runde gesichert.

| Gegenstand | Ändert das Vorgehen so |
|---|---|
| Lange Gabel | zwei Paletten zugleich, dafür weite Kurven: Touren planen |
| Glatte Reifen | deutlich schneller, rutscht: früh ausrollen |
| Fester Stapel | ein Einsturz je Runde bleibt folgenlos: hoch und schief wagen |
| Zweiter Zettel | ein Auftrag mehr zur Wahl, einen darf man liegen lassen: die passende Tour aussuchen |
| Pfeife | die Ameise kommt auf Tastendruck: zu Fuß vorausgehen |
| Kreide | drei Stellplätze am Tor zählen als vorbereitet: vorpacken lohnt |
| Tragegurt | acht Kisten je Griff, aber nur eine Sorte: Wege nach Sorte legen |
| Stoppuhr | steht, solange man zu Fuß ist: wenig fahren, viel laufen |

**Drei Run-Arten zum Start.** *Nachtschicht*: nur Scheinwerfer, Regalschilder dunkel; man merkt sich Plätze. *Glashütte*: jeder Auftrag ist zerbrechlich, ein Bruch muss aufgewischt werden; langsam ist schnell. *Umzug*: nach jeder Runde stehen die Regale anders; wer umsieht, bevor er fährt, gewinnt.

**Bildschirme.** (1) Schreibtisch: Karte mit Run-Art, Bestwert, Erschwernisse als Zeichen. (2) Ladebild mit Ort und Regel in einem Zeichen. (3) Im Spiel: oben Uhr und Paletten 1/3, unten die Gegenstände als Zeichen, sonst die gewohnte Anzeige. (4) Rundenende: drei Gegenstandskarten, darunter zwei Wege; eine Taste je Karte. (5) Schluss: Punkte, neue Freischaltung, „Nochmal“ und „Nach Hause“.

**Technik.** Ein Lauf ist ein Startwert plus Liste der Entscheidungen; Aufträge und Wege kommen aus `Variety._dice`, Run-Arten sind Zeilen wie `Variety.PLACES`, Gegenstände Zeilen mit denselben Schlüsseln wie `effects`. Eigene Spielstanddatei, damit das Lager unberührt bleibt.
