extends SceneTree
## Fotografiert den Prüfplatz in seinen Zuständen (braucht ein Fenster):
##   godot --path . --audio-driver Dummy --screen 1 -s res://tools/inspection_tour.gd -- <Ordner> [Rang]

var _game: Game
var _player: Player
var _bay: InspectionBay
var _panel: InspectionPanel
var _folder := ""


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	# Bricht ein Schritt ab, soll das Fenster trotzdem zugehen.
	create_timer(80.0).timeout.connect(quit.bind(1))
	var args := OS.get_cmdline_user_args()
	_folder = args[0]
	var rank := int(args[1]) if args.size() > 1 else 4
	DirAccess.make_dir_recursive_absolute(_folder)
	_game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_player = _game.get_node("Player")
	_player.capture_mouse = false
	root.add_child(_game)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	_bay = _game.bay
	_panel = _game.get_children().filter(func(node: Node) -> bool: return node is Hud)[0]._inspection
	_bay.rng.seed = 11
	_game.career.points = int(Inspection.RANKS[rank - 1].points)
	_game.career.shifts = 3
	_game.career.best_points = 870
	_game.career.best_streak = 4
	if rank >= Inspection.SCANNER_RANK:
		_game.career.loot.assign(["Goldbarren", "ein Leguan", "Trüffel", "Spielkonsolen"])
	await _wait(1.5)

	await _view(Vector3(-6.0, 0, -8.6), 0.05, -0.12, "01_pruefplatz")
	await _view(Vector3(-4.1, 0, -11.3), 0.0, -0.1, "02_am_pult")
	_bay.desk_used.emit()
	await _wait(0.6)
	await _shot("03_pultfenster")
	_bay.start_shift()
	_panel._close()
	_bay.shift.set_goal(&"tempo")
	_panel._on_shift_started()
	_bay._lessons.assign([[&"fehlmenge"], [&"schmuggel"] if rank >= Inspection.SCANNER_RANK else [&"papiere_menge"], []])
	# Die erste mit einer faulen Kiste ganz oben, damit man die Ware sieht.
	var first := Inspection.generate(_bay.rng, rank, 1, 69, [&"faul", &"fremd"])
	first.flaws[first.crates.size() - 1] = &"faul"
	_bay.next_delivery = first
	await _arrival()
	await _view(Vector3(-4.6, 0, -12.2), 0.75, -0.28, "04_lieferung")
	var spoiled := _bay.delivery.flaws.rfind(&"faul")
	var out := CheckedPallet.outside(spoiled)
	var crate := _bay.pallet.to_global(_bay.pallet.place(spoiled).origin + Vector3(out.x * 0.19, 0.12, 0))
	await _look(crate, Vector3(out.x * 1.25, 0, out.y * 0.5), "05_faule_kiste")
	_bay.use()
	await _wait(0.3)
	await _shot("05b_gesperrt")
	var low := _bay.delivery.flaws.find(&"faul")
	if low != spoiled:
		out = CheckedPallet.outside(low)
		await _look(_bay.pallet.to_global(_bay.pallet.place(low).origin + Vector3(out.x * 0.19, 0.12, 0)), Vector3(out.x * 1.25, 0, out.y * 0.5), "05c_faul_unten")
	await _look(_bay.pallet.to_global(Vector3(0.1, 0.7, 0.6)), Vector3(0.3, 0, 1.5), "06_palettenschein")
	_bay.toggle_flag(&"menge")
	_bay.stamp(false)
	await _wait(0.5)
	await _view(Vector3(-4.6, 0, -12.2), 0.75, -0.28, "07_urteil", 0.3)
	await _arrival()
	_bay.delivery.express = true
	_panel._on_arrived(_bay.delivery)
	_bay.shift.clock = Inspection.par_time(rank) * 0.6
	await _view(Vector3(-8.0, 0, -12.6), -0.75, -0.3, "08_fehlmenge_eilt")
	_bay.toggle_flag(&"menge")
	if rank >= 2:
		_bay.toggle_flag(&"gewicht")
	_bay.stamp(false)
	await _wait(0.6)
	await _shot("09_richtig")
	await _arrival()
	if rank >= Inspection.SCANNER_RANK:
		var hidden := _bay.delivery.flaws.find(&"schmuggel")
		out = CheckedPallet.outside(hidden)
		crate = _bay.pallet.to_global(_bay.pallet.place(hidden).origin + Vector3(out.x * 0.19, 0.12, 0))
		await _look(crate, Vector3(out.x * 1.3, 0, out.y * 0.4), "10_durchleuchtet")
	_player.rig.toggle_plan()
	await _wait(2.5)
	_game.look_at_spot(InspectionBay.SPOT)
	await _wait(1.2)
	await _shot("11_planung")
	_player.rig.toggle_plan()
	await _wait(1.5)
	_bay.shift.points = 1620
	_bay.shift.set_goal(&"funde")
	_bay.shift.goal_done = true
	_bay.shift.checked = 8
	_bay.shift.right = 7
	_bay.shift.found = 5
	_bay.shift.errors = 1
	_bay.shift.best_streak = 5
	_bay.end_shift()
	await _wait(1.0)
	await _shot("12_bericht")
	_panel._close()
	await _view(Vector3(-6.3, 0, -25.5), PI, -0.02, "13_von_aussen")
	quit()


func _arrival() -> void:
	while _bay.state != InspectionBay.State.CHECKING:
		await physics_frame
	await _wait(0.9)


func _view(at: Vector3, yaw: float, pitch: float, file: String, wait := 1.2) -> void:
	_player.global_position = at
	_player.rig.yaw = yaw
	_player.rig.pitch = pitch
	_player.rig.zoom_target = 0.0
	await _wait(wait)
	await _shot(file)


## Stellt die Figur `offset` neben den Punkt, richtet den Blick darauf und fotografiert.
func _look(point: Vector3, offset: Vector3, file: String) -> void:
	_player.global_position = Vector3(point.x, 0.02, point.z) + offset
	var to := point - _player.global_position - Vector3.UP * Player.EYE_HEIGHT
	_player.rig.yaw = atan2(-to.x, -to.z)
	_player.rig.pitch = atan2(to.y, Vector2(to.x, to.z).length())
	await _wait(1.0)
	await _shot(file)


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _shot(file: String) -> void:
	await RenderingServer.frame_post_draw
	var error := root.get_texture().get_image().save_jpg(_folder.path_join(file + ".jpg"), 0.88)
	print("%s %s  %d FPS" % [file, error_string(error), Engine.get_frames_per_second()])
