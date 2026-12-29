extends TestCase
## Dinge zum Benutzen in WC und Umkleiden: Taste E beim direkten Ansehen, Kabinen sperren nie ein, Mitspieler sehen dasselbe.

var _game: Game
var _player: Player


func test_usable_answers_only_to_a_direct_look() -> void:
	await _open()
	var tap := _first("Toilet", func(thing: Usable) -> bool: return thing is RoomThings.Tap)
	await _face(tap, 0.85)
	check(Usable.aimed(_player) == tap, "Der Hahn wird nicht erkannt")
	check(_game.day.offer() == Usable.NO_TEXT, "Hinweis ist nicht nur die Taste: „%s“" % _game.day.offer())
	_press()
	await physics_frames(3)
	check(tap.is_on(), "E dreht den Hahn nicht auf")
	_player.rig.yaw += 1.2
	check(Usable.aimed(_player) != tap, "Der Hahn gilt auch beim Wegsehen")
	# Er geht von selbst wieder zu.
	tap._left = 0.02
	await physics_frames(5)
	check(not tap.is_on(), "Der Hahn läuft ewig")


func test_usable_never_reaches_through_walls() -> void:
	await _open()
	for thing: Usable in _things():
		var place := thing.to_global(thing.spot)
		# Hinter der Wand, an der es hängt
		_player.global_position = place - thing.global_basis.z * 0.9 - Vector3.UP * (Player.EYE_HEIGHT + thing.spot.y)
		_player.global_position.y = _floor_of(thing) + 0.02
		_look_at(place)
		# Kabinen gehen von beiden Seiten, die Schreibtischlampe steht frei im Raum.
		if thing is RoomThings.Stall or thing is StaffThings.DeskLamp:
			continue
		check(Usable.aimed(_player) != thing, "%s lässt sich durch die Wand benutzen" % thing.id)


func test_usable_stall_never_locks_anyone_in() -> void:
	await _open()
	for stall: RoomThings.Stall in _things().filter(func(thing: Usable) -> bool: return thing is RoomThings.Stall and not thing.taken):
		if stall.is_on():
			stall.use(_player)
		await physics_frames(40)
		var inside := stall.to_global(Vector3(0.36, 0.02, -0.62))
		_player.global_position = inside
		await physics_frames(3)
		stall.use(_player)
		await physics_frames(40)
		check(stall.is_on() and stall.is_busy(), "%s zeigt innen nicht besetzt" % stall.id)
		check(not stall._shape.disabled, "%s ist zu und trotzdem durchlässig" % stall.id)
		_look_at(stall.to_global(stall.spot))
		check(Usable.aimed(_player) == stall, "Von innen findet man die Tür %s nicht" % stall.id)
		_press()
		await physics_frames(40)
		check(not stall.is_on() and stall._shape.disabled, "Aus %s kommt man nicht heraus" % stall.id)
		_look_at(stall.to_global(Vector3(0.36, 1.5, 2.0)))
		await _walk(1.0)
		check(stall.to_local(_player.global_position).z > 0.2, "Der Weg aus %s ist versperrt, steht bei %s" % [stall.id, stall.to_local(_player.global_position)])


func test_usable_taken_stall_stays_shut() -> void:
	await _open()
	var stall: RoomThings.Stall = _first("Toilet", func(thing: Usable) -> bool: return thing is RoomThings.Stall and thing.taken)
	_player.global_position = stall.to_global(Vector3(0.36, 0.02, 0.8))
	stall.use(_player)
	await physics_frames(40)
	check(stall.is_on() and stall._red.visible and stall._leaf.rotation.y == 0.0, "Die besetzte Kabine geht auf")


