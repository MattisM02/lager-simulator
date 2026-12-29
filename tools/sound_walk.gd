extends SceneTree
## Hörprobe: spielt im echten Spiel die Geräusche der letzten Runde durch und nimmt den fertigen Klang auf.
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

	var spot := _front(1.4) + Vector3.UP * 0.4
	_mark("WC: Lüfter, Spülung, Hahn, Seife, Papiertuch, Händetrockner, Schritte auf Fliesen")
	var fan := _loop(&"wc_fan", spot + Vector3.UP)
	Noises.play(_game, &"flush", spot)
	await _wait(3.2)
	Noises.play(_game, &"tap_turn", spot)
	var tap := _loop(&"tap", spot)
	await _wait(0.6)
	Noises.play(_game, &"soap", spot)
	await _wait(1.0)
	tap.queue_free()
	await _several([&"tap_turn", &"paper_towel"], spot, 0.7)
	var dryer := _loop(&"hand_dryer", spot)
	await _wait(1.2)
	dryer.queue_free()
	Noises.play(_game, &"hand_dryer_stop", spot)
	await _wait(1.6)
	fan.queue_free()
	await _several([&"step_tile", &"step_tile", &"step_tile"], _front(0.2), 0.45)
	_mark("Umkleide: Spind auf, Kleiderbügel zweimal, Spind zu")
	await _several([&"locker_open", &"hanger", &"hanger", &"locker_close"], spot, 0.6)
	_mark("Rampe: Betontreppe, dann Ameise und BT über die Überladebrücke")
	await _several([&"step_concrete", &"step_concrete", &"step_concrete"], _front(0.2), 0.45)
	await _several([&"dock_plate", &"dock_plate"], _front(3.0), 0.55)
	await _several([&"dock_plate_big", &"dock_plate_big"], _front(3.0), 0.85)
	_mark("Skilltree: zweimal auswählen, kaufen, Zweig frei")
	var clicks := Sounds.new()
	root.add_child(clicks)
	for id: StringName in [&"pick", &"pick", &"learn", &"branch"]:
		clicks.play(id)
		await _wait(0.4 if id == &"pick" else 1.1)
	_mark("Matze: zweimal brummen, räuspern, seufzen, Schlüssel, Fuß tippt")
	await _several([&"matze_grumble", &"matze_grumble", &"matze_throat", &"matze_sigh", &"matze_keys", &"matze_tap"], spot, 1.25)
	_mark("Ende")
	_recorder.finish()
	quit()


func _several(ids: Array[StringName], at: Vector3, pause: float) -> void:
	for id in ids:
		Noises.play(_game, id, at)
		await _wait(pause)


func _loop(id: StringName, at: Vector3) -> SoundMix.Loop:
	var player := Noises.loop(_game, id)
	player.global_position = at
	Noises.set_level(player, 1.0)
	return player


func _front(metres: float) -> Vector3:
	var ahead := -_player.rig.camera.global_basis.z
	return _player.rig.camera.global_position + Vector3(ahead.x, 0, ahead.z).normalized() * metres + Vector3.DOWN


func _mark(text: String) -> void:
	print("%5.1f s  %s" % [_recorder.seconds(), text])


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _place(at: Vector3, yaw: float) -> void:
	_player.global_position = at
	_player.velocity = Vector3.ZERO
	_player.rig.yaw = yaw
	_player.rig.pitch = -0.1
