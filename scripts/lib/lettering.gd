class_name Lettering
extends Object
## Schrifthöhen in der Halle an einer Stelle. Regel: Höhe = Leseabstand : 50, Schilder in Großbuchstaben.
## Neue Schilder nehmen eine dieser Stufen, keine eigene Zahl. tests/lettering_test.gd passt darauf auf.
## Ausgenommen sind Bildschirme an Fahrzeugen und schwebende Hinweise, die mit dem Abstand mitwachsen.

## Bildschirm im Büro, Etikett: gelesen aus 1,5 m.
const SCREEN := 0.03
## Aushang, Typenschild, Kennzeichen: 3 m.
const NOTICE := 0.06
## Regalplatz, Hinweis an der Wand: 7,5 m.
const RACK := 0.15
## Tor, Zeile auf einer Anzeigetafel: 15 m.
const GATE := 0.3
## Hallenschild, Stützen, Leuchttafeln: 27 m.
const HALL := 0.55
## Boden, Lkw, größte Zahl einer Leuchttafel: 50 m.
const GROUND := 1.0
const STEPS: Array[float] = [SCREEN, NOTICE, RACK, GATE, HALL, GROUND]

## Außen am Gebäude und auf dem Dach gilt die Regel nicht.
const FACADE := 1.5
const ROOF := 7.5

