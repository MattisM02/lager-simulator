extends SceneTree
## Fotografiert das Sortiment aus Packs und nennt je Packung die Dreiecke:
## "-- <Ordner> schaden [Kennung ...]" zeigt je Packung alle Schadensstufen nebeneinander.
##   godot --path . --audio-driver Dummy --screen 1 --resolution 1920x1080 -s res://tools/pack_show.gd -- <Ordner> [Kennung ...]
## Mit Kennungen nur diese aus Augenhöhe, sonst: ganzes Sortiment, Gruppen, eingedrückte, eine Palette und
## ein Lager mit 40 Paletten samt Draw Calls und Grafikzeit.

const PER_ROW := 11
const GAP := 0.14

var _stage: Node3D
var _camera := Camera3D.new()


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var folder := OS.get_cmdline_user_args()[0]
	var wanted := Array(OS.get_cmdline_user_args()).slice(1).map(func(id: String) -> StringName: return StringName(id))
	DirAccess.make_dir_recursive_absolute(folder)
	Wear.apply()
	_build_room()
	var all := Packs.CATALOG.keys()
	if &"schaden" in wanted:
		wanted.erase(&"schaden")
		await _damage(folder + "/schaden.png", wanted if not wanted.is_empty() else [&"waschpulver", &"rotwein", &"wasser", &"hundefutter", &"schokolade", &"bierkasten"])
		quit()
		return
	if not wanted.is_empty():
		await _photo(folder + "/nah.png", wanted, 5, 0.62, false, 0.2)
		quit()
		return
	for id: StringName in all:
		var mesh := Packs.mesh(id)
		var lods: Dictionary = Geo.lods_of(mesh)[0]
		var least: int = lods.values().map(func(part: PackedInt32Array) -> int: return part.size() / 3).min() if not lods.is_empty() else 0
		print("%s %d %d" % [id, mesh.surface_get_array_index_len(0) / 3, least])
	await _photo(folder + "/sortiment.png", all, PER_ROW, 1.0)
	for i in 4:
		await _photo(folder + "/sortiment_%d.png" % (i + 1), all.slice(i * 16, i * 16 + 16), 6, 0.78)
	var examples: Array[StringName] = [&"waschpulver", &"penne", &"tomaten", &"mehl", &"wasser", &"rotwein", &"bierkasten", &"hundefutter"]
	await _photo(folder + "/eingedrueckt.png", examples, 4, 0.66, true)
	await _pallet(folder + "/palette.png")
	await _crowd(folder + "/lager.png")
	quit()


func _build_room() -> void:
	var world := WorldEnvironment.new()
	var light := Environment.new()
	light.background_mode = Environment.BG_COLOR
	light.background_color = Color(0.62, 0.65, 0.68)
	light.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	light.ambient_light_color = Color(0.85, 0.9, 1.0)
	light.ambient_light_energy = 0.55
	light.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	light.ssao_enabled = true
	light.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	var sky := Sky.new()
	sky.sky_material = ProceduralSkyMaterial.new()
	light.sky = sky
	world.environment = light
	root.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, 28, 0)
	sun.light_energy = 1.0
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 14.0
	root.add_child(sun)
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(60, 60)
	plane.material = Geo.material(Color(0.42, 0.43, 0.44), 0.9)
	floor_mesh.mesh = plane
	root.add_child(floor_mesh)
	_camera.fov = 30.0
	root.add_child(_camera)
	_camera.make_current()


func _put(id: StringName, at: Vector3, turn := 0.0, crushed := false) -> void:
	var node := MeshInstance3D.new()
	node.mesh = Packs.mesh(id, crushed)
	node.position = at
	node.rotation.y = turn
	_stage.add_child(node)


func _photo(file: String, ids: Array, per_row: int, depth: float, crushed := false, height := 0.66) -> void:
	_stage = Node3D.new()
	root.add_child(_stage)
	var widest := 0.0
	var rows := ceili(float(ids.size()) / per_row)
	for row in rows:
		var line := ids.slice(row * per_row, row * per_row + per_row)
		var wide: float = line.reduce(func(sum: float, id: StringName) -> float: return sum + Packs.CATALOG[id].size.x + GAP, -GAP)
		widest = maxf(widest, wide)
		var x := -wide / 2
		for id: StringName in line:
			var size: Vector3 = Packs.CATALOG[id].size
			_put(id, Vector3(x + size.x / 2, row * 0.0, row * depth), -0.28, crushed)
			x += size.x + GAP
	var middle := Vector3(0, 0.1, (rows - 1) * depth / 2)
	var away := maxf(widest, rows * depth * 1.25) * 1.18
	_camera.position = middle + Vector3(0, height, 0.8).normalized() * away
	_camera.look_at(middle)
	await _shoot(file)


