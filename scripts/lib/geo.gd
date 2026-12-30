class_name Geo
extends RefCounted
## Baukasten für Modelle aus Code: sammelt Grundkörper nach Material und macht
## daraus ein einziges Mesh. Quader sind gefast, damit Kanten Licht fangen.

static var _materials := {}
## Grundkörper als Punktlisten, je Maß einmal berechnet.
static var _far_look: StandardMaterial3D
static var _averages := {}
static var _shapes := {}

## Solange das gilt, merkt sich ein Geo nur die Baufolge. Gab es genau diese schon, nimmt mesh() das fertige Netz, statt
## alles noch einmal zu errechnen: Der zweite Stapler kostet so fast nichts. Für ganze Fahrzeuge, siehe Vehicle.
static var sharing := false
## Baufolge -> fertiges Netz
static var _made := {}

## Material -> Part
var _surfaces := {}:
	get:
		if not _plan.is_empty():
			_follow_plan()
		return _surfaces
## Baufolge, noch nicht ausgeführt: abwechselnd Name und Angaben
var _plan := []


## Punkte eines Materials. Direkt gesammelt statt über SurfaceTool: Das liest jeden Körper
## von der Grafikkarte zurück und braucht dafür rund hundertmal so lange.
class Part:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	## Zweiter Ort je Punkt, leer oder für alle Punkte (Risse in Verpackungen)
	var marks := PackedVector2Array()
	var indices := PackedInt32Array()
	## Gröbere Fassungen, die ein angehängter Körper schon mitbringt: Kantenlänge -> Indizes
	var lods := {}


static func material(color: Color, roughness := 0.6, metallic := 0.0, glow := 0.0) -> StandardMaterial3D:
	var key := [color, roughness, metallic, glow]
	if not _materials.has(key):
		var result := StandardMaterial3D.new()
		result.albedo_color = color
		result.roughness = roughness
		result.metallic = metallic
		# Alle mit denselben Schaltern, leuchtend oder nicht: Das ergibt einen einzigen Shader statt vier.
		like_all(result)
		result.emission = color if glow > 0.0 else Color.BLACK
		result.emission_energy_multiplier = glow
		_materials[key] = result
	return _materials[key]


## Schalter, die jedes undurchsichtige Material gleich hat. Schwarze Emission sieht aus wie keine.
static func like_all(look: BaseMaterial3D) -> void:
	look.emission_enabled = true
	look.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_ALWAYS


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
		result.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_ALWAYS
		result.uv1_scale = Vector3.ONE * scale
		result.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		_materials[key] = result
	return _materials[key]


## Straßenbelag für waagerechte Flächen.
static func asphalt() -> ShaderMaterial:
	if not _materials.has("asphalt"):
		var result := ShaderMaterial.new()
		result.shader = load("res://assets/shaders/asphalt.gdshader")
		for part: String in ["diff", "nor", "arm"]:
			result.set_shader_parameter(part, load("res://assets/textures/asphalt_%s.jpg" % part))
		result.set_shader_parameter("stains", load("res://assets/textures/floor_stains.jpg"))
		_materials["asphalt"] = result
	return _materials["asphalt"]


## Weicher dunkler Fleck für den Kontaktschatten unter Dingen, die auf dem Boden stehen.
static func shade() -> StandardMaterial3D:
	if not _materials.has("shade"):
		var fade := Gradient.new()
		fade.offsets = [0.0, 0.35, 1.0]
		fade.colors = [Color(1, 1, 1, 0.62), Color(1, 1, 1, 0.5), Color(1, 1, 1, 0)]
		var spot := GradientTexture2D.new()
		spot.gradient = fade
		spot.fill = GradientTexture2D.FILL_RADIAL
		spot.fill_from = Vector2(0.5, 0.5)
		spot.fill_to = Vector2(1.0, 0.5)
		spot.width = 64
		spot.height = 64
		var result := StandardMaterial3D.new()
		result.albedo_color = Color(0.02, 0.025, 0.02)
		result.albedo_texture = spot
		result.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		result.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_materials["shade"] = result
	return _materials["shade"]


