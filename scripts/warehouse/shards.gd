class_name Shards
extends Node3D
## Scherben einer zerbrochenen Flasche mit einem Rest vom Etikett. Man hebt sie von Hand auf;
## vorher saugt die Scheuersaugmaschine dort nicht.

const PIECES := 13
## So weit streuen die Scherben, und so nah saugt nichts auf.
const SPREAD := 0.24
const KEEP := 0.22
## Verschiedene Haufen je Glasfarbe
const VARIANTS := 3
const FAR := 26.0

static var _meshes := {}

var glass := Color.WHITE


static func scatter(parent: Node3D, at: Vector3, glass_color: Color) -> Shards:
	return put(parent, Transform3D(Basis(Vector3.UP, randf() * TAU), Vector3(at.x, 0, at.z)), glass_color)


static func put(parent: Node3D, where: Transform3D, glass_color: Color) -> Shards:
	var result := Shards.new()
	result.glass = glass_color
	result.transform = where
	parent.add_child(result)
	return result


func _ready() -> void:
	add_to_group("shards")
	var piece := MeshInstance3D.new()
	piece.mesh = _heap(glass, posmod(hash(Vector2i((position * 50.0).x, (position * 50.0).z)), VARIANTS))
	piece.visibility_range_end = FAR
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(piece)


static func lie_at(node: Node, at: Vector3) -> bool:
	for shards: Shards in node.get_tree().get_nodes_in_group("shards"):
		if Vector2(shards.global_position.x - at.x, shards.global_position.z - at.z).length_squared() < KEEP * KEEP:
			return true
	return false


static func to_save(spills: Node) -> Array:
	return spills.get_tree().get_nodes_in_group("shards").map(func(shards: Shards) -> Array: return [shards.global_transform, shards.glass])


func pick_up() -> void:
	Noises.play(get_parent(), Spills.SOUNDS.pick, global_position, -10.0, 2.2)
	remove_from_group("shards")
	queue_free()


static func _heap(color: Color, variant: int) -> ArrayMesh:
	var key := [color, variant]
	if _meshes.has(key):
		return _meshes[key]
	var dice := RandomNumberGenerator.new()
	dice.seed = 40 + variant
	var geo := Geo.new()
	var look := Geo.material(color, 0.04)
	look.metallic_specular = 0.9
	var pale := Geo.material(color.lerp(Color(0.8, 0.86, 0.84), 0.55), 0.1)
	for i in PIECES:
		var away := SPREAD * sqrt(dice.randf())
		var turn := dice.randf() * TAU
		_splinter(geo, look if i % 3 else pale, dice, Vector3(cos(turn) * away, 0, sin(turn) * away), dice.randf_range(0.012, 0.045))
	# Der Boden der Flasche und der Hals bleiben meist ganz.
	geo.cylinder(look, 0.036, 0.022, Vector3(0.05, 0.013, 0.03), Vector3(6, 0, 4), 0.037, 18)
	geo.cylinder(look, 0.014, 0.07, Vector3(-0.09, 0.015, 0.06), Vector3(90, dice.randf() * 360.0, 0), 0.017, 14)
	Wear.sticker(geo, Geo.paper(false), Vector2(0.075, 0.055), Vector3(-0.02, 0.012, -0.07), Vector3(-86, dice.randf() * 360.0, 0), 0.5)
	_meshes[key] = geo.mesh()
	return _meshes[key]


## Gebogenes, dreieckiges Bruchstück mit scharfer Kante.
static func _splinter(geo: Geo, mat: Material, dice: RandomNumberGenerator, at: Vector3, size: float) -> void:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var basis := Basis(Vector3.UP, dice.randf() * TAU) * Basis(Vector3.RIGHT, dice.randf_range(-0.5, 0.5))
	var corners: Array[Vector3] = []
	for i in 3:
		var turn := TAU * (i + dice.randf_range(-0.25, 0.25)) / 3.0
		corners.append(basis * Vector3(cos(turn) * size, 0, sin(turn) * size * dice.randf_range(0.5, 1.0)))
	var lowest := minf(minf(corners[0].y, corners[1].y), corners[2].y)
	var lift := Vector3(0, 0.002 - lowest, 0) + at
	var thick := basis.y * 0.003
	for face: Array in [[0, 2, 1, 1.0], [0, 1, 2, -1.0]]:
		for k in 3:
			points.append(corners[face[k]] + lift + (thick if face[3] > 0.0 else Vector3.ZERO))
			normals.append(basis.y * face[3])
	for k in 3:
		var a := corners[k] + lift
		var b := corners[(k + 1) % 3] + lift
		var out := (b - a).cross(basis.y).normalized()
		for point: Vector3 in [a, a + thick, b, b, a + thick, b + thick]:
			points.append(point)
			normals.append(out)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array(range(points.size()))
	geo.append(mat, arrays, Transform3D.IDENTITY, Basis.IDENTITY)
