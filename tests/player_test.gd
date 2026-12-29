extends TestCase
## Prüft den Spieler in der echten Hauptszene mit echten Tastatur-Ereignissen.
## Halle innen: x -24..24, z -18..12, Tor 5 m breit in der Nordwand (z = -18).

const RADIUS := 0.35

var _player: Player


func test_stands_on_floor() -> void:
	await _start()
	check(_player.is_on_floor(), "Spieler steht nicht auf dem Boden")
	check(absf(_player.global_position.y) < 0.02, "Höhe %.3f statt 0" % _player.global_position.y)


func test_walks_with_wasd() -> void:
	await _start()
	var directions := {
		KEY_W: Vector3.FORWARD, KEY_S: Vector3.BACK, KEY_A: Vector3.LEFT, KEY_D: Vector3.RIGHT,
	}
	for key: Key in directions:
		await _place(Vector3.ZERO)
		await _hold([key], 60)
		var moved := _player.global_position
		var expected: Vector3 = directions[key] * Player.WALK_SPEED
		check(moved.distance_to(expected) < 0.5,
				"%s: bewegt um %s, erwartet etwa %s" % [OS.get_keycode_string(key), moved, expected])
		await physics_frames(30)
		check(_player.velocity.length() < 0.01, "Spieler hält nach dem Loslassen nicht an")


func test_shift_sprints_until_out_of_breath() -> void:
	await _start()
	await _place(Vector3.ZERO)
	await _hold([KEY_W, KEY_SHIFT], 60)
	var far := -_player.global_position.z
	check(far > Player.WALK_SPEED * 1.25, "Rennen schafft nur %.1f m in einer Sekunde" % far)
	check(_player.breath < 0.95, "Rennen kostet keine Puste")
	_player.breath = 0.01
	await _place(Vector3.ZERO)
	await _hold([KEY_W, KEY_SHIFT], 60)
	check(not _player.sprinting, "Rennt ohne Puste weiter")
	far = -_player.global_position.z
	check(far < Player.WALK_SPEED * 1.12, "Außer Puste und trotzdem %.1f m weit" % far)
	await physics_frames(330)
	check(_player.breath == 1.0, "Die Puste kommt nicht zurück: %.2f" % _player.breath)
	await _hold([KEY_SHIFT], 10)
	check(_player.breath == 1.0, "Umschalt im Stehen kostet Puste")


func test_diagonal_is_not_faster() -> void:
	await _start()
	await _place(Vector3.ZERO)
	await _hold([KEY_W, KEY_D], 60)
	var distance := _player.global_position.length()
	check(distance > 3.5 and distance <= Player.WALK_SPEED + 0.05, "Diagonal %.2f m in 1 s" % distance)


func test_looking_turns_walk_direction_and_clamps_pitch() -> void:
	await _start()
	await _place(Vector3.ZERO)
	_look_towards(PI / 2.0)
	await _hold([KEY_W], 60)
	check(_player.global_position.x < -3.5 and absf(_player.global_position.z) < 0.1,
			"Blick nach links, aber Position %s" % _player.global_position)
	_player.look(Vector2(0, -100000))
	check(is_equal_approx(_player.get_look_angles().x, Player.MAX_PITCH), "Blick nach oben nicht begrenzt")
	_player.look(Vector2(0, 100000))
	check(is_equal_approx(_player.get_look_angles().x, -Player.MAX_PITCH), "Blick nach unten nicht begrenzt")


func test_walls_stop_player() -> void:
	await _start()
	# Startpunkt, Blickrichtung (Grad), Achse, erwartete Position an der Wand
	var cases := [
		[Vector3(-38, 0, -12), 90.0, "x", Hall.WEST + RADIUS],
		[Vector3(22, 0, 0), -90.0, "x", Hall.EAST - RADIUS],
		[Vector3(0, 0, Hall.MAX_SOUTH - 2.0), 180.0, "z", Hall.MAX_SOUTH - RADIUS],
		[Vector3(-4, 0, -40), 0.0, "z", Hall.NORTH + RADIUS],
		# Der Tisch des Leitstands ist 0,86 m tief.
		[Hall.from_docks(Vector3(-7, 0, -15)), 90.0, "x", Hall.WEST + 0.86 + RADIUS],
		[Vector3(14, 0, -40), 0.0, "z", Hall.NORTH + RADIUS],
	]
	for case: Array in cases:
		await _place(case[0])
		_look_towards(deg_to_rad(case[1]))
		await _hold([KEY_W], 90)
		var position_on_axis: float = _player.global_position[case[2]]
		check(absf(position_on_axis - case[3]) < 0.05,
				"von %s: %s = %.2f, erwartet %.2f" % [case[0], case[2], position_on_axis, case[3]])


func test_gate_can_be_passed_both_ways() -> void:
	await _start()
	await _place(Vector3(0, 0, -16))
	await _hold([KEY_W], 90)
	check(_player.global_position.z < -20.0, "kommt nicht durch das Tor: %s" % _player.global_position)
	await _hold([KEY_S], 120)
	check(_player.global_position.z > -16.0, "kommt nicht wieder hinein: %s" % _player.global_position)


func test_jump_lands_again() -> void:
	await _start()
	await _hold([KEY_SPACE], 15)
	check(_player.global_position.y > 0.5, "Sprunghöhe nur %.2f m" % _player.global_position.y)
	await physics_frames(60)
	check(_player.is_on_floor(), "nach dem Sprung nicht gelandet")


func test_camera_follows_player() -> void:
	await _start()
	await _place(Vector3(3, 0, 2))
	await get_tree().process_frame
	var camera := get_viewport().get_camera_3d()
	check(_player.is_ancestor_of(camera), "aktive Kamera gehört nicht zum Spieler")
	check(camera.global_position.distance_to(Vector3(3, 1.65, 2)) < 0.05,
			"Kamera bei %s" % camera.global_position)


func _start() -> void:
	_player = add_scene("res://scenes/main.tscn").get_node("Player")
	await physics_frames(10)


func _place(at: Vector3) -> void:
	_player.global_position = at
	_player.velocity = Vector3.ZERO
	_player.reset_physics_interpolation()
	_look_towards(0.0)
	await physics_frames(2)


func _look_towards(yaw: float) -> void:
	_player.look(Vector2((_player.get_look_angles().y - yaw) / Player.MOUSE_SENSITIVITY, 0.0))


func _hold(keys: Array, frames: int) -> void:
	_send_keys(keys, true)
	await physics_frames(frames)
	_send_keys(keys, false)


func _send_keys(keys: Array, pressed: bool) -> void:
	for key: Key in keys:
		var event := InputEventKey.new()
		event.physical_keycode = key
		event.pressed = pressed
		Input.parse_input_event(event)
	Input.flush_buffered_events()
