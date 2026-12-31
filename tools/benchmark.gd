extends SceneTree
## Misst Bildzeiten in einem vollen, ausgebauten Lager (braucht ein Fenster, ohne VSync):
##   godot --path . --audio-driver Dummy --screen 1 --fixed-fps 60 -s res://tools/benchmark.gd -- [Angaben]
## Angaben: 1440p oder 1080p, hoch, mittel oder niedrig, klein (Lager vom ersten Tag),
## bilder (speichert je Szene ein Foto unter user://benchmark), sonst Teile von Szenennamen.
## regal: Regalware in ihren Verpackungen statt Obst in Bodenreihen, das sind doppelt so viele Paletten.
## Eigene Szenen: je eine Datei in tools/benchmark_scenes, siehe benchmark_scene.gd.
## skripte: statt der Szenen, was jedes Skript je Bild und je Physikschritt kostet.
## zaehlen: Zeichenaufrufe, Dreiecke, Körper und Grafikspeicher statt Zeiten; hängt nicht davon ab, was nebenher läuft.
## grenzen: die kurze feste Messung (etwa anderthalb Minuten) mit Grenzwert je Raum, siehe LIMITS. Setzt 1080p, hoch und regal
## selbst, braucht --fixed-fps 60 und endet mit Fehlercode 1, wenn ein Raum darüber liegt. Jeder Raum läuft dreimal gleich ab,
## von jedem Bild zählt das schnellste: So bleiben die eigenen Kosten übrig, auch wenn nebenher etwas läuft.
## werte=<Datei>: schreibt alle Bilder einzeln heraus, für benchmark_compare.gd.
##
## Alle Zeiten in Millisekunden. Bild: Abstand zweier Bilder. Skript: alles zwischen Bildbeginn und
## Zeichnen auf dem Hauptthread, Physik: die Skripte der Physikschritte. Zeichnen: der Renderer auf
## der CPU samt Warten auf die Grafikkarte, 3D: der Teil davon für die 3D-Ansicht. GPU: Zeit der
## Grafikkarte für die 3D-Ansicht, parallel zur CPU. >16,7: Bilder über dem Ziel von 60 fps.
## Eigen: Skript, Physik und Zeichnen zusammen. Was ein Bild darüber hinaus dauert, kam meist von außen.
##
## Mit --fixed-fps 60 rückt das Spiel je Bild genau eine Sechzigstelsekunde vor: Bild 100 ist in jedem
## Lauf dasselbe Bild. Über mehrere Läufe trennt benchmark_compare.gd so eigene Spitzen von fremden.
##
## „Rechner“ ist eine immer gleiche Rechenaufgabe vor und nach dem Lauf. Weichen ihre Zeiten von
## denen eines anderen Laufs ab, bremsten andere Programme, und die Läufe sind nicht vergleichbar.

const GOAL := 1000.0 / 60.0
const SECONDS := 12.0
## Ab hier ist ein einzelnes Bild ein Hänger (ms).
const HITCH := 50.0
## Raum -> so viele Zeichenaufrufe je Bild im Schnitt darf er kosten. Sie hängen nicht vom Rechner ab: Wer Deko, Ware oder
## Kleidung dazutut und darüber liegt, fasst Teile zusammen, statt die Grenze anzuheben.
const LIMITS := {"gasse": 1500, "obst": 1700, "tore": 1700, "chefbuero": 2500, "luftbild": 2000}
## Für alle Räume: 90 fps im Mittel, 60 fps im langsamsten Hundertstel, gemessen auf einer RTX 3080 mit Ryzen 5900X.
const MOST_MEAN := 1000.0 / 90.0
const MOST_SLOW := 1000.0 / 60.0
const OWN_SCENES := "res://tools/benchmark_scenes"
## Bodenreihen, mit den Gängen, die auch im Spiel dazwischen bleiben.
const FLOOR_ROWS: Array[float] = [-5.0, 0.0, 5.0, 10.0, 15.0, 20.0, 25.0, 30.0, 35.0, 40.0, 45.0]
const COLUMNS: Array[float] = [-21.76, -18.88, -16.0, -13.12, -10.24, -7.36, 7.36, 10.24, 13.12, 16.0, 18.88, 21.76]


