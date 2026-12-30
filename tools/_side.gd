extends SceneTree
func _initialize() -> void: _run()
func _run() -> void:
	create_timer(60.0, true, false, true).timeout.connect(quit)
	await process_frame
	var world := Node3D.new(); root.add_child(world)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-35, 60, 0); world.add_child(sun)
	var env := WorldEnvironment.new(); env.environment = Environment.new(); env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.5, 0.55, 0.6); env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color.WHITE; env.environment.ambient_light_energy = 0.6; world.add_child(env)
	var camera := Camera3D.new(); world.add_child(camera); camera.projection = Camera3D.PROJECTION_ORTHOGONAL; camera.size = 1.6; camera.current = true
	var sheet := Image.create(4 * 480, 3 * 540, false, Image.FORMAT_RGB8)
	var body := 0
	var all: Array[Avatar] = []
	for number in [1, 2, 3, 4]:
		var row := 0
		for ahead: float in [-0.1, -0.03, 0.03]:
			var place := Node3D.new(); world.add_child(place)
			var g := Geo.new()
			var orange := Geo.material(Color(0.75, 0.33, 0.1), 0.6)
			g.box(orange, Vector3(0.4, 0.025, 0.4), Vector3(0, 0.45, 0), Vector3.ZERO, 0.012)
			g.box(orange, Vector3(0.38, 0.26, 0.022), Vector3(0, 0.74, 0.2), Vector3(8, 0, 0), 0.01)
			g.box(orange, Vector3(1.2, 0.03, 0.8), Vector3(0, 0.735, -Entrance.CHAIR.z), Vector3.ZERO, 0.01)
			for x: float in [-0.17, 0.17]:
				g.rod(orange, 0.011, Vector3(x, 0, -0.18), Vector3(x, 0.44, -0.16), 6)
				g.rod(orange, 0.011, Vector3(x, 0, 0.2), Vector3(x, 0.85, 0.21), 6)
			var m := MeshInstance3D.new(); m.mesh = g.mesh(); place.add_child(m)
			var a := Avatar.new(); a.outfit = Crew.outfit(number); place.add_child(a)
			var size: float = a.scale.y
			var feet: Array[Node3D] = []
			for at in CrewMember.SIT_FEET:
				var foot := Node3D.new(); foot.position = at; a.add_child(foot); feet.append(foot)
			a.sit(Vector3(0, (Entrance.CHAIR.y + CrewMember.SIT_HIP) / size, ahead), feet, 0.0)
			place.position.z = 3.0 * (body * 3 + row)
			all.append(a)
			row += 1
		body += 1
	for i in 30:
		for a: Avatar in all: a.update(null, 0.0, false, 0.0, false)
		await process_frame
	for i in 12:
		var z := 3.0 * i - 0.1
		camera.look_at_from_position(Vector3(5, 0.75, z), Vector3(0, 0.75, z))
		for a: Avatar in all: a.update(null, 0.0, false, 0.0, false)
		await process_frame
		await RenderingServer.frame_post_draw
		var shot := root.get_texture().get_image(); shot.convert(Image.FORMAT_RGB8)
		sheet.blit_rect(shot, Rect2i((shot.get_width() - 480) / 2, 0, 480, 540), Vector2i(i / 3 * 480, i % 3 * 540))
	sheet.save_jpg(OS.get_cmdline_user_args()[0], 0.85)
	quit()
