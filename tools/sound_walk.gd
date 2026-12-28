extends SceneTree
## Hörprobe: spielt im echten Spiel alle Geräusche der Reihe nach an und nimmt den fertigen Klang samt Hall auf.
## Zu hören ist dabei nichts. Läuft in Echtzeit, rund eine Minute:
##   godot --headless --audio-driver Dummy --path . -s res://tools/sound_walk.gd -- <Datei.wav>

var _game: Game
var _player: Player
var _jack: Vehicle
var _lift: Vehicle
var _record := AudioEffectRecord.new()
var _started := 0


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	create_timer(120.0).timeout.connect(quit.bind(1))
	_game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_player = _game.get_node("Player")
	_player.capture_mouse = false
	root.add_child(_game)
	_game.weather._left = INF
	(_game.get_node("HallSounds") as HallSounds)._wait = INF
	for bus in AudioServer.bus_count:
		AudioServer.set_bus_volume_db(bus, 0.0)
	AudioServer.set_bus_mute(0, false)
	for vehicle: Vehicle in get_nodes_in_group("vehicles"):
		if vehicle.title == "BT":
			_jack = vehicle
		elif vehicle.title == "Gabelstapler":
			_lift = vehicle
	_place(Vector3(0, 0, 7), 0.0)
	await _wait(1.5)
	AudioServer.add_bus_effect(0, _record)
	_record.set_recording_active(true)
	_started = Time.get_ticks_msec()

	_mark("Halle: Grundton, fernes Klappern, ferner Rückfahrwarner")
	_near(&"far", 0.2, 17.0)
	_near(&"far_beep", 1.6, 20.0)
	await _wait(4.2)
	_mark("Schritte drinnen")
	await _walk(2.4)
	_mark("Schritte auf dem Hof")
	_place(Vector3(0, 0, Hall.NORTH - 9.0), 0.0)
	await _walk(2.0)
	_mark("Kiste greifen, auf Holz, auf Kisten")
	_place(Vector3(0, 0, 7), 0.0)
	for step: Array in [[&"crate", 0.0], [&"crate", 0.5], [&"crate_wood", 1.0], [&"crate_put", 1.6], [&"crate_put", 2.1], [&"crate_put", 2.6]]:
		_near(step[0], step[1])
	await _wait(3.2)

	_mark("BT leer: anfahren, Fugen, Hupe, Bremse")
	_put(_jack, Vector3(0, 0, 8))
	_player.enter(_jack)
	Input.action_press("move_forward")
	await _wait(3.6)
	_tap("horn")
	await _wait(0.8)
	Input.action_release("move_forward")
	Input.action_press("jump")
	await _wait(1.6)
	Input.action_release("jump")
	_mark("Palette aufnehmen, heben, beladen fahren, senken, auf Beton absetzen")
	var full := Pallet.create()
	for i in Pallet.MAX_CRATES:
		full.crates.append(&"aepfel")
	_put(_jack, Vector3(0, 0, 8))
	_jack.grab(full)
	Input.action_press("fork_up")
	await _wait(0.8)
	Input.action_release("fork_up")
	Input.action_press("move_forward")
	await _wait(3.0)
	Input.action_release("move_forward")
	Input.action_press("jump")
	await _wait(1.0)
	Input.action_release("jump")
	Input.action_press("fork_down")
	await _wait(1.4)
	Input.action_release("fork_down")
	_player.leave()
	_mark("Stapler: Mast heben und senken, Palette ins Regal, Anstoßen")
	_put(_lift, Vector3(0, 0, 4))
	_player.enter(_lift)
	_lift.set_fork_level(1)
	await _wait(2.2)
	Noises.play(_game, &"pallet_rack", _lift.load_point())
	_lift._fork_target = 0.0
	await _wait(2.4)
	Noises.play(_game, &"impact", _lift.global_position)
	await _wait(0.9)
	_player.leave()

	_mark("Lkw: Druckluft, Motor, Rückfahrwarner, Rolltor")
	var truck: Truck = get_nodes_in_group("trucks")[0]
	_place(truck.global_position + Vector3(6.0, 0, -9.0), PI / 2)
	truck.state = Truck.State.REVERSING
	truck.set_physics_process(false)
	truck._speed = 1.2
	Noises.play(truck, &"hiss", truck.global_position + Vector3.UP)
	await _wait(3.4)
	truck._speed = 0.0
	Noises.play(truck, &"shutter", truck._door.global_position)
	await _wait(2.2)
	truck.state = Truck.State.DOCKED
	_mark("Regen draußen, dann unter dem Hallendach")
	_place(Vector3(0, 0, Hall.NORTH - 9.0), 0.0)
	_game.weather.rain = 1.0
	_game.weather._raining = true
	await _wait(2.4)
	_place(Vector3(0, 0, 7), 0.0)
	await _wait(2.6)
	_game.weather._raining = false
	_game.weather.rain = 0.0
	_mark("Fürs Packen vorbereitet: Karton, Sechserpack Wein, Folie, Stapel knarzt, Palette stürzt ein")
	for step: Array in [[&"carton", 0.1], [&"carton", 0.6], [&"glass", 1.1], [&"glass", 1.8], [&"film", 2.4], [&"creak", 3.0], [&"collapse", 4.5]]:
		_near(step[0], step[1])
	await _wait(7.8)
	_mark("Ende")
	_record.set_recording_active(false)
	_record.get_recording().save_to_wav(OS.get_cmdline_user_args()[0])
	quit()


func _mark(text: String) -> void:
	print("%5.1f s  %s" % [(Time.get_ticks_msec() - _started) / 1000.0, text])


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


## Spielt etwas nach so vielen Sekunden vor den Augen des Spielers.
func _near(id: StringName, after: float, distance := 1.4) -> void:
	await _wait(after)
	Noises.play(_game, id, _player.global_position + Vector3(0.3 * distance, 0.6, -distance))


func _walk(seconds: float) -> void:
	Input.action_press("move_forward")
	await _wait(seconds)
	Input.action_release("move_forward")


func _tap(action: String) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = pressed
		Input.parse_input_event(event)


func _place(at: Vector3, yaw: float) -> void:
	_player.global_position = at
	_player.velocity = Vector3.ZERO
	_player.rig.yaw = yaw
	_player.rig.pitch = -0.1


func _put(vehicle: Vehicle, at: Vector3) -> void:
	vehicle.speed = 0.0
	vehicle.steer = 0.0
	vehicle.global_transform = Transform3D(Basis.IDENTITY, at)
	vehicle.reset_physics_interpolation()