## Maschinenlack mit Kratzern und Klarlack-Glanz.
static func paint(color: Color, metallic := 0.0) -> ShaderMaterial:
	return Wear.lacquer(color, metallic)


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
	if sharing:
		return _later(&"sheet", [mat, size, at, turn])
	if not _shapes.has("sheet"):
		_shapes["sheet"] = QuadMesh.new().get_mesh_arrays()
	var basis := _turned(turn)
	return append(mat, _shapes["sheet"], Transform3D(basis * Basis.from_scale(Vector3(size.x, size.y, 1)), at), basis)


func box(mat: Material, size: Vector3, at: Vector3, turn := Vector3.ZERO, bevel := 0.0) -> Geo:
	if sharing:
		return _later(&"box", [mat, size, at, turn, bevel])
	var basis := _turned(turn)
	if bevel > 0.0:
		return append(mat, _bevelled(size, bevel), Transform3D(basis, at), basis)
	if not _shapes.has("box"):
		_shapes["box"] = BoxMesh.new().get_mesh_arrays()
	return append(mat, _shapes["box"], Transform3D(basis * Basis.from_scale(size), at), basis)


func cylinder(mat: Material, radius: float, height: float, at: Vector3, turn := Vector3.ZERO,
		top := -1.0, segments := 16) -> Geo:
	if sharing:
		return _later(&"cylinder", [mat, radius, height, at, turn, top, segments])
	var basis := _turned(turn)
	return append(mat, _cylinder(radius, radius if top < 0.0 else top, height, segments), Transform3D(basis, at), basis)


func sphere(mat: Material, radius: float, at: Vector3, stretch := Vector3.ONE, segments := 12) -> Geo:
	if sharing:
		return _later(&"sphere", [mat, radius, at, stretch, segments])
	var key := ["sphere", segments]
	if not _shapes.has(key):
		var mesh := SphereMesh.new()
		mesh.radius = 1.0
		mesh.height = 2.0
		mesh.radial_segments = segments
		mesh.rings = maxi(segments / 2, 3)
		_shapes[key] = mesh.get_mesh_arrays()
	return append(mat, _shapes[key], Transform3D(Basis.from_scale(stretch * radius), at), Basis.from_scale(Vector3.ONE / stretch))


func ring(mat: Material, radius: float, thickness: float, at: Vector3, turn := Vector3.ZERO) -> Geo:
	if sharing:
		return _later(&"ring", [mat, radius, thickness, at, turn])
	var key := ["ring", radius, thickness]
	if not _shapes.has(key):
		var mesh := TorusMesh.new()
		mesh.inner_radius = radius - thickness
		mesh.outer_radius = radius + thickness
		mesh.rings = 48 if radius > 0.2 else 28 if radius > 0.05 else 14
		mesh.ring_segments = 8 if radius > 0.05 else 5
		_shapes[key] = mesh.get_mesh_arrays()
	var basis := _turned(turn)
	return append(mat, _shapes[key], Transform3D(basis, at), basis)


## Rohr zwischen zwei Punkten.
func rod(mat: Material, radius: float, from: Vector3, to: Vector3, segments := 10) -> Geo:
	if sharing:
		return _later(&"rod", [mat, radius, from, to, segments])
	var basis := Basis(Quaternion(Vector3.UP, (to - from).normalized()))
	return append(mat, _cylinder(1.0, 1.0, 1.0, segments),
			Transform3D(basis * Basis.from_scale(Vector3(radius, from.distance_to(to), radius)), (from + to) / 2.0), basis)


## Gebogenes Rohr: gerade zwischen den Punkten, an den Ecken mit bend Metern Anlauf gerundet. Bleibt innerhalb der Punkte.
func bent(mat: Material, radius: float, points: Array[Vector3], bend := 0.05, sides := 10) -> Geo:
	if sharing:
		return _later(&"bent", [mat, radius, points.duplicate(), bend, sides])
	const ARC := 5
	var way: Array[Vector3] = [points[0]]
	for i in range(1, points.size() - 1):
		var here := points[i]
		var from := here.move_toward(points[i - 1], minf(bend, here.distance_to(points[i - 1]) / 2.0))
		var to := here.move_toward(points[i + 1], minf(bend, here.distance_to(points[i + 1]) / 2.0))
		for step in ARC + 1:
			var part := float(step) / ARC
			way.append(from.lerp(here, part).lerp(here.lerp(to, part), part))
	way.append(points[-1])
	for i in way.size() - 1:
		if way[i].distance_to(way[i + 1]) < 0.0005:
			continue
		# Leichte Überlappung schließt den Spalt an der Außenseite der Biegung.
		var over := (way[i + 1] - way[i]).normalized() * radius * 0.2
		rod(mat, radius, way[i] - over * float(i > 0), way[i + 1] + over * float(i < way.size() - 2), sides)
	return self


