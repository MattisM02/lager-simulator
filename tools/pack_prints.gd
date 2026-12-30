extends SceneTree
## Malt je Ware ein Bild nach assets/goods/: die drei Ansichten ihres Umkartons (PackModels.REGIONS).
## Nur, was neu ist oder sich geändert hat; Namen dahinter malen diese Waren auf jeden Fall, „alle“ jede:
##   godot --path . --audio-driver Dummy -s res://tools/pack_prints.gd [-- name name | alle]
## Braucht ein Fenster. Danach einmal --headless --import, damit Godot die neuen Bilder übernimmt.

const Sheet := preload("res://tools/pack_sheet.gd")
const KEYS := "res://assets/goods/keys.json"
## Fotos entstehen so viel größer und werden dann verkleinert.
const SHARP := 2.0
## So importiert Godot sie: klein auf der Platte, im Speicher gepackt, mit Verkleinerungen für die Ferne.
const IMPORT := """[remap]

importer="texture"
type="CompressedTexture2D"

[params]

compress/mode=2
compress/high_quality=false
mipmaps/generate=true
detect_3d/compress_to=0
"""


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	root.size = Vector2i(320, 180)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var began := Time.get_ticks_msec()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(KEYS.get_base_dir()))
	var keys: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(KEYS)) if FileAccess.file_exists(KEYS) else {}
	var asked := OS.get_cmdline_user_args()
	var done := 0
	var blank := PlaceholderTexture2D.new()
	for good: StringName in Packs.CATALOG:
		var file := PackModels.PRINT % good
		if not (good in asked or "alle" in asked) and keys.get(good) == PackModels.print_key(good) and FileAccess.file_exists(file):
			continue
		# Ein altes Bild soll niemand mehr laden.
		PackModels.painting[good] = blank
		var sheet := await _paint(good, {})
		if Packs.case_of(good).hull != "karton":
			var first := ImageTexture.create_from_image(_with_mipmaps(sheet))
			PackModels.painting[good] = first
			sheet = await _paint(good, await _photos(good))
		PackModels.painting.erase(good)
		sheet = sheet.get_region(Rect2i(Vector2i.ZERO, PackModels.SHEET))
		sheet.save_webp(ProjectSettings.globalize_path(file), true, 0.86)
		if not FileAccess.file_exists(file + ".import"):
			FileAccess.open(file + ".import", FileAccess.WRITE).store_string(IMPORT)
		keys[good] = PackModels.print_key(good)
		done += 1
		if done % 10 == 0:
			_note(keys)
	for old: String in keys.keys():
		if not Packs.CATALOG.has(StringName(old)):
			keys.erase(old)
			for end: String in ["", ".import"]:
				DirAccess.remove_absolute(ProjectSettings.globalize_path(PackModels.PRINT % old + end))
	_note(keys)
	print("%d Bilder in %d s gemalt" % [done, (Time.get_ticks_msec() - began) / 1000])
	quit()


func _note(keys: Dictionary) -> void:
	keys.sort()
	FileAccess.open(KEYS, FileAccess.WRITE).store_string(JSON.stringify(keys, "\t") + "\n")


func _with_mipmaps(image: Image) -> Image:
	image.generate_mipmaps()
	return image


func _paint(good: StringName, photos: Dictionary) -> Image:
	var view := SubViewport.new()
	view.size = PackModels.DRAFT
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.msaa_2d = Viewport.MSAA_8X
	view.disable_3d = true
	var back := ColorRect.new()
	back.size = PackModels.DRAFT
	back.color = Color.WHITE
	view.add_child(back)
	var spans := {}
	var model := PackModels.new()
	model.build(good, Packs.CATALOG[good].size)
	spans.merge(model.panels)
	var case := Stack.block(good, Stack.grip(good))
	spans.merge({"vorn": Vector2(case.x, case.y), "seite": Vector2(case.z, case.y), "oben": Vector2(case.x, case.z)})
	for region: String in spans:
		var face := Sheet.new(good, region, spans[region])
		face.photo = photos.get(region)
		view.add_child(face)
	root.add_child(view)
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := view.get_texture().get_image()
	view.free()
	image.convert(Image.FORMAT_RGB8)
	return image


## Der volle Umkarton aus echten Packungen, von vorn, von der Seite und von oben im weichen Licht.
func _photos(good: StringName) -> Dictionary:
	var cells := Stack.cells(good)
	var one: Vector3 = Packs.CATALOG[good].size
	var case := Vector3(cells) * one
	var look := PackModels.look_of(good)
	# Das Material von vorhin kennt das neue Bild noch nicht.
	PackModels._materials.erase(good)
	PackModels._meshes.erase([good, one, false])
	var mesh := Packs.mesh(good)
	var result := {}
	var views := {"vorn": [Basis.IDENTITY, Vector2(case.x, case.y), case.z], "seite": [Basis(Vector3.UP, PI / 2), Vector2(case.z, case.y), case.x],
			"oben": [Basis(Vector3.RIGHT, -PI / 2), Vector2(case.x, case.z), case.y]}
	var shots := {}
	for region: String in views:
		var turn: Basis = views[region][0]
		var span: Vector2 = views[region][1]
		var area: Vector2 = PackModels.REGIONS[region].size
		var scale := maxf(area.x / span.x, area.y / span.y) * SHARP
		var view := SubViewport.new()
		view.own_world_3d = true
		view.size = Vector2i((span * scale).round()).clampi(16, 2048)
		view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		view.msaa_3d = Viewport.MSAA_4X
		view.mesh_lod_threshold = 0.0
		var around := WorldEnvironment.new()
		around.environment = Environment.new()
		around.environment.background_mode = Environment.BG_COLOR
		around.environment.background_color = (look.get("tint", look.get("paper", Color.GRAY)) as Color).darkened(0.6)
		around.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		around.environment.ambient_light_color = Color.WHITE
		around.environment.ambient_light_energy = 0.62
		view.add_child(around)
		var light := DirectionalLight3D.new()
		light.light_energy = 0.5
		light.light_specular = 0.6
		light.shadow_enabled = true
		light.directional_shadow_max_distance = 4.0
		light.basis = turn * Basis.from_euler(Vector3(-0.75, 0.5, 0))
		view.add_child(light)
		var camera := Camera3D.new()
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		camera.size = span.y
		camera.transform = Transform3D(turn, Vector3(0, case.y / 2, 0) + turn.z * (float(views[region][2]) / 2 + 1.0))
		camera.far = 4.0
		view.add_child(camera)
		for x in cells.x:
			for y in cells.y:
				for z in cells.z:
					var pack := MeshInstance3D.new()
					pack.mesh = mesh
					pack.position = Vector3((x + 0.5 - cells.x / 2.0) * one.x, y * one.y, (z + 0.5 - cells.z / 2.0) * one.z)
					view.add_child(pack)
		root.add_child(view)
		shots[region] = view
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	for region: String in shots:
		var area: Vector2 = PackModels.REGIONS[region].size
		var image: Image = shots[region].get_texture().get_image()
		shots[region].free()
		image.convert(Image.FORMAT_RGB8)
		image.resize(int(area.x), int(area.y), Image.INTERPOLATE_LANCZOS)
		result[region] = ImageTexture.create_from_image(image)
	PackModels._materials.erase(good)
	PackModels._meshes.erase([good, one, false])
	return result
