extends SceneTree
## Nimmt jede Handelsverpackung von vorn, hinten, der Seite und oben auf. Aus diesen Ansichten bestehen die Kästen, die
## in der Ferne statt der Modelle stehen (PackModels.far_mesh). Nach pack_prints.gd und nach jeder Änderung an den Modellen:
##   godot --path . --audio-driver Dummy --screen 1 -s res://tools/pack_faces.gd
## Danach einmal --headless --import.

## So dunkel ist, was man zwischen Flaschen und Gläsern hindurch sieht: der eigene Inhalt im Schatten.
const GAP := 0.5


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var wide := PackModels.FACE_COLUMNS
	var view := SubViewport.new()
	view.own_world_3d = true
	view.size = Vector2i.ONE * wide * PackModels.FACE_CELL
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.msaa_3d = Viewport.MSAA_8X
	view.debug_draw = Viewport.DEBUG_DRAW_UNSHADED
	view.mesh_lod_threshold = 0.0
	root.add_child(view)
	var around := WorldEnvironment.new()
	around.environment = Environment.new()
	around.environment.background_mode = Environment.BG_COLOR
	around.environment.background_color = Color.BLACK
	view.add_child(around)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = wide
	camera.position = Vector3(wide / 2.0, -wide / 2.0, 10)
	view.add_child(camera)
	var i := 0
	for id: StringName in PackModels.LOOKS:
		var size: Vector3 = Packs.CATALOG[id].size
		for turn: Basis in [Basis.IDENTITY, Basis(Vector3.UP, PI), Basis(Vector3.UP, -PI / 2), Basis(Vector3.RIGHT, PI / 2)]:
			var pack := MeshInstance3D.new()
			pack.mesh = Packs.mesh(id)
			var seen := (turn * size).abs()
			var fit := Basis.from_scale(Vector3(1.0 / seen.x, 1.0 / seen.y, 1.0)) * turn
			pack.transform = Transform3D(fit, Vector3(i % wide + 0.5, -(i / wide) - 0.5, 0) - fit * Vector3(0, size.y / 2, 0))
			view.add_child(pack)
			var behind := MeshInstance3D.new()
			behind.mesh = QuadMesh.new()
			var fill := StandardMaterial3D.new()
			var look: Dictionary = PackModels.LOOKS[id]
			fill.albedo_color = (look.get("tint", look.get("paper", look.get("board", Color.GRAY))) as Color).darkened(GAP)
			behind.material_override = fill
			behind.position = Vector3(i % wide + 0.5, -(i / wide) - 0.5, -2)
			view.add_child(behind)
			i += 1
	for frame in 12:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := view.get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	image.save_png(ProjectSettings.globalize_path(PackModels.FACES))
	FileAccess.open(PackModels.FACES.replace(".png", ".key"), FileAccess.WRITE).store_string(PackModels.print_key())
	quit()
