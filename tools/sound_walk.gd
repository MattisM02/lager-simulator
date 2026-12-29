extends SceneTree
## Hörprobe: lässt im echten Spiel Packungen fallen und einen Stapel einstürzen und nimmt den fertigen Klang auf.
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

	_mark("Je Material: abgesetzt, gefallen, hart aufgeprallt")
	for good: Array in [[&"kiste", "Obstkiste"], [&"chips", "Karton"], [&"rotwein", "Wein im Karton"], [&"wasserkasten", "Getränkekasten"],
			[&"wasser", "Sechserpack Wasser"], [&"mais", "Dosen"], [&"katzenstreu", "Sack"], [&"spaghetti", "Folienpack"]]:
		print("  %5.1f s  %s (%s)" % [_recorder.seconds(), good[1], PackNoises.material(good[0])])
		for speed: float in [0.5, 1.9, 5.5]:
			PackNoises.hit(_game, good[0], _front(1.8), speed)
			await _wait(0.52)
	_mark("Karton rutscht, dann Kunststoffkiste")
	for good: StringName in [&"chips", &"kiste"]:
		for i in 60:
			PackNoises.slide(_game, good, _front(1.8), 2.0 * (1.0 - i / 60.0))
			await physics_frame
	_mark("Stapel wankt immer stärker und stürzt ein, 3 m entfernt")
	var goods: Array[StringName] = []
	for i in 30:
		goods.append([&"chips", &"rotwein", &"mais", &"wasser"][i % 4])
	for i in 200:
		PackNoises.wobble(_game, _front(3.0) + Vector3.UP, i / 200.0)
		await physics_frame
	PackNoises.collapse(_game, _front(3.0), goods)
	await _wait(3.0)
	var far := Vector3(-20, 0, -14)
	_place(Vector3(18, 0, _game.hall.south - 4.0), 0.0)
	await _wait(0.4)
	_mark("Derselbe Einsturz am anderen Ende der Halle, %d m entfernt" % roundi(_player.global_position.distance_to(far)))
	PackNoises.collapse(_game, far, goods)
	await _wait(3.2)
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
