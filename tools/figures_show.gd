extends SceneTree
## Figuren im echten Licht des Spiels, zum Vergleich vorher und nachher. Je Ort ein Bogen: Gesicht (0,7 m), Hinterkopf,
## Hand, ganze Figur (2 m) und alle zusammen aus 8 m:
##   godot --path . --audio-driver Dummy --screen 1 --resolution 640x640 -s res://tools/figures_show.gd -- <Ordner> [halle] [kantine] [draussen] [nur=<Nummer>]

const SHOT := 640
## Stand der Gruppe (Höhe wird gemessen) und Richtung, in die sie schaut (Grad).
const PLACES := {"halle": [Vector3(20, 1.5, 24.5), 90.0], "kantine": [Vector3(38.2, 1.5, 50.2), 90.0], "draussen": [Vector3(4.0, 1.0, 62.75), 90.0]}
## Spielfigur, Frau mit Sommersprossen, kräftiger Älterer, Mann mit dunkler Haut. Ohne Haarteile, die sind ein eigenes Thema.
const PEOPLE: Array[Dictionary] = [
	{},
	{"look": {&"body": 2, &"head": 1, &"tone": 1, &"eyes": 3, &"freckles": 8, &"smile": 6, &"cloth": 6, &"bare": 1}},
	{"look": {&"girth": 7, &"bulk": 7, &"head": 3, &"hairdo": 1, &"hair": 6, &"age": 7, &"cheeks": 8, &"wide": 7, &"eyes": 4, &"bare": 1}},
	{"look": {&"body": 1, &"head": 1, &"tone": 4, &"hairdo": 1, &"eyes": 1, &"cloth": 4, &"bare": 1}, "worn": {&"weste": &"weste_gold", &"haende": &"handschuhe_gold"}},
]

var _camera := Camera3D.new()


func _initialize() -> void:
	_run()


func _run() -> void:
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
	var people: Array[Avatar] = []
	for i in PEOPLE.size():
		if not "nur=%d" % i in args and Array(args).any(func(arg: String) -> bool: return arg.begins_with("nur=")):
			continue
		var avatar := Avatar.new()
		root.add_child(avatar)
		if not PEOPLE[i].is_empty():
			avatar.wear(PEOPLE[i])
		people.append(avatar)
	for place: String in PLACES:
		if args.size() == 1 or place in args or not PLACES.keys().any(func(name: String) -> bool: return name in args):
			var sheet := await _sheet(game, people, place)
			sheet.save_jpg(args[0].path_join(place + ".jpg"), 0.92)
	quit()


func _sheet(game: Game, people: Array[Avatar], place: String) -> Image:
	var spot: Vector3 = PLACES[place][0]
	var turn := deg_to_rad(PLACES[place][1])
	var down := game.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(spot, spot + Vector3.DOWN * 9.0))
	print("%s: Boden %s" % [place, down.get("position", "keiner")])
	var floor_at: Vector3 = down.get("position", spot)
	var ahead := Vector3.FORWARD.rotated(Vector3.UP, turn)
	var aside := Vector3.RIGHT.rotated(Vector3.UP, turn)
	for i in people.size():
		people[i].global_position = floor_at + aside * (i - (people.size() - 1) * 0.5) * 0.9
		people[i].rotation.y = turn
	await _settle(people, 40)
	var sheet := Image.create(people.size() * SHOT, 5 * SHOT, false, Image.FORMAT_RGB8)
	for i in people.size():
		for other in people:
			other.visible = other == people[i]
		var bones := people[i].find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
		var head := _bone(bones, "Bip01 Head") + Vector3.UP * 0.07
		var hand := _bone(bones, "Bip01 R Finger2")
		var middle := people[i].global_position + Vector3.UP * 0.95
		# Auge, Ziel, Bildwinkel
		var shots := [
			[head + ahead.rotated(Vector3.UP, 0.35) * 0.7, head, 30.0],
			[head + ahead.rotated(Vector3.UP, 2.35) * 0.7, head, 30.0],
			[hand + (ahead - aside * 0.9 + Vector3.UP * 0.25).normalized() * 0.55, hand, 30.0],
			[middle + (ahead.rotated(Vector3.UP, -0.3) * 2.0 + Vector3.UP * 0.6), middle, 56.0],
		]
		for row in 4:
			_camera.look_at_from_position(shots[row][0], shots[row][1])
			_camera.fov = shots[row][2]
			sheet.blit_rect(await _shot(people), Rect2i(0, 0, SHOT, SHOT), Vector2i(i, row) * SHOT)
	for other in people:
		other.show()
	_camera.look_at_from_position(floor_at + ahead * 8.0 + Vector3.UP * 1.65, floor_at + Vector3.UP * 0.95)
	_camera.fov = 34.0
	sheet.blit_rect(await _shot(people), Rect2i(0, 0, SHOT, SHOT), Vector2i(0, 4) * SHOT)
	return sheet


func _bone(bones: Skeleton3D, title: String) -> Vector3:
	return bones.global_transform * bones.get_bone_global_pose(bones.find_bone(title)).origin


func _settle(people: Array[Avatar], frames: int) -> void:
	for frame in frames:
		for avatar in people:
			avatar.update(null, 0.0, false, 0.0, false)
		await process_frame


func _shot(people: Array[Avatar]) -> Image:
	await _settle(people, 8)
	await RenderingServer.frame_post_draw
	var shot := root.get_texture().get_image()
	shot.convert(Image.FORMAT_RGB8)
	shot.resize(SHOT, SHOT)
	return shot
