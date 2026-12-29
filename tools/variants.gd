extends SceneTree
## Zählt Materialien und Shader-Varianten im laufenden Spiel: Jede Variante wird eigens übersetzt und kostet Speicher.
## godot --headless --audio-driver Dummy --path . -s res://tools/variants.gd [-- alle]
## Zeigt auch, welche Varianten nur wenige Materialien haben: Dort lohnt sich das Zusammenlegen.

## Was am StandardMaterial3D einen anderen Shader ergibt.
const SWITCHES: Array[String] = ["transparency", "blend_mode", "cull_mode", "depth_draw_mode", "shading_mode", "diffuse_mode", "specular_mode",
	"vertex_color_use_as_albedo", "vertex_color_is_srgb", "emission_enabled", "emission_operator", "normal_enabled", "rim_enabled", "clearcoat_enabled",
	"anisotropy_enabled", "ao_enabled", "heightmap_enabled", "subsurf_scatter_enabled", "backlight_enabled", "refraction_enabled", "detail_enabled",
	"uv1_triplanar", "uv2_triplanar", "uv1_world_triplanar", "uv2_world_triplanar", "texture_filter", "texture_repeat", "billboard_mode",
	"billboard_keep_scale", "grow", "fixed_size", "no_depth_test", "disable_receive_shadows", "disable_ambient_light", "disable_fog", "use_point_size", "proximity_fade_enabled",
	"distance_fade_mode", "alpha_antialiasing_mode", "roughness_texture_channel", "metallic_texture_channel", "msdf_pixel_range", "orm_texture"]


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var game: Game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	game._saved = {}
	(game.get_node("Player") as Player).capture_mouse = false
	root.add_child(game)
	await create_timer(3.0).timeout
	game.progress.owned[&"personal"] = 3
	game._apply_upgrades()
	await create_timer(1.0).timeout
	var kinds := {}
	var materials := {}
	for node: Node in root.find_children("*", "GeometryInstance3D", true, false):
		for material: Material in _of(node):
			if material == null or materials.has(material):
				continue
			materials[material] = true
			var kind := _kind(material)
			if not kinds.has(kind):
				kinds[kind] = []
			kinds[kind].append("%s" % node.name)
	var own := kinds.keys().filter(func(kind: String) -> bool: return kind.begins_with("res://"))
	print("%d Materialien, %d Varianten: %d eigene Shader, %d Standard" % [materials.size(), kinds.size(), own.size(), kinds.size() - own.size()])
	if "alle" in OS.get_cmdline_user_args():
		kinds.keys().map(func(kind: String) -> void: print("%4d  %s  (%s)" % [kinds[kind].size(), kind, ", ".join(kinds[kind].slice(0, 3))]))
	quit()


func _of(node: Node) -> Array:
	var result := [node.material_override, node.material_overlay]
	var mesh: Mesh = null
	if node is MeshInstance3D:
		mesh = node.mesh
		for i in node.get_surface_override_material_count():
			result.append(node.get_surface_override_material(i))
	elif node is MultiMeshInstance3D and node.multimesh:
		mesh = node.multimesh.mesh
	if mesh and node.material_override == null:
		for i in mesh.get_surface_count():
			if node is not MeshInstance3D or node.get_surface_override_material(i) == null:
				result.append(mesh.surface_get_material(i))
	return result


func _kind(material: Material) -> String:
	if material is ShaderMaterial:
		return material.shader.resource_path if material.shader else "ohne Shader"
	var parts: PackedStringArray = []
	var plain := StandardMaterial3D.new()
	for part in SWITCHES:
		if part in material and part in plain and material.get(part) != plain.get(part):
			parts.append("%s=%s" % [part, "ja" if material.get(part) is Object else material.get(part)])
	return "Standard " + " ".join(parts)
