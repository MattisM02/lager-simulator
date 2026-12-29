# Langzeit: warum man nach 15 und nach 150 Stunden noch spielt

Stand Runde 3. **Gerechnet** heißt: `tools/curve.gd` mit den echten Preisen und Löhnen und angenommenen Spielertypen. **Bot** heißt: im echten Spiel gefahren. Ob es Spaß macht, weiß erst ein Mensch.

## Wo das Spiel stand (gerechnet)
| | ruhig | normal | geübt |
|---|---|---|---|
| Alle fünf Standorte gesehen | 3,7 h | 2,4 h | 1,5 h |
| Längste Strecke ohne Neues bis Stunde 15 | 333 min | 543 min | 676 min |
| Verdienst je Minute bei Stunde 15 | 1,7 Mio € | 36 Mio € | 132 Mio € |

Danach wuchsen nur Zahlen. Die Arbeit an der Ameise war in Stunde 100 dieselbe wie in Stunde 1.

Jetzt sind es höchstens rund 55, 51 und 44 Minuten (ruhig, normal, geübt; gerechnet mit ganzen Arbeitstagen samt Umziehen, Ansage und Heimfahrt); der fünfte Standort kommt nach rund 15, 11 und 7 Stunden.

## Was der lange Lauf gezeigt hat (Bot)
Der Bot spielt mit `tools/play_long.gd` Stunden am Stück: bestellt, lagert ein, baut aus, stellt ein, zieht um. Dabei fielen Dinge auf, die keine Rechnung zeigt:
- Ab etwa einer Stunde stand das Personal zur Hälfte still: Eine Sorte fehlte, die anderen belegten alle zwölf Plätze im Wareneingang. Behoben.
- Der Lkw im Wareneingang brachte nur sechs Paletten, jetzt achtzehn, und beide fuhren zugleich weg. Jetzt wird erst einer ganz leer.
- Personal übernahm den Auftrag, dessen Palette man selbst schon halb voll hatte. Behoben.
- Vier letzte Äpfel im Wareneingang galten als Lieferung, und der Auftrag über acht wartete ewig. Behoben, danach schaffte das Personal in der zweiten Stunde deutlich mehr.
- Vier Läufe über fünf Stunden (Halle, Leute, Lkw und Tage echt, Packen und Einlagern nach Zeitplan): kein Hänger, längste Zeit ohne Neues 39 bis 49 Minuten, zweiter Standort nach 2,7 bis 3,1 Stunden. Der Sternpreis ist seitdem von 1,5 auf 1,2 Mio. € gesenkt, also kommt er etwas früher.
- **Ab etwa Stunde 1,2 hängt alles am Einlagern.** Der Wareneingang steht voll, fünf bis sieben Leute sind nur zu 5 bis 40 % beschäftigt und schaffen im Schnitt 24 Aufträge je Schicht. Weitere Kommissionierer bringen dann fast nichts. Die Rechnung nahm vorher 56 an und war damit in den ersten Stunden etwa doppelt so schnell wie das Spiel; jetzt ist sie daran geeicht.
- Freie Plätze im Wareneingang (`INBOUND_SPARE`): 2 und 4 im Vergleich, je zwei Läufe. Verdienst bis Stunde 4,5 zusammen 7,4 und 7,9 Mio. €, Personal 837 und 864 Aufträge; zwischen zwei Startwerten schwankt es viel stärker. Kein messbarer Unterschied, es bleibt bei 2.

## Nach Stunde 15: kleine Bausteine
Alle spielen mit dem, was es schon gibt. Kein Baustein bestraft, keiner läuft ab.

| Baustein | Was man tut | Aufwand | Stand |
|---|---|---|---|
| **Seltene Kunden** | Alle acht eigenen Aufträge kommt einer mit Namen (Zoo, Zirkus, Museum …) und verlangt mehreres zugleich. 18 Kunden, je Stempel in Bronze, Silber, Gold | klein | gebaut |
| **Tagesrekorde** | Jeder der 27 besonderen Tage hat einen eigenen Rekord mit drei Marken. Die Ansage am Morgen wird zur Wahl: Welcher Rekord heute? | klein | gebaut |
| Warenkunde zum Anfassen | Ab Stufe 5 einer Ware ein Kniff dazu, etwa „Gurken dürfen als Unterlage“ | mittel | Vorschlag |
| Tagesregeln gemischt | Ab Tag 90 zwei besondere Tage auf einmal, beide zählen für ihren Rekord | klein | Vorschlag, als Nächstes |
| Pinnwand-Wette | Freiwillig am Morgen: „heute ohne Anstoßen“, zahlt am Abend doppelt oder nichts extra | klein | Vorschlag |
| Fotowand im Flur | Jeder Goldstempel hängt ein Bild an die Pinnwand | klein, braucht Bilder | Vorschlag |

Gerechnet, längste Strecke ohne etwas Neues, ohne und mit Stempeln und Marken:

| | ruhig | normal | geübt |
|---|---|---|---|
| Stunde 15 bis 25 | 191 → 147 min | 236 → 135 min | 338 → 96 min |
| Stunde 25 bis 50 | 478 → 258 min | 758 → 237 min | 1125 → 413 min |

Wer geübt ist, hat nach etwa 40 Stunden fast alles. Für die Zeit danach fehlt weiterhin ein größerer Baustein; dafür ist der Vorschlag unten.

## Wareneingang als Ausbau (nur gerechnet)
Beides steht als Probe in `tools/curve_model.gd` (`TRIALS`), nicht im Spiel. Der Einlagerer lief zusätzlich einmal in der echten Halle: 39 statt 28 Aufträge des Personals je Schicht (nur zwei Schichten, also grob). Für das Tor gilt die Obergrenze bei immer leerem Wareneingang (+38 %); solange er voll steht, bringt es weniger.

| Wirkung bis Stunde 15 (ruhig, normal, geübt) | Einlagerer (Stufe 12, 45.000 €) | Drittes Tor (Stufe 16, 250.000 €) |
|---|---|---|
| Eigene Aufträge | +26, +31, +39 % | unverändert |
| Aufträge des Personals | +23, +35, +34 % | höchstens +19, +30, +37 % |
| Fünfter Standort | 1,9 / 1,4 / 1,0 h früher | 0,8 / 0,4 / 0,3 h früher |
| Längste Pause ohne Neues | gleich | gleich |

Empfehlung: der Einlagerer. Er löst den Engpass, den die Läufe zeigen; das Tor bringt mehr Ware an eine Stelle, die schon voll ist.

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

## Nächste Schritte
1. Eine Sonderschicht zum Ausprobieren: eine Run-Art, acht Gegenstände, fünf Runden. Erst wenn die Spaß macht, die übrigen.
2. Standorte mit Eigenheiten: erste Fassung ist da (`Variety.PLACES`); nach dem fünften Standort zwei Eigenheiten zugleich.
3. Zwei besondere Tage auf einmal ab Tag 90, siehe „Nach Stunde 15“.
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