## Läuft vor allen anderen Knoten und nach ihnen: So ist bekannt, wie lange die Skripte brauchen.
class Edge extends Node:
	var bench: Object
	var last := false

	func _physics_process(_delta: float) -> void:
		if last:
			bench.end_physics()
		else:
			bench.begin_physics()


var _game: Game
var _player: Player
var _small := false
var _shelves := false
var _photos := false
var _scripts := false
var _count := false
var _limits := false
var _over := 0
var _values: FileAccess
var _wanted: Array[String] = []
## Name -> Szene aus einer eigenen Datei.
var _own := {}
var _size := Vector2i(2560, 1440)
var _quality := Game.Quality.HIGH

var _measuring := false
var _begun := 0
var _process_begun := 0
var _physics_begun := 0
var _physics := 0.0
var _script := 0.0
var _draw_begun := 0
var _draw := 0.0
## Je Bild: [Bild, Skript, Physik, Zeichnen, 3D, GPU, Draw Calls]
var _frames: Array[PackedFloat32Array] = []


func _initialize() -> void:
	for word in OS.get_cmdline_user_args():
		match word:
			"1080p": _size = Vector2i(1920, 1080)
			"1440p": _size = Vector2i(2560, 1440)
			"hoch": _quality = Game.Quality.HIGH
			"mittel": _quality = Game.Quality.MEDIUM
			"niedrig": _quality = Game.Quality.LOW
			"klein": _small = true
			"regal": _shelves = true
			"bilder": _photos = true
			"skripte": _scripts = true
			"zaehlen": _count = true
			"grenzen":
				_limits = true
				_shelves = true
				_size = Vector2i(1920, 1080)
				_quality = Game.Quality.HIGH
			_:
				if word.begins_with("werte="):
					_values = FileAccess.open(word.trim_prefix("werte="), FileAccess.WRITE)
				else:
					_wanted.append(word)
	_run()


func _run() -> void:
	await process_frame
	seed(7)
	root.mode = Window.MODE_WINDOWED
	root.borderless = true
	root.size = _size
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	_game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	for file in DirAccess.get_files_at(OWN_SCENES):
		if file.ends_with(".gd"):
			_own[file.get_basename()] = (load(OWN_SCENES.path_join(file)) as GDScript).new()
	if not _small:
		_game._saved = _full_warehouse()
		for title: String in _own:
			_own[title].fill(_game._saved)
	_player = _game.get_node("Player")
	_player.capture_mouse = false
	root.add_child(_game)
	_game.rng.seed = 7
	_game.choose_quality(_quality)
	_game.weather._left = INF
	while _game.curtained:
		await process_frame
	for last: bool in [false, true]:
		var edge := Edge.new()
		edge.bench = self
		edge.last = last
		edge.process_physics_priority = 1000000 if last else -1000000
		root.add_child(edge)
	process_frame.connect(_begin_frame)
	RenderingServer.frame_pre_draw.connect(func() -> void:
		_draw_begun = Time.get_ticks_usec()
		_script = (_draw_begun - _process_begun) / 1000.0)
	RenderingServer.frame_post_draw.connect(func() -> void: _draw = (Time.get_ticks_usec() - _draw_begun) / 1000.0)
	print("%s, %dx%d, Stufe %s, %s, %d Regale, %d Paletten, %d Mitarbeiter, %d Knoten" % [RenderingServer.get_video_adapter_name(), root.size.x, root.size.y,
			Game.QUALITY_NAMES[_quality], "Lager vom ersten Tag" if _small else "volles Lager",
			get_nodes_in_group("racks").size(), get_nodes_in_group("pallets").size(), get_nodes_in_group("crew").size(), Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])
	print("%-12s %6s | %-31s | %-31s | %6s | %6s | %6s | %6s | %-13s | %6s" % ["", "", "Bild", "Eigen", "", "", "", "", "GPU", ""])
	print("%-12s %6s | %7s %7s %7s %7s | %7s %7s %7s %7s | %6s | %6s | %6s | %6s | %6s %6s | %6s" % ["Szene", "Bilder", "Schnitt", "99 %",
			"längst.", ">16,7", "Schnitt", "99 %", "längst.", ">16,7", "Skript", "Physik", "Zeichn", "3D", "Schn.", "längst", "Draws"])
	await _wait(3.0)
	if _scripts:
		for spot: Array in [["In der Halle", 0.2], ["In der Planung", 0.82]]:
			stand(Vector3(0, 0, 18), 0.6, spot[1])
			await _wait(1.0)
			print(spot[0])
			await _cost_of_scripts(6.0)
	elif _count:
		await _count_load()
	else:
		_print_load()
		await _scenes()
		for title: String in _own:
			var own: Object = _own[title]
			own.bench = self
			own.game = _game
			own.player = _player
			if _is_wanted(title) and own.is_possible():
				await _scene(title, own.set_up, own.move, own.seconds)
				own.tear_down()
		_print_load()
	if _limits:
		print("Dabei: %d Leute an Hand-Geräten, davon %d BT-Fahrer, dazu %d Staplerfahrer" % [get_nodes_in_group("crew").size(),
				_game.crew.haulers().size(), _game.stowers().size()])
		print("GRENZEN: %s" % ("alle Räume eingehalten" if _over == 0 else "%d Räume darüber" % _over))
	quit(mini(_over, 1))


