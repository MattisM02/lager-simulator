extends SceneTree
## Jedes Teil aus der Fundkiste an der Figur, von allen Seiten und in Bewegung, als ein Bogen je Teil:
##   godot --path . --audio-driver Dummy --screen 1 --resolution 320x360 -s res://tools/wear_show.gd -- <Ordner> [Teil …]

const SIDES: Array[float] = [0.0, 45.0, 90.0, 180.0, 270.0]
const SHOT := Vector2i(320, 360)

var _camera := Camera3D.new()
var _avatar := Avatar.new()


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(args[0])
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
	root.add_child(_camera)
	root.add_child(_avatar)
	root.msaa_3d = Viewport.MSAA_4X
	_camera.fov = 26.0
	_camera.make_current()
	var hands: Array[Dictionary] = []
	for side: float in [-1.0, 1.0]:
		hands.append({"at": Transform3D(Basis.IDENTITY, Vector3(side * 0.2, 1.05, -0.42)), "bend": 0.3})
	for id: StringName in Wearables.LIST:
		if args.size() > 1 and String(id) not in args:
			continue
		var slot: StringName = Wearables.LIST[id].slot
		_avatar.wear({"worn": {slot: id}})
		var close := slot in [&"kopf", &"gesicht"]
		var low := slot == &"schuhe"
		var sheet := Image.create(SIDES.size() * SHOT.x, 4 * SHOT.y, false, Image.FORMAT_RGB8)
		# Stehen, gehen, tragen, hocken
		for row in 4:
			_avatar.low = 1.0 if row == 3 else 0.0
			_avatar.hold(hands)
			for i in 20:
				_avatar.update(null, 1.7 if row == 1 else 0.0, row == 2, 0.0, false)
				await process_frame
			var middle := Vector3(0, (1.7 if slot == &"kopf" else 1.62 if close else 0.3 if low else 1.1) - (0.55 if row == 3 and not low else 0.0), 0)
			for column in SIDES.size():
				var way := Vector3(0, 0.12, -1).rotated(Vector3.UP, deg_to_rad(SIDES[column])) * (1.6 if slot == &"kopf" else 1.35 if close else 2.0 if low else 3.6)
				_camera.look_at_from_position(middle + way, middle)
				sun.rotation = _camera.rotation + Vector3(-0.5, 0.5, 0)
				_avatar.update(null, 1.7 if row == 1 else 0.0, row == 2, 0.0, false)
				await process_frame
				await RenderingServer.frame_post_draw
				var shot := root.get_texture().get_image()
				shot.convert(Image.FORMAT_RGB8)
				shot.resize(SHOT.x, SHOT.y)
				sheet.blit_rect(shot, Rect2i(Vector2i.ZERO, SHOT), Vector2i(column, row) * SHOT)
		sheet.save_jpg(args[0].path_join(id + ".jpg"), 0.88)
	quit()
