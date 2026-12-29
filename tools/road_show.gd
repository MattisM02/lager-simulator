extends SceneTree
## Fotografiert Autos, Armaturenbrett und Straßenbaukasten auf einer kleinen Bühne.
##   godot --path . --audio-driver Dummy --screen 1 --resolution 1920x1080 -s res://tools/road_show.gd -- <Ordner> [autos] [innen] [strasse]

var _stage := Node3D.new()
var _camera := Camera3D.new()
var _sun := DirectionalLight3D.new()
var _air: Environment


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var folder := OS.get_cmdline_user_args()[0]
	var wanted := Array(OS.get_cmdline_user_args()).slice(1)
	DirAccess.make_dir_recursive_absolute(folder)
	Wear.apply()
	root.msaa_3d = Viewport.MSAA_4X
	root.add_child(_stage)
	root.add_child(_camera)
	_build_air()
	if wanted.is_empty() or "autos" in wanted:
		await _cars(folder)
	if wanted.is_empty() or "innen" in wanted:
		await _inside(folder)
	if wanted.is_empty() or "strasse" in wanted:
		await _street(folder)
	if wanted.is_empty() or "bahn" in wanted:
		await _crossing(folder)
	quit()


func _build_air() -> void:
	var world := WorldEnvironment.new()
	_air = Environment.new()
	var sky := ProceduralSkyMaterial.new()
	sky.sky_top_color = Color(0.3, 0.42, 0.6)
	sky.sky_horizon_color = Color(0.75, 0.76, 0.76)
	sky.ground_horizon_color = Color(0.4, 0.4, 0.38)
	sky.ground_bottom_color = Color(0.12, 0.12, 0.12)
	_air.sky = Sky.new()
	_air.sky.sky_material = sky
	_air.background_mode = Environment.BG_SKY
	_air.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_air.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_air.ssao_enabled = true
	_air.glow_enabled = true
	world.environment = _air
	root.add_child(world)
	_sun.rotation_degrees = Vector3(-42, 40, 0)
	_sun.light_energy = 1.3
	_sun.shadow_enabled = true
	root.add_child(_sun)


func _ground() -> void:
	var geo := Geo.new()
	geo.box(Geo.asphalt(), Vector3(120, 0.1, 120), Vector3(0, -0.05, 0))
	geo.instance(_stage)


func _clear() -> void:
	for child in _stage.get_children():
		child.free()


func _cars(folder: String) -> void:
	_ground()
	var sorts := CarModel.KINDS.keys()
	for i in sorts.size():
		var mesh := CarModel.body(sorts[i])
		var lods: Dictionary = Geo.lods_of(mesh)[0]
		var least: int = lods.values().map(func(part: PackedInt32Array) -> int: return part.size() / 3).min() if not lods.is_empty() else 0
		print("%s: %d Dreiecke, fern %d, %.1f m" % [sorts[i], mesh.surface_get_array_index_len(0) / 3, least, CarModel.length_of(sorts[i])])
		var car := CarModel.make(sorts[i], CarModel.COLORS[[4, 0, 2, 3, 5][i]], 0.35)
		car.position = Vector3(i * 3.1 - 5.6, 0, 0)
		_stage.add_child(car)
	await _photo(folder + "/vorn.png", Vector3(-8.5, 2.1, -8.5), Vector3(0.6, 0.6, 0), 46)
	await _photo(folder + "/hinten.png", Vector3(-8.5, 2.1, 9.5), Vector3(0.6, 0.6, 0), 46)
	_clear()
	_ground()
	for i in 3:
		var car := CarModel.make(sorts[i], CarModel.COLORS[[6, 1, 7][i]], [0.1, 0.5, 1.0][i])
		car.position = Vector3(0, 0, i * 2.6 - 2.6)
		car.rotation_degrees.y = 90
		_stage.add_child(car)
	await _photo(folder + "/seite.png", Vector3(0, 9.0, 12.0), Vector3(0, 0.4, 0), 24)
	for child in _stage.get_children():
		if child is CarModel:
			child.visible = child.position.z > 1.0
	await _photo(folder + "/nah_seite.png", Vector3(-1.4, 1.5, 7.4), Vector3(0, 0.75, 2.6), 46)
	await _photo(folder + "/nah_vorn.png", Vector3(-4.4, 1.3, 4.6), Vector3(-1.9, 0.7, 2.6), 50)
	await _photo(folder + "/nah_hinten.png", Vector3(4.6, 1.3, 4.4), Vector3(1.9, 0.7, 2.6), 50)


