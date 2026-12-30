extends SceneTree
## Bilder vom Feierabend: verdient am Tag, gezeigt am Auto, neu im Ausbau am Morgen.
## godot --path . -s res://tools/level_show.gd -- ordner [en] [gross] [ruhig|minus] [stufe0|stufe1|stufe2] [film]
## Verdient fünf Stufen, mit ruhig keine, mit minus kostet der Tag mehr, als er bringt. stufe wählt die Grafik.
## Mit film ohne Halt von der Treppe bis zum nächsten Morgen, für --write-movie.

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
	for level in 3:
		if "stufe%d" % level in args:
			Settings.change(&"grafik", level)
	var calm := "ruhig" in args or "minus" in args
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
	progress.stats[&"earned"] += 0 if "minus" in args else 1840
	progress.stats[&"shipped"] += 0 if "minus" in args else 6
	progress.stats[&"own"] += 0 if "minus" in args else 4
	progress.stats[&"crates"] += 0 if "minus" in args else 132
	if "minus" in args:
		progress.owned[&"personal"] = 2
	else:
		_game.money += 1840
	if _film:
		# Die geschenkten Zahlen lösen Ziele aus, deren Meldungen gehören nicht in den Film.
		hud._notices.hide()
	if calm:
		progress.add_xp(roundi(progress.xp_needed() * 0.45))
	else:
		for part in 4 if _film else 8:
			progress.add_xp(roundi(progress.xp_needed(progress.reached_level()) * 0.7))
			await _wait(0.1 if _film else 0.42)
			if part == 1:
				await _shoot("tag_leuchtet")
	await _wait(0.3 if _film else 1.6)
	await _shoot("tag")
	if not _film and not calm:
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
	await _walk_to_car()
	day._go_home()
	if _film:
		while not hud._day.evening.is_done:
			await process_frame
		await _wait(3.0)
		hud._day.proceed()
		await _wait(5.0)
		quit()
		return
	await _wait(1.2)
	await _shoot("auto_weich")
	await _wait(1.5)
	await _shoot("auto_geld")
	await _wait(2.2)
	await _shoot("auto_stufe")
	if not hud._day.evening.is_done:
		hud._day.proceed()
	await _wait(0.6)
	await _shoot("auto_ende")
	if calm:
		quit()
		return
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


## Die letzten Stufen hinunter und um das Geländer zur Fahrertür.
func _walk_to_car() -> void:
	var player := _game.player
	var foot := Entrance.STEPS_END
	player.global_position = Vector3(foot + 2.2, Entrance.PARKING_Y + 1.6, Entrance.FRONT_DOOR)
	player.reset_physics_interpolation()
	player.rig.yaw = PI / 2
	player.rig.pitch = -0.12
	await _wait(1.0)
	Input.action_press(&"move_forward")
	for goal: Vector3 in [Vector3(foot - 0.7, Entrance.PARKING_Y, Entrance.FRONT_DOOR), Vector3(foot - 0.3, Entrance.PARKING_Y, Entrance.FLIGHT.end.y + 1.4), Entrance.CAR_SPOT]:
		for i in 400:
			var way := goal - player.global_position
			if Vector2(way.x, way.z).length() < 0.5:
				break
			player.rig.yaw = lerp_angle(player.rig.yaw, atan2(-way.x, -way.z), 0.12)
			await process_frame
	Input.action_release(&"move_forward")
	await _wait(0.8)


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _shoot(name: String) -> void:
	if _film:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_folder.path_join(name + ".png"))