## Schlauch oder Kabel in weichem Bogen durch alle Punkte. Der Bogen schießt an Ecken über die Punkte hinaus: Für steife
## Gestelle ist bent da.
func hose(mat: Material, radius: float, points: Array[Vector3], steps := 5, sides := 7) -> Geo:
	if sharing:
		return _later(&"hose", [mat, radius, points.duplicate(), steps, sides])
	var before := points[0]
	for i in points.size() - 1:
		for step in steps:
			var next := points[i].cubic_interpolate(points[i + 1], points[maxi(i - 1, 0)], points[mini(i + 2, points.size() - 1)], (step + 1.0) / steps)
			var over := (next - before).normalized() * radius * 0.35
			rod(mat, radius, before - over, next + over, sides)
			before = next
	return self


## Körper aus einem Seitenprofil (x = Tiefe, y = Höhe), quer über width gezogen.
## Ecken des Profils werden mit radius gerundet, die Seitenkanten mit edge.
func hull(mat: Material, profile: PackedVector2Array, width: float, at: Vector3, radius := 0.1, edge := 0.08) -> Geo:
	if sharing:
		return _later(&"hull", [mat, profile.duplicate(), width, at, radius, edge])
	const ARC := 5
	if Geometry2D.is_polygon_clockwise(profile):
		profile = profile.duplicate()
		profile.reverse()
	var points := PackedVector2Array()
	var normals := PackedVector2Array()
	var count := profile.size()
	var area := 0.0
	for i in count:
		area += profile[i].cross(profile[(i + 1) % count])
	for i in count:
		var corner := profile[i]
		var before := (profile[(i - 1 + count) % count] - corner)
		var after := (profile[(i + 1) % count] - corner)
		var half := absf(before.angle_to(after)) / 2.0
		var cut := minf(radius / tan(half), minf(before.length(), after.length()) * 0.48)
		var center := corner + (before.normalized() + after.normalized()).normalized() * (cut / cos(half))
		var from := (corner + before.normalized() * cut - center)
		var to := (corner + after.normalized() * cut - center)
		# In einer Kehle, etwa am Radkasten, zeigt die Fläche zum Mittelpunkt der Rundung.
		var inward := -1.0 if (-before).cross(after) * area < 0.0 else 1.0
		for step in ARC + 1:
			var spoke := from.slerp(to, step / float(ARC))
			points.append(center + spoke)
			normals.append(spoke.normalized() * inward)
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
	return append(mat, tool.commit_to_arrays(), Transform3D(Basis.IDENTITY, at), Basis.IDENTITY)


## turn in Grad.
static func _turned(turn: Vector3) -> Basis:
	return Basis.from_euler(Vector3(deg_to_rad(turn.x), deg_to_rad(turn.y), deg_to_rad(turn.z)))


## Hängt einen Körper an. lods: seine gröberen Fassungen aus lods_of(), nur wenn alles aus diesem
## Material derselbe Körper ist, denn sie gelten dann für alle zusammen.
## turned dreht die Normalen und enthält im Gegensatz zu where keine Größe.
func append(mat: Material, arrays: Array, where: Transform3D, turned: Basis, lods := {}) -> Geo:
	if not _surfaces.has(mat):
		_surfaces[mat] = Part.new()
	var part: Part = _surfaces[mat]
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var base := part.points.size()
	part.points.append_array(where * points)
	part.normals.append_array(Transform3D(turned, Vector3.ZERO) * (arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array))
	if arrays[Mesh.ARRAY_TEX_UV] != null:
		part.uvs.append_array(arrays[Mesh.ARRAY_TEX_UV])
	part.uvs.resize(part.points.size())
	if arrays[Mesh.ARRAY_COLOR] != null:
		_pad(part.colors, base)
		part.colors.append_array(arrays[Mesh.ARRAY_COLOR])
	if arrays[Mesh.ARRAY_TEX_UV2] != null:
		# Was bis hierher ohne Marken dazukam, bekommt leere.
		part.marks.resize(base)
		part.marks.append_array(arrays[Mesh.ARRAY_TEX_UV2])
	for index: int in arrays[Mesh.ARRAY_INDEX]:
		part.indices.append(base + index)
	for size: float in lods:
		var coarse: PackedInt32Array = part.lods.get(size, PackedInt32Array())
		for index: int in lods[size]:
			coarse.append(base + index)
		part.lods[size] = coarse
	return self


