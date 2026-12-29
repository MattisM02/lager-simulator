extends SceneTree
## Matze von vorn, von der Seite, nah, beim Zeigen und Gehen, ohne das ganze Lager:
##   godot --path . --audio-driver Dummy --screen 1 --resolution 1600x900 -s res://tools/matze_show.gd -- <Ordner> [kopf=m102]

var _folder := ""
var _camera := Camera3D.new()
var _avatar := Avatar.new()


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	_folder = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(_folder)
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
	sun.rotation_degrees = Vector3(-42, 155, 0)
	sun.light_energy = 1.5
	sun.shadow_enabled = true
	root.add_child(sun)
	var floor := MeshInstance3D.new()
	floor.mesh = PlaneMesh.new()
	(floor.mesh as PlaneMesh).size = Vector2(12, 12)
	floor.material_override = Geo.material(Color(0.36, 0.37, 0.38), 0.8)
	root.add_child(floor)
	root.add_child(_camera)
	_avatar.outfit = Matze.LOOK.duplicate()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("kopf="):
			_avatar.outfit.head = arg.get_slice("=", 1)
	root.add_child(_avatar)
	_avatar.keep_left_hand_up()
	await _shoot("vorn", Vector3(0.3, 1.45, -2.6), Vector3(0, 0.95, 0), 42.0)
	await _shoot("schraeg", Vector3(-1.9, 1.5, -1.8), Vector3(0, 0.95, 0), 42.0)
	await _shoot("seite_rechts", Vector3(2.3, 1.4, -0.9), Vector3(0, 0.95, 0), 42.0)
	await _shoot("hinten", Vector3(-1.0, 1.6, 2.4), Vector3(0, 0.95, 0), 42.0)
	await _shoot("gesicht", Vector3(0.12, 1.68, -0.95), Vector3(0, 1.62, 0), 30.0)
	await _shoot("gesicht_seite", Vector3(-0.7, 1.68, -0.6), Vector3(0, 1.62, 0), 30.0)
	_avatar.point_at(Vector3(4, 0.8, -2))
	await _shoot("hand", Vector3(1.3, 1.5, -1.9), Vector3(0.62, 1.3, -0.4), 24.0)
	await _shoot("zeigen", Vector3(-0.6, 1.5, -2.7), Vector3(0.1, 1.0, 0), 46.0)
	_avatar.point_at(Vector3.INF)
	_avatar.check_time(true)
	await _shoot("uhr", Vector3(0.6, 1.5, -2.2), Vector3(0, 1.1, 0), 42.0)
	_avatar.check_time(false)
	_avatar.tap(true)
	await _shoot("wippen", Vector3(1.0, 0.7, -1.6), Vector3(0, 0.3, 0), 46.0)
	await _shoot("gehen", Vector3(1.9, 1.4, -1.8), Vector3(0, 0.95, 0), 42.0, 1.9)
	quit()


func _shoot(name: String, from: Vector3, to: Vector3, fov: float, speed := 0.0) -> void:
	_camera.make_current()
	_camera.fov = fov
	_camera.look_at_from_position(from, to)
	for i in 70:
		_avatar.update(null, speed, false, 0.0, false)
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_folder.path_join(name + ".png"))
