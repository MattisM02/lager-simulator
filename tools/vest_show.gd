extends SceneTree
## Weste und Arbeitskleidung im Licht des Spiels, zum Vergleich vorher und nachher:
##   godot --path . --audio-driver Dummy --screen 1 --resolution 640x640 -s res://tools/vest_show.gd -- <Ordner> [halle] [draussen] [bewegung] [fps] [nur=<Nummer>]
## halle.jpg, draussen.jpg: je Person eine Zeile mit Brust, Schulter, Saum und Rücken aus 0,7 m, ganz aus 2 m und aus 8 m.
## gelenke.jpg: je Person Ellenbeuge, Achsel, Knie, Knöchel, gebückt von der Seite und im Scheinwerfer aus 6 m.
## gruppe.jpg: alle Personen nebeneinander aus 2 und aus 8 m.
## film: Gehen und Bücken der gewählten Personen nebeneinander als Bilder film_000.jpg, 30 je Sekunde; Fenster 1280x720.
## bewegung.jpg: Gehen in vier Phasen, Bücken in vier Tiefen, Tragen, je von vorn, von der Seite und von hinten.

const SHOT := 640
const PLACES := {"halle": [Vector3(20, 1.5, 24.5), 90.0], "draussen": [Vector3(4.0, 1.0, 62.75), 90.0]}
const PEOPLE: Array[Dictionary] = [
	{},
	{"look": {&"bare": 1, &"hairdo": 1}, "worn": {&"weste": &"weste_gold"}},
	{"look": {&"bare": 1, &"hairdo": 1, &"girth": 7, &"bulk": 7}, "worn": {&"weste": &"weste_blau"}},
	{"look": {&"bare": 1, &"hairdo": 1, &"body": 1}, "worn": {&"weste": &"weste_limette"}},
	{"look": {&"bare": 1, &"head": 1, &"body": 2}, "worn": {&"weste": &"weste_pink"}},
	{"look": {&"bare": 1, &"hairdo": 1}, "worn": {&"ruecken": &"sackkarre", &"guertel": &"trinkflasche"}},
	{"look": {&"bare": 1, &"hairdo": 1}, "worn": {&"schuhe": &"schuhe_gold", &"haende": &"handschuhe_gold"}},
]
const WALK := 1.45

var _camera := Camera3D.new()


func _initialize() -> void:
	_run()


func _run() -> void:
	create_timer(210.0, true, false, true).timeout.connect(quit)
	await process_frame
	var args := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(args[0])
	Settings._values[&"grafik"] = 2
	var game: Game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	game._saved = {}
	game.may_save = false
	(game.get_node("Player") as Player).capture_mouse = false
	root.add_child(game)
	await create_timer(1.0).timeout
	(game.get_node("Hud") as Hud).hide()
	game.player.hide()
	root.add_child(_camera)
	_camera.near = 0.03
	_camera.make_current()
	var chosen: Array[Dictionary] = []
	for i in PEOPLE.size():
		if "nur=%d" % i in args or not Array(args).any(func(arg: String) -> bool: return arg.begins_with("nur=")):
			chosen.append(PEOPLE[i])
	# setze=drape:2,drape:4 zeigt jede Person einmal je Wert im Shader.
	var tried: Array[Dictionary] = []
	for arg in args:
		if arg.begins_with("setze="):
			for one in arg.get_slice("=", 1).split(","):
				for person in chosen:
					tried.append(person.merged({"set": one}))
	if tried:
		chosen = tried
	for place: String in PLACES:
		if place in args:
			(await _still(chosen, place)).save_jpg(args[0].path_join(place + ".jpg"), 0.92)
	if "bewegung" in args:
		(await _moving(chosen[0])).save_jpg(args[0].path_join("bewegung.jpg"), 0.92)
	if "gelenke" in args:
		(await _joints(chosen)).save_jpg(args[0].path_join("gelenke.jpg"), 0.92)
	if "gruppe" in args:
		(await _group()).save_jpg(args[0].path_join("gruppe.jpg"), 0.92)
	if "film" in args:
		await _film(chosen, args[0])
	if "fps" in args:
		var old: Shader = null
		for arg in args:
			if arg.begins_with("alt="):
				old = Shader.new()
				old.code = FileAccess.get_file_as_string(arg.trim_prefix("alt=")).replace('include "', 'include "res://assets/shaders/')
		await _measure(chosen[0], old)
	quit()


