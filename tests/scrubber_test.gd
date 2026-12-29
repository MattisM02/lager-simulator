extends TestCase
## Scheuersaugmaschine: fahren, aufsaugen, Tank, sauberer Boden, Spielstand.

const DELTA := 1.0 / 60

var _scrubber: Scrubber


func _set_up() -> void:
	FloorCare.reset()
	add_child(Spills.new())
	_scrubber = Scrubber.new()
	add_child(_scrubber)


func clean_up() -> void:
	FloorCare.reset()
	await super.clean_up()


## Fährt so viele Sekunden mit diesem Gas und Einschlag.
func _drive(seconds: float, throttle := 1.0, turn := 0.0) -> void:
	_scrubber.set_physics_process(false)
	for i in int(seconds / DELTA):
		await get_tree().physics_frame
		_scrubber.drive(throttle, turn, false, DELTA)
		_scrubber._animate(DELTA)
		_scrubber._drain_tank(DELTA)
		if _scrubber.wipes():
			_scrubber._clean()


func test_it_is_slow_and_turns_wide() -> void:
	_set_up()
	await _drive(3.0)
	check(_scrubber.speed > 1.0 and _scrubber.speed <= Balance.SCRUBBER.forward + 0.01, "Tempo %.2f" % _scrubber.speed)
	check(_scrubber.position.z < -2.0, "Kommt nicht voran")
	var least := Vector2(INF, INF)
	var most := -least
	for i in 24:
		await _drive(0.5, 1.0, 1.0)
		if i >= 4:
			var at := Vector2(_scrubber.position.x, _scrubber.position.z)
			least = least.min(at)
			most = most.max(at)
	check((most - least).x > 3.0, "Wendekreis nur %.1f m" % (most - least).x)
	check((_scrubber._wheel.basis.x - Vector3.RIGHT).length() > 0.3, "Lenkrad dreht nicht mit")


## Bullig, aber ohne Leuchte, und mit Platz in der engsten Gasse.
func test_it_is_stout_and_carries_no_beacon() -> void:
	_set_up()
	var bounds := AABB()
	for part: MeshInstance3D in _scrubber.body.find_children("*", "MeshInstance3D", true, false):
		bounds = bounds.merge(_scrubber.global_transform.affine_inverse() * part.global_transform * part.get_aabb())
	check(_scrubber.worn == 1, "Sieht aus wie neu")
	check(bounds.end.y < 1.5, "Etwas ragt auf %.2f m" % bounds.end.y)
	check(bounds.size.x > 1.1 and bounds.size.x < Balance.JACK_AISLE - 0.9, "Breite %.2f" % bounds.size.x)
	# Gewischt wird die ganze Spur der Räder, und die Lippe ragt nicht weit über die Karosserie.
	check(Scrubber.BREADTH < Scrubber.WIDTH and Scrubber.BREADTH * 1.2 < Scrubber.WIDTH + 0.1, "Lippe passt nicht zur Breite")
	for shape: CollisionShape3D in _scrubber.find_children("*", "CollisionShape3D", false, false):
		check(absf((shape.shape as BoxShape3D).size.x - Scrubber.WIDTH) < 0.15, "Kollision %s zu schmal oder breit" % shape.name)


## Vom Sitz sieht man eine Pfütze, bis die Maschine fast darüber ist.
func test_the_driver_sees_the_floor_ahead() -> void:
	_set_up()
	var eye := _scrubber.seat + Vector3(0, _scrubber.eye_height, -_scrubber.eye_reach)
	var goal := Vector3(0.25, 0, Scrubber.NOSE - 0.95)
	for part: MeshInstance3D in _scrubber.body.find_children("*", "MeshInstance3D", true, false):
		var into := (_scrubber.global_transform.affine_inverse() * part.global_transform).affine_inverse()
		var hit := part.mesh.generate_triangle_mesh().intersect_segment(into * eye, into * goal)
		# Das dünne Lenkrad stört nicht.
		if not _scrubber._wheel.is_ancestor_of(part):
			check(hit.is_empty(), "%s verdeckt den Boden bei %s" % [part.name, hit])


func test_it_soaks_up_a_puddle() -> void:
	_set_up()
	Spills.pour(Vector3(0, 0, -3), &"rotwein", 1.5)
	for i in 900:
		await get_tree().physics_frame
		if Spills.is_calm():
			break
	await _drive(4.0)
	check(_scrubber.dirty == 0.0, "Saugt mit gehobenen Bürsten")
	_scrubber.position = Vector3(0, 0, 0)
	_scrubber.speed = 0.0
	_scrubber.set_working(true)
	await _drive(5.0)
	check(not Spills.is_wet(Vector3(0, 0, -3)), "In der Mitte ist es noch nass")
	check(_scrubber.dirty > 0.7, "Nur %.2f l im Tank" % _scrubber.dirty)
	check(absf(_scrubber.dirty + Spills.total() - 1.5) < 0.4, "Menge stimmt nicht: Tank %.2f, Boden %.2f" % [_scrubber.dirty, Spills.total()])
	check(FloorCare.cleanness(Vector3(0, 0, -3)) > 0.9 and FloorCare.is_damp(Vector3(0, 0, -3)), "Keine feuchte, saubere Bahn")
	check(FloorCare.cleanness(Vector3(2, 0, -3)) == 0.0, "Wischt weit neben der Bahn")