## Was der Rechner zu tun bekommt, statt wie lange er braucht: gleich auch dann, wenn nebenher viel läuft.
func _count_load() -> void:
	var places := {"gasse": [Vector3(14, 0, 5), 0.0, 0.0], "halle": [Vector3(-5, 0, 30), -0.36, 0.0], "planung": [Vector3(0, 0, 18), 0.0, 0.82], "luftbild": [Vector3(0, 0, 18), 0.0, CameraRig.AERIAL], "tore": [Vector3(-31, 0, 14), -PI / 2, 0.0], "büro": [Office.DESK, 0.4, 0.0], "obst": [Vector3(-26, 0, 2.5), -PI / 2, 0.0]}
	print("%d Paletten, %d ruhende und %d wache Körper" % [get_nodes_in_group("pallets").size(), root.find_children("*", "RigidBody3D", true, false).size(),
			Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS)])
	for title: String in places:
		stand(places[title][0], places[title][1], places[title][2])
		await _wait(1.5)
		await RenderingServer.frame_post_draw
		print("%-10s %6d Zeichenaufrufe %9d Dreiecke" % [title, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
	print("Grafikspeicher %d MB, davon Texturen %d MB, Netze %d MB" % [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576,
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED) / 1048576])


func _print_load() -> void:
	var times := range(20).map(func(_i: int) -> float:
		var from := Time.get_ticks_usec()
		var sum := 0
		for i in 100000:
			sum += i
		return (Time.get_ticks_usec() - from) / 1000.0)
	times.sort()
	print("Rechner: Mitte %.2f, längste %.2f" % [times[10], times[-1]])


## Was jedes Skript im laufenden Spiel kostet: Statt der Engine ruft ein Schrittmacher alle Knoten auf und stoppt je Skript
## die Zeit. Schnitt je Bild, dazu das teuerste Hundertstel, denn daraus werden Ruckler. Läuft auch mit --headless.
func _cost_of_scripts(seconds: float) -> void:
	var pacer := Pacer.new()
	root.add_child(pacer)
	await _wait(seconds)
	pacer.print_costs()
	pacer.let_go()
	pacer.queue_free()


class Pacer extends Node:
	var _taken := {&"_process": [], &"_physics_process": []}
	## [Methode, Skript] -> Mikrosekunden je Bild
	var _costs := {}
	var _age := 0

	func _process(delta: float) -> void:
		if _age % 60 == 0:
			_take(&"_process")
			_take(&"_physics_process")
		_age += 1
		_call_all(&"_process", delta)

	func _physics_process(delta: float) -> void:
		_call_all(&"_physics_process", delta)

	## Auch was erst im Lauf dazukommt.
	func _take(method: StringName) -> void:
		for node in get_tree().root.find_children("*", "", true, false):
			var script: Script = node.get_script()
			if script == null or node == self or node is Edge or not node.has_method(method) \
					or not (node.is_processing() if method == &"_process" else node.is_physics_processing()):
				continue
			_taken[method].append([node, script.resource_path.get_file()])
			if method == &"_process":
				node.set_process(false)
			else:
				node.set_physics_process(false)

	func _call_all(method: StringName, delta: float) -> void:
		var spent := {}
		for entry: Array in _taken[method]:
			if is_instance_valid(entry[0]) and entry[0].is_inside_tree() and entry[0].can_process():
				var from := Time.get_ticks_usec()
				entry[0].call(method, delta)
				spent[entry[1]] = spent.get(entry[1], 0) + Time.get_ticks_usec() - from
		for file: String in spent:
			_costs.get_or_add([method, file], []).append(spent[file])

	func let_go() -> void:
		for method: StringName in _taken:
			for entry: Array in _taken[method]:
				if is_instance_valid(entry[0]):
					if method == &"_process":
						entry[0].set_process(true)
					else:
						entry[0].set_physics_process(true)

	func print_costs() -> void:
		var lines := []
		for key: Array in _costs:
			var all: Array = _costs[key]
			all.sort()
			lines.append([all.reduce(func(a: int, b: int) -> int: return a + b) / all.size(), all[int(all.size() * 0.99)], all[-1], key[0], key[1]])
		lines.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
		var total := 0
		for line: Array in lines:
			total += line[0]
		print("  zusammen %d µs" % total)
		for line: Array in lines.slice(0, 26):
			print("  %6d µs, 99 %% %6d, längste %6d  %s %s" % line)



func _scenes() -> void:
	# Zu Fuß durch eine Regalgasse, dabei umsehen.
	await _scene("gasse", func() -> void:
		stand(Vector3(14, 0, 5), 0.0, 0.0)
		Input.action_press("move_forward"), _sway.bind(0.0, 0.5))
	# Ich-Ansicht quer durch die ganze Halle, einmal rundherum.
	await _scene("halle", stand.bind(Vector3(0, 0, 46), 0.0, 0.0), func(at: float) -> void: _player.rig.yaw = at / SECONDS * TAU)
	await _scene("dritte", stand.bind(Vector3(0, 0, 18), 0.0, 0.2), func(at: float) -> void: _player.rig.yaw = at / SECONDS * TAU)
	# Mit dem Stapler im Kreis durch die Mitte.
	await _scene("stapler", func() -> void:
		_game.lend_forklift()
		var lift: Vehicle = get_nodes_in_group("vehicles").filter(func(vehicle: Vehicle) -> bool: return vehicle is Forklift)[0]
		lift.global_transform = Transform3D(Basis(Vector3.UP, 0.0), Vector3(1.5, 0, 26))
		lift.reset_physics_interpolation()
		_player.enter(lift)
		_player.rig.zoom_target = 0.2
		Input.action_press("move_forward")
		Input.action_press("move_left", 0.5), func(_at: float) -> void: pass)
	if _player.vehicle:
		_player.vehicle.speed = 0.0
		_player.leave()
	await _scene("hof", stand.bind(Vector3(Hall.WEST - 22.0, 0, 16), -PI / 2, 0.0), _sway.bind(-PI / 2, 1.2))
	await _scene("planung", stand.bind(Vector3(0, 0, 18), 0.0, 0.82), func(at: float) -> void:
		_player.rig.plan_focus = Vector3(sin(at) * 12.0, 0, 18.0 + cos(at) * 12.0))
	await _scene("luftbild", stand.bind(Vector3(0, 0, 18), 0.0, CameraRig.AERIAL), func(_at: float) -> void: pass)
	# Vom Boden in die Planung und zurück, alle zwei Sekunden.
	var flown := [0]
	await _scene("flug", func() -> void:
		stand(Vector3(0, 0, 18), 0.6, 0.0), func(at: float) -> void:
			if int(at / 2.0) >= flown[0]:
				flown[0] += 1
				_player.rig.toggle_plan())
	# Lieferung, Verladen, Feiern und Sichern, während man zusieht.
	var done := [0]
	await _scene("ereignisse", stand.bind(Vector3(0, 0, 4), 0.3, 0.2), func(at: float) -> void:
		if int(at) >= done[0]:
			done[0] += 1
			_event(done[0]))
	# Ein Schauer zieht auf, erst drinnen am Tor, dann draußen im Regen.
	await _scene("schauer", func() -> void:
		stand(Vector3(14, 0, -10), 0.0, 0.0)
		_game.weather._raining = true, _sway.bind(0.0, 0.6), 15.0)
	_game.weather.rain = 1.0
	_game.weather.wet = 1.0
	await _scene("regen", stand.bind(Vector3(Hall.WEST - 22.0, 0, 16), -PI / 2, 0.0), _sway.bind(-PI / 2, 1.2))


func _event(number: int) -> void:
	match number:
		1: _game.order_goods(&"gurken")
		2: _game._settle_order(_game.orders[0], Vector3(12, 0, -14), true)
		3: _game._celebrate(12)
		4: var _data := var_to_bytes(_game.to_save())
		5: _game._new_order()
		6: _game._settle_order(_game.orders[0], Vector3(18, 0, -14), false)
		7: _game.start_demand(&"aepfel")


## Stellt den Spieler auf: zoom 0 = Ich-Ansicht, 0,2 = von hinten, 0,82 = Planung.
func stand(at: Vector3, yaw: float, zoom: float) -> void:
	_player.global_position = at
	_player.reset_physics_interpolation()
	var rig := _player.rig
	rig.yaw = yaw
	rig.pitch = -0.08
	if zoom > CameraRig.THIRD_FAR and not rig.is_plan():
		rig._enter_plan(zoom)
	rig.zoom_target = zoom
	rig.zoom = zoom


func _sway(at: float, yaw: float, wide: float) -> void:
	_player.rig.yaw = yaw + sin(at * 1.3) * wide


func _is_wanted(title: String) -> bool:
	return _wanted.is_empty() or _wanted.any(func(part: String) -> bool: return part in title)


func _scene(title: String, set_up: Callable, move: Callable, seconds := SECONDS) -> void:
	if not _is_wanted(title) or (_limits and not LIMITS.has(title)):
		return
	if _limits:
		var passes: Array[Array] = []
		for i in 3:
			await _measure(set_up, move, 4.0)
			passes.append(_frames.duplicate())
		_judge(title, passes)
		return
	await _measure(set_up, move, seconds)
	_print_result(title)
	if _photos:
		await RenderingServer.frame_post_draw
		DirAccess.make_dir_recursive_absolute("user://benchmark")
		root.get_texture().get_image().save_png("user://benchmark/%s.png" % title)


func _measure(set_up: Callable, move: Callable, seconds: float) -> void:
	set_up.call()
	# Bis Texturen, Schatten und die zeitliche Glättung zur Ruhe kommen; Ereignisse zählen von Anfang an.
	await _wait(0.7)
	_frames.clear()
	_begun = 0
	_measuring = true
	var at := 0.0
	while at < seconds:
		move.call(at)
		await process_frame
		at += root.get_process_delta_time()
	_measuring = false
	for action in ["move_forward", "move_left"]:
		Input.action_release(action)


## Von jedem Bild das schnellste der Durchgänge gegen die Grenzen des Raums.
func _judge(title: String, passes: Array[Array]) -> void:
	var times: Array[float] = []
	var rows: Array[PackedFloat32Array] = []
	var draws := 0.0
	var own := [0.0, 0.0, 0.0, 0.0]
	var count: int = passes.map(func(frames: Array) -> int: return frames.size()).min()
	for i in count:
		var quickest: PackedFloat32Array = passes[0][i]
		for frames in passes:
			if frames[i][0] < quickest[0]:
				quickest = frames[i]
		times.append(quickest[0])
		rows.append(quickest)
		draws += quickest[6] / count
		for part in 4:
			own[part] += quickest[[1, 2, 3, 5][part]] / count
	var sum := func(all: Array) -> float: return all.reduce(func(one: float, other: float) -> float: return one + other, 0.0)
	var mean: float = sum.call(times) / count
	times.sort()
	var slow := times.slice(-maxi(count / 100, 1))
	var last: float = sum.call(slow) / slow.size()
	var faults := PackedStringArray()
	if mean > MOST_MEAN:
		faults.append("im Mittel unter 90 fps")
	if last > MOST_SLOW:
		faults.append("langsamstes 1 % unter 60 fps")
	if draws > LIMITS[title]:
		faults.append("mehr als %d Zeichenaufrufe" % LIMITS[title])
	_over += 1 if faults else 0
	print("%-10s %4.0f fps, langsamstes 1 %% %4.0f fps, %4d Zeichenaufrufe | Skript %.1f, Physik %.1f, Zeichnen %.1f, GPU %.1f ms | %s" % [
			title, 1000.0 / mean, 1000.0 / last, draws, own[0], own[1], own[2], own[3], ", ".join(faults) if faults else "gut"])
	# Dasselbe ungefiltert: Ein einmaliger Hänger fiele oben heraus, weil derselbe Durchlauf sonst schneller war.
	var all: Array[float] = []
	for frames in passes:
		for frame: PackedFloat32Array in frames:
			all.append(frame[0])
	all.sort()
	var tail := all.slice(-maxi(all.size() / 100, 1))
	print("           alle Bilder: %4.0f fps, langsamstes 1 %% %4.0f fps, längstes %.0f ms, %d von %d über %d ms" % [
			1000.0 * all.size() / sum.call(all), 1000.0 * tail.size() / sum.call(tail), all[-1],
			all.filter(func(time: float) -> bool: return time > HITCH).size(), all.size(), HITCH])
	# Die fünf längsten: Wer macht den Ruckler?
	rows.sort_custom(func(one: PackedFloat32Array, other: PackedFloat32Array) -> bool: return one[0] > other[0])
	print("           längste: %s" % "; ".join(rows.slice(0, 5).map(func(row: PackedFloat32Array) -> String:
			return "%.0f = %.1f + %.1f + %.1f" % [row[0], row[1], row[2], row[3]])))


func _begin_frame() -> void:
	var now := Time.get_ticks_usec()
	_process_begun = now
	if _measuring and _begun > 0:
		var view := root.get_viewport_rid()
		_frames.append(PackedFloat32Array([(now - _begun) / 1000.0, _script, _physics, _draw,
				RenderingServer.viewport_get_measured_render_time_cpu(view) + RenderingServer.get_frame_setup_time_cpu(),
				RenderingServer.viewport_get_measured_render_time_gpu(view),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)]))
	_begun = now
	_physics = 0.0


