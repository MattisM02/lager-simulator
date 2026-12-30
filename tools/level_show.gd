extends SceneTree
## Bilder der Lagerstufen: verdient am Tag, gefeiert am Auto, neu im Ausbau am Morgen.
## godot --path . -s res://tools/level_show.gd -- ordner [en] [gross] [film]
## Verdient fünf Stufen; der Laden dazwischen zeigt, was erst morgen frei ist.
## Mit film ohne Halt hintereinander, für --write-movie.

var _game: Game
var _folder := ""
var _film := false


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_folder = args[0]
	_film = "film" in args
	if "en" in args:
		Settings.change(&"sprache", 1)
	if "gross" in args:
		Settings.change(&"groesse", 2)
	_game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	(_game.get_node("Player") as Player).capture_mouse = false
	root.add_child(_game)
	for i in 300:
		await process_frame
		if not _game.curtained:
			break
	var hud: Hud = _game.get_node("Hud")
	var day := _game.day
	var progress := _game.progress
	day.tour.skip()
	day.arrive()
	day.changed = true
	_game.player.dress(true)
	day.phase = Day.Phase.WORK
	day.minutes = 15 * 60
	progress.owned[&"gang"] = 1
	progress.owned[&"vertraege"] = 1
	_game.player.global_position = Vector3(0, 0, 6)
	_game.player.reset_physics_interpolation()
	hud.show()
	await _wait(2.0)
	for part in 4 if _film else 8:
		progress.add_xp(roundi(progress.xp_needed(progress.reached_level()) * 0.7))
		await _wait(0.7 if _film else 0.42)
		if part == 1:
			await _shoot("tag_leuchtet")
	await _wait(1.6)
	await _shoot("tag")
	if not _film:
		hud._shop.open()
		await _wait(0.8)
		hud._shop._skills.tree.choose(&"tor")
		await _wait(0.8)
		await _shoot("ab_morgen")
		hud._shop._show_page(Shop.STAFF)
		await _wait(0.5)
		await _shoot("ab_morgen_personal")
		hud._shop.close()
	day.phase = Day.Phase.EVENING
	day._go_home()
	await _wait(0.6)
	await _shoot("auto_1")
	await _wait(1.6)
	await _shoot("auto_2")
	if _film:
		while hud._day.parade and hud._day.parade._at < hud._day.parade._feast.steps.size():
			await process_frame
		await _wait(2.6)
	hud._day.parade.press()
	await _wait(0.5)
	await _shoot("auto_ende")
	if hud._day.parade:
		hud._day.parade.press()
	hud._day.drive.pedals = Vector2(0.8, 0)
	await _wait(4.0)
	if _film:
		quit()
		return
	hud._day.drive._finish(false)
	await _wait(1.5)
	await _shoot("bilanz")
	hud._day.proceed()
	await _wait(2.0)
	_game.day.phase = Day.Phase.WORK
	hud._shop.open()
	await _wait(1.0)
	await _shoot("ausbau")
	hud._shop._show_page(Shop.HALL)
	await _wait(0.6)
	await _shoot("halle")
	hud._shop._show_page(Shop.STAFF)
	await _wait(0.6)
	await _shoot("personal")
	quit()


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _shoot(name: String) -> void:
	if _film:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_folder.path_join(name + ".png"))
