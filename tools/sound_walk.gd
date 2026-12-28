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

	var sounds: HallSounds = _game.get_node("HallSounds")
	_mark("Morgens: Licht geht an, die Halle ist leer, Schritte")
	sounds.daytime = &"morgen"
	sounds._fans = HallSounds.DAYTIMES[&"morgen"].air
	Noises.play(_game, &"lights_on", _front(9.0))
	await _wait(2.4)
	for i in 4:
		Noises.play(_game, &"step", _player.global_position)
		await _wait(0.5)
	_mark("Besprechung: Gemurmel, Zustimmung, kurzes Klatschen")
	var talk := _run_loop(&"meeting")
	await _wait(3.6)
	talk.queue_free()
	await _each([[&"agree", 1.3], [&"agree", 1.2], [&"clap_team", 2.2]])
	_mark("Betrieb: Die Halle füllt sich mit dem Personal")
	sounds.daytime = &"betrieb"
	_game.progress.owned[&"personal"] = Crew.NAMES.size()
	sounds._busy = 0.4
	await _wait(3.0)
	Noises.play(_game, &"far", _front(20.0))
	await _wait(3.5)
	_mark("Pausenklingel, es wird ruhiger")
	sounds.daytime = &"pause"
	Noises.play(_game, &"shift_bell", _front(14.0) + Vector3.UP * 3.0)
	await _wait(3.0)
	_mark("Ameise auf Ruf: Antwort, fährt allein heran, hält")
	Noises.play(_game, &"jack_answer", _front(10.0))
	await _wait(0.8)
	var jack := _run_loop(&"jack_drive")
	var begin: float = _recorder.seconds()
	while _recorder.seconds() < begin + 3.6:
		jack.global_position = _front(lerpf(10.0, 2.0, (_recorder.seconds() - begin) / 3.6)) + Vector3.RIGHT
		await process_frame
	jack.queue_free()
	await _ahead(&"jack_stop", 2.0, 1.0)
	_mark("Büro oben: Halle hinter Glas, Tastatur, Stuhl")
	sounds.process_mode = Node.PROCESS_MODE_DISABLED
	_hush(sounds)
	var office := _run_loop(&"office")
	await _wait(0.8)
	await _each([[&"typing", 2.0], [&"chair", 1.1], [&"typing", 1.7]])
	office.queue_free()
	_mark("Heimfahrt: im Auto, Blinker, dann Regen und Wischer")
	var ride := _surround(&"car_inside")
	await _wait(1.2)
	var blinker := _surround(&"blinker")
	await _wait(2.6)
	blinker.queue_free()
	_surround(&"rain_car")
	await _wait(1.0)
	_surround(&"wipers")
	await _wait(4.2)
	ride.stop()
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


func _hush(sounds: HallSounds) -> void:
	for child in sounds.get_children():
		if child is AudioStreamPlayer or child is AudioStreamPlayer3D:
			child.stop()


## Rings um den Hörer, ohne Ort.
func _surround(id: StringName) -> AudioStreamPlayer:
	var player := HallSounds._flat(id)
	player.volume_db = Noises.LOOPS[id].volume
	root.add_child(player)
	player.play()
	return player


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
