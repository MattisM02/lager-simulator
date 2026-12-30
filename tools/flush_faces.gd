extends SceneTree
## Schreibt alle Dreiecke der Halle und der Räume heraus, tools/flush_faces.py sucht darin deckungsgleiche Flächen
## verschiedener Bauteile (sie flackern) und frei schwebende Teile.
## Aufruf: Godot --headless --path . -s res://tools/flush_faces.gd -- <Ordner>, danach python tools/flush_faces.py <Ordner>

## Von Gleichem in großer Zahl reicht eine Probe.
const COPIES := 3

var _points := PackedVector3Array()
var _colors := PackedInt32Array()
var _owner := PackedInt32Array()
var _parts: Array[Dictionary] = []


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var folder := OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(folder)
	var game: Game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	game._saved = {}
	(game.get_node("Player") as Player).capture_mouse = false
	root.add_child(game)
	for i in 120:
		await process_frame
	for node: Node in game.find_children("*", "GeometryInstance3D", true, false):
		if _is_mover(node):
			continue
		if node is MeshInstance3D and (node as MeshInstance3D).mesh and not (node as MeshInstance3D).skin:
			var shown := node as MeshInstance3D
			_add(game.get_path_to(node), shown.mesh, [shown.global_transform], shown)
		elif node is MultiMeshInstance3D and (node as MultiMeshInstance3D).multimesh:
			var many := (node as MultiMeshInstance3D).multimesh
			var places := []
			var count := many.instance_count if many.visible_instance_count < 0 else many.visible_instance_count
			for i in mini(count, COPIES):
				places.append((node as Node3D).global_transform * many.get_instance_transform(i))
			_add(game.get_path_to(node), many.mesh, places, node as GeometryInstance3D)
	FileAccess.open(folder + "/points.bin", FileAccess.WRITE).store_buffer(_points.to_byte_array())
	FileAccess.open(folder + "/colors.bin", FileAccess.WRITE).store_buffer(_colors.to_byte_array())
	FileAccess.open(folder + "/owner.bin", FileAccess.WRITE).store_buffer(_owner.to_byte_array())
	FileAccess.open(folder + "/parts.json", FileAccess.WRITE).store_string(JSON.stringify(_parts))
	print("%d Bauteile, %d Dreiecke" % [_parts.size(), _owner.size()])
	quit()


## Was sich bewegt, Ware und Vorschaubilder gehören nicht zum Bau.
func _is_mover(node: Node) -> bool:
	while node:
		if node is Player or node is CrewMember or node is Vehicle or node is Truck or node is Skeleton3D \
				or node is Pallet or node is AnimatableBody3D or node is Planner or node is SubViewport or node is CanvasLayer \
				or node.name in [&"SkidMarks", &"ContactShades"]:
			return true
		node = node.get_parent()
	return false


func _add(path: String, mesh: Mesh, places: Array, node: GeometryInstance3D) -> void:
	if not mesh or node.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
		return
	for surface in mesh.get_surface_count():
		if mesh is ArrayMesh and (mesh as ArrayMesh).surface_get_primitive_type(surface) != Mesh.PRIMITIVE_TRIANGLES:
			continue
		var arrays := mesh.surface_get_arrays(surface)
		if arrays.is_empty():
			continue
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] else PackedInt32Array(range(vertices.size()))
		var tints: PackedColorArray = arrays[Mesh.ARRAY_COLOR] if arrays[Mesh.ARRAY_COLOR] else PackedColorArray()
		var look: Material = node.material_override if node.material_override else mesh.surface_get_material(surface)
		var clear := look is BaseMaterial3D and (look as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED \
				or look is ShaderMaterial and "ALPHA" in (look as ShaderMaterial).shader.code
		_parts.append({"path": path, "surface": surface, "look": str(look.get_instance_id()) if look else "", "clear": clear, "layers": node.layers,
				"tint": (look as BaseMaterial3D).albedo_color.to_html() if look is BaseMaterial3D else "", "shown": node.is_visible_in_tree()})
		for place: Transform3D in places:
			for index in order:
				_points.append(place * vertices[index])
			for i in order.size() / 3:
				_owner.append(_parts.size() - 1)
				_colors.append(tints[order[i * 3]].to_rgba32() if tints else 0)
