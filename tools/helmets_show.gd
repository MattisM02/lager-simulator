extends SceneTree
## Ein Spaßhelm (FunHelmets) im Licht der Halle, als Bogen:
##   godot --path . --audio-driver Dummy --screen 1 --resolution 640x640 -s res://tools/helmets_show.gd -- <Datei.jpg> <Teil> [Bogen]
## Ohne Bogen: von vorn, schräg, von links, von hinten, von rechts und im Ganzen aus 2 m.
## film: Die Figur geht eine freie Strecke hin, rennt zurück und bleibt stehen, die Kamera fährt mit. Für ein Video:
##   godot ... --resolution 960x540 --write-movie <Datei.avi> --fixed-fps 30 -s res://tools/helmets_show.gd -- - <Teil> film
## messen: GPU-Zeit je Bild ohne Seifenblasen und mit vollem Vorrat, auf hoher Grafik.
## nah: drei große Bilder für die Einzelheiten, das dritte von unten. koepfe: alle neun Köpfe von schräg vorn und schräg hinten. mit: mit Frisuren, Brillen, Ohrhörer und anderem im Gesicht.

const SHOT := 400
const PLACE := Vector3(20, 1.5, 24.5)
const TURN := 90.0
## Frisuren, die unter dem Rand am weitesten abstehen, und alles, was im Gesicht und am Ohr sitzen kann.
const WITH: Array[Dictionary] = [
	{"look": {&"bare": 1, &"hairdo": 2}}, {"look": {&"bare": 1, &"hairdo": 3}}, {"look": {&"body": 2, &"head": 1, &"bare": 1, &"hairdo": 3}},
	{"look": {&"body": 2, &"head": 1, &"bare": 1}}, {"look": {&"body": 2, &"head": 2, &"bare": 1}},
	{"worn": {&"gesicht": &"schutzbrille"}}, {"worn": {&"gesicht": &"sonnenbrille"}}, {"worn": {&"gesicht": &"sternbrille"}},
	{"worn": {&"gesicht": &"bleistift"}}, {"worn": {&"gesicht": &"rote_nase"}}, {"worn": {&"ohr": &"einzelhoerer"}},
	{"look": {&"beard": 8, &"jaw": 8, &"cheeks": 8, &"wide": 8, &"ears": 8}},
]

var _camera := Camera3D.new()
var _avatar := Avatar.new()
var _part := &""
var _ahead := Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(TURN))


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	_part = StringName(args[1])
	Settings._values[&"grafik"] = 0 if "film" in args or "messen" in args else 2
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
	root.add_child(_avatar)
	var down := game.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(PLACE, PLACE + Vector3.DOWN * 9.0))
	_avatar.global_position = down.get("position", PLACE)
	_avatar.rotation.y = deg_to_rad(TURN)
	var sheet: Image
	if "film" in args:
		await _film()
		quit()
		return
	if "messen" in args:
		await _measure(game)
		quit()
		return
	if "koepfe" in args:
		sheet = Image.create(9 * SHOT, 2 * SHOT, false, Image.FORMAT_RGB8)
		var column := 0
		for body: int in [0, 2]:
			for head in Looks.HEADS[body == 2].size():
				_wear({"look": {&"body": body, &"head": head, &"bare": 1}})
				for row in 2:
					sheet.blit_rect(await _shot([0.6, 2.5][row], 0.72), Rect2i(0, 0, SHOT, SHOT), Vector2i(column, row) * SHOT)
				column += 1
	elif "nah" in args:
		sheet = Image.create(3 * 800, 800, false, Image.FORMAT_RGB8)
		_wear({})
		var near: Array[float] = [0.6, -2.3, 0.0]
		for column in near.size():
			await _shot(near[column], 0.62)
			if column == 2:
				# Von unten: Sieht man in die Schale?
				_camera.look_at_from_position(_camera.global_position + Vector3.DOWN * 0.42, _camera.global_position - _ahead * 0.62 + Vector3.DOWN * 0.02)
			await _settle(4)
			await RenderingServer.frame_post_draw
			var big := root.get_texture().get_image()
			big.convert(Image.FORMAT_RGB8)
			big.resize(800, 800, Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(big, Rect2i(0, 0, 800, 800), Vector2i(column * 800, 0))
	elif "mit" in args:
		sheet = Image.create(6 * SHOT, 4 * SHOT, false, Image.FORMAT_RGB8)
		for column in WITH.size():
			_wear(WITH[column])
			for row in 2:
				sheet.blit_rect(await _shot([0.75, -1.45][row], 0.66), Rect2i(0, 0, SHOT, SHOT), Vector2i(column % 6, column / 6 * 2 + row) * SHOT)
	else:
		sheet = Image.create(6 * SHOT, SHOT, false, Image.FORMAT_RGB8)
		_wear({})
		var turns: Array[float] = [0.0, 0.7, PI / 2.0, PI, -PI / 2.0]
		for column in turns.size():
			sheet.blit_rect(await _shot(turns[column], 0.8), Rect2i(0, 0, SHOT, SHOT), Vector2i(column, 0) * SHOT)
		var middle := _avatar.global_position + Vector3.UP * 1.05
		_camera.look_at_from_position(middle + _ahead.rotated(Vector3.UP, -0.35) * 2.0 + Vector3.UP * 0.55, middle)
		_camera.fov = 56.0
		sheet.blit_rect(await _picture(), Rect2i(0, 0, SHOT, SHOT), Vector2i(5, 0) * SHOT)
	sheet.save_jpg(args[0], 0.92)
	quit()


## Geht die längste freie Strecke ab hier hin, rennt sie zurück, geht bis zur Mitte und bleibt dort stehen.
## Die Kamera steht neben der Mitte der Strecke und schwenkt mit: Die Blasen bleiben hinter der Figur in der Luft.
func _film() -> void:
	_wear({})
	var space := _avatar.get_world_3d().direct_space_state
	var from := _avatar.global_position + Vector3.UP
	var way := Vector3.FORWARD
	var far := 0.0
	for i in 24:
		var tried := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 24.0)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + tried * 30.0))
		var free: float = from.distance_to(hit.position) if hit else 30.0
		if free > far:
			far = free
			way = tried
	far = minf(far - 2.0, 24.0)
	var side := way.cross(Vector3.UP)
	if space.intersect_ray(PhysicsRayQueryParameters3D.create(from + way * far * 0.5, from + way * far * 0.5 + side * 3.5)):
		side = -side
	print("FILM Strecke %.1f m" % far)
	var start := _avatar.global_position
	var tripod := start + way * far * 0.5 + side * 2.4 + Vector3.UP * 1.95
	_camera.fov = 50.0
	var run := Balance.WALK_SPEED * Balance.SPRINT
	# [Tempo, Richtung, Dauer]: hin gehen, zurück rennen, bis zur Mitte gehen, stehen.
	var legs := [[Balance.WALK_SPEED, 1.0, far / Balance.WALK_SPEED], [run, -1.0, far / run], [Balance.WALK_SPEED, 1.0, far * 0.5 / Balance.WALK_SPEED], [0.0, 1.0, 4.0]]
	var gone := 0.0
	var aim := start + Vector3.UP * 1.8
	for leg: Array in legs:
		var travel: Vector3 = way * leg[1]
		_avatar.rotation.y = atan2(-travel.x, -travel.z)
		var left: float = leg[2]
		while left > 0.0:
			var step := root.get_process_delta_time()
			left -= step
			gone += leg[0] * leg[1] * step
			_avatar.global_position = start + way * gone
			_avatar.update(null, leg[0], false, 0.0, false)
			# Der Schwenk hinkt etwas nach, so bleibt die Spur der Blasen im Bild.
			aim = aim.lerp(_avatar.global_position + Vector3.UP * 1.85 - travel * minf(leg[0], 1.0) * 1.2, minf(step * 4.0, 1.0))
			_camera.look_at_from_position(tripod, aim)
			await process_frame