func test_reversing_does_not_wipe() -> void:
	_set_up()
	_scrubber.set_working(true)
	await _drive(2.0, -1.0)
	check(not _scrubber.wipes() and FloorCare.cleanness(_scrubber.position) == 0.0, "Wischt rückwärts")


func test_full_tank_stops_and_drains_at_home() -> void:
	_set_up()
	_scrubber.dirty = Scrubber.TANK - 0.01
	_scrubber.set_working(true)
	await _drive(3.0)
	check(_scrubber.is_full() and not _scrubber.working, "Voller Tank wischt weiter")
	check(_scrubber._digits.text == "100", "Anzeige zeigt %s" % _scrubber._digits.text)
	_scrubber.set_working(true)
	check(not _scrubber.working, "Bürsten gehen mit vollem Tank an")
	_scrubber.position = Scrubber.HOME
	_scrubber.speed = 0.0
	await _drive(4.0, 0.0)
	check(_scrubber.dirty == 0.0, "Am Ablauf bleiben %.1f l" % _scrubber.dirty)
	check(_scrubber._digits.text == "0", "Anzeige bleibt stehen")


func test_dirt_comes_back_and_floor_dries() -> void:
	FloorCare.reset()
	FloorCare.wipe(Vector3.ZERO, Vector3.RIGHT, 0.8, 0.4)
	check(FloorCare.cleanness(Vector3.ZERO) == 1.0, "Nicht gewischt")
	for i in int(FloorCare.DRYING * 12):
		FloorCare.tick(0.1)
	check(not FloorCare.is_damp(Vector3.ZERO), "Trocknet nicht")
	for i in 700:
		FloorCare.tick(1.0)
	var later := FloorCare.cleanness(Vector3.ZERO)
	check(later > 0.0 and later < 1.0, "Schmutz kommt nicht langsam zurück: %.2f" % later)
	var data := FloorCare.to_save()
	FloorCare.from_save(data)
	check(is_equal_approx(FloorCare.cleanness(Vector3.ZERO), later), "Saubere Bahn nicht gespeichert")
	FloorCare.from_save(PackedByteArray())
	check(FloorCare.cleanness(Vector3.ZERO) == 0.0 and FloorCare.to_save().is_empty(), "Alter Spielstand ist sauber")


func test_brushes_sweep_litter() -> void:
	FloorCare.reset()
	var litter := Litter.new(Rect2(-24, -18, 48, 30), [Rect2(-24, -18, 48, 30)] as Array[Rect2])
	add_child(litter)
	var kind: String = litter.places.keys().filter(func(name: String) -> bool: return not litter.places[name].is_empty())[0]
	var at: Vector3 = litter.places[kind][0].origin
	litter.sweep(at, Vector3.RIGHT, 0.8, 0.4)
	check(litter.places[kind][0].origin.y < 0.0, "Bleibt liegen")


func test_it_sweeps_glass_splinters() -> void:
	_set_up()
	var floor_here := Node3D.new()
	add_child(floor_here)
	GlassDust.put(floor_here, Vector3(0, 0, -1.0), Color(0.2, 0.5, 0.2))
	_scrubber.working = true
	await _drive(5.0)
	check(get_tree().get_nodes_in_group("glass_dust").is_empty(), "Splitter liegen noch")


func test_the_game_has_one_and_saves_it() -> void:
	var game: Game = add_scene("res://scenes/main.tscn")
	await get_tree().process_frame
	var found := get_tree().get_nodes_in_group("vehicles").filter(func(vehicle: Vehicle) -> bool: return vehicle is Scrubber)
	check(found.size() == 1, "%d Scheuersaugmaschinen am Anfang" % found.size())
	(found[0] as Scrubber).dirty = 12.0
	Spills.pour(Vector3(0, 0, 0), &"milch", 1.0)
	var data: Dictionary = bytes_to_var(var_to_bytes(game.to_save()))
	check(data.vehicles.filter(func(entry: Array) -> bool: return entry[0] == "Scheuersaugmaschine" and entry[6].dirty == 12.0).size() == 1, "Tank nicht gespeichert")
	check(not data.spills.is_empty(), "Lache nicht gespeichert")
	game.queue_free()
	await get_tree().process_frame
	# Ein alter Spielstand ohne sie und ohne Lachen
	data.vehicles = data.vehicles.filter(func(entry: Array) -> bool: return entry[0] != "Scheuersaugmaschine").map(func(entry: Array) -> Array: return entry.slice(0, 6))
	data.erase("spills")
	data.erase("floor_care")
	var old := (load("res://scenes/main.tscn") as PackedScene).instantiate() as Game
	old._saved = data
	add_child(old)
	await get_tree().process_frame
	found = get_tree().get_nodes_in_group("vehicles").filter(func(vehicle: Vehicle) -> bool: return vehicle is Scrubber and old.is_ancestor_of(vehicle))
	check(found.size() == 1, "Alter Spielstand hat %d Scheuersaugmaschinen" % found.size())


