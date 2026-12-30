extends SceneTree
## Ein Spaßhelm (FunHelmets) im Licht der Halle, als Bogen:
##   godot --path . --audio-driver Dummy --screen 1 --resolution 640x640 -s res://tools/helmets_show.gd -- <Datei.jpg> <Teil> [Bogen]
## Ohne Bogen: von vorn, schräg, von links, von hinten, von rechts und im Ganzen aus 2 m.
## film: Die Figur geht und rennt eine Strecke hin und her und bleibt stehen, die Kamera fährt vor ihr her. Für ein Video:
##   godot ... --resolution 1280x720 --write-movie <Datei.avi> --fixed-fps 30 -s res://tools/helmets_show.gd -- - <Teil> film
## messen: GPU-Zeit je Bild mit vollem Vorrat an Seifenblasen, abwechselnd gezeigt und versteckt, auf hoher Grafik.
## haltung: gebückt, tragend, geduckt und gebückt tragend.
## nah: drei große Bilder für die Einzelheiten, das dritte von unten. koepfe: alle neun Köpfe von schräg vorn und schräg hinten. mit: mit Frisuren, Brillen, Ohrhörer und anderem im Gesicht.
## frisur: mehrere Kopfteile (<Teil> als Liste mit Kommas) über Bob und Tolle, je schräg von vorn und von der Seite.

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
## Frisuren, deren Strähnen über die Schläfe bis vor das Ohr fallen: Dort sitzen Dosen, Fläschchen und Bügel.
const HAIR: Array[Dictionary] = [
	{&"bare": 1, &"hairdo": &"bob"}, {&"body": 2, &"head": 1, &"bare": 1, &"hairdo": &"bob"}, {&"bare": 1, &"hairdo": &"tolle"},
]

var _avatar := Avatar.new()
var _part := &""
var _carrying := false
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
	# Sonst wachsen neue Frisuren erst ein paar Bilder später.
	_avatar.hair_at_once = true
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
	elif "haltung" in args:
		# Gebückt, tragend, geduckt und gebückt tragend von schräg vorn: Stößt der Helm irgendwo an?
		sheet = Image.create(4 * SHOT, SHOT, false, Image.FORMAT_RGB8)
		_wear({})
		var poses := [[Balance.STOOP_MOST, false, 0.0, PI / 2.0], [0.0, true, 0.0, PI / 2.0], [0.0, false, 1.0, PI / 2.0], [Balance.STOOP_MOST, true, 0.0, 0.6]]
		for column in poses.size():
			_avatar.stoop = poses[column][0]
			_carrying = poses[column][1]
			_avatar.low = poses[column][2]
			# Erst wenn die Haltung steht, weiß die Kamera, wo der Kopf ist.
			await _settle(24)
			sheet.blit_rect(await _shot(poses[column][3], 1.7, true), Rect2i(0, 0, SHOT, SHOT), Vector2i(column, 0) * SHOT)
	elif "frisur" in args:
		# Je Zeile eine Frisur, je Teil zwei Spalten: schräg von vorn und genau von der Seite.
		var parts := args[1].split(",")
		sheet = Image.create(parts.size() * 2 * SHOT, HAIR.size() * SHOT, false, Image.FORMAT_RGB8)
		for row in HAIR.size():
			var look: Dictionary = HAIR[row].duplicate()
			look[&"hairdo"] = HairStyles.LIST.find(look[&"hairdo"])
			for column in parts.size():
				_part = StringName(parts[column])
				_wear({"look": look})
				for view in 2:
					sheet.blit_rect(await _shot([0.6, PI / 2.0][view], 0.62), Rect2i(0, 0, SHOT, SHOT), Vector2i(column * 2 + view, row) * SHOT)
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


## Geht eine freie Strecke hin, rennt zurück, geht wieder hin, rennt zurück und bleibt stehen.
## Die Kamera fährt schräg vor der Figur her und sieht zurück: So liegt die Spur der Blasen neben ihr im Bild.
## Die Figur füllt etwa die halbe Bildhöhe. An jeder Wende ein Schnitt.
func _film() -> void:
	_wear({})
	var space := _avatar.get_world_3d().direct_space_state
	var from := _avatar.global_position + Vector3.UP
	var way := Vector3.FORWARD
	var far := 0.0
	for i in 24:
		var tried := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 24.0)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + tried * 40.0))
		var free: float = from.distance_to(hit.position) if hit else 40.0
		if free > far:
			far = free
			way = tried
	# Vor und hinter der Strecke braucht die Kamera Platz.
	var start := _avatar.global_position + way * 5.5
	far = minf(far - 12.0, 18.0)
	# Auf der freien Seite: Gegenüber steht die Wand.
	var side := -way.cross(Vector3.UP)
	_camera.fov = 42.0
	var run := Balance.WALK_SPEED * Balance.SPRINT
	# [Tempo, Ziel auf der Strecke von 0 bis 1]
	var legs := [[Balance.WALK_SPEED, 1.0], [run, 0.0], [Balance.WALK_SPEED, 1.0], [run, 0.0]]
	var gone := 0.0
	var travel := way
	_avatar.global_position = start
	_avatar.rotation.y = atan2(-way.x, -way.z)
	for frame in 20:
		_avatar.update(null, 0.0, false, 0.0, false)
		_aim(travel, side)
		await process_frame
	# Ab hier zählt der Film: Davor liegen Laden und Startbild.
	print("FILM Strecke %.1f m, Beginn bei Bild %d" % [far, Engine.get_frames_drawn()])
	for leg: Array in legs:
		var to: float = leg[1] * far
		var forth := signf(to - gone)
		travel = way * forth
		_avatar.rotation.y = atan2(-travel.x, -travel.z)
		while (to - gone) * forth > 0.0:
			var step := root.get_process_delta_time()
			gone += leg[0] * forth * step
			_avatar.global_position = start + way * gone
			_avatar.update(null, leg[0], false, 0.0, false)
			_aim(travel, side)
			await process_frame
	var left := 3.5
	while left > 0.0:
		left -= root.get_process_delta_time()
		_avatar.update(null, 0.0, false, 0.0, false)
		_aim(travel, side)
		await process_frame
	print("FILM Ende bei Bild %d" % Engine.get_frames_drawn())