func begin_physics() -> void:
	_physics_begun = Time.get_ticks_usec()


func end_physics() -> void:
	_physics += (Time.get_ticks_usec() - _physics_begun) / 1000.0


func _print_result(title: String) -> void:
	for i in _frames.size():
		# Als Letztes die eigene Zeit auf der CPU.
		_frames[i].append(_frames[i][1] + _frames[i][2] + _frames[i][3])
		if _values:
			_values.store_line("%s;%d;%s" % [title, i, ";".join(Array(_frames[i]).map(func(value: float) -> String: return "%.3f" % value))])
	var columns: Array[Array] = []
	for column in 8:
		var values := _frames.map(func(frame: PackedFloat32Array) -> float: return frame[column])
		values.sort()
		var total := 0.0
		for value: float in values:
			total += value
		columns.append([total / values.size(), values[int(values.size() * 0.99)], values[-1]])
	var late := [0, 7].map(func(column: int) -> int: return _frames.filter(func(frame: PackedFloat32Array) -> bool: return frame[column] > GOAL).size())
	print("%-12s %6d | %7.2f %7.2f %7.2f %7d | %7.2f %7.2f %7.2f %7d | %6.2f | %6.2f | %6.2f | %6.2f | %6.2f %6.2f | %6d" % ([title, _frames.size()]
			+ columns[0] + [late[0]] + columns[7] + [late[1], columns[1][0], columns[2][0], columns[3][0], columns[4][0], columns[5][0], columns[5][2], columns[6][0]]))
	var slow := _frames.map(func(frame: PackedFloat32Array) -> float: return frame[0])
	slow.sort()
	slow = slow.slice(-maxi(slow.size() / 100, 1))
	print("    %.0f fps im Mittel, langsamstes 1 %% %.0f fps, %d Zeichenaufrufe" % [1000.0 / columns[0][0], 1000.0 * slow.size() / slow.reduce(func(a: float, b: float) -> float: return a + b), columns[6][0]])
	# Die drei längsten Bilder einzeln: Wer hat sie aufgehalten?
	var order := range(_frames.size())
	order.sort_custom(func(a: int, b: int) -> bool: return _frames[a][0] > _frames[b][0])
	for index: int in order.slice(0, 3):
		var frame := _frames[index]
		print("    Bild %5d: %6.2f, eigen %.2f = Skript %.2f + Physik %.2f + Zeichnen %.2f, GPU %.2f" % [index, frame[0], frame[7], frame[1],
				frame[2], frame[3], frame[5]])


