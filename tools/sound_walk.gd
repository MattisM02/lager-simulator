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

	var hand := _front(0.8) + Vector3.UP * 0.5
	_mark("Hand-Ameise: Deichsel fassen, anfahren, mitgehen, anhalten, Deichsel loslassen")
	Noises.play(_game, &"tiller_grab", hand)
	await _wait(0.8)
	await _drive(&"hj_motor", &"hj_roll", 1.0, 0.7, 7.0, true)
	Noises.play(_game, &"brake", hand, -8.0)
	await _wait(0.5)
	Noises.play(_game, &"tiller_up", hand)
	await _wait(1.2)
	_mark("Hand-Ameise hebt und senkt")
	await _fork(&"hj_pump", &"sink", &"clank", -12.0, 1.0)
	_mark("Zum Vergleich die Ameise in Fahrt")
	await _drive(&"motor", &"roll", 1.0, 0.7, 3.0, false)
	await _wait(0.5)
	_mark("Lange Ameise: hebt die Schere, Anschlag, sanftes Ablassen")
	await _fork(&"tj_pump", &"tj_sink", &"tj_stop", -4.0, 0.95)
	_mark("Lange Ameise fährt leer")
	await _drive(&"motor", &"roll", 0.94, 0.65, 3.0, false)
	_mark("Lange Ameise fährt mit zwei Paletten, eine Fuge")
	var rattle := _loop(&"rattle", _front(2.0))
	Noises.set_level(rattle, 0.6)
	Noises.play(_game, &"joint", _front(2.0))
	Noises.play(_game, &"rattle_hit", _front(2.0))
	Noises.play(_game, &"bt_thud", _front(2.0), -10.0, 1.12)
	await _drive(&"motor", &"roll", 0.86, 1.0, 3.0, false)
	rattle.queue_free()
	await _wait(0.6)
	var feet := _front(0.4) + Vector3.DOWN * 0.6
	for one: Array in [["Sprung auf Beton, normal", &"land", 3.5, 0], ["Sprung aus großer Höhe", &"land", 7.5, 0],
			["Sprung auf eine Palette", &"land_wood", 3.5, 0], ["Sprung auf Metall", &"land_metal", 3.5, 0],
			["Sprung mit Ware auf den Armen", &"land", 3.5, 3]]:
		_mark(one[0])
		Noises.play(_game, &"jump", feet)
		await _wait(0.65)
		# Untergrund vorgegeben, sonst wie in LandNoises.land.
		var force := clampf((one[2] - LandNoises.QUIET) / (LandNoises.HARD - LandNoises.QUIET), 0.0, 1.0)
		Noises.play(_game, one[1], feet, lerpf(-10.0, 4.0, sqrt(force)), lerpf(1.08, 0.88, force))
		if one[2] > LandNoises.HEAVY:
			Noises.play(_game, &"land_heavy", feet)
		if one[3]:
			Noises.play(_game, &"land_load", feet + Vector3.UP, lerpf(-12.0, 1.0, sqrt(force)) + 1.5, 1.0)
		await _wait(1.1)
	_mark("Stärker gepackt, zum Vergleich mit früher: Einsturz, Treppe, Überladebrücke, Gabel des BT")
	Noises.play(_game, &"collapse", _front(4.0))
	await _wait(2.6)
	await _several([&"stair", &"stair", &"dock_plate_big", &"bt_fork"], _front(2.0), 0.7)
	_mark("Ende")
	_recorder.finish()
	quit()


## Anfahren, rollen, ausrollen; mit Schritten beim Mitgehen.
func _drive(motor: StringName, roll: StringName, pitch: float, loud: float, seconds: float, walks: bool) -> void:
	var hum := _loop(motor, _front(1.6))
	var wheels := _loop(roll, _front(1.6))
	var stride := 0.0
	for i in int(seconds * 20.0):
		var pace := minf(minf(i / 20.0, seconds - i / 20.0), 1.0)
		hum.pitch_scale = pitch * lerpf(0.35, 0.85, pace)
		wheels.pitch_scale = lerpf(0.72, 1.08, pace)
		Noises.set_level(hum, minf(pace * 4.0, 1.0) * 0.6)
		Noises.set_level(wheels, loud * pow(pace, 0.8))
		stride += pace * 1.6 / 20.0
		if walks and stride > VehicleSounds.STRIDE:
			stride = 0.0
			Noises.play(_game, &"step", _front(0.2) + Vector3.DOWN * 0.6, -2.0)
		await _wait(0.05)
	hum.queue_free()
	wheels.queue_free()


func _fork(pump: StringName, sink: StringName, stop: StringName, loud: float, pitch: float) -> void:
	for id: StringName in [pump, sink]:
		var noise := _loop(id, _front(1.6))
		noise.pitch_scale = pitch
		await _wait(1.8)
		noise.queue_free()
		Noises.play(_game, stop, _front(1.6), loud)
		await _wait(0.7)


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
