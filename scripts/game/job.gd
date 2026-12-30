class_name Job
extends RefCounted
## Ein Kundenauftrag über mehrere Paletten. Jede Palette ist ein eigener Order mit eigener Liste; bezahlt wird
## alles auf einmal, wenn die letzte in der Bahn steht. Ein Order ohne Job ist ein Auftrag über eine Palette.

var number := 0
var size := 1
var lane := 0
## So viele Paletten sind schon ausgedacht: ausgegeben oder in ahead.
var drawn := 0
## Was nach der jetzigen Palette noch kommt, schon mit Liste, damit man rechtzeitig nachbestellen kann.
var ahead: Array[Order] = []
## Fertige Paletten in der Reihenfolge, in der sie dazukamen.
var staged: Array[Order] = []
## Steht schon eine eigene Palette da? Dann lässt das Personal den Auftrag in Ruhe.
var own := false
## Die nächste Palette soll ausliegen, ihre Mischung war aber noch nicht ausgedacht.
var due := false
## Alle da, aber nicht alle einwandfrei: So viele Sekunden kann man noch nachbessern. 0 = läuft nicht.
var closing := 0.0
## Goldener Auftrag, siehe Golden: gute Zeit in Sekunden, was davon noch bleibt, und ob die Uhr schon läuft.
var golden := false
var goal := 0.0
var left := 0.0
var begun := false


## Was bisher zusammengekommen ist.
func amount() -> int:
	return staged.reduce(func(sum: int, order: Order) -> int: return sum + order.earned, 0)


func is_whole() -> bool:
	return staged.size() >= size


## Keine Palette mit Mängeln?
func is_clean() -> bool:
	return staged.all(func(order: Order) -> bool: return order.flaws.is_empty())


## Die wievielte Palette das ist, ab 1.
func place_of(order: Order) -> int:
	return staged.find(order) + 1 if order in staged else mini(staged.size() + 1, size)