## Spielstand mit allen Ausbauten: größte Halle, alle Lagerplätze belegt, Personal und Fahrzeuge.
func _full_warehouse() -> Dictionary:
	var owned := {}
	for id: StringName in Progress.UPGRADES:
		owned[id] = Progress.UPGRADES[id].max
	# Acht Leute aus allen Rollen der Halle.
	for role: StringName in Balance.ROLES:
		owned[role] = {&"personal": 5, &"fahrer_stapler": 2, &"fahrer_bt": 1}.get(role, 0)
	owned[&"einlagerer"] = 0
	var goods := Goods.CATALOG.keys()
	if _shelves:
		goods = Packs.listing()
	var racks := []
	var spots: Array[Vector3] = []
	if _shelves:
		spots = Areas.rack_spots(&"gang_1") + Areas.rack_spots(&"gang_2")
	# Obst steht auch neben vollen Regalen in seinen Bodenreihen.
	var fruit := []
	if _shelves:
		for z: float in [-10.0, -5.0, 0.0, 5.0]:
			for i in 8:
				fruit.append(_full_row(Vector3(-20.5 + i * Planner.ROW_STEP, 0, z), fruit.size(), Store.PER_LEVEL, Goods.CATALOG.keys()))
	for z in [] if _shelves else FLOOR_ROWS:
		for x in COLUMNS:
			spots.append(Vector3(x, 0, z))
	for at in spots:
		racks.append(_full_row(at, racks.size(), Rack.LEVELS.size() * Store.PER_LEVEL if _shelves else Store.PER_LEVEL, goods))
	var vehicles := []
	for entry: Array in [["Ameise", Vector3(4, 0, -4)], ["Gabelstapler", Vector3(1.5, 0, 26)], ["Fahrrad", Vector3(-3, 0, -3)],
			["BT", Vector3(8, 0, -5)], ["Gabelstapler", Vector3(-2, 0, 40)]]:
		vehicles.append([entry[0], Transform3D(Basis.IDENTITY, entry[1]), null, false, []])
	var orders := []
	for i in 14:
		orders.append([i + 1, i % 3, 200, {goods[i % goods.size()]: Stack.grip(goods[i % goods.size()]) if _shelves else 4, goods[(i + 1) % goods.size()]: Stack.grip(goods[(i + 1) % goods.size()]) if _shelves else 3}, 0.0])
	return {
		"version": Game.SAVE_VERSION, "pack": Repack.NOW, "time": Time.get_unix_time_from_system(), "money": 1000000, "layout": Hall.LAYOUT, "zones": Areas.ZONES.keys(),
		"order_count": orders.size(), "orders": orders, "pallets": [], "racks": racks if _shelves else [], "floors": fruit if _shelves else racks, "vehicles": vehicles, "carried": [] as Array[StringName],
		"progress": {"pack": Repack.NOW, "level": 20, "owned": owned, "goal": Progress.GOALS.size(), "learned": {&"folge": 0.0},
				"stats": {&"shipped": 260, &"crates": 1500, &"earned": 1200000, &"own": 60, &"stored": 80, &"bought": 100}},
	}


## Ein Lagerplatz mit vollen, angebrochenen und einigen leeren Fächern.
func _full_row(at: Vector3, number: int, places: int, goods: Array) -> Array:
	var slots := []
	for i in places:
		var crates: Array[StringName] = []
		var good: StringName = goods[(number * 3 + i / 3) % goods.size()]
		crates.resize(maxi(int(Goods.per_pallet(good) * [1.0, 1.0, 0.7, 1.0, 0.35][(number + i) % 5]), 1))
		crates.fill(good)
		slots.append(null if (number * 9 + i) % 8 == 0 else crates)
	return [Transform3D(Basis.IDENTITY, at), slots]


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout
