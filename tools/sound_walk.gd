extends SceneTree
## Hörprobe: spielt im echten Spiel Paletten und Türen durch und nimmt den fertigen Klang auf.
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

	var empty := Pallet.create()
	var full := Pallet.create(&"aepfel", Pallet.MAX_CRATES)
	for pallet: Pallet in [empty, full]:
		_game.add_child(pallet)
		pallet.global_position = Vector3(0, 0, 3.6)
		_mark("%s Palette: schieben, anstoßen, Gabel fährt ein, heben, absetzen, rammen" % ("Leere" if pallet == empty else "Volle"))
		for i in 130:
			PalletNoises.push(pallet, 1.5 * sin(PI * i / 130.0))
			await physics_frame
		await _wait(0.3)
		PalletNoises.bump(pallet, pallet.global_position, 1.0)
		await _wait(0.7)
		PalletNoises.enter(pallet, pallet.global_position, 1.0)
		await _wait(0.9)
		PalletNoises.lift(pallet)
		await _wait(1.2)
		PalletNoises.set_down(pallet, 0.4)
		await _wait(0.9)
		PalletNoises.ram(pallet, pallet.global_position, 3.0)
		await _wait(1.1)
		pallet.queue_free()
	var kinds := ["Stahltür", "Holztür", "Glastür"]
	var spot := _front(1.2) + Vector3.UP * 0.4
	for kind in 3:
		_mark("%s: Klinke, auf, Türschließer, zu" % kinds[kind])
		DoorNoises.open(_game, kind, spot)
		await _wait(0.9)
		var closer := Noises.loop(_game, &"door_closer")
		closer.global_position = spot
		Noises.set_level(closer, 1.0)
		await _wait(1.3)
		closer.queue_free()
		DoorNoises.shut(_game, kind, spot, 0.35)
		await _wait(0.9)
	var room: Rect2 = Entrance.AREAS[0]
	_place(Vector3(room.get_center().x, 0, room.get_center().y), 0.0)
	await _wait(0.3)
	HallSounds.passages.assign([_front(5.0) + Vector3.UP])
	await _wait(0.6)
	_mark("Im Gebäude, 5 m vor dem offenen Durchgang")
	await _wait(3.0)
	HallSounds.passages.clear()
	_mark("Ende")
	_recorder.finish()
	quit()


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