func _inside(folder: String) -> void:
	_clear()
	_ground()
	var cockpit := Cockpit.new()
	_stage.add_child(cockpit)
	var other := CarModel.make(&"kombi", CarModel.COLORS[2])
	other.position = Vector3(0, 0, -11)
	other.lights = true
	other.braking = true
	other.blinker = 1
	_stage.add_child(other)
	cockpit.speed = 13.9
	cockpit.lights = true
	await _photo(folder + "/innen.png", Cockpit.EYE, Cockpit.EYE + Vector3(0.04, -0.12, -1), 70)
	await _photo(folder + "/innen_aussen.png", Vector3(-2.5, 2.4, -4.5), Vector3(0, 0.8, 0), 55)
	cockpit.steer = 1.0
	cockpit.wiping = true
	await _photo(folder + "/innen_lenkt.png", Cockpit.EYE, Cockpit.EYE + Vector3(0.25, -0.35, -1), 70)


## Dorfstraße am Abend, davor ein Stück Gewerbegebiet: So setzt man den Baukasten zusammen.
func _street(folder: String) -> void:
	_clear()
	var spot := func(place: float, side: float) -> Transform3D:
		var bend := func(at: float) -> Vector3: return Vector3(5.0 * sin(at * 0.03), 0, -at)
		var way: Vector3 = (bend.call(place + 0.5) - bend.call(place - 0.5)).normalized()
		var basis := Basis.looking_at(way)
		return Transform3D(basis, bend.call(place) + basis.x * side)
	var field := Geo.new()
	field.box(Geo.textured("concrete", Color(0.12, 0.17, 0.07), 0.2), Vector3(400, 0.1, 400), Vector3(0, -0.12, -100))
	field.instance(_stage)
	_stage.add_child(RoadKit.surface(spot, 0, 160, 3.4, Vector2(4, 8), [Vector2(38, 1), Vector2(44, 3), Vector2(50, 2)]))
	for side: float in [-1.0, 1.0]:
		_stage.add_child(RoadKit.pavement(spot, 0, 160, side))
		var facing := Basis(Vector3.UP, -side * PI / 2)
		for i in 7:
			_put(RoadKit.house(i * 2 + int(side > 0), 1.0), spot.call(8 + i * 20 + 5 * side, side * 14.5), facing)
			_put(RoadKit.hedge(10.0), spot.call(6 + i * 20, side * 6.2))
		for i in 5:
			if side > 0:
				_put(RoadKit.lamp(true), spot.call(12 + i * 30, 4.0))
			else:
				_put(RoadKit.lamp(true), spot.call(27 + i * 30, -4.0), Basis(Vector3.UP, PI))
	var light := RoadKit.traffic_light()
	_put(light, spot.call(38, 4.1))
	RoadKit.show_light(light, 0)
	var signs := [[&"ort", "Kistenbach"], [&"tempo", "30"], [&"zebra", ""], [&"stop", ""], [&"vorfahrt", ""], [&"vorfahrt_achten", ""], [&"baustelle", ""], [&"ampel", ""], [&"bahn", ""], [&"wegweiser", "Wiesenau"]]
	_put(RoadKit.sign(&"tempo", "30"), spot.call(20, 4.2))
	_put(RoadKit.sign(&"zebra"), spot.call(42, -4.2))
	for i in 3:
		var car := CarModel.make(CarModel.KINDS.keys()[i], CarModel.COLORS[i + 3])
		car.lights = true
		car.beam = true
		car.braking = i == 0
		_put(car, spot.call([31, 24, 62][i], [1.75, -1.75, -1.75][i]), Basis(Vector3.UP, 0.0 if i == 0 else PI))
	for i in 4:
		_put(RoadKit.beacon(), spot.call(52 + i * 3, 2.4))
	(_air.sky.sky_material as ProceduralSkyMaterial).sky_top_color = Color(0.07, 0.09, 0.18)
	(_air.sky.sky_material as ProceduralSkyMaterial).sky_horizon_color = Color(0.5, 0.3, 0.26)
	(_air.sky.sky_material as ProceduralSkyMaterial).ground_horizon_color = Color(0.2, 0.15, 0.14)
	_air.ambient_light_energy = 1.3
	_sun.light_energy = 0.12
	_sun.rotation_degrees = Vector3(-8, 150, 0)
	var eye: Transform3D = spot.call(6, 1.75)
	await _photo(folder + "/strasse.png", eye.origin + Vector3(0, 1.3, 0), (spot.call(30, 0.8) as Transform3D).origin + Vector3(0, 1.9, 0), 62)
	var cockpit := Cockpit.new()
	cockpit.lights = true
	cockpit.speed = 8.0
	cockpit.transform = spot.call(6, 1.75)
	_stage.add_child(cockpit)
	var follower := CarModel.make(&"klein", CarModel.COLORS[6])
	follower.lights = true
	_put(follower, spot.call(-3, 1.75))
	_stage.add_child(RoadKit.surface(spot, -60, 0))
	await _photo(folder + "/fahrt.png", cockpit.transform * Cockpit.EYE, cockpit.transform * (Cockpit.EYE + Vector3(0.05, -0.1, -1)), 70)
	await _cost("mit Spiegeln und Laternen", cockpit._rear)
	for glow: SpotLight3D in _stage.find_children("*", "SpotLight3D", true, false):
		glow.hide()
	await _cost("ohne Laternen", cockpit._rear)
	for glow: SpotLight3D in _stage.find_children("*", "SpotLight3D", true, false):
		glow.show()
	cockpit.free()
	follower.free()
	eye = spot.call(24, 0)
	await _photo(folder + "/haus.png", eye.origin + Vector3(0, 1.8, 0), (spot.call(33, 14) as Transform3D).origin + Vector3(0, 3.0, 0), 62)
	_clear()
	_ground()
	_air.ambient_light_energy = 1.0
	_sun.light_energy = 1.2
	_sun.rotation_degrees = Vector3(-42, 40, 0)
	(_air.sky.sky_material as ProceduralSkyMaterial).sky_horizon_color = Color(0.75, 0.76, 0.76)
	(_air.sky.sky_material as ProceduralSkyMaterial).sky_top_color = Color(0.3, 0.42, 0.6)
	for i in signs.size():
		_put(RoadKit.sign(signs[i][0], signs[i][1]), Transform3D(Basis.IDENTITY, Vector3(i * 1.75 - 7.6, 0, 0)))
	for i in 5:
		_put([RoadKit.post(), RoadKit.beacon(), RoadKit.traffic_light(), RoadKit.rail(), RoadKit.hedge(2.0)][i], Transform3D(Basis.IDENTITY, Vector3(i * 2.4 - 4.8, 0, 3)))
	_put(RoadKit.hall_block(1), Transform3D(Basis.IDENTITY, Vector3(-22, 0, -30)))
	_put(RoadKit.hall_block(2), Transform3D(Basis.IDENTITY, Vector3(16, 0, -30)))
	await _photo(folder + "/schilder.png", Vector3(0, 2.0, 11), Vector3(0, 1.9, 0), 50)


