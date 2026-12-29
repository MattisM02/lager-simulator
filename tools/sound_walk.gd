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
	_mark("Räume: Lichtschalter an und aus, Kabinenriegel zu und auf")
	await _several([&"light_switch", &"light_switch", &"cubicle_bolt", &"cubicle_bolt"], spot, 0.7)
	_mark("Wasserspender")
	Noises.play(_game, &"water_cooler", spot)
	await _wait(4.0)
	_mark("Getränkeautomat")
	Noises.play(_game, &"vending", spot)
	await _wait(4.4)
	_mark("Kaffeemaschine")
	Noises.play(_game, &"coffee", spot)
	await _wait(6.0)
	_mark("Ameise lenken: Griff fassen, Daumen zurückfedern und einrasten (zweimal), Gabelknöpfe")
	var hand := _front(0.5) + Vector3.UP * 0.6
	await _several([&"hand_grip"], hand, 0.8)
	for i in 2:
		await _several([&"thumb_spring", &"thumb_click"], hand, 0.12)
		await _wait(0.5)
	await _several([&"fork_button", &"fork_button"], hand, 0.4)
	_mark("BT: Pedal treten und loslassen, Kurbel langsam und schnell")
	Noises.play(_game, &"bt_pedal", hand + Vector3.DOWN)
	await _wait(0.6)
	Noises.play(_game, &"bt_pedal", hand + Vector3.DOWN, -4.0, 1.12)
	await _wait(0.6)
	var crank := _loop(&"crank", hand)
	for turning: float in [0.3, 1.0]:
		Noises.set_level(crank, sqrt(turning))
		crank.pitch_scale = lerpf(0.8, 1.12, turning)
		await _wait(1.0)
	crank.queue_free()
	await _wait(0.4)
	_mark("Abgesprungen: leere Ameise rollt aus und bleibt stehen")
	var roll := _loop(&"roll", _front(3.0))
	for i in 24:
		var pace := 1.0 - i / 24.0
		Noises.set_level(roll, 0.7 * pow(pace, 0.8))
		roll.pitch_scale = lerpf(0.72, 1.08, pace)
		await _wait(0.1)
	roll.queue_free()
	Noises.play(_game, &"brake", _front(3.0))
	await _wait(1.0)
	_mark("Ladung kippelt in der Kurve, eine Kiste rutscht und fällt")
	var creak := _loop(&"load_sway", _front(2.5))
	for i in 24:
		Noises.set_level(creak, sin(PI * i / 24.0))
		creak.pitch_scale = lerpf(0.85, 1.1, sin(PI * i / 24.0))
		await _wait(0.1)
		if i == 14:
			Noises.play(_game, &"slide_carton", _front(2.5))
		if i == 18:
			Noises.play(_game, &"drop_carton", _front(2.5) + Vector3.DOWN)
	creak.queue_free()
	await _wait(0.8)
	_mark("Mitarbeiter: greift, drei Schritte mit Last, legt ab")
	var mate := _front(2.0)
	await _several([&"staff_grab"], mate, 0.7)
	for i in 3:
		Noises.play(_game, &"step", mate + Vector3.DOWN, -6.0, 0.96)
		Noises.play(_game, &"step_load", mate)
		await _wait(0.55)
	await _several([&"staff_put"], mate, 1.0)
	var clicks := Sounds.new()
	root.add_child(clicks)
	_mark("Auftrag: sechs Paletten bereitgestellt")
	for number in 6:
		clicks.pallet_ready(number + 1)
		await _wait(0.4)
	await _wait(0.5)
	_mark("Auftrag komplett, große Auszahlung")
	clicks.order_done(true)
	await _wait(2.3)
	_mark("Auftrag mit Mängeln, geringerer Betrag")
	clicks.order_done(false)
	await _wait(1.4)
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
