# Charakter: Plan

Auftrag von Mattis, 30.12.2026: aufwendige Figur mit Gesicht und Körper, dazu Teile mit Rarität. Goldener Auftrag → Münze →
Automat in der Kantine → Teil → Anziehen am Spind.

## Was schon da ist

- `Avatar` baut jede Person aus Körper, Kopf und Kopfbedeckung (Rocketbox, MIT) und färbt sie im Shader `worker.gdshader`.
  Jeder Punkt kennt dort seine Lage in der Ruhepose: So lassen sich Gesicht und Körper später stufenlos formen, ohne neue Netze.
- Ausrüstung (Brille, Mütze, Ausweis …) hängt an Knochen und geht mit jeder Bewegung mit.
- Die Spielfigur ist als einzige noch ein festes Netz. Für den Editor wechselt sie auf denselben Baukasten wie das Personal.

## Kreislauf (Runde 1)

| Schritt | Wo | Regel |
|---|---|---|
| Goldener Auftrag | `Golden`, `Job.golden` | zwei Paletten mehr als sonst auf dieser Stufe, höchstens einer zugleich, das Personal lässt ihn liegen |
| Gute Zeit | `Job.left` | Ziel aus dem eigenen Tempo; die Uhr beginnt mit der ersten Kiste und steht nach Feierabend |
| Münze | `Wardrobe.coins` | nur dafür, nie käuflich |
| Automat | `LuckyMachine` | Hebel, drei Walzen, danach das Band mit den Paketen; überspringbar |
| Teil | `Wearables.LIST` | nur Aussehen, fünf Stufen, Chancen stehen am Automaten |
| Spind | `WardrobeView` | anziehen und ausziehen |

Verpasst man die Zeit, bleibt es ein gewöhnlicher großer Auftrag mit vollem Lohn.

**Kein Doppeltes:** Gezogen wird nur, was noch fehlt. Ist eine Stufe voll, verteilt sich ihre Chance auf die übrigen, und genau so
steht es auch da. Ist alles gezogen, nimmt der Automat keine Münze mehr an.

## Eigene Handschrift

Die Stufen heißen nach dem, woraus man im Lager packt: Karton, Holz, Kupfer, Silber, Gold, dazu ein bis fünf Striche für alle,
die Farben schlecht unterscheiden. Statt eines Glücksrads läuft ein Förderband mit Paketen unter einem Scanner durch.

## Danach

1. Editor: Kopf, Haut, Haare, Bart, Alter, Nase, Kiefer, Augen, Statur.
2. Mehr Teile, zuerst die Plätze, an denen es wenig gibt.
3. Aussehen für Mitspieler: `Wardrobe.shown()` ist schon ein kleines Wörterbuch zum Verschicken.

Matze, Keni und das Personal behalten ihr Aussehen.