## Stellt die Kamera schräg vor die Figur, die in Richtung travel unterwegs ist.
func _aim(travel: Vector3, side: Vector3) -> void:
	var feet := _avatar.global_position
	_camera.look_at_from_position(feet + travel * 1.8 + side * 3.9 + Vector3.UP * 1.6, feet - travel * 1.4 + Vector3.UP * 1.5)


## GPU-Zeit je Bild mit vollem Vorrat an Blasen rund um die Figur, abwechselnd je zehn Bilder gezeigt und versteckt.
## Es zählt der Unterschied benachbarter Blöcke: Andere Programme auf dem Rechner verschieben beide gleich.
func _measure(game: Game) -> void:
	_wear({})
	var head := _avatar.global_position + Vector3.UP * 1.75
	_camera.look_at_from_position(head + _ahead.rotated(Vector3.UP, 0.4) * 1.9, head + Vector3.UP * 0.3)
	_camera.fov = 52.0
	var view := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(view, true)
	game._auto_quality = false
	var pool := SoapBubbles.of(game)
	var blocks: Array[float] = []
	var calls := {false: 0, true: 0}
	var corners := {false: 0, true: 0}
	var most := 0
	var saved := OS.get_cmdline_user_args()[0].begins_with("-")
	var began := Time.get_ticks_msec()
	while Time.get_ticks_msec() - began < 80000 or blocks.size() % 2 == 1:
		var shown := blocks.size() % 2 == 1
		pool.layers = 1 if shown else 0
		var times: Array[float] = []
		for frame in 10:
			_avatar.update(null, 0.0, false, 0.0, false)
			for owner in range(1, 9):
				pool.blow(owner, head + Vector3(randf_range(-0.8, 0.8), randf_range(0.0, 0.5), randf_range(-0.8, 0.8)), Vector3.ZERO)
			await process_frame
			# Die ersten Bilder eines Blocks zählen nicht: Die Messung hinkt ein, zwei Bilder nach.
			if frame < 4:
				continue
			times.append(RenderingServer.viewport_get_measured_render_time_gpu(view))
			calls[shown] = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
			corners[shown] = int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
			most = maxi(most, pool.count())
			if shown and not saved and blocks.size() >= 3:
				saved = true
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_jpg(OS.get_cmdline_user_args()[0], 0.92)
		times.sort()
		blocks.append(times[times.size() / 2])
	var hidden: Array[float] = []
	var seen: Array[float] = []
	var more: Array[float] = []
	for pair in blocks.size() / 2:
		hidden.append(blocks[pair * 2])
		seen.append(blocks[pair * 2 + 1])
		more.append(blocks[pair * 2 + 1] - blocks[pair * 2])
	for list: Array[float] in [hidden, seen, more]:
		list.sort()
	print("MESSUNG %d Blockpaare, %d Blasen: ohne %.3f ms GPU je Bild, mit %.3f ms, Unterschied im Median %+.3f ms (mittlere Hälfte %+.3f bis %+.3f)" % [more.size(), most, hidden[hidden.size() / 2], seen[seen.size() / 2], more[more.size() / 2], more[more.size() / 4], more[more.size() * 3 / 4]])
	print("MESSUNG Zeichenaufrufe %d ohne, %d mit; Dreiecke %d ohne, %d mit" % [calls[false], calls[true], corners[false], corners[true]])


func _wear(what: Dictionary) -> void:
	var worn: Dictionary = what.get("worn", {}).duplicate()
	worn[&"kopf"] = _part
	_avatar.wear({"look": what.get("look", {}), "worn": worn})


## Der Kopf aus der Richtung turn (0 = von vorn, im Bogenmaß um die Hochachse) aus far Metern.
func _shot(turn: float, far: float, posed := false) -> Image:
	await _settle(12)
	var bones := _avatar.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var head := bones.global_transform * bones.get_bone_global_pose(bones.find_bone("Bip01 Head")).origin + Vector3.UP * 0.115
	if posed:
		# Bücken und Ducken rechnet das Skelett erst beim Zeichnen ein: Nur der Halter am Kopf weiß, wo er dann ist.
		head = _avatar._worn_gear[0].global_position + Vector3.UP * 0.05
	# Von vorn auf Augenhöhe, damit man unter den Schirm sieht.
	var lift := -0.12 if is_zero_approx(turn) else 0.05
	_camera.look_at_from_position(head + _ahead.rotated(Vector3.UP, turn) * far + Vector3.UP * lift, head + Vector3.UP * minf(lift, 0.0) * 0.4)
	_camera.fov = 36.0
	return await _picture()


func _settle(frames: int) -> void:
	for frame in frames:
		_avatar.update(null, 0.0, _carrying, 0.0, false)
		await process_frame


func _picture() -> Image:
	await _settle(8)
	await RenderingServer.frame_post_draw
	var shot := root.get_texture().get_image()
	shot.convert(Image.FORMAT_RGB8)
	shot.resize(SHOT, SHOT, Image.INTERPOLATE_LANCZOS)
	return shot
