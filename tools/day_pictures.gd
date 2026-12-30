extends SceneTree
## Bilder vom Eingang, seinen Räumen und dem Arbeitstag (braucht ein Fenster):
##   godot --path . --audio-driver Dummy --screen 1 -s res://tools/day_pictures.gd -- <Ordner> [Bild ...]
## Mit "freie Sicht" (top) blendet das Dach aus wie in der Planung.

## Name: Ort des Auges, Neigung und Drehung in Grad, Bildwinkel, Dach offen?
const VIEWS := {
	"oben": [Vector3(27, 62, 52.0), -90.0, 0.0, 55.0, true],
	"schraeg": [Vector3(6, 26, 78), -42.0, -28.0, 60.0, true],
	"aussen": [Vector3(10.0, 1.6, 78.0), -4.0, -14.0, 70.0, false],
	"auto": [Entrance.CAR_SPOT + Vector3(0, 1.65, 0), 7.0, 17.0, 75.0, false],
	"treppe": [Vector3(10.6, -1.35, 55.6), 10.0, -72.0, 75.0, false],
	"flur": [Vector3(26.9, 1.65, 52.5), -3.0, 0.0, 75.0, false],
	"flur_sued": [Vector3(26.9, 1.65, 18.6), -3.0, 180.0, 75.0, false],
	"flur_halle": [Vector3(28.6, 1.65, 28.2), -2.0, 48.0, 78.0, false],
	"halle_nah": [Vector3(26.4, 1.65, 24.9), 1.0, 78.0, 80.0, false],
	"herren": [Vector3(30.2, 1.65, 24.6), -8.0, -55.0, 80.0, false],
	"spind": [Vector3(33.0, 1.65, 25.3), -12.0, 180.0, 75.0, false],
	"damen": [Vector3(30.2, 1.65, 30.5), -8.0, -80.0, 80.0, false],
	"wc": [Vector3(30.2, 1.65, 36.5), -8.0, -90.0, 80.0, false],
	"vorrat": [Vector3(30.2, 1.65, 40.5), -8.0, -90.0, 80.0, false],
	"kueche": [Vector3(30.4, 1.65, 45.6), -8.0, -75.0, 80.0, false],
	"kantine": [Vector3(30.2, 1.65, 50.6), -8.0, -75.0, 80.0, false],
	"kantine2": [Vector3(41.4, 1.65, 54.3), -8.0, 55.0, 80.0, false],
	"stempeluhr": [Vector3(20.6, 1.65, 26.4), -4.0, -90.0, 75.0, false],
	"lagerraum": [Vector3(23.4, 1.65, 50.9), -8.0, 25.0, 80.0, false],
	"vorraum": [Vector3(20.0, 1.65, 54.2), -4.0, -70.0, 80.0, false],
	"buerotrakt": [Vector3(26.9, 1.65, 52.8), -4.0, 180.0, 75.0, false],
	"ausgabe": [Vector3(37.6, 1.65, 50.4), -6.0, 0.0, 85.0, false],
	"pinnwand": [Vector3(26.6, 1.55, 48.3), 0.0, -70.0, 80.0, false],
	"pinnwand_nah": [Vector3(28.0, 1.6, 47.2), 0.0, -90.0, 65.0, false],
	"parkplatz": [Vector3(10.5, -1.35, 66.0), 5.0, -35.0, 75.0, false],
	"luft": [Vector3(-22, 40, 108), -30.0, -33.0, 60.0, false],
	"buero": [Vector3(16.8, 5.6, 51.0), -7.0, 25.0, 80.0, false],
	"buero_sued": [Vector3(11.2, 5.6, 38.0), -8.0, 205.0, 80.0, false],
	"andenken": [Vector3(12.7, 5.55, 50.0), -22.0, 180.0, 70.0, false],
	"andenken_neu": [Vector3(12.7, 5.55, 50.0), -22.0, 180.0, 70.0, false],
	"ausblick": [Vector3(13.4, 5.6, 40.2), -8.0, 20.0, 80.0, false],
	"bueroscheibe": [Vector3(11.0, 5.6, 38.0), -12.0, 0.0, 80.0, false],
	"buero_unten": [Vector3(21.6, 1.65, 26.6), 6.0, 158.0, 75.0, false],
	"buero_west": [Vector3(2.0, 1.65, 34.0), 5.0, 230.0, 75.0, false],
	"buerotreppe": [Vector3(18.6, 1.65, 33.8), 14.0, 180.0, 75.0, false],
	"treppe_ab": [Vector3(18.4, 5.6, 46.0), -26.0, 0.0, 75.0, false],
	"darunter": [Vector3(17.0, 1.65, 38.0), 2.0, 155.0, 80.0, false],
	"funk": [Vector3.ZERO, 0.0, 0.0, 0.0, false],
	"vorfaelle": [Vector3.ZERO, 0.0, 0.0, 0.0, false],
	"fahrt": [Vector3.ZERO, 0.0, 0.0, 0.0, false],
	"karten": [Vector3.ZERO, 0.0, 0.0, 0.0, false],
	"planung": [Vector3.ZERO, 0.0, 0.0, 0.0, false],
	"bilanz": [Vector3.ZERO, 0.0, 0.0, 0.0, false],
	"wette": [Vector3.ZERO, 0.0, 0.0, 0.0, false],
	"umziehen": [Vector3.ZERO, 0.0, 0.0, 0.0, false],
	"besprechung": [Vector3(0, 1.65, 0), -6.0, 90.0, 75.0, false],
	"mittag": [Vector3(30.2, 1.65, 50.6), -8.0, -75.0, 80.0, false],
	"mittag_nah": [Vector3(34.4, 1.45, 51.3), -14.0, 38.0, 62.0, false],
	"mittag_essen": [Vector3(32.9, 1.55, 47.75), -20.0, 180.0, 62.0, false],
}


