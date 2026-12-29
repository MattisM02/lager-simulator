# Langzeit: warum man nach 15 und nach 150 Stunden noch spielt

Stand Runde 3. **Gerechnet** heißt: `tools/curve.gd` mit den echten Preisen und Löhnen und angenommenen Spielertypen. **Bot** heißt: im echten Spiel gefahren. Ob es Spaß macht, weiß erst ein Mensch.

## Wo das Spiel stand (gerechnet)
| | ruhig | normal | geübt |
|---|---|---|---|
| Alle fünf Standorte gesehen | 3,7 h | 2,4 h | 1,5 h |
| Längste Strecke ohne Neues bis Stunde 15 | 333 min | 543 min | 676 min |
| Verdienst je Minute bei Stunde 15 | 1,7 Mio € | 36 Mio € | 132 Mio € |

Danach wuchsen nur Zahlen. Die Arbeit am BT war in Stunde 100 dieselbe wie in Stunde 1.

Jetzt sind es höchstens 54, 49 und 45 Minuten (ruhig, normal, geübt; gerechnet mit ganzen Arbeitstagen samt Umziehen, Ansage und Heimfahrt); die fünf Standorte reichen bis Stunde 12, 8 und 6.

## Was der lange Lauf gezeigt hat (Bot)
Der Bot spielt mit `tools/play_long.gd` Stunden am Stück: bestellt, lagert ein, baut aus, stellt ein, zieht um. Dabei fielen Dinge auf, die keine Rechnung zeigt:
- Ab etwa einer Stunde stand das Personal zur Hälfte still: Eine Sorte fehlte, die anderen belegten alle zwölf Plätze im Wareneingang. Behoben.
- Der Lkw im Wareneingang brachte nur sechs Paletten, jetzt achtzehn, und beide fuhren zugleich weg. Jetzt wird erst einer ganz leer.
- Personal übernahm den Auftrag, dessen Palette man selbst schon halb voll hatte. Behoben.
- Mehr als 56 Aufträge in zehn Minuten schafft der Wareneingang nicht, egal wie viele Leute da sind. Das steht jetzt in der Rechnung. **Offen:** Diese Grenze als Ausbau verkaufen (drittes Eingangstor, oder jemand, der einlagert), statt sie still wirken zu lassen.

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
| Stunde 15 bis 25 | 198 → 103 min | 160 → 98 min | 270 → 97 min |
| Stunde 25 bis 50 | 508 → 236 min | 646 → 341 min | 792 → 700 min |

Wer geübt ist, hat nach etwa 30 Stunden fast alles. Für die Zeit danach fehlt weiterhin ein größerer Baustein; dafür ist der Vorschlag unten.

## Wareneingang als Ausbau (nur gerechnet)
Beides steht als Probe in `tools/curve_model.gd` (`TRIALS`), nicht im Spiel. Wie viel mehr durchkommt, ist beim Einlagerer geschätzt (+15 %), beim Tor die gemessene Obergrenze (+38 %).

| Wirkung bis Stunde 25 | Einlagerer (Stufe 12, 45.000 €) | Drittes Tor (Stufe 16, 250.000 €) |
|---|---|---|
| Gekauft nach (ruhig, normal, geübt) | 1,9 / 1,1 / 0,7 h | 2,5 / 1,9 / 1,5 h |
| Eigene Aufträge | +11 bis 15 % | unverändert |
| Aufträge des Personals | +11 bis 15 % | +23 bis 33 % |
| Fünfter Standort | 0,4 bis 0,7 h früher | 0,3 bis 0,8 h früher |
| Längste Pause bis Stunde 15 | gleich | gleich |

Beide verschieben die Kurve kaum. Der Einlagerer lässt mehr Zeit fürs Packen, nimmt aber Staplerarbeit weg; das Tor hilft nur dem Personal.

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

**Ein Lauf.** Am Schreibtisch „Sonderschicht“ wählen, das eigene Lager wird gesichert und steht still. Start im fremden Lager mit BT, Stapler und Schuhen auf Grundstufe. Runde: Tafel mit drei Aufträgen, vier Minuten Uhr, Ziel in Paletten (2, 2, 3, 3, zuletzt eine Meisterpalette mit allem zugleich). Ziel erreicht: überzählige Zeit wird zu Punkten, dann ein Gegenstand aus dreien und einer von zwei Wegen (leichter: Punkte ×1; schwerer: eine Besonderheit auf jedem Auftrag, Punkte ×1,5 und ein seltener Gegenstand). Ziel verfehlt: der Lauf endet mit den Punkten bis dahin, ohne Verlust. Nach Runde 5: Wertung oder „weiter, solange es geht“. Dauer 20 bis 25 Minuten, Abbruch jederzeit, Zwischenstand nach jeder Runde gesichert.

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
