extends SceneTree
## Hörprobe: fährt im echten Spiel mit Ameise und BT dieselbe Strecke und nimmt den fertigen Klang auf.
## Zu hören ist dabei nichts. Läuft in Echtzeit, rund eine Minute:
##   godot --headless --audio-driver Dummy --path . -s res://tools/sound_walk.gd -- <Datei.wav>
## Für 5.1 und 7.1 siehe speaker_check.gd.

## Freie Strecke quer durch die Halle.
const LANE := Vector3(0, 0, 7)

var _game: Game
var _player: Player
var _recorder: Node


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	create_timer(200.0).timeout.connect(quit.bind(1))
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
	_place(Vector3(0, 0, 6.2), 0.0)
	await _wait(1.5)
	_recorder = (load("res://tools/channel_recorder.gd") as GDScript).new(OS.get_cmdline_user_args()[0])
	root.add_child(_recorder)

	_mark("Ameise, leer: anfahren, rollen, bremsen, Gabel, Hupe")
	await _ride(PalletJack.new(), 0, 0.3)
	_mark("BT, leer: Trittstufe, Sitz, einschalten, dieselbe Strecke")
	await _ride(LongJack.new(), 0, 2.3)
	_mark("BT mit drei vollen Paletten")
	await _ride(LongJack.new(), 3, 2.3)
	_mark("Ende")
	_recorder.finish()
	quit()


func _ride(vehicle: Vehicle, pallets: int, boarding: float) -> void:
	_game.add_vehicle(vehicle, LANE, 0.0)
	for i in pallets:
		vehicle.grab(Pallet.create(&"aepfel", Pallet.MAX_CRATES))
	_player.enter(vehicle)
	await _wait(boarding)
	await _hold("move_forward", 3.6)
	print("        %.1f m/s, %s" % [vehicle.speed, vehicle.global_position])
	await _hold("jump", 0.7)
	await _wait(0.5)
	await _hold("fork_up", 1.0)
	var horn := InputEventAction.new()
	horn.action = &"horn"
	horn.pressed = true
	Input.parse_input_event(horn)
	await _wait(0.8)
	_player.leave()
	await _wait(0.2)
	for pallet in vehicle.loads():
		pallet.queue_free()
	vehicle.queue_free()
	await _wait(0.2)


func _hold(action: StringName, seconds: float) -> void:
	Input.action_press(action)
	await _wait(seconds)
	Input.action_release(action)


func _mark(text: String) -> void:
	print("%5.1f s  %s" % [_recorder.seconds(), text])


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _place(at: Vector3, yaw: float) -> void:
	_player.global_position = at
	_player.velocity = Vector3.ZERO
	_player.rig.yaw = yaw
	_player.rig.pitch = -0.1