func _initialize() -> void:
	_run()


## Die Heimfahrt mit einem ruhigen Fuß, alle fünf Sekunden ein Bild. tag=8 wählt den Tag, spaet fährt um 17:30, regen im Schauer,
## ja nimmt jede Gelegenheit wahr, von=20 bis=40 macht in diesen Sekunden jede Sekunde ein Bild.
func _ride(game: Game, args: PackedStringArray) -> void:
	for arg in args:
		if arg.begins_with("tag="):
			game.day.number = int(arg.get_slice("=", 1))
	game.day.running = true
	game.day.minutes = 17 * 60 + 30 if "spaet" in args else Balance.DAY_END + 10
	if "regen" in args:
		game.weather.pour()
		game.weather.rain = 1.0
		game.weather.wet = 1.0
	game.get_node("Hud").show()
	game.day.phase = Day.Phase.EVENING
	game.day._go_home()
	var view := (game.get_node("Hud") as Hud)._day
	var dense := Vector2.ZERO
	for arg in args:
		if arg.begins_with("von="):
			dense.x = float(arg.get_slice("=", 1))
		elif arg.begins_with("bis="):
			dense.y = float(arg.get_slice("=", 1))
	var since := -1.0
	var next := 0.5
	var shot := 0
	var worst := 0.0
	# Die Zeit der Grafikkarte zählt auch dann, wenn auf dem Rechner nebenbei viel läuft.
	var card := 0.0
	var screens: Array[RID] = []
	for screen: SubViewport in view.drive.find_children("*", "SubViewport", true, false):
		screens.append(screen.get_viewport_rid())
		RenderingServer.viewport_set_measure_render_time(screens[-1], true)
	var sum := 0.0
	var frames := 0
	while view.drive:
		var route := view.drive._drive
		var need := route.need()
		view.drive.pedals = Vector2(1.0, clampf(need / 5.0, 0.0, 1.0) if need > 1.0 else 0.0)
		if route.offered() == null:
			since = -1.0
		elif since < 0.0:
			since = route.seconds
		if since >= 0.0 and route.seconds > since + 1.2 and "ja" in args:
			view.drive.decide()
		var start := Time.get_ticks_usec()
		await process_frame
		var spent := (Time.get_ticks_usec() - start) / 1000.0
		frames += 1
		if frames > 60 and view.drive:
			sum += spent
			for screen in screens:
				card += RenderingServer.viewport_get_measured_render_time_gpu(screen)
			worst = maxf(worst, spent)
		if view.drive and route.seconds >= next:
			next += 1.0 if route.seconds >= dense.x and route.seconds < dense.y else 5.0
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(args[0].path_join("fahrt_%02d.png" % shot))
			shot += 1
	print("Fahrt %s: %.1f ms im Schnitt, davon Grafikkarte %.1f ms, schlimmstes Bild %.0f ms" % [game.day.number, sum / maxf(frames - 60, 1), card / maxf(frames - 60, 1), worst])
	for i in 60:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(args[0].path_join("fahrt_bilanz.png"))


