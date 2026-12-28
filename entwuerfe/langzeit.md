# Langzeit: warum man nach 15 und nach 150 Stunden noch spielt

Stand Runde 1. **Gerechnet** heißt: `tools/curve.gd` mit den echten Preisen und Löhnen und angenommenen Spielertypen. **Bot** heißt: im echten Spiel gefahren. Ob es Spaß macht, weiß erst ein Mensch.

## Wo das Spiel stand (gerechnet)
| | ruhig | normal | geübt |
|---|---|---|---|
| Alle fünf Standorte gesehen | 3,7 h | 2,4 h | 1,5 h |
| Längste Strecke ohne Neues bis Stunde 15 | 333 min | 543 min | 676 min |
| Verdienst je Minute bei Stunde 15 | 1,7 Mio € | 36 Mio € | 132 Mio € |

Danach wuchsen nur Zahlen. Die Arbeit am BT war in Stunde 100 dieselbe wie in Stunde 1.

Mit Runde 1 sind es noch 68, 64 und 63 Minuten; die fünf Standorte reichen bis Stunde 8, 6 und 4. Nach etwa Stunde 15 bis 20 kommt aber auch jetzt kaum noch Neues: Dafür ist der Vorschlag unten.

## Was andere Spiele lehren
- Zuwachsspiele halten, solange sie nach und nach neue *Möglichkeiten* zeigen. Ein Neuanfang muss sich sofort schneller anfühlen ([Tutsplus](https://code.tutsplus.com/numbers-getting-bigger-what-are-incremental-games-and-why-are-they-fun--cms-23925a), [Wikipedia](https://en.wikipedia.org/wiki/Incremental_game)).
- Arbeitssimulatoren: Kritisiert werden riesige Stückzahlziele („fake longevity“, [Mech Mechanic Simulator](https://www.trueachievements.com/game/Mech-Mechanic-Simulator/reviews)) und immer gleiche Handgriffe in langen Sitzungen ([Ship Graveyard Simulator](https://gamegrin.com/reviews/ship-graveyard-simulator-review)).
- Roguelikes: Slay the Spire schaltet Vielfalt frei, keine Stärke, und stapelt freiwillige Erschwernisse, eine je Stufe ([Analyse](https://saschb2b.github.io/game-mechanics/games/slay-the-spire/ascension)). Dauerhafte Verstärkung wird zur Pflicht und verdeckt das eigene Können ([Game Developer](https://www.gamedeveloper.com/design/the-pitfalls-of-meta-game-design)).

Gelesen wurden Suchauszüge, nicht die ganzen Texte. Belastbare Zahlen zur Spieldauer fanden sich nicht.

## Vier Schichten
| Stunden | Was zieht | Womit |
|---|---|---|
| 0–2 | Entdecken | Fahrzeuge, Ausbauten, zweiter Standort, erste Besonderheiten *(da)* |
| 2–15 | Dazulernen | Besonderheiten in Stufen, 16 besondere Tage, fünf Standorte *(da)* |
| 15–50 | Beherrschen | **Sonderschichten**: Läufe mit Zufall und Gegenständen *(Vorschlag)* |
| 50+ | Sich messen | Erschwernisse je Lauf, Wochenschicht mit festem Startwert, Meisterbrief je Run-Art *(Vorschlag)* |

## Vier Ansätze im Vergleich
| Ansatz | Dafür | Dagegen | Urteil |
|---|---|---|---|
| Endlosmodus mit schweren Zielen | billig, klar | dieselbe Arbeit mit größeren Zahlen | nur als Schluss eines Laufs |
| **Sonderschichten** (Runs) | jede anders, Können entscheidet, Ende absehbar | neue Regeln, neue Anzeige | **Kern ab Stunde 15** |
| Neuanfang am neuen Standort | gibt es schon | Abwechslung nur, wenn der Ort andere Regeln hat | bleibt; Orte bekommen Eigenheiten |
| Variabilität im Alltag | wirkt ab Minute 15, nützt allen anderen | trägt allein nicht hundert Stunden | **zuerst gebaut** |

## Der Kern: Sonderschicht
Man fährt freiwillig in ein fremdes Lager und hilft dort aus. Das eigene Lager steht so lange still, nichts verfällt.

- **Ablauf:** fünf Runden zu etwa vier Minuten. Je Runde ein Ziel (so viele Paletten, so viel Lohn). Zwischen den Runden wählt man einen von drei Gegenständen und einen von zwei Wegen: leichter mit wenig Lohn oder schwerer mit einem besseren Gegenstand.
- **Können:** Alle beginnen gleich. Eigene Ausbauten und Sterne zählen nicht, eigenes Fahren, Packen und Planen schon.
- **Gegenstände** ändern, *wie* man arbeitet: „Lange Gabel“ (zwei Paletten, breite Kurven), „Glatte Reifen“ (schneller, rutscht), „Fester Stapel“ (ein Einsturz frei), „Zweiter Zettel“ (zwei Aufträge auf einer Palette), „Pfeife“ (die Ameise kommt sofort).
- **Run-Arten:** Nachtschicht (nur Scheinwerfer), Kühlhaus (glatter Boden), Glashütte (alles bricht), Umzug (die Halle wird jede Runde anders), Inventur (Mengen nur einmal sehen).
- **Bleibt danach:** neue Gegenstände, Run-Arten, Lackierungen und Schilder fürs eigene Lager. Nie mehr Stärke.
- **Ab 50 Stunden:** zehn Erschwernisse, die man einzeln zuschaltet; danach „weiter, solange es geht“. Eine Wochenschicht mit gleichem Startwert für alle; wer sie auslässt, verliert nichts und kann sie nachholen.

Das nutzt, was schon da ist: Besonderheiten und Tage sind bereits Tabellen mit gespeichertem Startwert, ein Lauf ist eine Folge davon. Beschlossene Neuerungen passen hinein: Stapeln mit Einsturz und Bruch (Glashütte, „bruchfrei“ als Besonderheit), Aufwischen mit der Scheuersaugmaschine (Runde „Scherbenhaufen“), die Ameise auf Tastendruck (Gegenstand).

## Regeln für alles Weitere
Kein Warten als Inhalt. Keine Käufe mit echtem Geld. Keine Strafe fürs Aufhören, keine täglichen Pflichten, keine ablaufenden Belohnungen. Misslingt etwas Besonderes, gibt es den normalen Lohn.

## Nächste Schritte
1. Eine Sonderschicht zum Ausprobieren: eine Run-Art, acht Gegenstände, fünf Runden. Erst wenn die Spaß macht, die übrigen.
2. Standorte mit Eigenheiten (Hafen: große Lieferungen in Wellen, Flughafen: enge Abholfenster).
3. Mehr Besonderheiten: kurze Wege, punktgenau absetzen, bruchfrei.
