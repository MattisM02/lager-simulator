extends SceneTree
## Stellt typische Spielsituationen nach und fotografiert sie (braucht ein Fenster):
##   godot --path . --audio-driver Dummy --screen 1 -s res://tools/tour.gd -- <Ordner>

var _game: Game
var _player: Player
var _folder := ""


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	# Bricht ein Schritt ab, soll das Fenster trotzdem zugehen.
	create_timer(50.0).timeout.connect(quit.bind(1))
	_folder = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(_folder)
	_game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_player = _game.get_node("Player")
	_player.capture_mouse = false
	root.add_child(_game)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var vehicles := get_nodes_in_group("vehicles")
	var jack: Vehicle = vehicles[0]
	var lift: Vehicle = vehicles[1]
	var bike: Vehicle = vehicles[2]
	await _wait(1.0)

	await _view(Vector3(0, 0, 9), 0.35, -0.05, 0.0, "01_zu_fuss_ich")
	await _view(Vector3(-13.6, 0, 4.4), 0.3, -0.15, 0.22, "02_zu_fuss_dritte_person")

	_player.carried.assign([&"aepfel", &"gurken"])
	_player._show_carried()
	await _view(Vector3(-13.6, 0, 4.4), 2.6, -0.1, 0.13, "02b_kiste_tragen")
	_player.carried.clear()
	_player._show_carried()
	var fruit := Pallet.create()
	for good: StringName in [&"gurken", &"gurken", &"gurken", &"gurken", &"aepfel", &"nektarinen", &"zitronen", &"gurken"]:
		fruit.crates.append(good)
	fruit.position = Vector3(5, 0, 5)
	_game.add_child(fruit)
	await _view(Vector3(5, 0, 6.35), 0.0, -0.95, 0.0, "02a_ware")
	fruit.free()
	await _view(Vector3(17.2, 0, -12.5), 0.35, -0.04, 0.0, "02c_ladetor")
	await _view(Vector3(3, 0, -40), PI + 0.5, 0.02, 0.0, "02d_hof")
	await _view(Vector3(8.5, 0, -38.5), -2.45, -0.02, 0.0, "02e_lkw")
	jack.grab(Pallet.create())
	for good: StringName in [&"aepfel", &"aepfel", &"gurken", &"gurken", &"zitronen", &"nektarinen"]:
		jack.load_pallet.add_crate(good)
	_put(jack, Vector3(-5, 0, 0), 0.5)
	_player.enter(jack)
	await _drive(0.4, "03_bt_ich", 0.0, 0.0, -0.25)
	await _drive(0.6, "04_bt_dritte_person", 0.2, 0.5, -0.25)
	_stop()

	_put(lift, Vector3(-15.2, 0, -12.7), 0.0)
	var pallet := Pallet.create(&"gurken", 20)
	lift.grab(pallet)
	_put(lift, Vector3(-13.12, 0, 4.2), 0.0)
	lift.fork_height = 2.25
	lift.fork.position.y = 2.25
	_player.enter(lift)
	await _drive(0.0, "05_stapler_ich", 0.0, 0.0, 0.12)
	await _drive(0.0, "06_stapler_dritte_person", 0.27, 0.7, -0.1)
	_stop()

	_put(bike, Vector3(9.5, 0, 3), 0.0)
	_player.enter(bike)
	await _drive(1.6, "07_fahrrad_dritte_person", 0.18, 0.6, -0.15, 0.5)
	await _drive(0.2, "08_fahrrad_ich", 0.0, 0.0, -0.35)
	_stop()

	_player.global_position = Vector3(0, 0, 2)
	_player.rig.yaw = 0.0
	_player.rig.zoom_target = 0.2
	await _wait(1.2)
	# Erst messen (ohne Bilder zu speichern), dann fotografieren.
	for way: String in ["hinauf", "hinunter"]:
		_player.rig.toggle_plan()
		var slowest := 0.0
		var last := Time.get_ticks_usec()
		var end := last + 2000000
		while last < end:
			await process_frame
			var now := Time.get_ticks_usec()
			slowest = maxf(slowest, (now - last) / 1000.0)
			last = now
		print("Übergang %s: längstes Bild %.1f ms" % [way, slowest])
	_player.rig.toggle_plan()
	await _wait(0.45)
	await _shot("09_uebergang")
	await _wait(2.0)
	await _shot("10_planung")
	# Leistung in 1440p je Grafikstufe, Blick quer durch die Halle.
	_player.rig.toggle_plan()
	_player.global_position = Vector3(6, 0, 9)
	_player.rig.yaw = 0.9
	_player.rig.pitch = -0.1
	root.size = Vector2i(2560, 1440)
	for quality in Game.Quality.size():
		_game.set_quality(quality)
		await _wait(1.0)
		var frames := Engine.get_frames_drawn()
		await _wait(1.0)
		if quality == Game.Quality.LOW:
			await _shot("11_grafik_niedrig")
		print("1440p Stufe %d: %d FPS" % [quality, Engine.get_frames_drawn() - frames])
	quit()


func _view(at: Vector3, yaw: float, pitch: float, zoom: float, file: String) -> void:
	_player.global_position = at
	_player.rig.yaw = yaw
	_player.rig.pitch = pitch
	_player.rig.zoom_target = zoom
	await _wait(1.5)
	await _shot(file)


func _drive(seconds: float, file: String, zoom: float, yaw: float, pitch: float, turn := 0.0) -> void:
	_player.rig.zoom_target = zoom
	_player.rig.zoom = zoom
	_press("move_forward", seconds > 0.0)
	_press("move_left", turn > 0.0)
	var left := seconds
	while left > 0.0:
		await process_frame
		left -= root.get_process_delta_time()
	_player.rig.yaw = yaw
	_player.rig.pitch = pitch
	if seconds == 0.0:
		await _wait(0.8)
	else:
		await _wait(0.1)
	await _shot(file)
	_press("move_forward", false)
	_press("move_left", false)


func _press(action: String, pressed: bool) -> void:
	if pressed:
		Input.action_press(action)
	else:
		Input.action_release(action)


func _stop() -> void:
	_player.vehicle.speed = 0.0
	_player.leave()


func _put(vehicle: Vehicle, at: Vector3, yaw: float) -> void:
	vehicle.speed = 0.0
	vehicle.global_transform = Transform3D(Basis(Vector3.UP, yaw), at)
	vehicle.reset_physics_interpolation()


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _shot(file: String) -> void:
	await RenderingServer.frame_post_draw
	var error := root.get_texture().get_image().save_png(_folder.path_join(file + ".png"))
	print("%s %s  %d FPS" % [file, error_string(error), Engine.get_frames_per_second()])
