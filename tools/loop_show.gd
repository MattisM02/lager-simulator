extends SceneTree
## Der Weg zum neuen Teil im Spiel, Bild für Bild: goldener Auftrag, Fundkiste, Ziehung, Spind.
##   godot --path . --audio-driver Dummy --screen 1 --resolution 1600x900 -s res://tools/loop_show.gd -- <Ordner> [en]

var _folder := ""
var _game: Game
var _camera := Camera3D.new()


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	_folder = args[0]
	DirAccess.make_dir_recursive_absolute(_folder)
	_game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_game._saved = {}
	_game.may_save = false
	(_game.get_node("Player") as Player).capture_mouse = false
	root.add_child(_game)
	await create_timer(2.0).timeout
	if "en" in args:
		Words.use(1)
	var hud: Hud = _game.get_node("Hud")
	root.add_child(_camera)
	_camera.fov = 62.0
	_game.golden._pause = INF
	var job := _game.golden.call_in()
	job.begun = true
	_look(Vector3(Hall.outbound_lane(job.lane).end.x + 4.0, 2.0, Hall.outbound_lane(job.lane).get_center().y + 7.0), Vector3(Hall.outbound_lane(job.lane).get_center().x, 4.0, -10.9))
	await _shoot("1_auftrag", 1.2)
	var machine: LuckyMachine
	for thing in get_nodes_in_group(Usable.GROUP):
		if thing is LuckyMachine:
			machine = thing
	_look(machine.to_global(Vector3(0.25, 1.62, 2.0)), machine.to_global(Vector3(0, 0.85, 0)))
	_game.player.global_position = machine.to_global(Vector3(0, 0, 2.4))
	await _shoot("2_fundkiste", 6.0)
	_game.wardrobe.earn(Wearables.LIST.size())
	machine.use(_game.player)
	await _shoot("3_chancen", 0.6)
	# Fürs Bild fehlt nur noch dieses eine Teil.
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("gewinnt="):
			var all: Array[StringName] = []
			all.assign(Wearables.LIST.keys().filter(func(id: StringName) -> bool: return String(id) != arg.get_slice("=", 1)))
			_game.wardrobe.owned = all
	hud._draw.proceed()
	await _shoot("4_band", 0.8)
	await _shoot("5_gewonnen", 4.5)
	hud._draw.close()
	while _game.wardrobe.owned.size() < 10:
		_game.wardrobe.pull(_game.rng)
	for id in _game.wardrobe.owned:
		_game.wardrobe.put_on(id)
	_game.day.locker_used.emit()
	await _shoot("6_spind", 1.5)
	hud._wardrobe._choose_slot(&"ohr")
	await _shoot("6_ohr", 1.2)
	hud._wardrobe.turn_to(WardrobeView.Page.FACE)
	await _shoot("7_gesicht", 0.9)
	hud._wardrobe.turn_to(WardrobeView.Page.FORM)
	await _shoot("7_form", 0.9)
	hud._wardrobe.turn_to(WardrobeView.Page.BODY)
	await _shoot("8_koerper", 0.9)
	hud._wardrobe.close()
	quit()


func _look(from: Vector3, to: Vector3) -> void:
	_camera.look_at_from_position(from, to)
	_camera.make_current()


func _shoot(title: String, wait: float) -> void:
	await create_timer(wait).timeout
	_camera.make_current()
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(_folder.path_join(title + ".jpg"), 0.9)