func test_usable_switch_darkens_its_room_only() -> void:
	await _open()
	var button: RoomThings.Switch = _first("Toilet", func(thing: Usable) -> bool: return thing is RoomThings.Switch)
	var other: RoomThings.Switch = _first("Women", func(thing: Usable) -> bool: return thing is RoomThings.Switch)
	other.use(_player)
	other.use(_player)
	button.use(_player)
	check(button.lamps.size() > 0 and other.lamps.size() > 0, "Schalter ohne Lampe")
	check(button.lamps[0].light_energy == 0.0 and other.lamps[0].light_energy > 0.0, "Der Schalter trifft die falschen Lampen")
	button.use(_player)
	check(button.lamps[0].light_energy == button.lamps[0].get_meta(&"energy"), "Das Licht geht nicht wieder an")


func test_usable_state_travels_to_guests() -> void:
	await _open()
	var before := Usable.shared(get_tree())
	check(before.size() == _things().size() and before.size() > 20, "Namen doppelt: %d von %d" % [before.size(), _things().size()])
	var tap := _first("Men", func(thing: Usable) -> bool: return thing is RoomThings.Tap)
	var after := before.duplicate()
	after[tap.id] += 1
	Usable.follow(get_tree(), after)
	check(tap.is_on() and Usable.shared(get_tree()) == after, "Der Gast sieht den offenen Hahn nicht")
	# Der Gast entscheidet nichts selbst.
	var asked := []
	Usable.ask = func(id: StringName, _by: Node3D) -> void: asked.append(id)
	tap.use(_player)
	Usable.ask = Callable()
	check(asked == [tap.id] and tap.is_on(), "Der Gast fragt den Host nicht")


func test_usable_machines_run_once_and_stop() -> void:
	await _open()
	var kinds := {}
	for thing: Usable in _things():
		if not (thing is StaffThings.Once or thing is StaffThings.DeskLamp):
			continue
		kinds[thing.get_script() if thing is StaffThings.DeskLamp else String(thing.id).get_slice("/", 0)] = true
		var place := thing.to_global(thing.spot)
		_player.global_position = place + thing.global_basis.z * 0.75
		_player.global_position.y = _floor_of(thing) + 0.02
		await physics_frames(2)
		_look_at(place)
		check(Usable.aimed(_player) == thing, "%s ist von vorn nicht zu benutzen" % thing.id)
		var was := thing.is_on()
		thing.use(_player)
		await physics_frames(3)
		check(thing.is_on() != was, "%s tut nichts" % thing.id)
		if thing is StaffThings.Once:
			thing._left = 0.02
			await physics_frames(5)
			check(not thing.is_on(), "%s läuft ewig" % thing.id)
	check(kinds.size() >= 3, "Kaum Geräte zum Benutzen: %s" % [kinds.keys()])


func _open() -> void:
	_game = add_scene("res://scenes/main.tscn")
	_player = _game.get_node("Player")
	await physics_frames(5)
	_game.day.arrive()
	_game.entrance.inside().get_node("RoomDetails").set_process(false)
	for room: Node3D in _game.entrance.inside().get_node("RoomDetails").get_children():
		room.visible = true
	_game.entrance.upper.visible = true
	await physics_frames(5)


func _floor_of(thing: Usable) -> float:
	return Office.FLOOR if thing.global_position.y > Office.FLOOR - 0.5 else 0.0


func _things() -> Array[Node]:
	return get_tree().get_nodes_in_group(Usable.GROUP)


func _first(room: String, is_it: Callable) -> Usable:
	return _things().filter(func(thing: Usable) -> bool: return String(thing.id).begins_with(room) and is_it.call(thing))[0]


func _face(thing: Usable, away: float) -> void:
	_player.global_position = thing.global_position + thing.global_basis.z * away + Vector3.UP * 0.02
	await physics_frames(2)
	_look_at(thing.to_global(thing.spot))


func _look_at(at: Vector3) -> void:
	var way := at - _player.eye()
	_player.rig.yaw = atan2(-way.x, -way.z)
	_player.rig.pitch = atan2(way.y, Vector2(way.x, way.z).length())


func _press() -> void:
	_player.interact()


func _walk(seconds: float) -> void:
	Input.action_press("move_forward")
	await physics_frames(roundi(seconds * 60))
	Input.action_release("move_forward")
	await physics_frames(3)
