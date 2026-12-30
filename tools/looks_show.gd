extends SceneTree
## Was sich an Gesicht und Körper einstellen lässt, als Bögen: Köpfe, Regler ganz links und ganz rechts, Gewürfelte, Körper.
##   godot --path . --audio-driver Dummy --screen 1 --resolution 300x340 -s res://tools/looks_show.gd -- <Ordner> [Bogen …]

const SHOT := Vector2i(240, 272)

var _folder := ""
var _camera := Camera3D.new()
var _avatar := Avatar.new()
var _only: Array = []


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	_folder = args[0]
	_only = args.slice(1)
	DirAccess.make_dir_recursive_absolute(_folder)
	root.msaa_3d = Viewport.MSAA_4X
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color(0.32, 0.35, 0.38)
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color(0.8, 0.86, 0.95)
	world.environment.ambient_light_energy = 0.55
	world.environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	root.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 150, 0)
	sun.light_energy = 1.5
	root.add_child(sun)
	root.add_child(_camera)
	root.add_child(_avatar)
	_camera.make_current()
	var heads: Array = []
	for body: int in [0, 2]:
		for head in Looks.count(&"head", {&"body": body}):
			heads.append(Looks.change(Looks.change({}, &"body", body), &"head", head))
	await _sheet("koepfe", heads, 0.0, true, true)
	await _sheet("koepfe_seite", heads, 80.0, true, true)
	var sliders: Array = []
	for id: StringName in Looks.FACE:
		if Looks.is_slider(id):
			sliders.append_array([Looks.change({}, id, 0), Looks.change({}, id, Looks.STEPS)])
	await _sheet("regler", sliders, 30.0, true, true)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var dice: Array = []
	for i in 18:
		dice.append(Looks.random(rng))
	await _sheet("wuerfel", dice, 25.0, true, false)
	var bodies: Array = []
	for body in 3:
		for id: StringName in [&"girth", &"bulk"]:
			for to: int in [0, Looks.STEPS]:
				bodies.append(Looks.change(Looks.change({}, &"body", body), id, to))
		for color: int in [1, 4]:
			bodies.append(Looks.change(Looks.change(Looks.change({}, &"body", body), &"helmet", color), &"cloth", color))
	await _sheet("koerper", bodies, 35.0, false, false)
	quit()


## bare: ohne Helm, dafür mit Kopfhörern, damit man Haare sieht.
func _sheet(title: String, looks: Array, turn: float, close: bool, bare: bool) -> void:
	if not _only.is_empty() and title not in _only:
		return
	var across := 9 if close else 6
	var sheet := Image.create(across * SHOT.x, ceili(looks.size() / float(across)) * SHOT.y, false, Image.FORMAT_RGB8)
	_camera.fov = 22.0 if close else 30.0
	for i in looks.size():
		_avatar.wear({"worn": {&"kopf": &"kopfhoerer"} if bare else {}, "look": looks[i]})
		var small := 0.068 if Looks.is_small(looks[i]) else 0.0
		var middle := Vector3(0, (1.66 if close else 0.95) - small, 0)
		_camera.look_at_from_position(middle + Vector3(0, 0.05, -1).rotated(Vector3.UP, deg_to_rad(turn)) * (1.05 if close else 3.8), middle)
		for wait in 6:
			_avatar.update(null, 0.0, false, 0.0, false)
			await process_frame
		await RenderingServer.frame_post_draw
		var shot := root.get_texture().get_image()
		shot.convert(Image.FORMAT_RGB8)
		shot.resize(SHOT.x, SHOT.y, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(shot, Rect2i(Vector2i.ZERO, SHOT), Vector2i(i % across, i / across) * SHOT)
	sheet.save_jpg(_folder.path_join(title + ".jpg"), 0.9)
