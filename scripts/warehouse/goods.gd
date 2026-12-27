class_name Goods
## Warenkatalog. Preise gelten pro Kiste.

const CATALOG := {
	&"aepfel": {"name": "Äpfel", "color": Color(0.5, 0.018, 0.025), "ripe": Color(0.66, 0.13, 0.04), "mark": Color(0.8, 0.0, 0.13), "buy": 6, "sell": 14},
	&"gurken": {"name": "Gurken", "color": Color(0.1, 0.27, 0.06), "ripe": Color(0.3, 0.45, 0.12), "mark": Color(0.12, 0.6, 0.14), "buy": 5, "sell": 12},
	&"nektarinen": {"name": "Nektarinen", "color": Color(0.95, 0.4, 0.07), "ripe": Color(0.72, 0.13, 0.05), "mark": Color(1.0, 0.5, 0.08), "buy": 8, "sell": 18},
	&"zitronen": {"name": "Zitronen", "color": Color(0.92, 0.72, 0.06), "ripe": Color(0.8, 0.76, 0.16), "mark": Color(1.0, 0.9, 0.12), "buy": 7, "sell": 16},
}
const CRATE_SIZE := Vector3(0.39, 0.24, 0.59)
const PLASTIC := Color(0.21, 0.215, 0.225)

static var _meshes := {}
static var _black: StandardMaterial3D


static func title(good: StringName) -> String:
	return CATALOG[good].name


## Farbe des Streifens auf den Kisten, auch für Auftragsliste und Wegweiser.
static func mark(good: StringName) -> Color:
	return CATALOG[good].mark


## Schwarze Klappkiste mit Ware darin; ohne Namen ist sie leer.
static func crate_mesh(good: StringName) -> ArrayMesh:
	if _meshes.has(good):
		return _meshes[good]
	var black := _plastic()
	var label := Geo.paper(true)
	var fruit := _fruit_material(good) if good else null
	var stem := Geo.material(Color(0.2, 0.13, 0.05), 0.9)
	var hole := Geo.material(Color(0.01, 0.01, 0.012), 0.9)
	var s := CRATE_SIZE
	var geo := Geo.new()
	geo.box(black, Vector3(s.x, 0.03, s.z), Vector3(0, 0.015, 0))
	for side: float in [-1.0, 1.0]:
		geo.box(black, Vector3(0.02, s.y - 0.05, s.z), Vector3(side * (s.x / 2 - 0.018), s.y / 2, 0))
		geo.box(black, Vector3(s.x, s.y - 0.05, 0.02), Vector3(0, s.y / 2, side * (s.z / 2 - 0.018)))
		# Rand und Rippen
		geo.box(black, Vector3(0.036, 0.03, s.z), Vector3(side * (s.x / 2 - 0.018), s.y - 0.015, 0))
		geo.box(black, Vector3(s.x, 0.03, 0.036), Vector3(0, s.y - 0.015, side * (s.z / 2 - 0.018)))
		for rib: float in [-0.2, 0.0, 0.2]:
			geo.box(black, Vector3(0.018, s.y - 0.04, 0.02), Vector3(side * (s.x / 2 - 0.008), s.y / 2, rib))
		# Griff, Rippen und Etikett an der Stirnseite
		geo.box(hole, Vector3(0.12, 0.03, 0.004), Vector3(0, s.y - 0.055, side * (s.z / 2 - 0.007)))
		for rib: float in [-0.17, -0.1, 0.1, 0.17]:
			geo.box(black, Vector3(0.012, s.y - 0.05, 0.014), Vector3(rib, s.y / 2, side * (s.z / 2 - 0.004)))
		geo.sheet(label, Vector2(0.12, 0.09), Vector3(0.0, 0.08, side * (s.z / 2 - 0.0065)), Vector3(0, 0 if side > 0 else 180, 0))
		# Luftschlitze: zwei Reihen an den Längsseiten, je zwei Felder neben dem Etikett
		for y: float in [0.055, 0.098]:
			for i in 8:
				var z := (i - 3.5) * 0.066
				if absf(absf(z) - 0.2) < 0.02:
					continue
				geo.sheet(hole, Vector2(0.046, 0.024), Vector3(side * (s.x / 2 - 0.0072), y, z), Vector3(0, side * 90, 0))
			for x: float in [-0.135, 0.135]:
				geo.sheet(hole, Vector2(0.046, 0.024), Vector3(x, y, side * (s.z / 2 - 0.0072)), Vector3(0, 0 if side > 0 else 180, 0))
	if good:
		_mark(geo, good)
	if good == &"":
		pass
	elif good == &"gurken":
		for i in 7:
			var at := Vector3(-0.144 + i * 0.048, 0.18 + 0.012 * (i % 2), (i * 5 % 7 - 3) * 0.005)
			var turn := (i % 3 - 1) * 3.0
			geo.cylinder(fruit, 0.026, 0.37, at, Vector3(90, turn, 0), -1.0, 14)
			for end: float in [-1.0, 1.0]:
				geo.sphere(fruit, 0.026, at + Vector3(0, 0, end * 0.185).rotated(Vector3.UP, deg_to_rad(turn)), Vector3(1, 1, 1.7), 14)
	else:
		var stretch := Vector3(1, 0.92, 1.25) if good == &"zitronen" else Vector3.ONE
		for x in 4:
			for z in 6:
				var at := Vector3(-0.129 + x * 0.086, 0.175 + 0.012 * ((x + z) % 2), -0.215 + z * 0.086)
				geo.sphere(fruit, 0.046, at, stretch, 16)
				if good == &"aepfel":
					geo.box(stem, Vector3(0.004, 0.016, 0.004), at + Vector3(0.004, 0.047, 0))
	_meshes[good] = geo.mesh_with_lods()
	return _meshes[good]