## Was ohne Farbe dazukam, ist weiß.
static func _pad(colors: PackedColorArray, count: int) -> void:
	var had := colors.size()
	colors.resize(count)
	for i in range(had, count):
		colors[i] = Color.WHITE


func _later(step: StringName, how: Array) -> Geo:
	_plan.append_array([step, how])
	return self


func _follow_plan() -> void:
	var plan := _plan
	_plan = []
	var was := sharing
	sharing = false
	for i in range(0, plan.size(), 2):
		callv(plan[i], plan[i + 1])
	sharing = was


## Das Netz zur Baufolge, beim ersten Mal errechnet. Ohne Baufolge hat dieses Geo schon eigene Flächen.
func _shared(kind: String, make: Callable) -> ArrayMesh:
	if _plan.is_empty():
		return make.call()
	var key := [kind, _plan.duplicate()]
	if not _made.has(key):
		_made[key] = make.call()
	return _made[key]


func mesh() -> ArrayMesh:
	return _shared("mesh", _mesh)


func _mesh() -> ArrayMesh:
	var result := ArrayMesh.new()
	for mat: Material in _surfaces:
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _arrays(mat), [], (_surfaces[mat] as Part).lods)
		result.surface_set_material(result.get_surface_count() - 1, mat)
	_remember(result, _surfaces.keys().map(_arrays))
	return result


## Nur der Anfang jeder Fläche, etwa die ersten 12 von 20 gleichen Körpern.
func share_mesh(share: float) -> ArrayMesh:
	var result := ArrayMesh.new()
	for mat: Material in _surfaces:
		var arrays := _arrays(mat)
		var points := roundi((_surfaces[mat] as Part).points.size() * share)
		for kind: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_COLOR]:
			if arrays[kind] != null:
				arrays[kind] = arrays[kind].slice(0, points)
		arrays[Mesh.ARRAY_INDEX] = arrays[Mesh.ARRAY_INDEX].slice(0, roundi(arrays[Mesh.ARRAY_INDEX].size() * share))
		var lods := {}
		for size: float in (_surfaces[mat] as Part).lods:
			var coarse: PackedInt32Array = (_surfaces[mat] as Part).lods[size]
			lods[size] = coarse.slice(0, roundi(coarse.size() * share))
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], lods)
		result.surface_set_material(result.get_surface_count() - 1, mat)
	return result


func _arrays(mat: Material) -> Array:
	var part: Part = _surfaces[mat]
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = part.points
	arrays[Mesh.ARRAY_NORMAL] = part.normals
	arrays[Mesh.ARRAY_TEX_UV] = part.uvs
	if not part.colors.is_empty():
		_pad(part.colors, part.points.size())
		arrays[Mesh.ARRAY_COLOR] = part.colors
	if not part.marks.is_empty():
		part.marks.resize(part.points.size())
		arrays[Mesh.ARRAY_TEX_UV2] = part.marks
	arrays[Mesh.ARRAY_INDEX] = part.indices
	return arrays


## Merkt sich die Punkte am Netz: Sie von der Grafikkarte zurückzulesen hält das Bild an.
static func _remember(made: ArrayMesh, all: Array) -> void:
	made.set_meta("parts", all)


## Punktlisten je Material eines fertigen Netzes, nur zum Lesen.
static func parts(source: ArrayMesh) -> Array:
	if source.has_meta("parts"):
		return source.get_meta("parts")
	return range(source.get_surface_count()).map(source.surface_get_arrays)


