extends SceneTree
## Zeigt Umkartons im Licht des Studios, zum Prüfen neuer Waren:
##   godot --path . --audio-driver Dummy -s res://tools/case_show.gd -- BILD.png [name name ... | neu | abteilung | obst]
## Ohne Namen alle. „neu“ sind alle mit eigener Stufe.


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var asked := OS.get_cmdline_user_args()
	var file := asked[0]
	var goods: Array = Packs.CATALOG.keys().filter(func(good: StringName) -> bool:
		return asked.size() == 1 or good in asked or Packs.CATALOG[good].department in asked or "neu" in asked and (Packs.CATALOG[good].has("level") or Packs.CATALOG[good].has("cool")))
	if "obst" in asked:
		goods = Goods.FRUITS.keys()
	var view := SubViewport.new()
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.msaa_3d = Viewport.MSAA_4X
	root.size = Vector2i(320, 180)
	root.add_child(view)
	var around := WorldEnvironment.new()
	around.environment = Environment.new()
	around.environment.background_mode = Environment.BG_COLOR
	around.environment.background_color = Color(0.5, 0.52, 0.55)
	around.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	around.environment.ambient_light_color = Color.WHITE
	around.environment.ambient_light_energy = 0.55
	view.add_child(around)
	var light := DirectionalLight3D.new()
	light.basis = Basis.from_euler(Vector3(-0.9, 0.5, 0))
	light.shadow_enabled = true
	view.add_child(light)
	var turn := Basis(Vector3.UP, -0.5)
	var per_row := maxi(ceili(sqrt(goods.size() * 1.9)), 1)
	var rows := ceili(goods.size() / float(per_row))
	const STEP := Vector2(0.86, 0.86)
	for i in goods.size():
		var node := MeshInstance3D.new()
		node.mesh = Goods.unit_mesh(goods[i], Goods.unit(goods[i]))
		node.transform = Transform3D(turn, Vector3((i % per_row - (per_row - 1) / 2.0) * STEP.x, ((rows - 1) / 2.0 - i / per_row) * STEP.y - 0.2, 0))
		view.add_child(node)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	view.size = Vector2i(1900, int(1900.0 * rows * STEP.y / (per_row * STEP.x)))
	camera.size = rows * STEP.y
	camera.transform = Transform3D(Basis(Vector3.RIGHT, -0.35 if Goods.is_pack(goods[0]) else -0.9), Vector3.ZERO).translated_local(Vector3(0, 0, 8))
	view.add_child(camera)
	for i in 8:
		await process_frame
	await RenderingServer.frame_post_draw
	view.get_texture().get_image().save_png(file)
	quit()