func _floor_at(place: String) -> Vector3:
	var spot: Vector3 = PLACES[place][0]
	var down := _camera.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(spot, spot + Vector3.DOWN * 9.0))
	return down.get("position", spot)


func _make(person: Dictionary, at: Vector3, turn: float) -> Avatar:
	var avatar := Avatar.new()
	root.add_child(avatar)
	if person.has("look"):
		avatar.wear(person)
	if person.has("set"):
		avatar._body_look.set_shader_parameter(person.set.get_slice(":", 0), float(person.set.get_slice(":", 1)))
	avatar.global_position = at
	avatar.rotation.y = turn
	return avatar


func _still(people: Array[Dictionary], place: String) -> Image:
	var turn := deg_to_rad(PLACES[place][1])
	var ahead := Vector3.FORWARD.rotated(Vector3.UP, turn)
	var sheet := Image.create(6 * SHOT, people.size() * SHOT, false, Image.FORMAT_RGB8)
	var at := _floor_at(place)
	for i in people.size():
		var avatar := _make(people[i], at, turn)
		await _settle(avatar, 40)
		# Blickwinkel um die Figur, Höhe des Ziels, Höhe des Auges, Abstand, Bildwinkel
		var shots := [[0.35, 1.28, 1.45, 0.75, 44.0], [1.35, 1.36, 1.6, 0.7, 40.0], [0.7, 1.0, 1.25, 0.7, 44.0], [2.8, 1.25, 1.45, 0.75, 44.0], [-0.4, 0.95, 1.5, 2.0, 56.0], [-0.4, 0.95, 1.6, 8.0, 15.0]]
		for k in shots.size():
			var aim: Vector3 = at + Vector3.UP * shots[k][1]
			_camera.fov = shots[k][4]
			_camera.look_at_from_position(at + ahead.rotated(Vector3.UP, shots[k][0]) * shots[k][3] + Vector3.UP * shots[k][2], aim)
			sheet.blit_rect(await _shot(avatar), Rect2i(0, 0, SHOT, SHOT), Vector2i(k, i) * SHOT)
		avatar.queue_free()
	return sheet


func _joints(people: Array[Dictionary]) -> Image:
	var turn := deg_to_rad(PLACES.halle[1])
	var ahead := Vector3.FORWARD.rotated(Vector3.UP, turn)
	var at := _floor_at("halle")
	var sheet := Image.create(6 * SHOT, people.size() * SHOT, false, Image.FORMAT_RGB8)
	var lamp := SpotLight3D.new()
	lamp.light_color = Color(1.0, 0.95, 0.85)
	lamp.light_energy = 0.5
	lamp.spot_range = 17.0
	lamp.spot_angle = 30.0
	lamp.spot_attenuation = 0.35
	root.add_child(lamp)
	for i in people.size():
		var avatar := _make(people[i], at, turn)
		var shots := [[1.1, 1.12, 1.2, 0.95, 40.0], [0.5, 1.35, 1.3, 0.75, 40.0], [0.4, 0.55, 0.8, 0.9, 44.0], [0.5, 0.2, 0.55, 0.8, 40.0], [1.3, 0.8, 1.1, 2.2, 44.0], [0.2, 1.0, 1.6, 6.0, 20.0]]
		for k in shots.size():
			avatar.stoop = 0.7 if k == 4 else 0.0
			await _settle(avatar, 40)
			var way := ahead.rotated(Vector3.UP, shots[k][0])
			_camera.fov = shots[k][4]
			_camera.look_at_from_position(at + way * shots[k][3] + Vector3.UP * shots[k][2], at + Vector3.UP * shots[k][1])
			lamp.visible = k == 5
			lamp.look_at_from_position(at + way * 6.0 + Vector3.UP * 0.8, at + Vector3.UP * 0.9)
			RenderingServer.global_shader_parameter_set(&"head_beam", Vector4(lamp.position.x, lamp.position.y, lamp.position.z, Vehicle.RETRO_DAY if k == 5 else 0.0))
			RenderingServer.global_shader_parameter_set(&"head_beam_way", -lamp.global_basis.z)
			sheet.blit_rect(await _shot(avatar), Rect2i(0, 0, SHOT, SHOT), Vector2i(k, i) * SHOT)
		avatar.queue_free()
	lamp.queue_free()
	RenderingServer.global_shader_parameter_set(&"head_beam", Vector4.ZERO)
	return sheet


