class_name Homes
extends Node
## Jede Regalware hat ihr eigenes Abteil: unten greift man sie, darüber steht ihre Reserve. Neue Ware bekommt von selbst das
## nächste freie Abteil am Versand. Kunden bestellen nur, was eines hat; der Rest wartet im Katalog.

const PAUSE := 0.5

var _game: Game
var _wait := 0.0


func _init(game: Game) -> void:
	name = "Homes"
	_game = game


func _ready() -> void:
	Goods.homes = {}
	Goods.homed = true


func _exit_tree() -> void:
	# Das nächste Spiel hat sein eigenes Verzeichnis, vielleicht schon.
	if get_tree().get_nodes_in_group("game").all(func(game: Node) -> bool: return game == _game):
		Goods.homes = {}
		Goods.homed = false


func _process(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0:
		_wait = PAUSE
		settle()


## Gibt jeder Ware ohne Abteil ein freies. Zuerst kommt, was schon in Regalen steht, dann das Sortiment der Reihe nach.
func settle() -> void:
	var free: Array[Rack] = []
	var homes := {}
	for rack in _racks():
		if rack.is_mixed():
			continue
		var good := rack.ware()
		rack.show_name()
		if good != &"" and (not Goods.all().has(good) or homes.has(good)):
			rack.claim(&"")
			good = &""
		if good == &"":
			free.append(rack)
		else:
			homes[good] = rack
	Goods.homes = homes
	if free.is_empty():
		return
	var there := {}
	for rack in _racks():
		for pallet in rack.slots:
			if pallet and pallet.crates and not homes.has(pallet.crates[0]) and Goods.store(pallet.crates[0]) == &"regal":
				there[pallet.crates[0]] = there.get(pallet.crates[0], 0) + pallet.crates.size()
	var waiting := there.keys()
	waiting.sort_custom(func(one: StringName, other: StringName) -> bool: return there[one] > there[other])
	for good in Goods.of(&"regal"):
		if not homes.has(good) and good not in waiting:
			waiting.append(good)
	for good: StringName in waiting:
		var rack := _best(free, good)
		if rack:
			free.erase(rack)
			rack.claim(good)
			homes[good] = rack


## Diese Ware zieht in dieses Abteil. Was dort wohnte, bekommt ihr altes. Die Paletten räumt der Stapler nach und nach um.
func give(rack: Rack, good: StringName) -> void:
	var before := rack.ware()
	if rack.is_mixed() or before == good:
		return
	var old: Variant = Goods.homes.get(good)
	if is_instance_valid(old) and old != rack:
		(old as Rack).claim(before)
	rack.claim(good)
	settle()


## Listenware, für die noch kein Abteil frei ist.
static func waiting() -> Array[StringName]:
	var result: Array[StringName] = []
	if Goods.homed:
		result.assign(Goods.of(&"regal").filter(func(good: StringName) -> bool: return not Goods.homes.has(good)))
	return result


## Wie gut dieses Fach zu dieser Ware passt, 0 am besten, −1 gar nicht. picked: Sie hat schon irgendwo einen Greifplatz.
static func rank(store: Store, index: int, good: StringName, picked: bool) -> int:
	var ware := store.wares[index % Store.PER_LEVEL]
	if store is Rack:
		var rack := store as Rack
		if rack.is_mixed():
			return -1 if store.is_pick(index) else 3
		if store.is_pick(index):
			return 0 if ware == good else 1 if ware == &"" and not picked else -1
		return 2 if ware == good else 4 if ware == &"" else 5
	if store.is_pick(index):
		return 0 if ware == good else (1 if not picked else 5) if ware == &"" else 6
	return 2 if ware == good else 3 if ware == &"" else 4


func _racks() -> Array[Rack]:
	var result: Array[Rack] = []
	for rack: Rack in get_tree().get_nodes_in_group("racks"):
		if not rack.is_queued_for_deletion() and _game.is_ancestor_of(rack):
			result.append(rack)
	return result


## Wo schon etwas davon steht, sonst nah am Versand. Kühlware wohnt in der Kühle, sobald dort ein Regal steht.
func _best(free: Array[Rack], good: StringName) -> Rack:
	var cool := Goods.is_cool(good)
	var chilled := cool and _racks().any(_is_chilled)
	var best: Rack = null
	var least := INF
	for rack in free:
		if _is_chilled(rack) != chilled:
			continue
		var far := rack.position.distance_to(Vector3(Areas.SHIPPING.get_center().x, 0, Areas.SHIPPING.get_center().y)) - 1000.0 * minf(rack.amount_of(good), 1.0)
		if far < least:
			least = far
			best = rack
	return best


func _is_chilled(rack: Rack) -> bool:
	return _game.hall.cool_room != null and Areas.COOL.has_point(Vector2(rack.position.x, rack.position.z))
