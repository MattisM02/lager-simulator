extends SceneTree
## Keni auf der Bank vor dem Eingang: Podest, Gesicht, Zug an der Zigarette, Gruß aus den eigenen Augen, Trikot von hinten:
##   godot --path . --audio-driver Dummy --screen 1 --resolution 1600x900 -s res://tools/keni_show.gd -- <Ordner>

var _folder := ""
var _camera := Camera3D.new()


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	_folder = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(_folder)
	var game: Game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	var player: Player = game.get_node("Player")
	await _wait(1.0)
	var keni: Keni = game.entrance.get_node("Keni")
	var at := keni.global_position
	keni._next = 99.0
	print("Rauch: ", keni._smoke.global_basis.get_scale(), " ", keni._breath.emitting, " ", keni._smoke.global_position - at)
	player.global_position = at + Vector3(-0.2, 0.02, -1.5)
	player.rig.yaw = PI
	player.rig.pitch = -0.35
	await _wait(1.0)
	await _own("vorher")
	print("Hinweis: „%s“" % game.day.offer())
	player.interact()
	await _wait(0.6)
	await _own("gruss")
	print("Hand: %s  Nicken: %s" % [player._avatar.is_greeting(), keni.is_nodding()])
	await _wait(3.0)
	player.global_position = at + Vector3(-9.0, -3.0, 5.0)
	root.add_child(_camera)
	_camera.make_current()
	var back := Avatar.new()
	back.outfit = Keni.LOOK
	back.position = at + Vector3(-1.9, 0, -1.6)
	back.rotation.y = 0.5
	game.add_child(back)
	await _shoot("stehend_hinten", at + Vector3(-1.2, 1.5, 0.4), at + Vector3(-1.9, 1.05, -1.6), 50.0, back)
	await _shoot("stehend_vorn", at + Vector3(-2.6, 1.5, -3.1), at + Vector3(-1.9, 1.05, -1.6), 60.0, back)
	back.queue_free()
	await _shoot("podest", at + Vector3(-6.5, 1.6, 2.8), at + Vector3(0, 0.6, -1.0), 50.0)
	await _shoot("oben", at + Vector3(-3.6, 2.2, -2.2), at + Vector3(0.2, 0.5, -0.2), 55.0)
	await _shoot("vorn", at + Vector3(-0.4, 1.35, -2.4), at + Vector3(0, 0.75, 0), 40.0)
	await _shoot("seite", at + Vector3(-2.2, 1.2, -0.7), at + Vector3(0, 0.65, -0.1), 40.0)
	await _shoot("gesicht", at + Vector3(0.05, 1.3, -0.7), at + Vector3(0, 1.18, 0.1), 26.0)
	await _shoot("ohr", at + Vector3(-0.75, 1.3, -0.35), at + Vector3(0, 1.18, 0.1), 26.0)
	await _shoot("arm_seite", at + Vector3(-1.7, 1.15, -0.55), at + Vector3(-0.2, 0.85, 0), 38.0)
	await _shoot("arm_nah", at + Vector3(-1.15, 1.05, -0.5), at + Vector3(-0.4, 0.82, 0.12), 34.0)
	await _shoot("arm_hinten", at + Vector3(-1.3, 0.98, 0.12), at + Vector3(-0.4, 0.82, 0.12), 46.0)
	keni._gaze = Vector2(0.06, 0.0)
	keni._gaze_for = 9.0
	await _shoot("gesicht_vorn", at + Vector3(0.08, 1.33, -0.62), at + Vector3(0.0, 1.27, 0.1), 26.0)
	await _shoot("asche_oben", at + Vector3(0.35, 2.5, -0.45), at + Vector3(0.35, 0.0, -0.1), 50.0)
	await _shoot("asche_vorn", at + Vector3(0.35, 1.1, -2.2), at + Vector3(0.35, 0.55, 0), 42.0)
	await _shoot("asche_nah", at + Vector3(0.75, 1.35, -0.75), at + Vector3(0.75, 0.85, -0.2), 40.0)
	keni._next = 0.0
	await _wait(0.1)
	await _wait(1.0)
	await _shoot("zug", at + Vector3(0.5, 1.35, -0.9), at + Vector3(0, 1.15, 0), 32.0, null, 0.0)
	await _shoot("zug_vorn", at + Vector3(-0.3, 1.3, -1.0), at + Vector3(0, 1.15, 0), 32.0, null, 0.0)
	await _wait(2.6)
	await _shoot("rauch", at + Vector3(1.0, 1.4, -1.6), at + Vector3(0, 1.05, -0.2), 50.0, null, 0.0)
	quit()


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _own(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_folder.path_join(name + ".png"))


func _shoot(name: String, from: Vector3, to: Vector3, fov: float, standing: Avatar = null, settle := 0.6) -> void:
	_camera.make_current()
	_camera.fov = fov
	_camera.look_at_from_position(from, to)
	var until := Time.get_ticks_msec() + settle * 1000.0
	while true:
		if standing:
			standing.stand(&"")
			standing.update(null, 0.0, false, 0.0, false)
		await process_frame
		if Time.get_ticks_msec() >= until:
			break
	await _own(name)