## Gröbere Fassungen je Material eines Netzes aus mesh_with_lods().
static func lods_of(source: ArrayMesh) -> Array:
	return source.get_meta("lods", [])


## Wie mesh(), dazu gröbere Fassungen für die Ferne, zwischen denen die Engine selbst wählt.
## Kostet rund 1 ms je 1000 Dreiecke: nur für Netze, die einmal gebaut und oft gezeigt werden.
func mesh_with_lods() -> ArrayMesh:
	return _shared("lods", _mesh_with_lods)


func _mesh_with_lods() -> ArrayMesh:
	var steps := ImporterMesh.new()
	for mat: Material in _surfaces:
		steps.add_surface(Mesh.PRIMITIVE_TRIANGLES, _arrays(mat), [], {}, mat)
	var id := LodStore.key(steps)
	var coarse := LodStore.find(id)
	if coarse.is_empty():
		steps.generate_lods(60.0, 25.0, [])
		for i in steps.get_surface_count():
			var lods := {}
			for level in steps.get_surface_lod_count(i):
				lods[steps.get_surface_lod_size(i, level)] = steps.get_surface_lod_indices(i, level)
			coarse.append(lods)
		LodStore.keep(id, coarse)
	var result := ArrayMesh.new()
	var all := []
	for i in steps.get_surface_count():
		all.append(steps.get_surface_arrays(i))
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, all[i], [], coarse[i])
		result.surface_set_material(i, steps.get_surface_material(i))
	_remember(result, all)
	result.set_meta("lods", coarse)
	return result


## Verbiegt alles bisher Gebaute: warp bildet einen Punkt auf seinen neuen Ort ab. Kanten über longest
## Meter werden vorher geteilt, sonst blieben große Flächen eben.
func bend(warp: Callable, longest := 0.7) -> Geo:
	const STEP := 0.01
	for mat: Material in _surfaces:
		var part: Part = _surfaces[mat]
		if part.colors.is_empty():
			_split(part, longest)
		for i in part.points.size():
			var at := part.points[i]
			var to: Vector3 = warp.call(at)
			var bent := Basis(warp.call(at + Vector3(STEP, 0, 0)) - to, warp.call(at + Vector3(0, STEP, 0)) - to, warp.call(at + Vector3(0, 0, STEP)) - to)
			part.points[i] = to
			part.normals[i] = (bent.inverse().transposed() * part.normals[i]).normalized()
	return self


## Beult alles bisher Gebaute im Umkreis ein. Die Punktfarbe merkt sich, wie stark (Rot: 1 = heil), damit der Lack dort abplatzt.
## Danach nichts mehr anhängen.
func dent(at: Vector3, radius: float, push: Vector3) -> Geo:
	if sharing:
		return _later(&"dent", [at, radius, push])
	const STEP := 0.004
	var near := AABB(at - Vector3.ONE * radius, Vector3.ONE * radius * 2.0)
	var give := func(spot: Vector3) -> float:
		return pow(maxf(1.0 - spot.distance_squared_to(at) / (radius * radius), 0.0), 2.0)
	for part: Part in _surfaces.values():
		_split(part, radius / 3.0, near)
		if part.colors.is_empty():
			part.colors.resize(part.points.size())
			part.colors.fill(Color.WHITE)
		for i in part.points.size():
			var spot := part.points[i]
			var amount: float = give.call(spot)
			if amount == 0.0:
				continue
			var slope := Vector3(give.call(spot + Vector3(STEP, 0, 0)), give.call(spot + Vector3(0, STEP, 0)), give.call(spot + Vector3(0, 0, STEP))) - Vector3.ONE * amount
			slope /= STEP
			var bent := Basis(Vector3.RIGHT + push * slope.x, Vector3.UP + push * slope.y, Vector3.BACK + push * slope.z)
			part.points[i] = spot + push * amount
			part.normals[i] = (bent.inverse().transposed() * part.normals[i]).normalized()
			part.colors[i].r = minf(part.colors[i].r, 1.0 - amount)
	return self


