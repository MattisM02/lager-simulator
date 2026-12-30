extends TestCase
## Regal: unten der Greifplatz, oben nur Reserve. Leere Greifplätze zeigen sich am Regal, der Einlagerer stellt nach.

const MINUTE := 60 * 60

var _game: Game
var _rack: Rack
var _good: StringName


func _start(hired := false) -> void:
	_game = add_scene("res://scenes/main.tscn")
	_game.weather._left = INF
	_game.orders.clear()
	_game._order_timer = INF
	_game._rush_timer = INF
	_game._demand_timer = INF
	for pallet: Pallet in get_tree().get_nodes_in_group("pallets"):
		pallet.set_carried(true)
		pallet.free()
	if hired:
		_game.progress.owned[&"fahrer_stapler"] = 1
	_game.player.global_position = Vector3(0, 0, 9)
	for store: Store in get_tree().get_nodes_in_group("stores"):
		store.wares.fill(&"")
	if get_tree().get_nodes_in_group("racks").is_empty():
		_game.add_rack(Vector3(15, 0, 1), 0.0)
	_rack = get_tree().get_nodes_in_group("racks")[0]
	_good = Goods.all().keys().filter(func(good: StringName) -> bool: return Goods.store(good) == &"regal")[0]
	await physics_frames(3)


func _until(done: Callable, frames := MINUTE * 2) -> bool:
	for i in frames / 10:
		if done.call():
			return true
		await physics_frames(10)
	return done.call()


func _needs() -> Array[Dictionary]:
	_game._needs_at = -1
	return _game.refill_needs()


func test_only_the_bottom_is_picked() -> void:
	await _start()
	_game._store(_rack, 0, _good, 6)
	_game._store(_rack, Store.PER_LEVEL, _good, Goods.per_pallet(_good))
	var below := _rack.slots[0]
	var above := _rack.slots[Store.PER_LEVEL]
	check(_rack.is_pick(0) and _rack.is_pick(2) and _rack.is_reserve(3) and _rack.is_reserve(_rack.slots.size() - 1), "Nur die unterste Ebene ist Greifplatz")
	check(not below.is_reserve() and above.is_reserve(), "Reserve steht oben")
	check(_game.pick_sources(_good) == [below], "Gegriffen wird nur unten: %s" % [_game.pick_sources(_good)])
	check(_game.reserve_of(_good) == [above], "Reserve wird nicht gefunden")
	check(_game.player._usable(below) and not _game.player._usable(above), "Von der Reserve nimmt man einzelne Packungen")
	check(_rack.wares[0] == _good and _rack.wares[1] == &"", "Die Spalte kennt ihre Ware nicht: %s" % [_rack.wares])
	for block: FloorBlock in get_tree().get_nodes_in_group("floors"):
		check(block.is_pick(0) and block.is_pick(2), "Bodenreihen sind Greifplätze")


func test_an_empty_place_shows_what_is_missing() -> void:
	await _start()
	_game._store(_rack, 1, _good, 2)
	_game._store(_rack, Store.PER_LEVEL + 1, _good, Goods.per_pallet(_good))
	var needs := _needs()
	check(needs.size() == 1 and needs[0].state == &"knapp" and needs[0].column == 1, "Zwei Packungen sind knapp: %s" % [needs])
	var pallet := _rack.slots[1]
	pallet.set_carried(true)
	pallet.free()
	needs = _needs()
	check(needs.size() == 1 and needs[0].state == &"leer" and needs[0].from == _rack.slots[Store.PER_LEVEL + 1] and needs[0].store == _rack,
			"Leerer Greifplatz mit Reserve darüber: %s" % [needs])
	_game._needs_at = -1
	_game._show_needs()
	var mark := _rack.get_node_or_null("Need1") as MeshInstance3D
	check(mark != null and mark.visible, "Am Regal ist nichts zu sehen")
	check(mark != null and (mark.material_override as ShaderMaterial).get_shader_parameter("tint") == Balance.NEED_REFILL, "Falsche Farbe fürs Nachstellen")
	check(_rack.get_node_or_null("Need0") == null, "Auch der Nachbar leuchtet")
	var above := _rack.slots[Store.PER_LEVEL + 1]
	above.set_carried(true)
	above.free()
	needs = _needs()
	check(needs.size() == 1 and needs[0].state == &"fehlt" and needs[0].from == null, "Ohne Reserve fehlt die Ware: %s" % [needs])
	_game._needs_at = -1
	_game._show_needs()
	check((mark.material_override as ShaderMaterial).get_shader_parameter("tint") == Balance.NEED_MISSING, "Falsche Farbe, wenn Nachschub fehlt")
	# Steht dieselbe Ware woanders zum Greifen, gehört die leere Spalte wieder niemandem.
	_game._store(_rack, 2, _good, Goods.per_pallet(_good))
	check(_needs().is_empty() and _rack.wares[1] == &"", "Leere Spalte mahnt weiter: %s" % [_rack.wares])
	_game._needs_at = -1
	_game._show_needs()
	check(not mark.visible, "Das Zeichen bleibt stehen")


