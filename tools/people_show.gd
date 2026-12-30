extends SceneTree
## Sechs verschiedene Figuren aus dem Editor am Spind, oben im Ganzen, unten das Gesicht:
##   godot --path . --audio-driver Dummy --screen 1 --resolution 480x640 -s res://tools/people_show.gd -- <Datei.jpg> [saat=<Zahl>]
## Mit saat= sind sie gewürfelt statt ausgesucht.

const SHOT := Vector2i(480, 640)
## Erfundene Leute: Einstellungen aus Looks und getragene Teile.
const PEOPLE: Array[Dictionary] = [
	{"look": {&"body": 1, &"head": 0, &"tone": 5, &"hairdo": 2, &"hair": 1, &"eyes": 1, &"lips": 7, &"nose_wide": 6, &"smile": 6, &"beard": 3, &"cloth": 3, &"bare": 1}, "worn": {&"weste": &"weste_limette"}},
	{"look": {&"body": 2, &"head": 1, &"tone": 1, &"hairdo": 3, &"hair": 4, &"eyes": 3, &"freckles": 8, &"smile": 7, &"nose": 2, &"cloth": 6, &"bare": 1}, "worn": {&"weste": &"weste_pink", &"schuhe": &"schuhe_weiss"}},
	{"look": {&"girth": 8, &"bulk": 7, &"head": 3, &"hairdo": 1, &"hair": 6, &"moustache": 2, &"age": 7, &"cheeks": 8, &"wide": 8, &"nose": 7, &"eyes": 4, &"cloth": 5, &"bare": 1}, "worn": {}},
	{"look": {&"body": 2, &"head": 3, &"tone": 3, &"hairdo": 5, &"hair": 1, &"eyes": 2, &"lips": 7, &"jaw": 2, &"cloth": 1, &"bare": 1}, "worn": {&"weste": &"weste_petrol", &"gesicht": &"sonnenbrille"}},
	{"look": {&"head": 4, &"tone": 2, &"hairdo": 6, &"hair": 9, &"eyes": 5, &"jaw": 7, &"chin": 7, &"long": 7, &"brows": 1, &"bulk": 0, &"cloth": 2, &"bare": 1}, "worn": {&"weste": &"weste_blau", &"haende": &"handschuhe_rot"}},
	{"look": {&"body": 1, &"head": 1, &"tone": 4, &"hairdo": 4, &"hair": 2, &"beard": 8, &"ears": 7, &"eyes": 1, &"cloth": 4, &"bare": 1}, "worn": {&"weste": &"weste_gold", &"haende": &"handschuhe_gold"}},
]


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color(0.32, 0.35, 0.38)
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color(0.8, 0.86, 0.95)
	world.environment.ambient_light_energy = 0.6
	world.environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	root.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.light_energy = 1.4
	root.add_child(sun)
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.fov = 26.0
	camera.make_current()
	root.msaa_3d = Viewport.MSAA_4X
	var avatar := Avatar.new()
	root.add_child(avatar)
	var rng := RandomNumberGenerator.new()
	var rolled := false
	for arg in args:
		if arg.begins_with("saat="):
			rng.seed = int(arg.get_slice("=", 1))
			rolled = true
	var sheet := Image.create(PEOPLE.size() * SHOT.x, 3 * SHOT.y, false, Image.FORMAT_RGB8)
	for i in PEOPLE.size():
		avatar.wear({"look": Looks.random(rng)} if rolled else PEOPLE[i])
		for frame in 20:
			avatar.update(null, 0.0, false, 0.0, false)
			await process_frame
		var small := Looks.is_small(PEOPLE[i].look) and not rolled
		for row in 3:
			var middle := Vector3(0, 0.95 if row == 0 else 1.6 if small else 1.67, 0)
			var way := Vector3(0, 0.1, -1).rotated(Vector3.UP, deg_to_rad(20.0 if row < 2 else 130.0)) * (4.4 if row == 0 else 1.15)
			camera.look_at_from_position(middle + way, middle)
			sun.rotation = camera.rotation + Vector3(-0.5, 0.5, 0)
			await process_frame
			await RenderingServer.frame_post_draw
			var shot := root.get_texture().get_image()
			shot.convert(Image.FORMAT_RGB8)
			shot.resize(SHOT.x, SHOT.y)
			sheet.blit_rect(shot, Rect2i(Vector2i.ZERO, SHOT), Vector2i(i, row) * SHOT)
	sheet.save_jpg(args[0], 0.9)
	quit()
