extends TestCase
## Punktlandung im Fach: Es zählt allein, wo die Palette steht, nie Gabelspitze oder Fahrzeug.

var _game: Game
var _player: Player
var _rack: Rack


func test_hands_bullseye_counts_where_the_pallet_stands() -> void:
	await _start()
	for vehicle: Vehicle in [_vehicle("Ameise"), _vehicle("Gabelstapler"), _game.add_vehicle(LongJack.new(), Vector3(14, 0, 8), 0.0)]:
		_player.enter(vehicle)
		# Wie tief die Gabel in der Palette steckt, darf nichts ausmachen.
		for deep: float in [0.0, 0.14]:
			await _check_store(vehicle, deep, Vector3(0.03, 0, -0.04), true)
			await _check_store(vehicle, deep, Vector3(0.03, 0, 0.3), false)
		_player.leave()
		vehicle.global_position = Vector3(20 + vehicle.get_index(), 0, 30)


func test_hands_bullseye_with_two_pallets_counts_each_alone() -> void:
	await _start()
	var jack: LongJack = _game.add_vehicle(LongJack.new(), Vector3(14, 0, 8), 0.0)
	_player.enter(jack)
	jack.grab(_pallet())
	await physics_frames(2)
	jack.grab(_pallet())
	await physics_frames(2)
	var inner := jack.loads()[0]
	var outer := jack.loads()[1]
	# Die innere steht über dem Fach, die äußere weit dahinter: Nur die innere geht hinein und wird gewertet.
	_over(jack, inner, Vector3(0.02, 0, 0.02))
	await physics_frames(3)
	check(jack.slot_in_reach().get("pallet") == inner, "Gemeint ist die falsche Palette")
	await _set_down(jack)
	check(_rack.slots[0] == inner and Store.is_precise(inner.missed, inner.askew), "Innere: %.2f m" % inner.missed)
	check(jack.loads() == [outer] and outer.missed == INF and outer.fresh, "Die äußere wurde mitgewertet")
	_clear()
	_over(jack, outer, Vector3(0, 0, 0.3))
	await physics_frames(3)
	await _set_down(jack)
	check(_rack.slots[0] == outer and not Store.is_precise(outer.missed, outer.askew), "Äußere: %.2f m" % outer.missed)


func test_hands_outline_lies_under_the_pallet_that_goes_down() -> void:
	await _start()
	var outline: PalletOutline = (_game.get_node("Hud") as Hud)._outline
	for vehicle: Vehicle in [_vehicle("Ameise"), _game.add_vehicle(LongJack.new(), Vector3(14, 0, 8), 0.0)]:
		_clear()
		_player.enter(vehicle)
		vehicle.grab(_pallet())
		await physics_frames(2)
		var pallet := vehicle.load_pallet
		for off: Vector3 in [Vector3(0.02, 0, 0.02), Vector3(0, 0, 0.3)]:
			_over(vehicle, pallet, off)
			await physics_frames(3)
			await get_tree().process_frame
			await get_tree().process_frame
			check(outline.visible, "%s: kein Umriss" % vehicle.title)
			var way := outline.global_position - pallet.global_position
			check(Vector2(way.x, way.z).length() < 0.03, "%s: Umriss %.2f m neben der Palette" % [vehicle.title, Vector2(way.x, way.z).length()])
			check(outline._paint.albedo_color == (PalletOutline.FITS if off.z < 0.1 else PalletOutline.NEAR), "%s: falsche Farbe" % vehicle.title)
		_player.leave()
		await physics_frames(3)
		await get_tree().process_frame
		check(not outline.visible, "Umriss bleibt ohne Fahrzeug stehen")