## Halbiert Dreiecke an ihrer längsten Kante, bis keine mehr über longest liegt. near: nur in diesem Bereich.
static func _split(part: Part, longest: float, near := AABB()) -> void:
	var everywhere := not near.has_volume()
	var middles := {}
	var open := Array(part.indices)
	var done := PackedInt32Array()
	while not open.is_empty():
		var c: int = open.pop_back()
		var b: int = open.pop_back()
		var a: int = open.pop_back()
		var ab := part.points[a].distance_squared_to(part.points[b])
		var bc := part.points[b].distance_squared_to(part.points[c])
		var ca := part.points[c].distance_squared_to(part.points[a])
		var most := maxf(ab, maxf(bc, ca))
		if most <= longest * longest or not everywhere \
				and not near.intersects(AABB(part.points[a], Vector3.ZERO).expand(part.points[b]).expand(part.points[c]).grow(0.001)):
			done.append_array([a, b, c])
			continue
		# Die längste Kante nach vorn drehen
		var tri := [a, b, c] if most == ab else [b, c, a] if most == bc else [c, a, b]
		var key := Vector2i(mini(tri[0], tri[1]), maxi(tri[0], tri[1]))
		if not middles.has(key):
			middles[key] = part.points.size()
			part.points.append((part.points[key.x] + part.points[key.y]) / 2.0)
			part.normals.append((part.normals[key.x] + part.normals[key.y]).normalized())
			part.uvs.append((part.uvs[key.x] + part.uvs[key.y]) / 2.0)
			if not part.colors.is_empty():
				part.colors.append(part.colors[key.x].lerp(part.colors[key.y], 0.5))
		var middle: int = middles[key]
		open.append_array([tri[0], middle, tri[2], middle, tri[1], tri[2]])
	part.indices = done


func instance(parent: Node, node_name := "Mesh", with_lods := false) -> MeshInstance3D:
	var result := MeshInstance3D.new()
	result.name = node_name
	result.mesh = mesh_with_lods() if with_lods else mesh()
	parent.add_child(result)
	return result


## Kennzeichen am Material: klebt flach auf anderem und wirft selbst keinen Schatten.
const FLAT := &"flat"


## Schatten aller Netze unter root in je einem Zeichenaufruf statt einem je Material. Die Sonnen zeichnen
## jedes Material in mehrere Schattenkarten, dabei sieht man dem Schatten den Lack nicht an.
static func join_shadows(root: Node) -> void:
	for node: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		join_shadow(node)


## Ab range Metern zeigt jedes Netz unter root nur noch eine Fläche mit Punktfarben statt einer je Material.
## Der Zwilling hängt am selben Knoten und bewegt sich mit. Vor join_shadows aufrufen, solange die Punkte bekannt sind.
static func far_twins(root: Node, distance: float) -> void:
	for node: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if node.mesh is not ArrayMesh or node.mesh.get_surface_count() < 3 or node.visibility_range_end > 0.0:
			continue
		var plain := _plain(node.mesh)
		if plain == null:
			continue
		var twin := MeshInstance3D.new()
		twin.name = "Far"
		twin.mesh = plain
		twin.layers = node.layers
		twin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		twin.visibility_range_begin = distance
		node.visibility_range_end = distance
		node.add_child(twin)


