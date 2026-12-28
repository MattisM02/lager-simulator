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
	(_game.get_node("HallSounds") as HallSounds)._call_wait = INF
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

	_mark("Bedientöne: auf, zu, gekauft, abgelehnt, Griffe in Folge")
	var tones: Sounds = (_game.get_node("Hud") as Hud)._sounds
	for step: Array in [[&"open", 0.4], [&"close", 0.5], [&"buy", 0.8], [&"denied", 0.6]]:
		tones.play(step[0])
		await _wait(step[1])
	for chain in [1, 2, 3]:
		tones.grip(chain)
		await _wait(0.25)
	_mark("Bedientöne: bezahlt, genau eingelagert, Eilauftrag, Ziel, neue Stufe")
	tones.coin(1, true)
	await _wait(0.7)
	for step: Array in [[&"precise", 1.0], [&"rush", 0.9], [&"goal", 1.4], [&"level", 2.1]]:
		tones.play(step[0])
		await _wait(step[1])

	_mark("Nah und trocken: Schritte, Kiste, Palette knallt auf den Boden; dann dieselbe aus 27 m, dazu ein Einsturz")
	_place(Vector3(0, 0, Hall.NORTH + 2.0), PI)
	await _walk(1.2)
	await _each([[&"crate", 0.5], [&"crate_put", 0.7], [&"pallet_down", 1.2]])
	_place(Vector3(0, 0, Hall.NORTH + 2.0), PI)
	Noises.play(_game, &"pallet_down", Vector3(0, 0, _game.hall.south - 1.0))
	await _wait(2.0)
	Noises.play(_game, &"collapse", Vector3(0, 0, _game.hall.south - 1.0))
	await _wait(2.6)

	_mark("BT leer, dann mit voller Palette: die Ladung klappert")
	_put(_jack, Vector3(0, 0, 8))
	_player.enter(_jack)
	await _drive("move_forward", 2.6)
	var full := Pallet.create()
	for i in Pallet.MAX_CRATES:
		full.crates.append(&"aepfel")
	_put(_jack, Vector3(0, 0, 8))
	_jack.grab(full)
	await _wait(0.4)
	await _drive("move_forward", 4.2)
	_get_off()
	_mark("Stapler setzt zurück")
	_put(_lift, Vector3(0, 0, -8))
	_player.enter(_lift)
	await _drive("move_back", 1.9)
	_get_off()

	_mark("Hof am Abend: Wind und Vögel, Schritte trocken")
	_place(Vector3(0, 0, Hall.NORTH - 9.0), 0.0)
	_near(&"bird", 0.3, 10.0)
	_near(&"bird", 2.2, 12.0)
	await _wait(2.4)
	await _walk(1.4)
	_mark("Hof nass: Schritte, dann BT auf nassem Asphalt")
	_game.weather.wet = 1.0
	_place(Vector3(0, 0, Hall.NORTH - 9.0), 0.0)
	await _walk(1.8)
	_put(_jack, Vector3(0, 0, Hall.NORTH - 6.0))
	_player.enter(_jack)
	await _drive("move_forward", 2.6)
	_get_off()
	_game.weather.wet = 0.0
	_mark("Hafen: Möwen; Flughafen bei Nacht: Grillen")
	_place(Vector3(0, 0, Hall.NORTH - 9.0), 0.0)
	Site.current = 1
	_near(&"gull", 0.1, 24.0)
	await _wait(2.0)
	Site.current = 3
	await _wait(1.6)
	Site.current = 0

	_mark("Fürs Ankommen: Autotür, Schlüssel, Haustür auf und zu, Glastür")
	_place(Vector3(0, 0, 7), 0.0)
	await _each([[&"car_door", 0.7], [&"keys", 0.8], [&"door_open", 0.7], [&"door_close", 0.8], [&"glass_door", 1.2]])
	_mark("Spind auf, Umziehen, Spind zu, Stempeluhr")
	await _each([[&"locker_open", 0.6], [&"clothes", 1.9], [&"locker_close", 0.8], [&"punch_clock", 1.0]])
	_mark("Metalltreppe, Büro, Kaffeemaschine, Kantine, Motorstart")
	await _each([[&"stair", 0.42], [&"stair", 0.42], [&"stair", 0.42], [&"stair", 0.6]])
	await _room(&"office", 2.4)
	await _each([[&"coffee", 2.8]])
	await _room(&"canteen", 2.2)
	await _each([[&"car_start", 3.2]])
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


func _drive(action: String, seconds: float) -> void:
	Input.action_press(action)
	await _wait(seconds)
	Input.action_release(action)


func _get_off() -> void:
	_player.vehicle.speed = 0.0
	_player.leave()


func _each(steps: Array) -> void:
	for step: Array in steps:
		_near(step[0], 0.0)
		await _wait(step[1])


## Raumklang, wie ihn später das Büro oder die Kantine hat.
func _room(id: StringName, seconds: float) -> void:
	var player := Noises.loop(_game, id)
	player.global_position = _player.global_position + Vector3(0, 1.5, -1.5)
	Noises.set_level(player, 1.0)
	await _wait(seconds)
	player.queue_free()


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
