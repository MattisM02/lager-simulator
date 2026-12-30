class_name Route
## Der Weg durch die Reihen: in Schlangenlinie, Gang für Gang, ohne hin und her zu fahren.
## Pickzettel, Wegweiser und Personal ordnen die Ware danach.

## Lagerplätze, deren Reihen höchstens so weit auseinander liegen, zählen als eine Reihe.
const SAME_ROW := 1.0
const LOOSE := 1000000.0

static var _frame := -1
## Wo die Lagerplätze stehen, für die _starts gilt.
static var _places := []
static var _starts := {}


## Wie weit hinten auf dem Weg die Palette steht: je kleiner, desto früher kommt man vorbei.
## Was nicht in einer Reihe steht, kommt zuletzt.
static func way(pallet: Pallet) -> float:
	if pallet.rack == null:
		return LOOSE
	var start: Dictionary = _all(pallet.get_tree()).get(pallet.rack, {})
	if start.is_empty():
		return LOOSE
	var at := pallet.rack.slot_spot(pallet.rack_slot)
	return start.pass * 1000.0 + 500.0 + (at.x if start.lies else at.z) * start.towards


## Früheste Stelle auf dem Weg, an der es diese Ware gibt.
static func first(good: StringName, sources: Array) -> float:
	var result := LOOSE * 2.0
	for pallet: Pallet in sources:
		if pallet.crates.has(good):
			result = minf(result, way(pallet))
	return result


## Je Lagerplatz: in welchem Durchgang man an ihm vorbeikommt und in welche Richtung.
static func _all(tree: SceneTree) -> Dictionary:
	if _frame == Engine.get_process_frames():
		return _starts
	_frame = Engine.get_process_frames()
	var stores := tree.get_nodes_in_group("stores")
	var places := stores.map(func(store: Store) -> Array: return [store, store.global_transform])
	if places != _places:
		_places = places
		_starts = plan(stores)
	return _starts


## Je Gang zwei Reihen, eine links und eine rechts. Der letzte Gang führt zu den Toren hin, die davor
## abwechselnd hin und zurück. Obst und Regalware haben je einen eigenen Weg.
static func plan(stores: Array) -> Dictionary:
	var result := {}
	for kind: StringName in Planner.STORES:
		for lies: bool in [true, false]:
			var part := stores.filter(func(store: Store) -> bool:
				return store.kind() == kind and (absf(cos(store.global_rotation.y)) > 0.7) == lies)
			var side := func(store: Store) -> float: return -store.global_position.z if lies else store.global_position.x
			part.sort_custom(func(a: Store, b: Store) -> bool: return side.call(a) < side.call(b))
			var rows: Array[Array] = []
			for store: Store in part:
				if rows.is_empty() or side.call(store) - side.call(rows[-1][0]) > SAME_ROW:
					rows.append([])
				rows[-1].append(store)
			var last := (rows.size() - 1) / 2
			for i in rows.size():
				var towards := 1.0 if (last - i / 2) % 2 == 0 else -1.0
				for store: Store in rows[i]:
					# Liegende Reihen enden im Osten, stehende im Norden bei den Toren.
					result[store] = {"pass": i / 2 + (0 if lies else 100), "lies": lies, "towards": towards if lies else -towards}
	return result
