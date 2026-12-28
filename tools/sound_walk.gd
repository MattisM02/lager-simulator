extends SceneTree
## Hörprobe: lässt im echten Spiel eine Flasche brechen, räumt auf und nimmt den fertigen Klang auf.
## Zu hören ist dabei nichts. Läuft in Echtzeit, rund eine Minute:
##   godot --headless --audio-driver Dummy --path . -s res://tools/sound_walk.gd -- <Datei.wav>
## Für 5.1 und 7.1 siehe speaker_check.gd.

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

	const SPOT := Vector3(0, 0, 4.0)
	var machine: Scrubber = get_nodes_in_group("vehicles").filter(func(vehicle: Vehicle) -> bool: return vehicle is Scrubber)[0]
	machine.global_position = Vector3(0, 0, 8.6)
	machine.rotation = Vector3.ZERO
	_mark("EINZELN: Auslaufen, dreimal")
	for i in 3:
		Noises.play(_game, &"spill", _player.global_position + Vector3(0, 0, -1.5))
		await _wait(2.1)
	await _wait(0.7)
	_mark("EINZELN: Scheuersaugmaschine am Steuer, an, fahren, aus")
	_player.enter(machine)
	await _wait(0.9)
	await _hold(&"scrub", 0.1)
	await _wait(2.0)
	await _hold(&"move_forward", 1.6)
	await _wait(0.8)
	await _hold(&"scrub", 0.1)
	await _wait(2.6)
	_player.leave()
	machine.speed = 0.0
	machine.global_position = Vector3(0, 0, 8.6)
	_place(Vector3(0, 0, 6.2), 0.0)
	await _wait(0.8)
	_mark("ABLAUF: Eine Flasche Rotwein bricht, zwei Meter vor einem, dann ein Bier")
	Spills.smash(SPOT, &"rotwein", 0.75)
	await _wait(1.6)
	Spills.smash(SPOT + Vector3(0.5, 0, -0.4), &"bier", 0.5)
	await _wait(2.0)
	_mark("Hin zu den Scherben, durch die Lache, Scherben aufheben")
	await _hold(&"move_forward", 0.75)
	for shards: Shards in get_nodes_in_group("shards"):
		await _wait(0.6)
		shards.pick_up()
	await _wait(0.8)
	await _hold(&"move_forward", 0.6)
	await _hold(&"move_back", 1.6)
	_mark("Zur Maschine: Schlüssel, Bürsten und Lippe runter, Sauger läuft hoch")
	_player.enter(machine)
	await _wait(1.4)
	await _hold(&"scrub", 0.1)
	await _wait(1.6)
	_mark("Durch die Lache: erst trocken, dann schlürft es")
	var before := Spills.total()
	await _hold(&"move_forward", 6.0)
	print("       Aufgesaugt: %.2f von %.2f l, Tank %.2f l" % [before - Spills.total(), before, machine.dirty])
	_mark("Bürsten hoch, Sauger läuft aus")
	await _hold(&"scrub", 0.1)
	await _wait(2.4)
	_mark("Am Ladegerät läuft der Tank leer (hierher versetzt, Tank auf 50 l gestellt)")
	machine.speed = 0.0
	machine.global_position = Scrubber.HOME
	machine.dirty = 50.0
	await _wait(2.8)
	_player.leave()
	_mark("Ende")
	_recorder.finish()
	quit()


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