## Nur der Farbstreifen, für Kisten, deren Ware verdeckt ist.
static func mark_mesh(good: StringName) -> ArrayMesh:
	var key := "streifen_" + good
	if not _meshes.has(key):
		var geo := Geo.new()
		_mark(geo, good)
		_meshes[key] = geo.mesh()
	return _meshes[key]


## Farbstreifen rundum: So erkennt man die Ware auch von der Seite und hoch oben im Regal.
static func _mark(geo: Geo, good: StringName) -> void:
	var color := Geo.material(CATALOG[good].mark, 0.55)
	var s := CRATE_SIZE
	for side: float in [-1.0, 1.0]:
		geo.sheet(color, Vector2(0.33, 0.04), Vector3(0, 0.148, side * (s.z / 2 + 0.0045)), Vector3(0, 0 if side > 0 else 180, 0))
		geo.sheet(color, Vector2(0.52, 0.04), Vector3(side * (s.x / 2 + 0.003), 0.148, 0), Vector3(0, side * 90, 0))


## Kistenkörper für die Ferne: gleiche Maße und Farben, ein Bruchteil der Dreiecke.
static func far_crate_mesh() -> ArrayMesh:
	if not _meshes.has("fern"):
		var black := _plastic()
		var s := CRATE_SIZE
		var geo := Geo.new()
		for side: float in [-1.0, 1.0]:
			geo.box(black, Vector3(0.03, s.y, s.z), Vector3(side * (s.x / 2 - 0.015), s.y / 2, 0))
			geo.box(black, Vector3(s.x, s.y, 0.03), Vector3(0, s.y / 2, side * (s.z / 2 - 0.015)))
		_meshes["fern"] = geo.mesh_with_lods()
	return _meshes["fern"]


## Nur die Ware einer Kiste, für die Ferne.
static func far_fruit_mesh(good: StringName) -> ArrayMesh:
	var key := "fern_" + good
	if not _meshes.has(key):
		var fruit := _fruit_material(good)
		var geo := Geo.new()
		_mark(geo, good)
		if good == &"gurken":
			for i in 7:
				geo.cylinder(fruit, 0.026, 0.44, Vector3(-0.144 + i * 0.048, 0.186, 0), Vector3(90, 0, 0), -1.0, 4)
		else:
			for x in 4:
				for z in 6:
					geo.sphere(fruit, 0.046, Vector3(-0.129 + x * 0.086, 0.181, -0.215 + z * 0.086), Vector3.ONE, 5)
		_meshes[key] = geo.mesh_with_lods()
	return _meshes[key]


## Kistenkunststoff; die Farbe der einzelnen Kiste kommt aus dem MultiMesh dazu.
static func _plastic() -> StandardMaterial3D:
	if _black == null:
		_black = StandardMaterial3D.new()
		_black.albedo_color = PLASTIC
		_black.roughness = 0.5
		_black.vertex_color_use_as_albedo = true
	return _black


static func _fruit_material(good: StringName) -> ShaderMaterial:
	var result := ShaderMaterial.new()
	result.shader = load("res://assets/shaders/fruit.gdshader")
	result.set_shader_parameter("color", CATALOG[good].color)
	result.set_shader_parameter("ripe", CATALOG[good].ripe)
	result.set_shader_parameter("spots", load("res://assets/textures/floor_stains.jpg"))
	if good == &"gurken":
		result.set_shader_parameter("cell", Vector2(0.048, 2.0))
		result.set_shader_parameter("origin", Vector2(0.168, 1.0))
		result.set_shader_parameter("bumps", 1.0)
	elif good == &"aepfel":
		result.set_shader_parameter("crown", 0.85)
	elif good == &"nektarinen":
		result.set_shader_parameter("shine", 0.5)
	return result
