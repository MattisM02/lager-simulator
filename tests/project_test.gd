extends TestCase


func test_all_scripts_and_scenes_load() -> void:
	var paths := _find_files("res://scripts") + _find_files("res://scenes") + _find_files("res://tools")
	check(not paths.is_empty(), "keine Skripte oder Szenen gefunden")
	for path in paths:
		var resource := load(path)
		check(resource != null, "%s lädt nicht" % path)
		if resource is GDScript:
			check((resource as GDScript).can_instantiate(), "%s kompiliert nicht" % path)


func test_main_scene_runs() -> void:
	var path: String = ProjectSettings.get_setting("application/run/main_scene", "")
	check(path == "res://scenes/main.tscn", "main_scene ist '%s'" % path)
	var main := add_scene("res://scenes/main.tscn")
	await physics_frames(5)
	check(main.is_inside_tree(), "Grundszene ist nicht im Baum")
	check(get_viewport().get_camera_3d() != null, "keine aktive Kamera")
	check(main.find_children("*", "WorldEnvironment").size() == 1, "genau ein WorldEnvironment erwartet")
	var suns := main.find_children("*", "DirectionalLight3D").map(func(sun: Node) -> String: return sun.name)
	suns.sort()
	check(suns == ["EveningSun", "Sun"], "genau Grundlicht und Abendsonne erwartet, nicht %s" % [suns])


func test_ground_is_solid() -> void:
	add_scene("res://scenes/main.tscn")
	await physics_frames(2)
	var query := PhysicsRayQueryParameters3D.create(Vector3(40, 5, 40), Vector3(40, -5, 40))
	var hit := get_viewport().world_3d.direct_space_state.intersect_ray(query)
	check(not hit.is_empty(), "der Boden hat keine Kollision")


func _find_files(directory: String) -> PackedStringArray:
	var result: PackedStringArray = []
	for file in DirAccess.get_files_at(directory):
		if file.get_extension() in ["gd", "tscn"]:
			result.append(directory.path_join(file))
	for child in DirAccess.get_directories_at(directory):
		result.append_array(_find_files(directory.path_join(child)))
	return result
