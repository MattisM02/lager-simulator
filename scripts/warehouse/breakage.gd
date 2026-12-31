class_name Breakage
## Was beim Sturz zerbricht, läuft aus: Glas mit Scherben, Kartons und Kunststoff ohne. Welche Ware, wie viel und
## womit, steht in „spill“ in Packs.

## Zuletzt Ausgelaufenes: [Ort, Art, Liter, Richtung], für Tests.
static var last := []


static func can_break(good: StringName) -> bool:
	return Goods.is_pack(good) and Packs.CATALOG[good].has("spill")


static func is_glass(good: StringName) -> bool:
	return can_break(good) and Packs.CATALOG[good].spill[2]


## Die eine Bruchregel: Wie wahrscheinlich geht diese Packung bei diesem Aufprall (m/s) kaputt?
## Wie eine Packung nach so einem Aufprall aussieht, auch wenn nichts ausläuft.
static func damage(speed: float) -> PackModels.Damage:
	if speed < Balance.PACK_DENT.x:
		return PackModels.Damage.WHOLE
	return PackModels.Damage.DENTED if speed < Balance.PACK_DENT.y else PackModels.Damage.TORN


static func chance(good: StringName, speed: float) -> float:
	if not can_break(good):
		return 0.0
	var limits := Balance.BREAK_GLASS if is_glass(good) else Balance.BREAK_SOFT
	return clampf(inverse_lerp(limits.x, limits.y, speed), 0.0, 1.0)


## Tempo nach freiem Fall aus dieser Höhe (m).
static func fall_speed(height: float) -> float:
	return sqrt(2.0 * 9.8 * maxf(height, 0.0))


## Gibt zurück, wie viele Liter es waren, höchstens most. shards false: nur Flüssigkeit. Bei einem Sturz genügt ein Haufen Scherben.
static func pour(at: Vector3, good: StringName, packs: int, way: Vector3, shards := true, most := INF) -> float:
	var inside: Array = Packs.CATALOG[good].spill
	# Nie ist gleich alles kaputt, was in einer Packung steckt.
	var liters: float = minf(inside[1] * packs * Balance.SPILL_SHARE, minf(Balance.SPILL_MOST, most))
	last = [at, inside[0], liters, way]
	if inside[2] and shards:
		Spills.smash(at, inside[0], liters, way)
	elif liters > 0.0:
		Spills.pour(at, inside[0], liters, way)
	return liters