## Vom Stempeln bis zur Ansage, mit sieben Leuten: der Kreis, beide Wahlen und die Antworten.
func _meet(game: Game, folder: String) -> void:
	game.player.rig.camera.make_current()
	game.get_node("Hud").show()
	game.progress.owned[&"personal"] = 7
	game.day.number = 24
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("tag="):
			game.day.number = int(arg.get_slice("=", 1))
	game.day.arrive()
	for i in 90:
		await process_frame
	game.day.changed = true
	game.player.dress(true)
	game.day._stamp()
	game.day._put(game.day.meeting.spot(), PI / 2)
	for view: Array in [["1", 50, -1], ["2", 50, 0], ["3", 8, 1]]:
		if view[2] >= 0:
			(game.get_node("Hud") as Hud)._meeting.choose(view[2])
		for i: int in view[1]:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(folder.path_join("besprechung_%s.png" % view[0]))


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var main: Node = (load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene).instantiate()
	if "en" in args:
		Settings.change(&"sprache", 1)
	if "gross" in args:
		Settings.change(&"groesse", 2)
	(main.get_node("Player") as Player).capture_mouse = false
	root.add_child(main)
	var game := main as Game
	for i in 200:
		await process_frame
		if not game.curtained:
			break
	main.find_children("*", "CanvasLayer", true, false).map(func(layer: CanvasLayer) -> void: layer.hide())
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.make_current()
	for name: String in VIEWS:
		if args.size() > 1 and name not in args.slice(1):
			continue
		var view: Array = VIEWS[name]
		if name == "besprechung":
			await _meet(game, args[0])
			continue
		if name == "fahrt":
			await _ride(game, args)
			camera.make_current()
			continue
		if name in ["karten", "planung", "bilanz", "wette", "umziehen"]:
			await _show(game, args[0], name)
			camera.make_current()
			continue
		if name == "vorfaelle":
			await _errands(game, args[0])
			camera.make_current()
			continue
		for arg in args:
			if arg.begins_with("uhr="):
				game.weather.daylight.minutes = float(arg.get_slice("=", 1)) * 60.0
		if name == "andenken":
			var tiers := [7, 9, 4, 2, 5, 1, 8, 0]
			for i in tiers.size():
				game.progress._tiers[Progress.MILESTONES.keys()[i]] = tiers[i]
			(game.find_child("Trophies", true, false) as Trophies).refresh()
		elif name == "andenken_neu":
			game.progress._tiers.clear()
			(game.find_child("Trophies", true, false) as Trophies).refresh()
		if name == "funk":
			await _radio(game, args[0])
			camera.make_current()
			continue
		if name.begins_with("mittag"):
			game.progress.owned[&"personal"] = 7
			game.orders.clear()
			game._order_timer = INF
			game.day.running = true
			game.day.phase = Day.Phase.WORK
			game.day.minutes = Balance.DAY_LUNCH.x + 1
			for i in 60:
				await process_frame
			for i in game.crew.members().size():
				var member := game.crew.members()[i]
				member.arrive_now()
			# Bis alle sitzen
			for i in 150:
				await process_frame
		camera.position = view[0]
		camera.rotation_degrees = Vector3(view[1], view[2], 0)
		camera.fov = view[3]
		var lift := func() -> void:
			game.hall.set_open(1.0)
			game.entrance._process(0.0)
		if view[4]:
			RenderingServer.frame_pre_draw.connect(lift)
		for i in 45:
			await process_frame
		var start := Time.get_ticks_usec()
		for i in 30:
			await process_frame
		var spent := (Time.get_ticks_usec() - start) / 30000.0
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(args[0].path_join(name + ".png"))
		print("%s  %.1f ms" % [name, spent])
		if view[4]:
			RenderingServer.frame_pre_draw.disconnect(lift)
	quit()


