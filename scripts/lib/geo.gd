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


## Oberfläche aus assets/textures, dreiseitig aufgetragen (braucht keine UVs).
## scale: Wiederholungen pro Meter. roughness multipliziert die Rauheit der Textur.
static func textured(texture: String, tint: Color, scale: float, roughness := 1.0, metallic := 0.0,
		world := false) -> StandardMaterial3D:
	var key := [texture, tint, scale, roughness, metallic, world]
	if not _materials.has(key):
		var path := "res://assets/textures/%s_%s.jpg"
		var result := StandardMaterial3D.new()
		result.albedo_color = tint
		result.albedo_texture = load(path % [texture, "diff"])
		result.normal_enabled = true
		result.normal_texture = load(path % [texture, "nor"])
		result.roughness = roughness
		result.roughness_texture = load(path % [texture, "arm"])
		result.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		result.metallic = metallic
		result.uv1_triplanar = true
		result.uv1_world_triplanar = world
		result.uv1_scale = Vector3.ONE * scale
		result.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		_materials[key] = result
	return _materials[key]


## Maschinenlack mit Kratzern und Klarlack-Glanz.
static func paint(color: Color, metallic := 0.0) -> StandardMaterial3D:
	var result := textured("paint", color, 0.9, 0.75, metallic)
	result.normal_scale = 0.5
	result.clearcoat_enabled = true
	result.clearcoat = 0.45
	result.clearcoat_roughness = 0.25
	return result


## Bedrucktes Papier: Zeilen, dazu bei Etiketten ein Strichcode.
static func paper(barcode: bool) -> StandardMaterial3D:
	var key := ["paper", barcode]
	if not _materials.has(key):
		var image := Image.create(128, 128, true, Image.FORMAT_RGB8)
		image.fill(Color(0.93, 0.93, 0.9))
		var ink := Color(0.12, 0.12, 0.14)
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		if barcode:
			var x := 10
			while x < 116:
				var width := rng.randi_range(1, 4)
				image.fill_rect(Rect2i(x, 62, width, 48), ink)
				x += width + rng.randi_range(2, 4)
			image.fill_rect(Rect2i(10, 12, 70, 14), ink)
			image.fill_rect(Rect2i(10, 36, 100, 5), ink)
			image.fill_rect(Rect2i(10, 46, 82, 5), ink)
		else:
			image.fill_rect(Rect2i(10, 8, 62, 7), ink)
			image.fill_rect(Rect2i(8, 22, 112, 12), Color(0.55, 0.68, 0.86))
			for row in 11:
				image.fill_rect(Rect2i(8, 40 + row * 8, 112, 1), Color(0.6, 0.6, 0.62))
				image.fill_rect(Rect2i(12, 43 + row * 8, rng.randi_range(20, 60), 3), ink)
				image.fill_rect(Rect2i(94, 43 + row * 8, rng.randi_range(8, 20), 3), ink)
		image.generate_mipmaps()
		var result := StandardMaterial3D.new()
		result.albedo_texture = ImageTexture.create_from_image(image)
		result.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		result.roughness = 0.75
		_materials[key] = result
	return _materials[key]


## Bedruckte Fläche, zeigt ohne Drehung nach +Z.
func sheet(mat: Material, size: Vector2, at: Vector3, turn := Vector3.ZERO) -> Geo:
	var mesh := QuadMesh.new()
	mesh.size = size
	return add(mat, mesh, at, turn)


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
func rod(mat: Material, radius: float, from: Vector3, to: Vector3, segments := 10) -> Geo:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = from.distance_to(to)
	mesh.radial_segments = segments
	mesh.rings = 1
	var basis := Basis(Quaternion(Vector3.UP, (to - from).normalized()))
	_tool(mat).append_from(mesh, 0, Transform3D(basis, (from + to) / 2.0))
	return self


## Körper aus einem Seitenprofil (x = Tiefe, y = Höhe), quer über width gezogen.
## Ecken des Profils werden mit radius gerundet, die Seitenkanten mit edge.
func hull(mat: Material, profile: PackedVector2Array, width: float, at: Vector3, radius := 0.1, edge := 0.08) -> Geo:
	const ARC := 5
	if Geometry2D.is_polygon_clockwise(profile):
		profile = profile.duplicate()
		profile.reverse()
	var points := PackedVector2Array()
	var normals := PackedVector2Array()
	var count := profile.size()
	for i in count:
		var corner := profile[i]
		var before := (profile[(i - 1 + count) % count] - corner)
		var after := (profile[(i + 1) % count] - corner)
		var half := absf(before.angle_to(after)) / 2.0
		var cut := minf(radius / tan(half), minf(before.length(), after.length()) * 0.48)
		var center := corner + (before.normalized() + after.normalized()).normalized() * (cut / cos(half))
		var from := (corner + before.normalized() * cut - center)
		var to := (corner + after.normalized() * cut - center)
		for step in ARC + 1:
			var spoke := from.slerp(to, step / float(ARC))
			points.append(center + spoke)
			normals.append(spoke.normalized())
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Ringe quer zum Profil: Kante, Fläche, Kante. [x, Einzug, Anteil der Seite an der Normalen]
	var rings := []
	for step in 4:
		var angle := PI / 2 * step / 3.0
		rings.append([-width / 2 + edge * (1.0 - sin(angle)), edge * (1.0 - cos(angle)), angle])
	rings.reverse()
	for i in range(3, -1, -1):
		rings.append([-rings[i][0], rings[i][1], -rings[i][2]])
	var total := points.size()
	# rings[0] liegt nach dem Umdrehen ganz außen; Winkel dort 90 Grad = Normale zeigt zur Seite.
	for ring: Array in rings:
		for i in total:
			var spot := points[i] - normals[i] * float(ring[1])
			var out := cos(float(ring[2]))
			tool.set_normal(Vector3(-sin(float(ring[2])), normals[i].y * out, normals[i].x * out).normalized())
			tool.add_vertex(Vector3(ring[0], spot.y, spot.x))
	for r in rings.size() - 1:
		for i in total:
			var next := (i + 1) % total
			var a := r * total + i
			var b := r * total + next
			for index: int in [a, b, a + total, b, b + total, a + total]:
				tool.add_index(index)
	var last := (rings.size() - 1) * total
	var flat := Geometry2D.triangulate_polygon(points)
	for i in range(0, flat.size(), 3):
		for index: int in [flat[i], flat[i + 2], flat[i + 1]]:
			tool.add_index(index)
		for index: int in [flat[i], flat[i + 1], flat[i + 2]]:
			tool.add_index(last + index)
	return add(mat, tool.commit(), at)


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
	# Eckpunkt der Fläche "axis" an der Ecke mit den Vorzeichen "corner". Jeder Punkt behält
	# die Normale seiner Hauptfläche, dadurch wirkt die Fase wie eine weiche Rundung.
	var point := func(axis: int, corner: Vector3) -> Array:
		var result := inner * corner
		result[axis] = half[axis] * corner[axis]
		return [result, Vector3(float(axis == 0), float(axis == 1), float(axis == 2)) * corner[axis]]
	var face := func(corners: Array) -> void:
		var normal: Vector3 = (corners[1][0] - corners[0][0]).cross(corners[2][0] - corners[0][0])
		if normal.dot(corners[0][0] + corners[1][0] + corners[2][0]) > 0.0:
			corners.reverse()
		for i in range(1, corners.size() - 1):
			for vertex: Array in [corners[0], corners[i], corners[i + 1]]:
				points.append(vertex[0])
				normals.append(vertex[1])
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
