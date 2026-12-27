extends SceneTree
## Zerlegt Rocketbox-Figuren in Körper, Köpfe und Helme, die auf dasselbe Skelett passen.
## Vorher die FBX-Dateien nach assets/characters/worker/ legen und importieren, danach wieder löschen:
##   godot --headless --path . -s res://tools/bake_people.gd

const FOLDER := "res://assets/characters/worker/"
## Datei: welche Teile daraus gebraucht werden
const PARTS := {
	"worker": ["body", "helmet"], "m108": ["body", "head"], "m101": ["head"], "m102": ["head"], "m105": ["head"],
	"f101": ["body", "head", "helmet"], "sf003": ["head"], "sf004": ["head"], "f170": ["head"],
}


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(FOLDER + "parts")
	for file: String in PARTS:
		var model: Node3D = (load(FOLDER + file + ".fbx") as PackedScene).instantiate()
		var source: MeshInstance3D = model.find_children("*", "MeshInstance3D", true, false)[0]
		var person := "m107" if file == "worker" else file
		for i in source.mesh.get_surface_count():
			var part := source.mesh.surface_get_material(i).resource_name.get_slice("_", 1)
			if part not in PARTS[file]:
				continue
			var mesh := ArrayMesh.new()
			var arrays := source.mesh.surface_get_arrays(i)
			if part == "head" and file in ["sf003", "sf004", "f170", "m105"]:
				_flatten_hair(arrays)
			if part == "head" and file in ["sf003", "sf004"]:
				_lengthen_neck(arrays)
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			mesh.set_meta("skin", source.skin)
			ResourceSaver.save(mesh, FOLDER + "parts/%s_%s.res" % [person, part], ResourceSaver.FLAG_COMPRESS)
		if file == "f101":
			# Das Frauenskelett allein, ohne Netz
			source.get_parent().remove_child(source)
			for node: Node in model.find_children("*", "", true, false):
				node.owner = model
			var scene := PackedScene.new()
			scene.pack(model)
			ResourceSaver.save(scene, FOLDER + "woman.scn", ResourceSaver.FLAG_COMPRESS)
	quit()


## Bei diesen Köpfen ist das Haar zu dick für den Helm: Oben rückt es nach innen, sonst sticht es durch.
func _flatten_hair(arrays: Array) -> void:
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var box := AABB(points[0], Vector3.ZERO)
	for point in points:
		box = box.expand(point)
	# Im Netz der Figuren zeigt Z nach oben und Y nach hinten.
	var middle := box.get_center()
	for i in points.size():
		# Vorn erst über der Stirn, damit das Gesicht bleibt, wie es ist.
		var behind := smoothstep(middle.y - 0.06, middle.y, points[i].y)
		var from := lerpf(0.05, 0.115, behind)
		var high := smoothstep(from + 0.035, from, box.end.z - points[i].z)
		var turned := Vector2(points[i].x - middle.x, points[i].y - middle.y) * lerpf(1.0, 0.84, high)
		points[i] = Vector3(middle.x + turned.x, middle.y + turned.y, points[i].z - high * 0.012)
	arrays[Mesh.ARRAY_VERTEX] = points


## Unter der Schutzweste der Soldatinnen war der Hals kurz, im offenen Kragen klafft sonst eine Lücke.
func _lengthen_neck(arrays: Array) -> void:
	const FROM := 1.475
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i in points.size():
		if points[i].z < FROM:
			points[i].z -= (FROM - points[i].z) * 2.6
	arrays[Mesh.ARRAY_VERTEX] = points