func _group() -> Image:
	var turn := deg_to_rad(PLACES.halle[1])
	var ahead := Vector3.FORWARD.rotated(Vector3.UP, turn)
	var aside := Vector3.RIGHT.rotated(Vector3.UP, turn)
	var from := _floor_at("halle")
	var row: Array[Avatar] = []
	for i in PEOPLE.size() - 1:
		row.append(_make(PEOPLE[i], from + aside * (i - (PEOPLE.size() - 2) / 2.0) * 0.8, turn))
	var size := root.size
	var sheet := Image.create(size.x, size.y * 2, false, Image.FORMAT_RGB8)
	for k in 2:
		var far: float = [2.0, 8.0][k]
		_camera.fov = [70.0, 30.0][k]
		_camera.look_at_from_position(from + ahead * far + Vector3.UP * 1.55, from + Vector3.UP * [1.05, 0.95][k])
		for avatar in row:
			await _settle(avatar, 6)
		await RenderingServer.frame_post_draw
		var shot := root.get_texture().get_image()
		shot.convert(Image.FORMAT_RGB8)
		sheet.blit_rect(shot, Rect2i(Vector2i.ZERO, size), Vector2i(0, k * size.y))
	for avatar in row:
		avatar.queue_free()
	return sheet


func _film(people: Array[Dictionary], folder: String) -> void:
	var turn := deg_to_rad(PLACES.halle[1])
	var ahead := Vector3.FORWARD.rotated(Vector3.UP, turn)
	var aside := Vector3.RIGHT.rotated(Vector3.UP, turn)
	var at := _floor_at("halle")
	var row: Array[Avatar] = []
	for i in people.size():
		row.append(_make(people[i], at + aside * (i - (people.size() - 1) / 2.0) * 0.95, turn))
	_camera.fov = 42.0
	for avatar in row:
		await _settle(avatar, 20)
	# 4 s gehen, 1 s stehen, 3 s bücken und aufrichten, je zwei Schritte der Bewegung je Bild
	for frame in 240:
		var time := frame / 30.0
		var walks := time < 4.0
		for step in 2:
			for avatar in row:
				avatar.stoop = sin(clampf((time - 4.8) / 2.8, 0.0, 1.0) * PI)
				avatar.position += ahead * WALK / 60.0 if walks else Vector3.ZERO
				avatar.update(null, WALK if walks else 0.0, false, 0.0, false)
			await process_frame
		var middle := at + ahead * WALK * minf(time, 4.0)
		_camera.look_at_from_position(middle + ahead.rotated(Vector3.UP, 0.75) * 2.7 + Vector3.UP * 1.45, middle + Vector3.UP * 0.92)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg(folder.path_join("film_%03d.jpg" % frame), 0.9)
	for avatar in row:
		avatar.queue_free()