## karten: alle Tage zum Lesen, je drei. planung: ein Regal vor dem nächsten, zu eng für den Stapler.
## bilanz: ohne eigene Heimfahrt, mit Haken für morgen und verlorener Wette. wette: vor der Pinnwand am Morgen.
func _show(game: Game, folder: String, name: String) -> void:
	game.player.rig.camera.make_current()
	var hud: Hud = game.get_node("Hud")
	hud.show()
	if name == "karten":
		var view := hud._meeting
		view.open()
		var days := Variety.DAYS.keys()
		for page in ceili(days.size() / 3.0):
			view.ids.assign(days.slice(page * 3, page * 3 + 3))
			view.picked = 0
			view._fill()
			for i in 25:
				await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(folder.path_join("karten_%02d.png" % page))
		return
	if name == "wette":
		game.day.number = 3
		game.day.arrive()
		game.day.changed = true
		game.player.dress(true)
		game.day._put(Entrance.PINBOARD - Vector3(0.7, 0, 0), -PI / 2)
		game.player.rig.pitch = -0.12
		for taken in 2:
			for i in 60:
				await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(folder.path_join("wette_%d.png" % taken))
			game.day.use()
		return
	if name == "umziehen":
		# Vor dem Wechsel und danach
		game.day.number = 3
		game.day.arrive()
		game.day._put(Entrance.MEN_LOCKER, 0.0)
		game.day.use()
		for after in 2:
			var until := game.day._busy - (Day.CHANGE_TIME * 0.33 if after == 0 else Day.CHANGE_TIME - 0.45)
			while game.day._busy > until and game.day._busy > 0.0:
				await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(folder.path_join("umziehen_%d.png" % after))
		return
	if name == "bilanz":
		game.day.bet.offer(3, 0)
		game.day.bet.taken = true
		game.day.bet.broken = true
		game.day._before[&"earned"] = game.progress.stat(&"earned") - 840
		game.day.running = true
		game.day.rides = false
		game.day.phase = Day.Phase.EVENING
		game.day._go_home()
		for i in 90:
			await process_frame
		hud._day.switch_ride()
		for i in 20:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(folder.path_join("bilanz.png"))
		return
	var planner: Planner = game.get_node("Planner")
	game.money = 90000
	game.player.rig.toggle_plan()
	for i in 90:
		await process_frame
	var rack: Store = get_nodes_in_group("stores").filter(func(store: Store) -> bool: return store.kind() == &"regal")[0]
	planner.select(&"regal")
	planner._yaw = rack.global_rotation.y
	for i in 40:
		planner._pointer = game.player.rig.camera.unproject_position(rack.global_transform * Vector3(0, 0, 3.6))
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder.path_join("planung.png"))


## Am Funkgerät: der Hinweis und die Wahl der neuen Ansage.
func _radio(game: Game, folder: String) -> void:
	game.get_node("Hud").show()
	game.day.running = true
	game.day.changed = true
	game.player.dress(true)
	game.day.open_shift(&"normal", &"tempo")
	game.player.rig.camera.make_current()
	game.day._put(Office.RADIO, 0.0)
	game.player.rig.yaw = PI * 0.42
	game.player.rig.pitch = -0.25
	for view: String in ["funk", "funk_wahl"]:
		for i in 90:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(folder.path_join(view + ".png"))
		game.day.use()


## Jeder kleine Vorfall und das Mittagessen, so wie man davorsteht, mit allem auf dem Bildschirm.
func _errands(game: Game, folder: String) -> void:
	game.progress.owned[&"personal"] = 3
	game.get_node("Hud").show()
	game.day.running = true
	game.day.number = 11 if "andere" in OS.get_cmdline_user_args() else 4
	game.day.changed = true
	game.player.dress(true)
	game.day.open_shift(&"ernte", &"tempo")
	game.player.rig.camera.make_current()
	for i in 90:
		await process_frame
	var from := {&"besuch": Vector3(-1.3, 0, -0.9), &"lkw": Vector3(0.9, 0, 1.4), &"handschuh": Vector3(0.6, 0, 1.4), &"kaffee": Vector3(-1.6, 0, 0),
			&"post": Vector3(-1.0, 0, -0.9), &"karte": Vector3(-1.0, 0, -0.5), &"hilfe": Vector3(1.0, 0, 1.2)}
	var only := Array(OS.get_cmdline_user_args().slice(2)).filter(func(arg: String) -> bool: return arg != "andere")
	for id: StringName in Incidents.LIST.keys() + [&"mittag"]:
		if only and String(id) not in only:
			continue
		var errand := game.day.incidents
		errand.today = id if id != &"mittag" else &""
		errand.step = -1
		game.day.minutes = Incidents.starts(game.day.number) + 1.0 if id != &"mittag" else Balance.DAY_LUNCH.x + 2.0
		await process_frame
		await process_frame
		var at := errand.place(Incidents.LIST[id].steps[0][0] if id != &"mittag" else &"theke")
		var off: Vector3 = from.get(id, Vector3(-0.6, 0, 1.2))
		game.player.global_position = at + off + Vector3.UP * 0.02
		game.player.reset_physics_interpolation()
		game.player.rig.yaw = atan2(off.x, off.z)
		game.player.rig.pitch = -0.75 if id == &"handschuh" else -0.12
		for i in 40:
			await process_frame
			if id == &"hilfe":
				# Geht mit, bis das Bild steht.
				game.player.global_position = errand.place(&"kollege") + off
				game.player.reset_physics_interpolation()
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(folder.path_join("vorfall_%s.png" % id))