func test_hands_storing_nudges_only_a_little() -> void:
	await _start()
	var jack := _vehicle("Ameise")
	_player.enter(jack)
	jack.grab(_pallet())
	await physics_frames(2)
	var pallet := jack.load_pallet
	_over(jack, pallet, Vector3(0, 0, 0.3))
	await physics_frames(3)
	await _set_down(jack)
	var left := Store.miss(_rack.slot_transform(0), pallet.global_transform).x
	check(absf(left - (0.3 - Balance.SNAP_MOST)) < 0.03, "Aus 30 cm daneben werden %.0f cm" % (left * 100.0))


func _check_store(vehicle: Vehicle, deep: float, off: Vector3, wanted: bool) -> void:
	_clear()
	vehicle.grab(_pallet())
	await physics_frames(2)
	var pallet := vehicle.load_pallet
	pallet.position.z -= deep * signf(vehicle.load_z)
	_over(vehicle, pallet, off)
	await physics_frames(3)
	var name := "%s, %.0f cm tief, %s" % [vehicle.title, deep * 100.0, off]
	var slot := vehicle.slot_in_reach()
	check(not slot.is_empty() and slot.pallet == pallet and slot.index == 0, "%s: kein Fach" % name)
	if slot.is_empty():
		return
	check(vehicle.fits_exactly(slot) == wanted, "%s: Vorschau sagt %s" % [name, not wanted])
	check(ForkAim.read(_player, vehicle.fork_task()).fits == wanted, "%s: Anzeige am Fach sagt %s" % [name, not wanted])
	var before: int = _game.progress.stats.get(&"precise", 0)
	await _set_down(vehicle)
	check(_rack.slots[0] == pallet and vehicle.loads().is_empty(), "%s: nicht eingelagert" % name)
	check(absf(pallet.missed - Vector2(off.x, off.z).length()) < 0.02, "%s: gemessen %.2f m" % [name, pallet.missed])
	check((_game.progress.stats.get(&"precise", 0) > before) == wanted, "%s: Punktlandung %s" % [name, not wanted])


## Stellt das Fahrzeug so, dass genau diese Palette um off neben der Mitte von Fach 0 steht.
func _over(vehicle: Vehicle, pallet: Pallet, off: Vector3) -> void:
	vehicle.speed = 0.0
	vehicle.velocity = Vector3.ZERO
	vehicle.global_rotation.y = _rack.global_rotation.y
	vehicle.force_update_transform()
	var goal := _rack.slot_transform(0) * off
	var way := goal - pallet.global_position
	vehicle.global_position += Vector3(way.x, 0, way.z)
	vehicle.reset_physics_interpolation()


func _set_down(vehicle: Vehicle) -> void:
	_send(KEY_F, true)
	await physics_frames(10)
	_send(KEY_F, false)
	await physics_frames(30)
	vehicle.speed = 0.0


func _pallet() -> Pallet:
	var goods: Array[StringName] = [&"aepfel", &"aepfel"]
	var pallet := _game._add_pallet(goods, Transform3D(Basis.IDENTITY, Vector3(18, 0, 30)))
	pallet.fresh = true
	return pallet


func _clear() -> void:
	if _rack.slots[0]:
		_rack.slots[0].free()
		_rack.slots[0] = null


func _start() -> void:
	Goods.moved = {&"aepfel": &"regal"}
	_game = add_scene("res://scenes/main.tscn")
	_player = _game.get_node("Player")
	await physics_frames(10)
	_game._order_timer = 1000.0
	_player.crew = null
	_rack = get_tree().get_first_node_in_group("racks")
	for index in 3:
		if _rack.slots[index]:
			_rack.slots[index].free()
			_rack.slots[index] = null


func clean_up() -> void:
	Goods.moved = {}
	await super()


func _vehicle(title: String) -> Vehicle:
	if title == "Gabelstapler":
		# Im neuen Spiel kommt er erst mit Gang 1.
		_game.lend_forklift()
	return get_tree().get_nodes_in_group("vehicles").filter(func(v: Vehicle) -> bool: return v.title == title)[0]


func _send(key: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = down
	Input.parse_input_event(event)