func test_staff_packs_only_from_below() -> void:
	await _start()
	_game._store(_rack, Store.PER_LEVEL, _good, Goods.per_pallet(_good))
	_game.progress.owned[&"personal"] = 1
	var order := Order.new()
	order.lines = {_good: 2}
	_game.orders.append(order)
	_game._let_staff_work(1.0)
	check(order.helper < 0, "Das Personal packt aus der Reserve")
	_game._store(_rack, 0, _good, 6)
	_game._let_staff_work(1.0)
	check(order.helper >= 0, "Vom Greifplatz packt niemand")


func test_old_saves_move_down() -> void:
	await _start()
	var full: Array[StringName] = []
	full.resize(Goods.per_pallet(_good))
	full.fill(_good)
	var slots := []
	slots.resize(_rack.slots.size())
	slots[Store.PER_LEVEL] = full.duplicate()
	slots[Store.PER_LEVEL * 2] = full.duplicate()
	slots[1] = full.slice(0, 3)
	slots[Store.PER_LEVEL + 1] = full.duplicate()
	_game._fill_store(_rack, slots)
	check(_rack.slots[0] != null and _rack.slots[Store.PER_LEVEL] == null and _rack.slots[Store.PER_LEVEL * 2] != null, "Die unterste Palette rückt nicht auf den Greifplatz")
	check(_rack.slots[0] != null and _rack.slots[0].global_position.distance_to(_rack.slot_transform(0).origin) < 0.01, "Sie steht nicht im Fach")
	check(_rack.slots[1].crates.size() == 3 and _rack.slots[Store.PER_LEVEL + 1] != null, "Was schon unten stand, bleibt nicht")
	check(_rack.amount_of(_good) == Goods.per_pallet(_good) * 3 + 3, "Ware geht verloren: %d" % _rack.amount_of(_good))
	check(_rack.wares[0] == _good and _rack.wares[1] == _good, "Spalten kennen ihre Ware nicht")
	# Neue Spielstände merken sich die Ware je Spalte, auch für leere Greifplätze.
	var saved: Array = _game.to_save().racks.filter(func(entry: Array) -> bool: return entry[0].origin.distance_to(_rack.global_position) < 0.01)[0]
	check(saved.size() > 3 and saved[3][0] == _good, "Ware der Spalte steht nicht im Spielstand")


func test_he_refills_and_clears_empties() -> void:
	await _start(true)
	_game._store(_rack, 0, _good, 1)
	_game._store(_rack, Store.PER_LEVEL, _good, Goods.per_pallet(_good))
	var empty := _rack.slots[0]
	var reserve := _rack.slots[Store.PER_LEVEL]
	empty.crates.clear()
	empty._refresh()
	var id := empty.get_instance_id()
	check(await _until(func() -> bool: return not is_instance_id_valid(id)), "Die leere Palette bleibt stehen")
	check(await _until(func() -> bool: return _rack.slots[0] == reserve), "Die Reserve kommt nicht herunter")
	# Abgesetzt wird, wo die Gabel steht: Die Palette setzt sich erst.
	await physics_frames(40)
	check(reserve.global_position.distance_to(_rack.slot_transform(0).origin) < 0.08 and reserve.collision_layer != 0, "Sie steht daneben: %s statt %s, Schicht %d" % [reserve.global_position, _rack.slot_transform(0).origin, reserve.collision_layer])
	check(_rack.slots[Store.PER_LEVEL] == null and _game.progress.stat(&"refilled") == 1, "Oben steht sie noch")
	check(_needs().is_empty(), "Es fehlt noch etwas: %s" % [_needs()])


func test_he_stows_below_first_then_above() -> void:
	await _start(true)
	_rack.wares[2] = _good
	var first := _game._spawn_inbound(_good, 0)
	var second := _game._spawn_inbound(_good, 3)
	check(await _until(func() -> bool: return first.rack != null and second.rack != null), "Nicht eingelagert")
	var slots := [first.rack_slot, second.rack_slot]
	slots.sort()
	check(first.rack == _rack and second.rack == _rack and slots == [2, Store.PER_LEVEL + 2], "Erst der Greifplatz, dann die Reserve darüber: %s" % [slots])


## Der Einlagerer nutzt alle fünf Ebenen.
func test_he_reaches_the_highest_level() -> void:
	await _start(true)
	var top := (Rack.LEVELS.size() - 1) * Store.PER_LEVEL
	for rack: Rack in get_tree().get_nodes_in_group("racks"):
		if rack != _rack:
			rack.free()
	for index in _rack.slots.size():
		if index != top + 1:
			_game._store(_rack, index, _good, Goods.per_pallet(_good))
	var fresh := _game._spawn_inbound(_good, 0)
	check(await _until(func() -> bool: return fresh.rack != null), "Nicht eingelagert")
	check(fresh.rack_slot == top + 1, "Steht auf %d" % fresh.rack_slot)


## Und holt von ganz oben auch wieder herunter.
func test_he_refills_from_the_highest_level() -> void:
	await _start(true)
	var top := (Rack.LEVELS.size() - 1) * Store.PER_LEVEL
	_game._store(_rack, top + 1, _good, Goods.per_pallet(_good))
	var reserve := _rack.slots[top + 1]
	_rack.wares[1] = _good
	check(await _until(func() -> bool: return reserve.rack_slot == 1), "Holt nicht von Ebene 5: Fach %d" % reserve.rack_slot)
	check(_rack.slots[1] == reserve and _rack.slots[top + 1] == null, "Fächer stimmen nicht")