func _crossing(folder: String) -> void:
	_clear()
	_ground()
	_put(RoadKit.rails(), Transform3D(Basis.IDENTITY, Vector3(0, 0, -6)))
	var train := RoadKit.train()
	_put(train, Transform3D(Basis(Vector3.UP, PI / 2), Vector3(-3, 0.1, -6)))
	for side: float in [1.0, -1.0]:
		var barrier := RoadKit.barrier()
		_put(barrier, Transform3D(Basis(Vector3.UP, 0.0 if side > 0 else PI), Vector3(side * 4.0, 0, -6 + side * 3.4)))
		RoadKit.move_barrier(barrier, 0.0 if side > 0 else 0.6, true)
	var tractor := CarModel.make(&"trecker", CarModel.COLORS[5], 0.8)
	tractor.lights = true
	_put(tractor, Transform3D(Basis(Vector3.UP, 0.9), Vector3(-6.0, 0, 3.4)))
	_put(RoadKit.balloon(true), Transform3D(Basis.IDENTITY, Vector3(-34, 22, -70)))
	await _photo(folder + "/bahn.png", Vector3(1.4, 1.7, 10.5), Vector3(-1.4, 2.0, -6), 62)
	await _photo(folder + "/trecker.png", Vector3(-9.8, 1.9, -1.6), Vector3(-5.6, 1.1, 3.4), 55)
	await _photo(folder + "/ballon.png", Vector3(-20, 18, -40), Vector3(-34, 33, -70), 50)


## Grafikzeit im Mittel über 60 Bilder, das Bild nach hinten getrennt.
func _cost(title: String, rear: SubViewport) -> void:
	var views := [root.get_viewport_rid(), rear.get_viewport_rid()]
	var sums := [0.0, 0.0]
	for view: RID in views:
		RenderingServer.viewport_set_measure_render_time(view, true)
	for i in 90:
		# Beim Messen in jedem Bild neu, sonst zählen die ausgelassenen als null.
		rear.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		await process_frame
		if i >= 30:
			for k in 2:
				sums[k] += RenderingServer.viewport_get_measured_render_time_gpu(views[k]) / 60.0
	print("%s: Bild %.2f ms, Blick nach hinten %.2f ms je Erneuerung, %d Zeichenaufrufe" % [title, sums[0], sums[1],
			RenderingServer.viewport_get_render_info(views[1], RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)])


func _put(node: Node3D, at: Transform3D, turn := Basis.IDENTITY) -> void:
	node.transform = Transform3D(at.basis * turn * node.basis, at.origin)
	_stage.add_child(node)


func _photo(path: String, from: Vector3, to: Vector3, angle: float) -> void:
	_camera.fov = angle
	_camera.look_at_from_position(from, to)
	for i in 12:
		await process_frame
	var picture := root.get_texture().get_image()
	picture.save_png(path)
	print("%s  %d Zeichenaufrufe" % [path.get_file(), RenderingServer.viewport_get_render_info(root.get_viewport_rid(), RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)])
