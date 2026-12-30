class_name Repack
## Bringt Spielstände aus der Zeit vor den Bodenreihen auf den heutigen Stand: Damals passten 20 Kisten auf eine
## Palette, Obst lag in Regalen, und eine Kiste war mehr wert. Es geht nichts verloren: Paletten werden
## aufgefüllt, den Wertunterschied der Ware gibt es als Geld.

## Diese Fassung schreibt das Spiel in den Spielstand.
const NOW := 2
const OLD_CRATES := 20
## Einkaufspreise von damals.
const OLD_BUY := {&"aepfel": 6, &"gurken": 5, &"nektarinen": 8, &"zitronen": 7}
## So viele Kisten von heute sind so viel Arbeit wie eine von damals: für Zähler, Warenkunde und Bestzeit.
const MORE := 4


static func is_old(data: Dictionary) -> bool:
	return data.get("pack", 1) < NOW


## Der Spielstand mit heutigen Paletten, Aufträgen und Zählern. data bleibt, wie es ist.
static func renew(data: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var result := data.duplicate(true)
	result.pack = NOW
	var gain := 0.0
	for entry: Array in result.racks:
		for i in entry[1].size():
			if entry[1][i] != null:
				gain += _grow(entry[1][i])
	for entry: Array in result.pallets:
		gain += _grow(entry[1])
	for entry: Array in result.vehicles:
		if entry[2] != null:
			gain += _grow(entry[2])
		for load: Array in entry[4] if entry.size() > 4 else []:
			gain += _grow(load[0])
	result.money += ceili(gain)
	for entry: Array in result.orders:
		# Dieselben Kunden, aber ganze Paletten. Weniger als versprochen zahlt keiner. Damals gab es nur Obst.
		var order := Order.random(entry[0], rng, entry[3].keys()[0] if entry[3] else &"aepfel")
		entry[2] = maxi(order.reward, entry[2])
		entry[3] = order.lines
	return result


## Füllt eine sortenreine Palette im selben Verhältnis auf und nennt, was die Ware dabei an Wert verliert.
static func _grow(crates: Array) -> float:
	var before := 0.0
	for good: StringName in crates:
		before += OLD_BUY.get(good, 0)
	if not crates.is_empty() and crates.all(func(good: StringName) -> bool: return good == crates[0]):
		for i in mini(ceili(crates.size() * float(Pallet.MAX_CRATES) / OLD_CRATES), Pallet.MAX_CRATES) - crates.size():
			crates.append(crates[0])
	var after := 0.0
	for good: StringName in crates:
		after += Goods.buy(good)
	return maxf(before - after, 0.0)


## Gestapelte Paletten aus der Zeit vor den Umkartons: Wo der Umkarton heute längs liegt, dreht sich der Block mit. Was
## dadurch oder wegen angebrochener Blöcke nicht mehr aufliegt, rückt Stack.mend() beim Laden zurecht. Die Packungen
## bleiben dieselben.
static func box_up(data: Dictionary) -> Dictionary:
	if data.has("cases"):
		return data
	var result := data.duplicate(true)
	for entry: Array in result.pallets:
		_turn(entry[1])
	for entry: Array in result.vehicles:
		if entry[2] != null:
			_turn(entry[2])
		for load: Array in entry[4] if entry.size() > 4 else []:
			_turn(load[0])
	return result


static func _turn(load: Array) -> void:
	for piece: Variant in load:
		if piece is Array and Packs.CATALOG.has(piece[0]) and Packs.case_of(piece[0]).turned != null:
			piece[3] = not piece[3]


## Wo in dieser Halle Platz für Bodenreihen ist: in Reihen mit Gängen dazwischen, höchstens most Stück.
static func free_spots(game: Game, planner: Planner, most: int, kind := &"boden") -> Array[Vector3]:
	var result: Array[Vector3] = []
	var pitch := FloorBlock.DEPTH + Balance.FLOOR_AISLE
	var z := Game.FIRST_FLOOR.z + pitch * floorf((Hall.MAX_SOUTH - Game.FIRST_FLOOR.z - 2.0) / pitch)
	while z > Hall.NORTH + 8.0:
		var x := Game.FIRST_FLOOR.x
		while x < Hall.EAST - 5.0 and result.size() < most:
			var at := Vector3(x, 0, z)
			if Areas.zone_at(Vector2(x, z)) != &"" and planner.can_place(kind, at, 0.0) and planner.has_aisle(at):
				result.append(at)
			x += Planner.ROW_STEP
		z -= pitch
	return result
