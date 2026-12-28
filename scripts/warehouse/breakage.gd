class_name Breakage
## Was beim Sturz zerbricht, läuft aus: Glas mit Scherben, Kartons und Kunststoff ohne. Welche Ware, wie viel und
## womit, steht in Packs.BREAKS.

## Zuletzt Ausgelaufenes: [Ort, Art, Liter, Richtung], für Tests.
static var last := []


static func can_break(good: StringName) -> bool:
	return Packs.BREAKS.has(good)


static func is_glass(good: StringName) -> bool:
	return can_break(good) and Packs.BREAKS[good][2]


static func pour(at: Vector3, good: StringName, packs: int, way: Vector3) -> void:
	var inside: Array = Packs.BREAKS[good]
	# Nie ist gleich alles kaputt, was in einer Packung steckt.
	var liters: float = minf(inside[1] * packs * Balance.SPILL_SHARE, Balance.SPILL_MOST)
	last = [at, inside[0], liters, way]
	if inside[2]:
		Spills.smash(at, inside[0], liters, way)
	else:
		Spills.pour(at, inside[0], liters, way)
