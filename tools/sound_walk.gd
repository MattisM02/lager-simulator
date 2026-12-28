extends SceneTree
## Hörprobe: spielt im echten Spiel die neuen Geräusche der Reihe nach an und nimmt den fertigen Klang auf.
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
	_place(Vector3(0, 0, Hall.NORTH + 2.0), PI)
	await _wait(1.5)
	_recorder = (load("res://tools/channel_recorder.gd") as GDScript).new(OS.get_cmdline_user_args()[0])
	root.add_child(_recorder)

	_mark("Dieselbe Kiste nah (1,5 m), mittel (9 m), weit (22 m)")
	for metres: float in [1.5, 9.0, 22.0]:
		await _ahead(&"crate_put", metres, 0.9)
	_mark("Dieselbe Palette knallt auf den Boden: nah, mittel, weit")
	for metres: float in [2.0, 11.0, 26.0]:
		await _ahead(&"pallet_down", metres, 1.5)
	_mark("Dieselbe Hupe: 6 m frei, 6 m hinter der Hallenwand")
	await _ahead(&"honk", 6.0, 1.0)
	_place(Vector3(Hall.EAST - 3.0, 0, Hall.NORTH + 5.0), PI)
	await _wait(0.1)
	Noises.play(_game, &"honk", Vector3(Hall.EAST + 3.0, 1.2, Hall.NORTH + 5.0))
	await _wait(1.0)
	_place(Vector3(0, 0, Hall.NORTH + 2.0), PI)
	_mark("Elektromotor einmal rundherum: vorn, rechts, hinten, links")
	var motor := _run_loop(&"scrub_motor")
	await _circle([motor], 5.0)
	motor.queue_free()

	_mark("Eine Flasche zerbricht, dann mehrere; Scherben rieseln nach")
	await _each([[&"bottle_break", 1.4], [&"bottles_break", 2.0], [&"shards", 1.3]])
	_mark("Auslaufen, Tropfen, Sprudel")
	await _each([[&"spill", 2.3], [&"drip", 0.4], [&"drip", 0.5], [&"drip", 0.6], [&"fizz", 2.0]])
	_mark("Schritte und Rolle durch die Pfütze, Kehren, Scherben und Karton in die Tonne")
	await _each([[&"step_spill", 0.5], [&"step_spill", 0.5], [&"step_spill", 0.5], [&"wheel_spill", 0.8], [&"sweep", 0.7], [&"sweep", 0.8], [&"bin_glass", 1.1], [&"bin_throw", 0.8]])

	_mark("Scheuersaugmaschine: Schlüssel, Motor, Bürsten, Sauglippe, Sauger trocken, dann nass")
	await _each([[&"scrub_key", 0.8]])
	var machine: Array[AudioStreamPlayer3D] = [_run_loop(&"scrub_motor")]
	await _wait(1.1)
	machine.append(_run_loop(&"scrub_brush"))
	await _wait(1.3)
	await _each([[&"squeegee", 0.6]])
	machine.append(_run_loop(&"scrub_vac"))
	await _wait(1.4)
	machine.append(_run_loop(&"scrub_vac_wet"))
	Noises.set_level(machine[2], 0.4)
	await _wait(2.2)
	_mark("Sauger läuft aus, Tank leeren")
	for loop in machine:
		loop.queue_free()
	await _each([[&"scrub_stop", 1.8], [&"tank_drain", 4.0]])

	_mark("Stapeln: Karton, Folienpack, Kasten, Sack, Dosen, Rollen; Lage voll; Stapel wackelt")
	for id: StringName in [&"put_carton", &"put_shrink", &"put_box", &"put_sack", &"put_cans", &"put_rolls"]:
		await _each([[id, 0.5]])
	await _each([[&"layer_full", 1.0], [&"wobble", 1.2]])
	_mark("Eine Palette mit 30 Packungen stürzt ein, 3 m vor einem")
	Noises.play(_game, &"collapse", _front(3.0))
	for i in 30:
		Noises.play(_game, [&"put_carton", &"put_cans", &"put_box", &"put_shrink"][i % 4], _front(3.0) + Vector3(0.3 * (i % 7) - 1.0, -1.0, 0), 3.0, 0.7)
		await _wait(0.03)
	Noises.play(_game, &"bottles_break", _front(3.0))
	await _wait(2.4)
	_mark("Ende")
	_recorder.finish()
	quit()


func _front(metres: float) -> Vector3:
	return _player.rig.camera.global_position + Vector3(0, -0.6, metres)


func _ahead(id: StringName, metres: float, after: float) -> void:
	Noises.play(_game, id, _front(metres))
	await _wait(after)


func _run_loop(id: StringName) -> AudioStreamPlayer3D:
	var loop := Noises.loop(_game, id)
	loop.global_position = _front(1.6)
	Noises.set_level(loop, 1.0)
	return loop


func _circle(loops: Array, seconds: float) -> void:
	var camera := _player.rig.camera
	var begin: float = _recorder.seconds()
	while _recorder.seconds() < begin + seconds:
		var angle: float = TAU * (_recorder.seconds() - begin) / seconds
		for loop: Node3D in loops:
			loop.global_position = camera.global_position + camera.global_basis * (Vector3(sin(angle), 0, -cos(angle)) * 2.5)
		await process_frame


func _mark(text: String) -> void:
	print("%5.1f s  %s" % [_recorder.seconds(), text])


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


## Spielt vor den Augen des Spielers eins nach dem anderen: [Geräusch, Sekunden bis zum nächsten].
func _each(steps: Array) -> void:
	for step: Array in steps:
		await _ahead(step[0], 1.5, step[1])


func _place(at: Vector3, yaw: float) -> void:
	_player.global_position = at
	_player.velocity = Vector3.ZERO
	_player.rig.yaw = yaw
	_player.rig.pitch = -0.1
