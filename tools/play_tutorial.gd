extends "res://tools/play_day.gd"
## Spielt den Rundgang mit Matze durch, nur nach den Anzeigen, und schreibt mit, was er wann sagt und wie weit er weg ist.
##   godot --path . --audio-driver Dummy --screen 1 --fixed-fps 60 -s res://tools/play_tutorial.gd -- <Ordner> [pad] [en] [saat=3] [typ=normal] [traege] [nah]
## traege: bleibt bei jedem Schritt erst 25 Sekunden stehen. nah: dazu je Satz ein Bild von Matze aus der Nähe.
## Mit --headless ohne Bilder. Endet mit 0, wenn er bis zum Schluss geführt hat.

const MOST := 60 * 60 * 8
var _said := ""
var _step := -2
var _lazy := 0
## Bilder, in denen er dicht vor der Kamera steht, und der kleinste Abstand dabei.
var _in_view := 0
var _closest := INF
var _left := 0.0


## Auf dem Parkplatz und seiner Treppe führt der Wegweiser selbst, das Raster der Halle kennt sie nicht.
func _next_point(to: Vector3) -> Vector3:
	var at := _player.global_position
	return to if Entrance.PIT.grow(0.3).has_point(Vector2(at.x, at.z)) else super(to)


func _run() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	_folder = args[0]
	_pad = "pad" in args
	DirAccess.make_dir_recursive_absolute(_folder)
	if "en" in args:
		Settings.change(&"sprache", 1)
	_game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_player = _game.get_node("Player")
	_player.capture_mouse = false
	root.add_child(_game)
	_hud = _game.get_node("Hud")
	for arg in args:
		if arg.begins_with("saat="):
			_seed = int(arg.get_slice("=", 1))
			seed(_seed)
			_game.rng.seed = _seed
			_game.orders.clear()
			_game._order_count = 0
			for i in 2:
				_game._new_order()
		elif arg.begins_with("typ="):
			_type = TYPES[arg.get_slice("=", 1)]
	var tour := _game.day.tour
	_game.day.arrive()
	tour.start()
	print("Aufträge: %s" % [_game.orders.map(func(order: Order) -> Dictionary: return order.lines)])
	_game.paid.connect(func(amount: int, _at: Vector3, _by_hand: bool) -> void: print("%5.1f s  Lohn %d €, Rest der Frist %.0f s" % [_frame / 60.0, amount, _left]))
	for i in 60:
		await physics_frame
	_most = 0
	while tour.is_on() and _frame < MOST:
		_frame += 1
		_left = _game.rush_order().rush if _game.rush_order() else 0.0
		if tour.step != _step:
			_step = tour.step
			print("%5.1f s  === %s, Matze bei %s" % [_frame / 60.0, Tutorial.STEPS[_step].id, tour.matze.position.snappedf(0.1)])
			_lazy = 60 * 25 if "traege" in args else 0
		await _listen_to(tour.matze, "nah" in args)
		_watch_view(tour.matze)
		if _step >= 0 and Tutorial.STEPS[_step].id == &"verladen" and _frame % 600 == 0 and _player.vehicle:
			print("%5.1f s  Ameise bei %s, Drehung %.0f°, Matze %s" % [_frame / 60.0, _player.vehicle.global_position.snappedf(0.1), rad_to_deg(_player.vehicle.global_rotation.y), tour.matze.position.snappedf(0.1)])
		_lazy -= 1
		if _lazy > 0:
			_move(&"")
		elif _hud._shop.is_open and not tour.sells():
			_press -= 1
			if _press == 0:
				_release()
			if _frame % 60 == 0:
				_tap("Escape", 3)
		elif not _buy_aisle():
			_play()
		await _note()
		await physics_frame
	_release()
	print("%s nach %.0f s, Konto %s" % ["GESCHAFFT" if not tour.is_on() else "NICHT GESCHAFFT", _frame / 60.0, Ui.euro(_game.money)])
	print("Matze dicht im Bild: %.1f s, nächster Abstand %.1f m" % [_in_view / 60.0, _closest])
	if tour.is_on():
		_tell_around()
	for i in 200:
		await _listen_to(tour.matze, "nah" in args)
		await physics_frame
	quit(1 if tour.is_on() else 0)


## Vor Gang 1: absteigen, hingehen, die angezeigte Taste, im Hallenplan bestätigen.
func _buy_aisle() -> bool:
	if not _game.day.tour.sells():
		return false
	_press -= 1
	if _press > 0:
		return true
	_release()
	if _hud._shop.is_open:
		if _frame % 40 == 0:
			_tap("E", 3)
	elif _player.vehicle:
		if absf(_player.vehicle.speed) > 0.2:
			_move(&"brake")
		elif _frame % 20 == 0:
			_tap("E", 3)
	elif _frame % 20 == 0 and "Gang 1" in _hud._prompt_text.text:
		_move(&"")
		_tap(_hud._prompt_key.text, 3)
	else:
		var step := _game.day.way()
		step.sign = DAY_SIGNS[0]
		_walk(step)
	return true


func _listen_to(matze: Matze, near: bool) -> void:
	var text: String = matze._speech._text.text if matze._speech else ""
	if text == _said:
		return
	_said = text
	print("%5.1f s      MATZE (%.1f m): %s" % [_frame / 60.0, matze.global_position.distance_to(_player.global_position), text.replace("\n", " / ")])
	if DisplayServer.get_name() == "headless":
		return
	for i in 14:
		await physics_frame
	await RenderingServer.frame_post_draw
	_shots += 1
	root.get_texture().get_image().save_png(_folder.path_join("%02d_%s.png" % [_shots, Tutorial.STEPS[maxi(_step, 0)].id]))
	if not near:
		return
	var eye := Camera3D.new()
	eye.fov = 55
	_game.add_child(eye)
	var before := root.get_viewport().get_camera_3d()
	eye.look_at_from_position(matze.global_position + (Vector3(0.7, 0, -2.4)).rotated(Vector3.UP, matze.rotation.y) + Vector3.UP * 1.7, matze.global_position + Vector3.UP * 1.45)
	eye.make_current()
	for i in 3:
		await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_folder.path_join("%02d_%s_nah.png" % [_shots, Tutorial.STEPS[maxi(_step, 0)].id]))
	before.make_current()
	eye.queue_free()


func _watch_view(matze: Matze) -> void:
	if matze == null or _player.vehicle:
		return
	var way := (matze.global_position - _player.global_position) * Vector3(1, 0, 1)
	_closest = minf(_closest, way.length())
	if way.length() < 1.6 and way.normalized().dot(Vector3.FORWARD.rotated(Vector3.UP, _player.rig.yaw)) > 0.8:
		_in_view += 1
		if _in_view % 20 == 1:
			print("%5.1f s  dicht im Bild: %.1f m, Schritt %s" % [_frame / 60.0, way.length(), Tutorial.STEPS[maxi(_step, 0)].id])