## Eine gemischte Palette, wie sie beim Packen entstehen soll.
func _pallet(file: String) -> void:
	_stage = Node3D.new()
	root.add_child(_stage)
	Geo.new().box(Geo.material(Color(0.5, 0.38, 0.25), 0.9), Pallet.SIZE, Pallet.SIZE * Vector3(0, 0.5, 0)).instance(_stage)
	var y := Pallet.SIZE.y
	# Ware, Breite x Tiefe des Rasters je Lage, Lagen
	for layer: Array in [[&"bierkasten", 1, 2], [&"spiralnudeln", 1, 1], [&"rotwein", 1, 1], [&"cornflakes", 1, 1]]:
		var size: Vector3 = Packs.CATALOG[layer[0]].size
		for level: int in layer[2]:
			var columns := int(0.801 / size.x)
			var lines := int(1.201 / size.z)
			for i in columns * lines:
				_put(layer[0], Vector3((i % columns - (columns - 1) / 2.0) * size.x, y, (i / columns - (lines - 1) / 2.0) * size.z), PI if i / columns == 0 else 0.0)
			y += size.y
	_put(&"toilettenpapier", Vector3(-0.0, y, 0.3))
	_camera.position = Vector3(2.6, 1.9, 4.2)
	_camera.look_at(Vector3(0, 0.95, 0))
	await _shoot(file)


## 40 sortenreine Paletten, so hoch wie im Regal
func _crowd(file: String) -> void:
	_stage = Node3D.new()
	root.add_child(_stage)
	var ids := Packs.CATALOG.keys()
	var count := 0
	for i in 40:
		var id: StringName = ids[i * 3 % ids.size()]
		var size: Vector3 = Packs.CATALOG[id].size
		var columns := maxi(int(0.801 / size.x), 1)
		var lines := maxi(int(1.201 / size.z), 1)
		for level in int(1.65 / size.y):
			for j in columns * lines:
				_put(id, Vector3(i % 8 * 1.3 - 4.5 + (j % columns - (columns - 1) / 2.0) * size.x, level * size.y, -(i / 8) * 2.2 + (j / columns - (lines - 1) / 2.0) * size.z))
				count += 1
	_camera.position = Vector3(-6.5, 2.6, 5.0)
	_camera.look_at(Vector3(-0.5, 0.6, -3))
	_camera.fov = 65.0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	for i in 60:
		await process_frame
	var times: Array[float] = []
	for i in 60:
		await process_frame
		times.append(RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
	times.sort()
	print("LAGER %d Packungen, %d Draw Calls, %d Dreiecke, %.2f ms Grafik" % [count, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), times[30]])
	await _shoot(file)


func _shoot(file: String) -> void:
	for i in 12:
		await process_frame
	root.get_texture().get_image().save_png(file)
	_stage.free()


## Je Packung eine Vierergruppe: heil, verbeult, aufgerissen, geplatzt; drei Packungen in einer Reihe.
func _damage(file: String, ids: Array) -> void:
	_stage = Node3D.new()
	root.add_child(_stage)
	for i in ids.size():
		var size: Vector3 = Packs.CATALOG[ids[i]].size
		for stage: PackModels.Damage in PackModels.Damage.values():
			var node := MeshInstance3D.new()
			node.mesh = Packs.damaged(ids[i], stage)
			node.position = Vector3((stage - 1.5) * 0.62 + (i % 2 - 0.5) * 2.7, 0, (i / 2) * 0.85)
			node.rotation.y = -0.3
			_stage.add_child(node)
			if i == 0 or stage == PackModels.Damage.BURST:
				print("%s Stufe %d: %d Dreiecke statt %d" % [ids[i], stage, node.mesh.surface_get_array_index_len(0) / 3, Packs.mesh(ids[i]).surface_get_array_index_len(0) / 3])
	_camera.position = Vector3(0, 2.6, 5.4)
	_camera.look_at(Vector3(0, 0.05, 0.9))
	_camera.fov = 34.0
	await _shoot(file)