func test_the_key_lowers_the_brushes() -> void:
	var game: Game = add_scene("res://scenes/main.tscn")
	await get_tree().process_frame
	var found: Scrubber = get_tree().get_nodes_in_group("vehicles").filter(func(vehicle: Vehicle) -> bool: return vehicle is Scrubber)[0]
	game.player.enter(found)
	await physics_frames(5)
	check("Bürsten senken" in game.player.prompt(), "Kein Hinweis: %s" % game.player.prompt())
	Input.action_press("scrub")
	await physics_frames(2)
	Input.action_release("scrub")
	check(found.working, "Taste senkt die Bürsten nicht")
	game.player.leave()


func test_shards_are_picked_up_by_hand() -> void:
	var game: Game = add_scene("res://scenes/main.tscn")
	await get_tree().process_frame
	var player := game.player
	player.global_position = Vector3(0, 0, 4)
	player.rig.yaw = 0.0
	Spills.smash(Vector3(0, 0, 3.2), &"wasser", 0.5)
	await physics_frames(3)
	check(player.find_target() is Shards, "Scherben nicht erkannt")
	check("Scherben" in player.prompt(), "Kein Hinweis: %s" % player.prompt())
	var left := get_tree().get_nodes_in_group("shards").size()
	player.interact()
	await physics_frames(2)
	check(get_tree().get_nodes_in_group("shards").size() == left - 1, "Ein Griff hebt nicht genau ein Teil auf")


func _press(action: StringName, down: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = Pad.BUTTONS[action]
	event.pressed = down
	Input.parse_input_event(event)
	await physics_frames(2)
	await get_tree().process_frame


func _hears(id: StringName) -> bool:
	return Noises._playing.any(func(player: Variant) -> bool: return is_instance_valid(player) and player.stream == Noises.stream(id))


func test_the_horn_on_the_pad_leaves_the_brushes_alone() -> void:
	var game: Game = add_scene("res://scenes/main.tscn")
	await get_tree().process_frame
	var found: Scrubber = get_tree().get_nodes_in_group("vehicles").filter(func(vehicle: Vehicle) -> bool: return vehicle is Scrubber)[0]
	game.player.enter(found)
	await physics_frames(3)
	for order: Array in [[&"scrub", &"fork_down"], [&"fork_down", &"scrub"]]:
		Noises._playing.clear()
		for action: StringName in order:
			await _press(action, true)
		check(_hears(&"honk"), "%s: keine Hupe" % [order])
		for action: StringName in order:
			await _press(action, false)
		check(not found.working, "%s: Die Hupe senkt die Bürsten" % [order])
	await _press(&"scrub", true)
	await _press(&"scrub", false)
	check(found.working, "RB allein senkt die Bürsten nicht")
	game.player.leave()


func test_it_slurps_only_in_a_puddle() -> void:
	_set_up()
	Spills.pour(Vector3(0, 0, -4.0), &"wasser", 3.0)
	_scrubber.set_working(true)
	await _drive(1.5)
	check(_scrubber._suction.playing and _scrubber._scrub.playing and not _scrubber._slurp.playing, "Schlürft schon im Trockenen")
	var slurped := false
	for i in 12:
		await _drive(0.25)
		slurped = slurped or _scrubber._slurp.playing
	check(slurped, "Schlürft in der Lache nicht")
	_scrubber.set_working(false)
	await _drive(0.4, 0.0)
	check(not _scrubber._suction.playing and not _scrubber._slurp.playing, "Sauger läuft weiter")


func test_a_breaking_bottle_and_wet_steps_are_heard() -> void:
	_set_up()
	Noises._playing.clear()
	Spills.smash(Vector3(0, 0, -4.0), &"bier", 0.5)
	for id: StringName in [&"bottle_break", &"spill", &"fizz"]:
		check(_hears(id), "%s fehlt" % id)
	await physics_frames(90)
	check(Noises.step_at(Vector3(0, 0, -4.0)) == &"step_spill" and Noises.step_at(Vector3(5, 0, -4.0)) != &"step_spill", "Schritte in der Lache")