## GPU-Zeit je Bild: erst ohne Blasen, dann mit vollem Vorrat rund um die Figur, dann wieder ohne.
func _measure(game: Game) -> void:
	_wear({})
	var head := _avatar.global_position + Vector3.UP * 1.75
	_camera.look_at_from_position(head + _ahead.rotated(Vector3.UP, 0.4) * 1.9, head + Vector3.UP * 0.3)
	_camera.fov = 52.0
	var view := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(view, true)
	game._auto_quality = false
	var pool := SoapBubbles.of(game)
	for phase: String in ["ohne", "mit", "ohne", "mit"]:
		var sum := 0.0
		var frames := 0
		var most := 0
		var began := Time.get_ticks_msec()
		while Time.get_ticks_msec() - began < 12000:
			_avatar.update(null, 0.0, false, 0.0, false)
			if phase == "mit":
				for owner in range(1, 9):
					pool.blow(owner, head + Vector3(randf_range(-0.8, 0.8), randf_range(0.0, 0.5), randf_range(-0.8, 0.8)), Vector3.ZERO)
			await process_frame
			if phase == "mit" and frames == 8 and not OS.get_cmdline_user_args()[0].begins_with("-"):
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_jpg(OS.get_cmdline_user_args()[0], 0.92)
			# Die erste Sekunde zählt nicht: Da platzen noch Blasen oder entstehen erst.
			if Time.get_ticks_msec() - began > 6000:
				sum += RenderingServer.viewport_get_measured_render_time_gpu(view)
				frames += 1
				most = maxi(most, pool.count())
		print("MESSUNG %s: %.3f ms GPU je Bild, %d Bilder, höchstens %d Blasen" % [phase, sum / maxi(frames, 1), frames, most])


func _wear(what: Dictionary) -> void:
	var worn: Dictionary = what.get("worn", {}).duplicate()
	worn[&"kopf"] = _part
	_avatar.wear({"look": what.get("look", {}), "worn": worn})


## Der Kopf aus der Richtung turn (0 = von vorn, im Bogenmaß um die Hochachse) aus far Metern.
func _shot(turn: float, far: float) -> Image:
	await _settle(12)
	var bones := _avatar.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var head := bones.global_transform * bones.get_bone_global_pose(bones.find_bone("Bip01 Head")).origin + Vector3.UP * 0.115
	# Von vorn auf Augenhöhe, damit man unter den Schirm sieht.
	var lift := -0.12 if is_zero_approx(turn) else 0.05
	_camera.look_at_from_position(head + _ahead.rotated(Vector3.UP, turn) * far + Vector3.UP * lift, head + Vector3.UP * minf(lift, 0.0) * 0.4)
	_camera.fov = 36.0
	return await _picture()


func _settle(frames: int) -> void:
	for frame in frames:
		_avatar.update(null, 0.0, false, 0.0, false)
		await process_frame


func _picture() -> Image:
	await _settle(8)
	await RenderingServer.frame_post_draw
	var shot := root.get_texture().get_image()
	shot.convert(Image.FORMAT_RGB8)
	shot.resize(SHOT, SHOT, Image.INTERPOLATE_LANCZOS)
	return shot
