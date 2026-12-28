extends SceneTree
## Lässt ein Rauschen einmal um den Hörer kreisen, dann Umgebung und einen Bedienton klingen, und schreibt alle Kanäle mit.
## Der Filmschreiber von Godot mischt dabei in der eingestellten Anordnung, auch ohne passendes Gerät. In override.cfg:
##   [editor]
##   movie_writer/speaker_mode=3   (0 Stereo, 2 5.1, 3 7.1)
##   godot --path . --write-movie <Datei.avi> --fixed-fps 60 --resolution 160x90 -s res://tools/speaker_check.gd -- <Datei.wav>
## Zu hören ist dabei nichts.

const ROUND := 8.0

var _recorder: Node


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	# Das Bild interessiert nicht, winzig geht es schneller.
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var game: Game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	(game.get_node("Player") as Player).capture_mouse = false
	root.add_child(game)
	for bus in AudioServer.bus_count:
		AudioServer.set_bus_volume_db(bus, 0.0)
	AudioServer.set_bus_mute(0, false)
	var hall: HallSounds = game.get_node("HallSounds")
	hall._wait = INF
	hall._call_wait = INF
	game.weather._left = INF
	await create_timer(1.5).timeout
	_recorder = (load("res://tools/channel_recorder.gd") as GDScript).new(OS.get_cmdline_user_args()[0])
	root.add_child(_recorder)
	print("Lautsprecher: %d" % AudioServer.get_speaker_mode())
	hall.process_mode = Node.PROCESS_MODE_DISABLED
	for child in hall.get_children():
		if child is AudioStreamPlayer or child is AudioStreamPlayer3D:
			child.stop()
	var camera := get_root().get_camera_3d()
	var tone := Noises.loop(game, &"scrub_vac")
	Noises.set_level(tone, 1.0)
	await _at("Kreis")
	for i in int(ROUND * 60):
		var angle := TAU * i / (ROUND * 60)
		tone.global_position = camera.global_position + camera.global_basis * (Vector3(sin(angle), 0, -cos(angle)) * 2.0)
		await process_frame
	tone.queue_free()
	await _at("Pause")
	hall.process_mode = Node.PROCESS_MODE_INHERIT
	game.weather.rain = 1.0
	await _at("Umgebung")
	await create_timer(3.0).timeout
	hall.process_mode = Node.PROCESS_MODE_DISABLED
	for child in hall.get_children():
		if child is AudioStreamPlayer or child is AudioStreamPlayer3D:
			child.stop()
	await _at("Bedienton")
	((game.get_node("Hud") as Hud)._sounds as Sounds).play(&"goal")
	await create_timer(2.0).timeout
	await _at("Hall")
	Noises._start(game, &"collapse", camera.global_position + Vector3(0, 0, 5), 0.0, 1.0, &"Halle")
	await create_timer(3.0).timeout
	await _at("Ende")
	_recorder.finish()
	quit()


func _at(part: String) -> void:
	await create_timer(0.3).timeout
	print("Marke %s %.3f" % [part, _recorder.seconds()])
