class_name Geo
extends RefCounted
## Baukasten für Modelle aus Code: sammelt Grundkörper nach Material und macht
## daraus ein einziges Mesh. Quader sind gefast, damit Kanten Licht fangen.

static var _materials := {}
static var _bevel_cache := {}

var _surfaces := {}


static func material(color: Color, roughness := 0.6, metallic := 0.0, glow := 0.0) -> StandardMaterial3D:
	var key := [color, roughness, metallic, glow]
	if not _materials.has(key):
		var result := StandardMaterial3D.new()
		result.albedo_color = color
		result.roughness = roughness
		result.metallic = metallic
		if glow > 0.0:
			result.emission_enabled = true
			result.emission = color
			result.emission_energy_multiplier = glow
		_materials[key] = result
	return _materials[key]


func box(mat: Material, size: Vector3, at: Vector3, turn := Vector3.ZERO, bevel := 0.0) -> Geo:
	var mesh: Mesh
	if bevel > 0.0:
		mesh = _bevelled(size, bevel)
	else:
		mesh = BoxMesh.new()
		(mesh as BoxMesh).size = size
	return add(mat, mesh, at, turn)


func cylinder(mat: Material, radius: float, height: float, at: Vector3, turn := Vector3.ZERO,
		top := -1.0, segments := 16) -> Geo:
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = radius
	mesh.top_radius = radius if top < 0.0 else top
	mesh.height = height
	mesh.radial_segments = segments
	mesh.rings = 1
	return add(mat, mesh, at, turn)


func sphere(mat: Material, radius: float, at: Vector3, stretch := Vector3.ONE, segments := 12) -> Geo:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = segments
	mesh.rings = maxi(segments / 2, 3)
	_tool(mat).append_from(mesh, 0, Transform3D(Basis.from_scale(stretch), at))
	return self


func ring(mat: Material, radius: float, thickness: float, at: Vector3, turn := Vector3.ZERO) -> Geo:
	var mesh := TorusMesh.new()
	mesh.inner_radius = radius - thickness
	mesh.outer_radius = radius + thickness
	mesh.rings = 28
	mesh.ring_segments = 8
	return add(mat, mesh, at, turn)


## Rohr zwischen zwei Punkten.
func rod(mat: Material, radius: float, from: Vector3, to: Vector3) -> Geo:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = from.distance_to(to)
	mesh.radial_segments = 10
	mesh.rings = 1
	var basis := Basis(Quaternion(Vector3.UP, (to - from).normalized()))
	_tool(mat).append_from(mesh, 0, Transform3D(basis, (from + to) / 2.0))
	return self


## turn in Grad.
func add(mat: Material, mesh: Mesh, at: Vector3, turn := Vector3.ZERO) -> Geo:
	var radians := Vector3(deg_to_rad(turn.x), deg_to_rad(turn.y), deg_to_rad(turn.z))
	_tool(mat).append_from(mesh, 0, Transform3D(Basis.from_euler(radians), at))
	return self


func mesh() -> ArrayMesh:
	var result := ArrayMesh.new()
	for mat: Material in _surfaces:
		(_surfaces[mat] as SurfaceTool).commit(result)
		result.surface_set_material(result.get_surface_count() - 1, mat)
	return result


func instance(parent: Node, node_name := "Mesh") -> MeshInstance3D:
	var result := MeshInstance3D.new()
	result.name = node_name
	result.mesh = mesh()
	parent.add_child(result)
	return result


static func collider(parent: Node, size: Vector3, at: Vector3, node_name := "Shape") -> CollisionShape3D:
	var shape := BoxShape3D.new()
	shape.size = size
	var result := CollisionShape3D.new()
	result.name = node_name
	result.shape = shape
	result.position = at
	parent.add_child(result)
	return result


static func sign_text(parent: Node, text: String, at: Vector3, height: float, color := Color(0.08, 0.1, 0.16),
		turn_y := 0.0) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.font_size = 96
	label.pixel_size = height / 96.0
	label.modulate = color
	label.outline_size = 0
	label.double_sided = false
	label.position = at
	label.rotation_degrees.y = turn_y
	parent.add_child(label)
	return label


func _tool(mat: Material) -> SurfaceTool:
	if not _surfaces.has(mat):
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		_surfaces[mat] = tool
	return _surfaces[mat]


static func _bevelled(size: Vector3, bevel: float) -> ArrayMesh:
	var key := [size, bevel]
	if _bevel_cache.has(key):
		return _bevel_cache[key]
	var half := size / 2.0
	var inner := half - Vector3.ONE * minf(bevel, half[half.min_axis_index()] * 0.9)
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	# Eckpunkt der Fläche "axis" an der Ecke mit den Vorzeichen "corner".
	var point := func(axis: int, corner: Vector3) -> Vector3:
		var result := inner * corner
		result[axis] = half[axis] * corner[axis]
		return result
	var face := func(corners: Array) -> void:
		var normal: Vector3 = (corners[1] - corners[0]).cross(corners[2] - corners[0]).normalized()
		var outward := normal.dot(corners[0] + corners[1] + corners[2]) > 0.0
		if outward:
			corners.reverse()
		else:
			normal = -normal
		for i in range(1, corners.size() - 1):
			for vertex: Vector3 in [corners[0], corners[i], corners[i + 1]]:
				points.append(vertex)
				normals.append(normal)
	for axis in 3:
		var u := (axis + 1) % 3
		var v := (axis + 2) % 3
		for side: float in [-1.0, 1.0]:
			var corners := []
			for signs: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var corner := Vector3.ZERO
				corner[axis] = side
				corner[u] = signs.x
				corner[v] = signs.y
				corners.append(point.call(axis, corner))
			face.call(corners)
			for other: float in [-1.0, 1.0]:
				var a := Vector3.ZERO
				a[u] = side
				a[v] = other
				a[axis] = -1.0
				var b := a
				b[axis] = 1.0
				face.call([point.call(u, a), point.call(u, b), point.call(v, b), point.call(v, a)])
	for x: float in [-1.0, 1.0]:
		for y: float in [-1.0, 1.0]:
			for z: float in [-1.0, 1.0]:
				var corner := Vector3(x, y, z)
				face.call([point.call(0, corner), point.call(1, corner), point.call(2, corner)])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	# Mit Index wie die eingebauten Körper: SurfaceTool verliert sonst beim Mischen Teile.
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array(range(points.size()))
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_bevel_cache[key] = mesh
	return mesh