static func _plain(source: ArrayMesh) -> ArrayMesh:
	if source.has_meta("plain"):
		return source.get_meta("plain")
	var geo := Geo.new()
	var all := parts(source)
	if _far_look == null:
		_far_look = material(Color(1, 1, 1), 0.62).duplicate()
		_far_look.vertex_color_use_as_albedo = true
		like_all(_far_look)
	for i in source.get_surface_count():
		var mat := source.surface_get_material(i)
		if mat.has_meta(FLAT) or not _is_solid(mat):
			continue
		var arrays: Array = all[i].duplicate()
		var tints := PackedColorArray()
		tints.resize((arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
		tints.fill(_average(mat).srgb_to_linear())
		arrays[Mesh.ARRAY_COLOR] = tints
		arrays[Mesh.ARRAY_TEX_UV] = null
		geo.append(_far_look, arrays, Transform3D.IDENTITY, Basis.IDENTITY)
	var result := geo.mesh_with_lods() if not geo._surfaces.is_empty() else null
	source.set_meta("plain", result)
	return result


## Farbe eines Materials, wie sie von weitem wirkt.
static func _average(mat: Material) -> Color:
	if mat is ShaderMaterial:
		var set_color: Variant = (mat as ShaderMaterial).get_shader_parameter("color")
		# Schmutz und Schrammen machen Lack im Mittel dunkler.
		return (set_color as Color).darkened(0.12) if set_color is Color else Color(0.3, 0.3, 0.3)
	var plain := mat as BaseMaterial3D
	var result := plain.albedo_color
	if plain.albedo_texture:
		if not _averages.has(plain.albedo_texture):
			var image := plain.albedo_texture.get_image()
			if image.is_compressed():
				image.decompress()
			image.resize(1, 1, Image.INTERPOLATE_TRILINEAR)
			_averages[plain.albedo_texture] = image.get_pixel(0, 0)
		result *= _averages[plain.albedo_texture] as Color
	return result


## with_lods: ohne gröbere Fassungen ist das Netz viel schneller gebaut, für den laufenden Betrieb.
static func join_shadow(node: MeshInstance3D, with_lods := true) -> void:
	if node.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_ON or node.mesh is not ArrayMesh or node.mesh.get_surface_count() < 2:
		return
	var joined := _joined(node.mesh, with_lods)
	if joined == null:
		return
	var shadow := MeshInstance3D.new()
	shadow.name = "Shadow"
	shadow.mesh = joined
	shadow.layers = node.layers
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(shadow)


## Dasselbe Netz mit nur einem Material, null wenn ein Teil durchscheint oder sich im Wind bewegt.
static func _joined(source: ArrayMesh, with_lods: bool) -> ArrayMesh:
	if source.has_meta("joined"):
		return source.get_meta("joined")
	var result: ArrayMesh = null
	var casting := range(source.get_surface_count()).filter(func(i: int) -> bool: return not source.surface_get_material(i).has_meta(FLAT))
	if casting.all(func(i: int) -> bool: return _is_solid(source.surface_get_material(i))):
		var geo := Geo.new()
		var black := material(Color.BLACK)
		var all := parts(source)
		for i: int in casting:
			var arrays: Array = all[i].duplicate()
			arrays[Mesh.ARRAY_TEX_UV] = null
			arrays[Mesh.ARRAY_COLOR] = null
			geo.append(black, arrays, Transform3D.IDENTITY, Basis.IDENTITY)
		# Autos gleicher Form in anderer Farbe teilen sich den Schatten.
		var key := ["joined", hash((geo._surfaces[black] as Part).points)]
		if not _shapes.has(key):
			_shapes[key] = geo.mesh_with_lods() if with_lods else geo.mesh()
		result = _shapes[key]
	source.set_meta("joined", result)
	# Ab hier braucht sie niemand mehr, und sie belegen Speicher.
	source.remove_meta("parts")
	return result


static func _is_solid(mat: Material) -> bool:
	if mat is ShaderMaterial:
		var code := (mat as ShaderMaterial).shader.code
		return not (code.contains("ALPHA") or code.contains("VERTEX +=") or code.contains("VERTEX.") or code.contains("cull_disabled"))
	var plain := mat as BaseMaterial3D
	return plain != null and plain.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED and plain.cull_mode == BaseMaterial3D.CULL_BACK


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
	label.font = Ui.hall_font()
	label.font_size = 96
	label.pixel_size = height / 96.0
	label.modulate = color
	label.outline_size = 0
	label.double_sided = false
	label.position = at
	label.rotation_degrees.y = turn_y
	# Weiter weg wäre die Schrift keine vier Bildpunkte hoch, kostete aber denselben Zeichenaufruf.
	label.visibility_range_end = height * 180.0
	parent.add_child(label)
	return label


static func _cylinder(bottom: float, top: float, height: float, segments: int) -> Array:
	var key := ["cylinder", bottom, top, height, segments]
	if not _shapes.has(key):
		var mesh := CylinderMesh.new()
		mesh.bottom_radius = bottom
		mesh.top_radius = top
		mesh.height = height
		mesh.radial_segments = segments
		mesh.rings = 1
		_shapes[key] = mesh.get_mesh_arrays()
	return _shapes[key]


static func _bevelled(size: Vector3, bevel: float) -> Array:
	var key := [size, bevel]
	if _shapes.has(key):
		return _shapes[key]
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
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array(range(points.size()))
	_shapes[key] = arrays
	return arrays