func _moving(person: Dictionary) -> Image:
	var turn := deg_to_rad(PLACES.halle[1])
	var ahead := Vector3.FORWARD.rotated(Vector3.UP, turn)
	var from := _floor_at("halle")
	var avatar := _make(person, from, turn)
	_camera.fov = 40.0
	var sheet := Image.create(9 * SHOT / 2, 3 * SHOT / 2, false, Image.FORMAT_RGB8)
	for k in 9:
		var walks := k < 4 or k == 8
		avatar.stoop = [0.25, 0.5, 0.75, 1.0][k - 4] if k >= 4 and k < 8 else 0.0
		for frame in 24 if k < 4 and k > 0 else 60:
			if walks:
				avatar.global_position += ahead * WALK / 60.0
			avatar.update(null, WALK if walks else 0.0, k == 8, 0.0, false)
			await process_frame
		for row in 3:
			var at := avatar.global_position
			_camera.look_at_from_position(at + ahead.rotated(Vector3.UP, [0.4, 1.57, 2.8][row]) * 1.7 + Vector3.UP * 1.45, at + Vector3.UP * 1.1)
			await RenderingServer.frame_post_draw
			avatar.update(null, WALK if walks else 0.0, k == 8, 0.0, false)
			await process_frame
			await RenderingServer.frame_post_draw
			var shot := root.get_texture().get_image()
			shot.convert(Image.FORMAT_RGB8)
			shot.resize(SHOT / 2, SHOT / 2, Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(shot, Rect2i(0, 0, SHOT / 2, SHOT / 2), Vector2i(k, row) * SHOT / 2)
	avatar.queue_free()
	return sheet


## Zeit der Grafikkarte je Bild ohne Figuren, mit einer ganz nah und mit zwölf aus 4 m, je mit altem und neuem Stoff.
## old: früherer Figuren-Shader zum Vergleich; ohne ihn wird nur der Westenschnitt aus- und eingeschaltet.
func _measure(person: Dictionary, old: Shader = null) -> void:
	const NOW := preload("res://assets/shaders/worker.gdshader")
	var at := _floor_at("halle")
	var turn := deg_to_rad(PLACES.halle[1])
	var ahead := Vector3.FORWARD.rotated(Vector3.UP, turn)
	var aside := Vector3.RIGHT.rotated(Vector3.UP, turn)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	var crowd: Array[Avatar] = []
	for i in 12:
		crowd.append(_make(person, at + aside * (i % 6 - 2.5) * 0.7 + ahead * -(i / 6) * 0.8, turn))
	_camera.fov = 56.0
	# Doppelte Auflösung, damit der Shader und nicht das Rauschen zählt; alter und neuer Stoff abwechselnd im selben Lauf.
	root.scaling_3d_scale = 2.0
	var times := {}
	for turn_no in 4:
		for case: String in ["leer", "nah alt", "nah neu", "zwoelf alt", "zwoelf neu"]:
			for i in 12:
				crowd[i].visible = case.begins_with("zwoelf") or (case.begins_with("nah") and i == 2)
				if old:
					for look: ShaderMaterial in [crowd[i]._body_look, crowd[i]._head_look]:
						look.shader = NOW if case.ends_with("neu") else old
				else:
					crowd[i]._body_look.set_shader_parameter("tailored", case.ends_with("neu"))
			var near := crowd[2].global_position
			if case.begins_with("nah"):
				_camera.look_at_from_position(near + ahead * 0.6 + Vector3.UP * 1.3, near + Vector3.UP * 1.25)
			else:
				_camera.look_at_from_position(at + ahead * 4.0 + Vector3.UP * 1.6, at + Vector3.UP * 1.0)
			for frame in 70:
				for avatar in crowd:
					if avatar.visible:
						avatar.update(null, 0.0, false, 0.0, false)
				await process_frame
				if frame >= 20:
					times.get_or_add(case, []).append(RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
	for case: String in times:
		times[case].sort()
		print("GPU %s: %.2f ms" % [case, times[case][times[case].size() / 2]])


func _settle(avatar: Avatar, frames: int) -> void:
	for frame in frames:
		avatar.update(null, 0.0, false, 0.0, false)
		await process_frame


func _shot(avatar: Avatar) -> Image:
	await _settle(avatar, 8)
	await RenderingServer.frame_post_draw
	var shot := root.get_texture().get_image()
	shot.convert(Image.FORMAT_RGB8)
	shot.resize(SHOT, SHOT, Image.INTERPOLATE_LANCZOS)
	return shot
