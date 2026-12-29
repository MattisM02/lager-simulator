extends SceneTree
## Fotografiert ein volles Lager aus festen Blickwinkeln und misst dabei Draw Calls, Dreiecke und
## Grafikzeit. Ohne Oberfläche und mit fester Grafikstufe, also vorher/nachher vergleichbar:
##   godot --path . --audio-driver Dummy --screen 1 --resolution 1920x1080
##         -s res://tools/gallery.gd -- <Ordner> [stufe=0] [standort=0] [regen=0] [uhr=12.5] [wolken=0.75] [mittel=0.333] [kleinteile=0.25] [alter=1000] [runden=3]
##         [nur=halle,hof]

## Name -> [Auge, Ziel, Öffnungswinkel]
const VIEWS := {
	"halle": [Vector3(8, 1.7, 10.5), Vector3(-6, 1.8, -5), 70.0],
	"gang": [Vector3(-6.4, 1.7, 2.7), Vector3(-16, 1.3, 2.2), 70.0],
	"reihe_nah": [Vector3(-15.2, 1.6, 2.6), Vector3(-13.6, 1.1, 0.0), 60.0],
	"palette_nah": [Vector3(6.6, 1.5, 3.1), Vector3(5, 0.5, 1.6), 50.0],
	"stapler": [Vector3(7.6, 1.6, 3.6), Vector3(10.5, 1.1, 6.6), 50.0],
	"bt": [Vector3(3.6, 1.6, 9.6), Vector3(5.5, 0.7, 7.2), 50.0],
	"fahrrad": [Vector3(1.4, 1.2, 2.6), Vector3(3.6, 0.6, 4.0), 45.0],
	"figur": [Vector3(0.9, 1.6, 9.6), Vector3(0, 1.1, 8), 45.0],
	"figur_vorn": [Vector3(0.55, 1.65, 6.6), Vector3(0, 1.35, 8), 40.0],
	"schrift_nord": [Vector3(3, 1.7, 8), Vector3(4, 3.6, -18), 62.0],
	"schrift_sued": [Vector3(0, 1.7, -7), Vector3(-1, 3.2, 15), 72.0],
	"schrift_west": [Vector3(-14.5, 1.7, -2.0), Vector3(-24, 1.6, -3.2), 70.0],
	"schrift_vorn": [Vector3(2, 1.7, -36), Vector3(4, 4.2, -18), 72.0],
	"schrift_leitstand": [Vector3(-5.5, 1.7, -11.5), Vector3(-5.5, 1.7, -18), 62.0],
	"schrift_eil": [Vector3(9, 1.7, 0), Vector3(12, 4.2, -14), 62.0],
	"schrift_ausbau": [Vector3(-19.5, 1.7, 2.2), Vector3(-24, 1.4, 2.2), 62.0],
	"schrift_buero": [Vector3(-6.4, 1.6, -15.9), Vector3(-6.4, 1.35, -18), 55.0],
	"schrift_palette": [Vector3(6.5, 1.7, -4.5), Vector3(6.5, 0.2, -8.5), 50.0],
	"schrift_boden": [Vector3(10, 1.9, -3.5), Vector3(13, 0.5, -11), 70.0],
	"obst": [Vector3(-3.6, 1.7, 5.5), Vector3(-10, 0.9, 1.5), 65.0],
	"obst_nah": [Vector3(-7.4, 1.7, 3.2), Vector3(-10.6, 1.75, 1.0), 62.0],
	"maschine_fern": [Vector3(-4, 1.7, 5), Vector3(21.5, 0.6, 0.9), 16.0],
	"maschine_nah": [Vector3(0, 1.7, 3), Vector3(21.5, 0.6, 0.9), 18.0],
	"hof_west": [Vector3(-27, 1.7, -46), Vector3(-42, 3.6, -28), 70.0],
	"tore": [Vector3(9, 1.7, -7), Vector3(16, 1.8, -18), 70.0],
	"bildschirme": [Vector3(-8.2, 1.68, -16.1), Vector3(-8.2, 1.62, -18), 70.0],
	"leitstand": [Vector3(-7, 1.7, -11), Vector3(-7, 1.4, -18), 70.0],
	"decke": [Vector3(0, 1.7, 10), Vector3(6, 6.5, 0), 70.0],
	"parkplatz": [Vector3(-59.2, 1.7, 18.0), Vector3(-51.2, 0.6, 27.0), 62.0],
	"hof": [Vector3(3, 1.7, -40), Vector3(-6, 3.0, -18), 70.0],
	"lkw": [Vector3(8.5, 1.8, -40), Vector3(14, 1.8, -32), 60.0],
	"lkw_seite": [Vector3(3.5, 1.9, -36.5), Vector3(11, 1.7, -33.5), 60.0],
	"lkw_front": [Vector3(9.8, 1.7, -37.4), Vector3(11.8, 1.9, -33.6), 60.0],
	"lkw_heck": [Vector3(8.2, 2.5, -29.0), Vector3(11.6, 2.2, -32.6), 55.0],
	"dock": [Vector3(13.4, 1.7, -13), Vector3(12, 1.6, -18), 60.0],
	"spur": [Vector3(-1.5, 1.7, 4), Vector3(0.5, 0.0, -2), 70.0],
	"loescher": [Vector3(8.4, 1.6, 11.2), Vector3(8.0, 1.5, 9.0), 50.0],
	"strasse": [Vector3(0, 1.7, -30), Vector3(-30, 3.0, -70), 70.0],
	"wiese": [Vector3(-30, 1.7, 5), Vector3(-60, 2.0, 25), 70.0],
	"auto": [Vector3(-49, 1.5, 4.6), Vector3(-53, 0.7, -1), 50.0],
	"nachbar": [Vector3(-24, 2.2, -68), Vector3(-40, 4.0, -85), 65.0],
	"kuehler": [Vector3(7.4, 2.6, -32.0), Vector3(11.4, 2.1, -29.8), 60.0],
	"wand": [Vector3(0, 1.7, 5), Vector3(7, 3.4, 15), 70.0],
	"aussenwand": [Vector3(34, 1.7, -14), Vector3(24, 3.0, 2), 70.0],
	"regalfuss": [Vector3(-10.6, 0.95, 3.4), Vector3(-13.6, 0.5, 0.6), 50.0],
	"regalende": [Vector3(-4.1, 1.05, 2.9), Vector3(-6.1, 0.55, 1.1), 50.0],
	"bt_nah": [Vector3(4.2, 1.15, 8.7), Vector3(5.5, 0.45, 7.3), 50.0],
	"bt_vorn": [Vector3(7.2, 1.2, 5.2), Vector3(5.6, 0.45, 6.6), 50.0],
	"stapler_nah": [Vector3(8.7, 1.1, 5.2), Vector3(10.5, 0.6, 6.6), 50.0],
	"bt_stand": [Vector3(5.5, 1.75, 7.25), Vector3(5.5, 0.95, 6.3), 60.0],
	"stapler_heck": [Vector3(12.4, 1.75, 7.6), Vector3(10.6, 1.0, 6.6), 55.0],
	"stapler_mast": [Vector3(9.0, 1.7, 5.4), Vector3(10.4, 1.2, 6.3), 55.0],
	"personal": [Vector3(14.5, 1.5, -6.0), Vector3(14.5, 1.0, -9), 65.0],
	"personal_links": [Vector3(13.1, 1.62, -7.75), Vector3(13.1, 1.4, -9), 62.0],
	"gesichter_links": [Vector3(13.3, 1.62, -8.1), Vector3(13.3, 1.55, -9), 50.0],
	"gesichter_rechts": [Vector3(15.7, 1.62, -8.1), Vector3(15.7, 1.55, -9), 50.0],
	"personal_rechts": [Vector3(15.7, 1.62, -7.75), Vector3(15.7, 1.4, -9), 62.0],
	"boden": [Vector3(15, 1.6, -6.5), Vector3(15, 0.0, -13), 65.0],
	"ecke": [Vector3(18.6, 1.6, -11.5), Vector3(24, 0.4, -17), 60.0],
	"grosser_bt": [Vector3(0.4, 1.5, 9.6), Vector3(2.4, 0.6, 6.4), 60.0],
	"scheuer_vorn": [Vector3(19.4, 1.55, 2.9), Vector3(21.5, 0.6, 1.0), 50.0],
	"scheuer_seite": [Vector3(21.3, 1.3, 3.5), Vector3(21.6, 0.65, 0.9), 50.0],
	"scheuer_heck": [Vector3(6.6, 1.5, -3.2), Vector3(5.0, 0.55, -5.0), 50.0],
	"wischen": [Vector3(3.2, 1.75, -0.2), Vector3(4.8, 0.1, -4.2), 62.0],
	"fahrersitz": [Vector3(4.6, 1.57, -1.5), Vector3(4.6, 0.95, -2.35), 70.0],
	"packungen": [Vector3(-1.9, 1.65, -2.6), Vector3(-1.4, 0.85, -5.2), 58.0],
	"packungen_nah": [Vector3(-1.75, 1.35, -3.6), Vector3(-1.35, 0.95, -4.8), 50.0],
	"lache": [Vector3(3.6, 1.62, -1.2), Vector3(4.6, 0.0, -3.2), 60.0],
	"scherben": [Vector3(4.45, 0.42, -2.62), Vector3(4.6, 0.0, -3.1), 50.0],
	"lache_nah": [Vector3(4.4, 0.55, -2.2), Vector3(5.0, 0.0, -3.2), 50.0],
	"lachen": [Vector3(-3.0, 1.7, -7.5), Vector3(4.0, 0.0, -2.5), 70.0],
	"planung": [Vector3(-2, 22, 15), Vector3(-2, 0, -2), 50.0],
	"luftbild": [Vector3(-55, 45, -75), Vector3(0, 0, 0), 55.0],
}
## Blicke von oben in die offene Halle
const OPEN: Array[String] = ["planung"]
const ROWS: Array[float] = [-5.0, 5.0]
const COLUMNS: Array[float] = [-8.36]
const WARMUP := 50
const MEASURED := 60

var _game: Game
var _options := {"warten": "4", "fluegel": "0", "sorte": "", "lachen": "0", "wischen": "0", "stufe": "0", "standort": "0", "regen": "0", "uhr": "-1", "wolken": "0", "runden": "3", "mittel": str(Wear.MEDIUM_SHARE), "kleinteile": str(Wear.litter), "nur": "", "alter": str(RackWear.USED)}


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	create_timer(280.0).timeout.connect(quit.bind(1))
	seed(1)
	var folder := OS.get_cmdline_user_args()[0]
	for option in OS.get_cmdline_user_args().slice(1):
		_options[option.get_slice("=", 0)] = option.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(folder)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Wear.MEDIUM_SHARE = float(_options.mittel)
	Wear.litter = float(_options.kleinteile)
	var site := int(_options.standort)
	_game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_game._saved = {"progress": {"site": site}} if site > 0 else {}
	Site.current = site
	(_game.get_node("Player") as Player).capture_mouse = false
	root.add_child(_game)
	(_game.get_node("Hud") as CanvasLayer).hide()
	_game.player.rig.zoom_target = 0.3
	_game.player.position = Vector3(0, 0, 8)
	_fill()
	_game.choose_quality(int(_options.stufe))
	if int(_options.regen) > 0:
		_game.weather.pour()
	_game.weather.clouds = float(_options.wolken)
	_game.weather.cover = float(_options.wolken)
	if float(_options.uhr) >= 0.0:
		_game.weather.daylight.minutes = float(_options.uhr) * 60.0
	if int(_options.fluegel) > 0:
		_game._wing.grow(int(_options.fluegel))
	if int(_options.lachen) > 0:
		await process_frame
		if float(_options.warten) < 4.0:
			await create_timer(4.0).timeout
		_spill(int(_options.lachen))
	if int(_options.wischen) > 0:
		await create_timer(5.0).timeout
		await _wipe()
	await create_timer(22.0 if int(_options.regen) > 0 else float(_options.warten)).timeout
	# Ab hier steht alles still, damit zwei Läufe dasselbe zeigen.
	_game.process_mode = Node.PROCESS_MODE_DISABLED
	# Der Spieler steht weit weg, dann schläft die Anzeige am Leitstand.
	(_game.get_node("DeskScreens") as DeskScreens).refresh()
	(_game.get_node("DeskScreens") as Node3D).show()
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.make_current()
	RenderingServer.frame_pre_draw.connect(func() -> void:
		camera.cull_mask = Game.EVERYTHING if _game.hall.sees_outside(camera) else Game.EVERYTHING & ~Layers.OUTSIDE
		_game.spare_inside(_game.hall.hides_inside(camera)))
	var viewport := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport, true)
	var wanted: PackedStringArray = _options.nur.split(",", false)
	var times := {}
	var counts := {}
	for lap in int(_options.runden):
		for view: String in VIEWS:
			if not wanted.is_empty() and view not in wanted:
				continue
			camera.fov = VIEWS[view][2]
			camera.look_at_from_position(VIEWS[view][0], VIEWS[view][1])
			if view == "fahrersitz":
				camera.global_transform = _game.player.rig.camera.global_transform
				camera.fov = _game.player.rig.camera.fov
			_game.hall.set_open(1.0 if view in OPEN else 0.0)
			for i in WARMUP:
				await process_frame
			var gpu: Array[float] = []
			var cpu: Array[float] = []
			for i in MEASURED:
				await process_frame
				gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(viewport))
				cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(viewport) + RenderingServer.get_frame_setup_time_cpu())
			gpu.sort()
			cpu.sort()
			times.get_or_add(view, []).append([gpu[MEASURED / 4], cpu[MEASURED / 4]])
			if lap == 0:
				counts[view] = [Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
						Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)]
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png(folder.path_join(view + ".png"))
	# Andere Programme können ein Bild nur langsamer machen: Die schnellste Runde stört am wenigsten.
	for view: String in times:
		var laps: Array = times[view]
		var gpu: Array = laps.map(func(lap: Array) -> float: return lap[0])
		var cpu: Array = laps.map(func(lap: Array) -> float: return lap[1])
		print("%-12s %5d Draw Calls  %5d Tsd. Dreiecke  GPU %5.2f ms  CPU %5.2f ms" % [view, counts[view][0], counts[view][1] / 1000, gpu.min(), cpu.min()])
	print("Bildspeicher Texturen %.0f MB, Netze %.0f MB" % [Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0,
			Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED) / 1048576.0])
	quit()


## So viele Lachen, eine neben der anderen, jede Sorte kommt dran.
func _spill(count: int) -> void:
	var kinds := Spills.KINDS.keys()
	for i in count:
		var at := Vector3(4.6 - i % 5 * 1.9, 0, -3.1 + i / 5 * 2.4)
		Spills.smash(at, StringName(_options.sorte) if _options.sorte else kinds[i % kinds.size()], 1.0 if i else 4.0 if _options.wischen == "2" else 1.5, Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)))


## Die Scheuersaugmaschine fährt mit gesenkten Bürsten halb durch die erste Lache; jemand sitzt darauf.
func _wipe() -> void:
	var scrubber: Scrubber = get_nodes_in_group("vehicles").filter(func(vehicle: Vehicle) -> bool: return vehicle is Scrubber)[0]
	for shards: Shards in get_nodes_in_group("shards"):
		if shards.global_position.distance_to(Vector3(4.6, 0, -3.1)) < 1.0:
			shards.pick_up()
	scrubber.global_transform = Transform3D(Basis.IDENTITY, Vector3(4.6 if _options.wischen == "1" else 5.05, 0, 1.4))
	_game.player.carry([] as Array[StringName])
	_game.player.enter(scrubber)
	_game.player.rig.pitch = -0.6
	if "fahrersitz" in _options.nur:
		_game.player.rig.zoom_target = 0.0
	scrubber.set_physics_process(false)
	scrubber.set_working(true)
	while scrubber.global_position.z > (-6.3 if _options.wischen == "2" else -3.9):
		await physics_frame
		scrubber.drive(1.0, 0.0, false, 1.0 / 60)
		scrubber._animate(1.0 / 60)
		if scrubber.wipes():
			scrubber._clean()
	if "fahrersitz" in _options.nur:
		scrubber.steer = 0.0
		scrubber._animate(1.0 / 60)
		await create_timer(1.5).timeout
	else:
		_game.player.leave()


## Palette aus Handelspackungen: je Eintrag Ware und Zahl der Lagen.
func _stack(at: Vector3, layers: Array) -> void:
	var pallet := Node3D.new()
	pallet.position = at
	pallet.rotation.y = randf_range(-0.08, 0.08)
	_game.add_child(pallet)
	Geo.new().box(Geo.textured("wood", Color(0.85, 0.7, 0.5), 1.6), Pallet.SIZE, Pallet.SIZE * Vector3(0, 0.5, 0)).instance(pallet)
	var y := Pallet.SIZE.y
	for layer: Array in layers:
		var size: Vector3 = Packs.CATALOG[layer[0]].size
		var columns := int(0.801 / size.x)
		var lines := int(1.201 / size.z)
		for level: int in layer[1]:
			for i in columns * lines:
				var pack := MeshInstance3D.new()
				pack.mesh = PackModels.mesh(layer[0], size)
				pack.position = Vector3((i % columns - (columns - 1) / 2.0) * size.x + randf_range(-0.004, 0.004), y, (i / columns - (lines - 1) / 2.0) * size.z)
				pack.rotation.y = randf_range(-0.012, 0.012)
				pallet.add_child(pack)
			y += size.y


## Ein eingerichtetes Lager: Bodenreihen mit Ware, Personal und ein paar Paletten am Boden.
func _fill() -> void:
	var goods := Goods.CATALOG.keys()
	for z in ROWS:
		for x in COLUMNS:
			_game.add_store(&"boden", Vector3(x, 0, z), 0.0, int(_options.alter))
	var place := 0
	for rack: Store in get_nodes_in_group("stores"):
		for slot in rack.slots.size():
			place += 1
			if rack.slots[slot] == null and place % 4 != 0:
				_game._store(rack, slot, goods[place % goods.size()], Pallet.MAX_CRATES if place % 3 else 13)
	var mixed := Pallet.create()
	for i in 12:
		mixed.crates.append(goods[i * 7 % goods.size()])
	mixed.position = Vector3(5, 0, 1.6)
	_game.add_child(mixed)
	if "personal" in _options.nur:
		for i in Crew.LOOKS.size():
			var avatar := Avatar.new()
			avatar.outfit = Crew.outfit(i)
			avatar.position = Vector3(12.2 + i * 0.64, 0, -9)
			avatar.rotation.y = PI
			avatar.scale = Vector3.ONE * float(Crew.LOOKS[i][4])
			_game.add_child(avatar)
			avatar.update(null, 0.0, false, 0.0, false)
	if "packungen" in _options.nur:
		_stack(Vector3(-2.2, 0, -5.4), [[&"bierkasten", 2], [&"spiralnudeln", 1], [&"rotwein", 1], [&"cornflakes", 1]])
		_stack(Vector3(-0.8, 0, -5.4), [[&"wasser", 1], [&"rotwein", 2], [&"spiralnudeln", 2], [&"cornflakes", 1]])
	if "grosser_bt" in _options.nur:
		_game.add_vehicle(LongJack.new(), Vector3(2.4, 0, 6.4), 0.6)
	_game.progress.owned[&"personal"] = 3
	_game._apply_upgrades()
	if "schrift_eil" in _options.nur:
		_game.progress.stats[&"shipped"] = 2
		_game._rush_timer = 0.0
