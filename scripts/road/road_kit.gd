class_name RoadKit
extends RefCounted
## Baukasten für Straßen: Jede Funktion liefert ein fertiges Teil, wo es steht entscheidet, wer es aufruft.
## Alle Teile stehen auf ihrem Ursprung und schauen mit der Vorderseite nach +Z (dem Fahrer entgegen, der nach −Z fährt).
## Netze und Materialien sind geteilt; Farbe, Licht und Zufall eines Hauses sitzen als Werte an der Instanz.
## strip()/surface() folgen einer Kurve: spot(meter, rechts_der_Mitte) → Transform3D, genau wie Drive.spot.

enum Stuff { WALL, ROOF, CHIMNEY, WOOD, HALL }

## Helligkeit einer Laterne.
const LAMP_POWER := 5.0
const LIT := Color(1.0, 0.8, 0.52)
const WALLS: Array[Color] = [Color(0.86, 0.8, 0.68), Color(0.8, 0.78, 0.74), Color(0.76, 0.55, 0.38), Color(0.68, 0.73, 0.7), Color(0.84, 0.66, 0.42)]
const ROOFS: Array[Color] = [Color(0.42, 0.15, 0.09), Color(0.29, 0.12, 0.08), Color(0.13, 0.135, 0.15)]
const BANDS: Array[Color] = [Color(0.1, 0.25, 0.42), Color(0.45, 0.1, 0.06), Color(0.12, 0.3, 0.17)]
## Hausgrößen: Breite, Traufhöhe, Tiefe.
const HOUSES: Array[Vector3] = [Vector3(9.4, 3.3, 7.6), Vector3(8.2, 5.8, 8.0), Vector3(12.0, 3.2, 8.2), Vector3(10.4, 5.7, 7.4)]
const HALLS: Array[Vector3] = [Vector3(26, 6.2, 16), Vector3(36, 7.6, 18), Vector3(20, 5.4, 14)]
const PITCH := 42.0

static var _cache := {}


# --- Fahrbahn -----------------------------------------------------------------------------------


## Fahrbahn samt Linien als ein Netz. marks: [Vector2(meter, Art)], Art 1 Haltelinie rechts, 2 links, 3 Zebrastreifen.
static func surface(spot: Callable, from: float, to: float, half := 3.4, dash := Vector2(4, 8), marks: Array[Vector2] = []) -> MeshInstance3D:
	var look := ShaderMaterial.new()
	look.shader = load("res://assets/shaders/road.gdshader")
	look.set_shader_parameter("stains", load("res://assets/textures/floor_stains.jpg"))
	look.set_shader_parameter("grain", Geo.asphalt().get_shader_parameter("diff"))
	look.set_shader_parameter("half_width", half)
	look.set_shader_parameter("dash", dash)
	look.set_shader_parameter("mark_count", mini(marks.size(), 8))
	var spots := PackedVector2Array(marks.slice(0, 8))
	spots.resize(8)
	look.set_shader_parameter("marks", spots)
	return strip(look, spot, from, to, PackedVector2Array([Vector2(-half, 0), Vector2(-half / 2, 0.02), Vector2(0, 0.035), Vector2(half / 2, 0.02), Vector2(half, 0)]))


## Gehweg mit Bordstein. side: 1 rechts, −1 links.
static func pavement(spot: Callable, from: float, to: float, side: float, inner := 3.4, wide := 1.9) -> MeshInstance3D:
	var line := PackedVector2Array([Vector2(inner, -0.02), Vector2(inner + 0.015, 0.1), Vector2(inner + 0.04, 0.12), Vector2(inner + wide, 0.13), Vector2(inner + wide + 0.02, -0.05)])
	if side < 0.0:
		line.reverse()
		for i in line.size():
			line[i].x = -line[i].x
	return strip(Geo.textured("concrete", Color(0.62, 0.61, 0.58), 0.5), spot, from, to, line)


## Zieht einen Querschnitt (rechts der Mitte, Höhe) an der Strecke entlang. UV in Metern.
static func strip(mat: Material, spot: Callable, from: float, to: float, line: PackedVector2Array, step := 2.0) -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_material(mat)
	var count := maxi(ceili((to - from) / step), 1)
	for part in line.size() - 1:
		var base := part * (count + 1) * 2
		var rise := (line[part + 1] - line[part]).normalized()
		for i in count + 1:
			var place := lerpf(from, to, float(i) / count)
			var here: Transform3D = spot.call(place, 0.0)
			for corner in 2:
				var at := line[part + corner]
				tool.set_normal((here.basis * Vector3(-rise.y, rise.x, 0)).normalized())
				tool.set_uv(Vector2(at.x, place))
				tool.add_vertex(here * Vector3(at.x, at.y, 0))
		for i in count:
			for corner: int in [0, 2, 1, 1, 2, 3]:
				tool.add_index(base + i * 2 + corner)
	var node := MeshInstance3D.new()
	node.mesh = tool.commit()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


# --- Am Straßenrand -----------------------------------------------------------------------------


## Peitschenlaterne; der Arm reicht 1,8 m nach −X über die Straße. lit schaltet Leuchte und Lichtkreis.
static func lamp(lit: bool) -> Node3D:
	var node := MeshInstance3D.new()
	node.name = "Lamp"
	node.mesh = _once(["lamp", lit], func() -> Mesh:
		var geo := Geo.new()
		var steel := Geo.material(Color(0.3, 0.33, 0.32), 0.5, 0.5)
		geo.cylinder(steel, 0.09, 1.1, Vector3(0, 0.55, 0), Vector3.ZERO, 0.075, 12)
		geo.box(Geo.material(Color(0.22, 0.24, 0.23), 0.6), Vector3(0.02, 0.4, 0.1), Vector3(0, 0.7, 0.078))
		geo.bent(steel, 0.05, [Vector3(0, 1.0, 0), Vector3(0, 5.6, 0), Vector3(-0.25, 6.35, 0), Vector3(-1.0, 6.62, 0), Vector3(-1.5, 6.66, 0)] as Array[Vector3], 0.35)
		geo.box(steel, Vector3(0.72, 0.1, 0.26), Vector3(-1.75, 6.68, 0), Vector3(0, 0, -3), 0.04)
		geo.box(Geo.material(LIT, 0.4, 0.0, 5.0 if lit else 0.0), Vector3(0.56, 0.03, 0.19), Vector3(-1.75, 6.625, 0), Vector3(0, 0, -3), 0.012)
		return geo.mesh_with_lods())
	if lit:
		# Ohne Schatten kostet so ein Licht fast nichts, und Bordstein, Hecke und Autos bekommen es auch ab.
		var light := SpotLight3D.new()
		light.position = Vector3(-1.75, 6.55, 0)
		light.rotation_degrees.x = -90.0
		light.spot_range = 15.0
		light.spot_angle = 68.0
		light.spot_angle_attenuation = 0.7
		light.spot_attenuation = 0.7
		light.light_color = Color(1.0, 0.74, 0.44)
		light.light_energy = LAMP_POWER
		light.light_specular = 0.4
		light.distance_fade_enabled = true
		light.distance_fade_begin = 90.0
		light.distance_fade_length = 30.0
		node.add_child(light)
	return node


## Lichtkreis am Boden.
static func pool(size: float, at: Vector3, power := 0.16, tint := Color(1.0, 0.72, 0.4)) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = "Pool"
	node.mesh = _once(["pool", size], func() -> Mesh:
		var plate := PlaneMesh.new()
		plate.size = Vector2(size, size)
		var look := ShaderMaterial.new()
		look.shader = load("res://assets/shaders/light_pool.gdshader")
		plate.material = look
		return plate)
	node.position = at
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.set_instance_shader_parameter("power", power)
	node.set_instance_shader_parameter("tint", tint)
	return node


## Ampel am Mast. show_light(ampel, 0 rot, 1 gelb, 2 grün, 3 rot und gelb, −1 aus).
static func traffic_light() -> Node3D:
	var node := MeshInstance3D.new()
	node.name = "TrafficLight"
	node.mesh = _once(["ampel"], func() -> Mesh:
		var geo := Geo.new()
		var steel := Geo.material(Color(0.4, 0.42, 0.42), 0.5, 0.5)
		var dark := Geo.material(Color(0.03, 0.045, 0.04), 0.6)
		var white := Geo.material(Color(0.75, 0.75, 0.72), 0.6)
		geo.cylinder(steel, 0.06, 3.5, Vector3(0, 1.75, 0), Vector3.ZERO, -1.0, 12)
		geo.box(white, Vector3(0.56, 1.22, 0.02), Vector3(0, 2.95, 0.06), Vector3.ZERO, 0.01)
		geo.box(dark, Vector3(0.5, 1.16, 0.012), Vector3(0, 2.95, 0.074), Vector3.ZERO, 0.004)
		geo.box(dark, Vector3(0.32, 0.98, 0.2), Vector3(0, 2.95, 0.17), Vector3.ZERO, 0.04)
		for i in 3:
			var at := Vector3(0, 3.26 - i * 0.31, 0.27)
			geo.cylinder(Geo.material([Color(0.09, 0.012, 0.01), Color(0.09, 0.055, 0.008), Color(0.008, 0.06, 0.03)][i], 0.25), 0.105, 0.012, at, Vector3(90, 0, 0), -1.0, 20)
			# Schute über jeder Lampe
			for step in 7:
				var angle := deg_to_rad(lerpf(8.0, 172.0, step / 6.0))
				geo.box(dark, Vector3(0.064, 0.006, 0.17), at + Vector3(cos(angle) * 0.122, sin(angle) * 0.122, 0.075), Vector3(0, 0, rad_to_deg(angle) + 90.0))
		geo.box(Geo.material(Color(0.7, 0.55, 0.05), 0.5), Vector3(0.09, 0.14, 0.07), Vector3(0, 1.1, 0.09), Vector3.ZERO, 0.015)
		return geo.mesh_with_lods())
	for i in 3:
		var light := MeshInstance3D.new()
		light.name = "Light%d" % i
		light.mesh = _once(["ampellicht", i], func() -> Mesh:
			var geo := Geo.new()
			var tint: Color = [Color(1.0, 0.07, 0.03), Color(1.0, 0.55, 0.04), Color(0.08, 1.0, 0.45)][i]
			geo.cylinder(Geo.material(tint, 0.3, 0.0, 4.0), 0.1, 0.008, Vector3(0, 3.26 - i * 0.31, 0.279), Vector3(90, 0, 0), -1.0, 20)
			return geo.mesh())
		light.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		light.visible = false
		node.add_child(light)
	return node


static func show_light(light: Node3D, state: int) -> void:
	for i in 3:
		(light.get_node("Light%d" % i) as Node3D).visible = state == i or (state == 3 and i < 2)


## Verkehrszeichen am Pfosten. kind: &"tempo" (text = Zahl), &"stop", &"vorfahrt", &"vorfahrt_achten", &"baustelle", &"ampel",
## &"bahn", &"zebra", &"ort" und &"ort_ende" (text = Name), &"wegweiser" (text = Ziel).
static func sign(kind: StringName, text := "") -> Node3D:
	var node := MeshInstance3D.new()
	node.name = "Sign"
	node.mesh = _once(["schild", kind], func() -> Mesh: return _sign_mesh(kind))
	if kind == &"ort" or kind == &"ort_ende":
		_write(node, text, Vector3(0, 2.2, 0.045), 0.3, Color(0.03, 0.03, 0.03))
	elif kind == &"wegweiser":
		_write(node, text, Vector3(-0.05, 2.2, 0.045), 0.2, Color(0.03, 0.03, 0.03))
	elif kind == &"tempo":
		_write(node, text, Vector3(0, 2.3, 0.045), 0.26, Color(0.03, 0.03, 0.03))
	elif kind == &"stop":
		_write(node, "STOP", Vector3(0, 2.3, 0.045), 0.2, Color.WHITE)
	return node


static func _write(node: Node3D, text: String, at: Vector3, height: float, color: Color) -> void:
	Geo.sign_text(node, text, at, height, color)


static func _sign_mesh(kind: StringName) -> Mesh:
	var geo := Geo.new()
	var steel := Geo.material(Color(0.48, 0.5, 0.5), 0.45, 0.6)
	var white := Wear.lacquer(Color(0.82, 0.82, 0.8))
	var red := Wear.lacquer(Color(0.62, 0.025, 0.02))
	var black := Geo.material(Color(0.015, 0.015, 0.015), 0.6)
	var yellow := Wear.lacquer(Color(0.92, 0.62, 0.02))
	var middle := Vector3(0, 2.3, 0.03)
	if kind in [&"ort", &"ort_ende", &"wegweiser"]:
		var size := Vector2(1.9, 0.8) if kind != &"wegweiser" else Vector2(1.7, 0.36)
		for x: float in [-0.55, 0.55]:
			geo.rod(steel, 0.03, Vector3(x, 0, 0), Vector3(x, 2.2 + size.y / 2, 0), 8)
		geo.box(black, Vector3(size.x, size.y, 0.014), Vector3(0, 2.2, 0.03), Vector3.ZERO, 0.005)
		geo.box(yellow, Vector3(size.x - 0.05, size.y - 0.05, 0.004), Vector3(0, 2.2, 0.038))
		if kind == &"ort_ende":
			geo.box(red, Vector3(size.x * 1.0, 0.06, 0.002), Vector3(0, 2.2, 0.041), Vector3(0, 0, 20))
		elif kind == &"wegweiser":
			for side: float in [-1.0, 1.0]:
				geo.box(black, Vector3(0.12, 0.025, 0.002), Vector3(0.72, 2.2 + side * 0.04, 0.041), Vector3(0, 0, side * -42))
		return geo.mesh_with_lods()
	geo.rod(steel, 0.03, Vector3.ZERO, Vector3(0, 2.6, 0), 8)
	# Scheiben: dreieckig, achteckig oder rund, jede Farbe eine dünne Lage weiter vorn
	var disc := func(mat: Material, radius: float, layer: int, corners := 32, turn := 0.0) -> void:
		geo.append(mat, _disc(radius, corners, turn), Transform3D(Basis.IDENTITY, middle + Vector3(0, 0, 0.002 * layer)), Basis.IDENTITY)
	match kind:
		&"stop":
			disc.call(white, 0.4, 1, 8, PI / 8)
			disc.call(red, 0.38, 2, 8, PI / 8)
		&"vorfahrt":
			disc.call(white, 0.4, 1, 4)
			disc.call(yellow, 0.3, 2, 4)
		&"zebra":
			geo.box(Wear.lacquer(Color(0.02, 0.12, 0.45)), Vector3(0.6, 0.6, 0.006), middle, Vector3.ZERO, 0.002)
			disc.call(white, 0.27, 2, 3, PI / 2)
			for i in 3:
				geo.box(black, Vector3(0.05, 0.05, 0.002), middle + Vector3(-0.1 + i * 0.1, -0.09, 0.007))
			geo.box(black, Vector3(0.03, 0.13, 0.002), middle + Vector3(0, 0.0, 0.007), Vector3(0, 0, 12))
		&"tempo":
			disc.call(red, 0.32, 1)
			disc.call(white, 0.25, 2)
		_:
			var down := kind == &"vorfahrt_achten"
			disc.call(red, 0.46, 1, 3, -PI / 2 if down else PI / 2)
			disc.call(white, 0.31, 2, 3, -PI / 2 if down else PI / 2)
			if kind == &"ampel":
				for i in 3:
					geo.append([red, yellow, Wear.lacquer(Color(0.03, 0.4, 0.15))][i], _disc(0.035, 14, 0), Transform3D(Basis.IDENTITY, middle + Vector3(0, 0.07 - i * 0.085, 0.006)), Basis.IDENTITY)
			elif kind == &"bahn":
				# Zaun über Schwelle
				for i in 4:
					geo.box(black, Vector3(0.022, 0.13, 0.002), middle + Vector3(-0.09 + i * 0.06, -0.03, 0.006))
				for y: float in [-0.07, 0.0]:
					geo.box(black, Vector3(0.24, 0.018, 0.002), middle + Vector3(0, y, 0.0065))
			elif kind == &"baustelle":
				# Schaufelnde Figur neben ihrem Haufen
				geo.append(black, _disc(0.026, 12, 0), Transform3D(Basis.IDENTITY, middle + Vector3(-0.02, 0.09, 0.006)), Basis.IDENTITY)
				geo.box(black, Vector3(0.04, 0.12, 0.002), middle + Vector3(-0.045, 0.015, 0.006), Vector3(0, 0, -20))
				geo.box(black, Vector3(0.018, 0.12, 0.002), middle + Vector3(-0.09, -0.08, 0.006), Vector3(0, 0, -14))
				geo.box(black, Vector3(0.018, 0.12, 0.002), middle + Vector3(-0.04, -0.08, 0.006), Vector3(0, 0, 14))
				geo.box(black, Vector3(0.014, 0.2, 0.002), middle + Vector3(0.03, -0.03, 0.006), Vector3(0, 0, 48))
				geo.append(black, _disc(0.06, 3, PI / 2), Transform3D(Basis.IDENTITY, middle + Vector3(0.1, -0.11, 0.006)), Basis.IDENTITY)
	# Rückseite
	geo.append(steel, _disc(0.3, 24, 0), Transform3D(Basis(Vector3.UP, PI), middle + Vector3(0, 0, -0.002)), Basis(Vector3.UP, PI))
	return geo.mesh_with_lods()


## Ebene Scheibe nach +Z.
static func _disc(radius: float, corners: int, turn: float) -> Array:
	var points := PackedVector3Array([Vector3.ZERO])
	var normals := PackedVector3Array([Vector3.BACK])
	var uvs := PackedVector2Array([Vector2.ZERO])
	var indices := PackedInt32Array()
	for i in corners:
		var angle := turn + TAU * i / corners
		points.append(Vector3(cos(angle), sin(angle), 0) * radius)
		normals.append(Vector3.BACK)
		uvs.append(Vector2(cos(angle), sin(angle)) * radius)
		indices.append_array([0, 1 + (i + 1) % corners, 1 + i])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	return arrays


## Leitpfosten; Rückstrahler leuchten schwach wie im Scheinwerferlicht.
static func post() -> MeshInstance3D:
	return _piece(["pfosten"], "Post", func(geo: Geo) -> void:
		geo.box(Geo.material(Color(0.8, 0.8, 0.78), 0.7), Vector3(0.12, 1.0, 0.09), Vector3(0, 0.5, 0), Vector3.ZERO, 0.03)
		geo.box(Geo.material(Color(0.02, 0.02, 0.02), 0.7), Vector3(0.123, 0.22, 0.093), Vector3(0, 0.82, 0), Vector3(0, 0, 8), 0.02)
		geo.box(Geo.material(Color(1.0, 0.9, 0.7), 0.3, 0.0, 0.8), Vector3(0.045, 0.16, 0.01), Vector3(0, 0.82, 0.047)))


## Leitplanke, 4 m lang, längs der Straße; die Vorderseite schaut nach −X.
static func rail() -> MeshInstance3D:
	return _piece(["planke"], "Rail", func(geo: Geo) -> void:
		var steel := Wear.lacquer(Color(0.5, 0.52, 0.53), 0.6)
		geo.hull(steel, [Vector2(-2.02, 0.45), Vector2(2.02, 0.45), Vector2(2.02, 0.75), Vector2(-2.02, 0.75)], 0.03, Vector3.ZERO, 0.01, 0.01)
		for y: float in [0.51, 0.69]:
			geo.rod(steel, 0.05, Vector3(-0.02, y, -2.02), Vector3(-0.02, y, 2.02), 8)
		for z: float in [-1.0, 1.0]:
			geo.box(steel, Vector3(0.06, 0.8, 0.1), Vector3(0.07, 0.38, z)))


## Warnbake mit Lampe für Baustellen.
static func beacon(lit := true) -> MeshInstance3D:
	return _piece(["bake", lit], "Beacon", func(geo: Geo) -> void:
		var white := Wear.lacquer(Color(0.82, 0.82, 0.8))
		var red := Wear.lacquer(Color(0.7, 0.03, 0.02))
		geo.box(Geo.material(Color(0.04, 0.04, 0.04), 0.9), Vector3(0.75, 0.1, 0.4), Vector3(0, 0.05, 0), Vector3.ZERO, 0.02)
		geo.box(white, Vector3(0.25, 1.0, 0.03), Vector3(0, 0.62, 0), Vector3.ZERO, 0.01)
		for i in 4:
			geo.box(red, Vector3(0.29, 0.1, 0.034), Vector3(0, 0.26 + i * 0.25, 0), Vector3(0, 0, 24))
		geo.cylinder(Geo.material(Color(1.0, 0.6, 0.05), 0.3, 0.0, 3.0 if lit else 0.0), 0.08, 0.07, Vector3(0, 1.23, 0), Vector3(90, 0, 0), -1.0, 16))


## Hecke längs der Z-Achse, auf ganze Meter gerundet.
static func hedge(length: float, height := 1.1) -> MeshInstance3D:
	var meters := maxi(roundi(length), 1)
	var node := _piece(["hecke", meters], "Hedge", func(geo: Geo) -> void:
		var dice := RandomNumberGenerator.new()
		dice.seed = 5
		geo.box(Geo.material(Color(0.03, 0.06, 0.018), 1.0), Vector3(0.28, 0.76, meters - 0.3), Vector3(0, 0.4, 0), Vector3.ZERO, 0.1)
		var leaves := Grounds.leaf_material()
		for i in meters * 130 + 50:
			# Rundum: gleichmäßig auf einem Rahmen quer zur Hecke, oben mal höher, mal tiefer
			var z := dice.randf_range(-0.5, 0.5) * meters
			var bump := 0.07 * sin(z * 2.3) + 0.05 * sin(z * 5.1 + 1.0)
			var around := dice.randf()
			var at := Vector3(dice.randf_range(-0.24, 0.24), 0.93 + bump, z)
			var turn := Vector3(dice.randf_range(-115, -45), dice.randf() * 360.0, 0)
			if i < 50:
				var end := signf(i - 24.5)
				at = Vector3(dice.randf_range(-0.24, 0.24), dice.randf_range(0.08, 0.95), end * (meters / 2.0 - 0.06))
				turn = Vector3(dice.randf_range(-35, 20), (0.0 if end > 0.0 else 180.0) + dice.randf_range(-40, 40), dice.randf() * 360.0)
			elif around > 0.3:
				var side := 1.0 if around > 0.65 else -1.0
				at = Vector3(side * (0.27 + bump * 0.4), dice.randf_range(0.05, 0.96), z)
				turn = Vector3(dice.randf_range(-40, 15), side * 90.0 + dice.randf_range(-40, 40), dice.randf() * 360.0)
			geo.sheet(leaves, Vector2.ONE * dice.randf_range(0.34, 0.54), at + Vector3(dice.randf_range(-0.05, 0.05), 0, 0), turn), false)
	node.scale.y = height
	return node


# --- Bahnübergang und Himmel --------------------------------------------------------------------


## Halbschranke mit Blinklicht und Andreaskreuz; der Baum reicht nach −X über die Fahrbahn.
## move_barrier(schranke, 0 zu … 1 offen, blinkt, welches Licht).
static func barrier(reach := 3.7) -> Node3D:
	var node := _piece(["schranke"], "Barrier", func(geo: Geo) -> void:
		var grey := Wear.lacquer(Color(0.55, 0.57, 0.57))
		var steel := Geo.material(Color(0.42, 0.44, 0.44), 0.45, 0.6)
		var white := Wear.lacquer(Color(0.84, 0.84, 0.82))
		var red := Wear.lacquer(Color(0.66, 0.03, 0.02))
		var dark := Geo.material(Color(0.015, 0.015, 0.016), 0.6)
		geo.box(Geo.textured("concrete", Color(0.6, 0.59, 0.56), 0.8), Vector3(0.7, 0.1, 0.8), Vector3(0.1, 0.05, 0))
		geo.box(grey, Vector3(0.42, 1.12, 0.5), Vector3(0.1, 0.62, 0), Vector3.ZERO, 0.04)
		geo.box(dark, Vector3(0.012, 0.03, 0.12), Vector3(0.316, 0.75, 0))
		# Mast mit Kreuz, Blinklichttafel und Glocke
		geo.rod(steel, 0.05, Vector3(0.7, 0, 0), Vector3(0.7, 3.5, 0), 12)
		for turn: float in [-35.0, 35.0]:
			geo.box(white, Vector3(1.24, 0.17, 0.025), Vector3(0.7, 3.12, 0.07 + turn * 0.0004), Vector3(0, 0, turn), 0.005)
			for end: float in [-1.0, 1.0]:
				geo.box(red, Vector3(0.3, 0.172, 0.027), Vector3(0.7, 3.12, 0.07 + turn * 0.0004) + Vector3(cos(deg_to_rad(turn)), sin(deg_to_rad(turn)), 0) * end * 0.472, Vector3(0, 0, turn))
		geo.box(dark, Vector3(0.7, 0.32, 0.05), Vector3(0.7, 2.4, 0.07), Vector3.ZERO, 0.02)
		for i in 2:
			geo.cylinder(Geo.material(Color(0.1, 0.01, 0.008), 0.25), 0.105, 0.015, Vector3(0.53 + i * 0.34, 2.4, 0.1), Vector3(90, 0, 0), -1.0, 20)
			geo.ring(dark, 0.115, 0.012, Vector3(0.53 + i * 0.34, 2.4, 0.12), Vector3(90, 0, 0))
		geo.sphere(steel, 0.12, Vector3(0.7, 3.56, 0), Vector3(1, 0.6, 1), 14))
	var boom := _piece(["schrankenbaum", reach], "Boom", func(geo: Geo) -> void:
		var white := Wear.lacquer(Color(0.84, 0.84, 0.82))
		var red := Wear.lacquer(Color(0.66, 0.03, 0.02))
		var parts := maxi(roundi(reach / 0.6), 1)
		for i in parts:
			geo.box(red if i % 2 == 0 else white, Vector3(reach / parts, 0.13 - 0.05 * i / parts, 0.045), Vector3(-0.15 - (i + 0.5) * reach / parts, 0, 0))
		# Gegengewicht hinter der Achse
		geo.box(Geo.material(Color(0.1, 0.1, 0.1), 0.6), Vector3(0.42, 0.2, 0.1), Vector3(0.34, 0, 0), Vector3.ZERO, 0.02)
		geo.cylinder(Geo.material(Color(1.0, 0.1, 0.05), 0.3, 0.0, 2.0), 0.035, 0.06, Vector3(-0.1 - reach, 0.05, 0.03), Vector3(90, 0, 0), -1.0, 12))
	boom.position = Vector3(-0.02, 1.02, 0.31)
	node.add_child(boom)
	for i in 2:
		var light := _piece(["schrankenlicht", i], "Light%d" % i, func(geo: Geo) -> void:
			geo.cylinder(Geo.material(Color(1.0, 0.06, 0.03), 0.3, 0.0, 5.0), 0.1, 0.01, Vector3(0.53 + i * 0.34, 2.4, 0.112), Vector3(90, 0, 0), -1.0, 20))
		light.visible = false
		node.add_child(light)
	return node


static func move_barrier(node: Node3D, open: float, blinks: bool, which := 0) -> void:
	(node.get_node("Boom") as Node3D).rotation.z = -1.42 * clampf(open, 0.0, 1.0)
	for i in 2:
		(node.get_node("Light%d" % i) as Node3D).visible = blinks and which == i


## Gleis quer zur Straße: Schotter, Schwellen, Schienen, Bohlen im Übergang. Läuft längs der X-Achse.
static func rails(length := 160.0, half_road := 3.4) -> MeshInstance3D:
	return _piece(["gleis", length, half_road], "Rails", func(geo: Geo) -> void:
		var steel := Geo.material(Color(0.4, 0.33, 0.28), 0.4, 0.7)
		var stone := Geo.textured("concrete", Color(0.3, 0.27, 0.24), 1.3)
		var wood := Geo.textured("wood", Color(0.24, 0.19, 0.15), 0.8)
		for side: float in [-1.0, 1.0]:
			var wide := length / 2 - half_road
			geo.box(stone, Vector3(wide, 0.16, 3.2), Vector3(side * (half_road + wide / 2), -0.03, 0), Vector3.ZERO, 0.05)
			for i in int(minf(wide, 40.0) / 0.65):
				geo.box(wood, Vector3(0.26, 0.05, 2.5), Vector3(side * (half_road + 0.3 + i * 0.65), 0.06, 0))
			geo.box(steel, Vector3(length, 0.1, 0.07), Vector3(0, 0.055, side * 0.75))
		# Im Übergang liegen Gummiplatten bündig mit der Schiene
		for z: float in [-1.15, 0.0, 1.15]:
			geo.box(Geo.material(Color(0.04, 0.04, 0.042), 0.9), Vector3(half_road * 2, 0.1, 1.3 if z == 0.0 else 0.64), Vector3(0, 0.045, z), Vector3.ZERO, 0.01))


## Triebwagenzug, erfunden, Front nach −Z, Ursprung an der Spitze auf dem Gleis. lit: Licht in den Fenstern.
static func train(cars := 3, lit := true) -> MeshInstance3D:
	return _piece(["zug", cars, lit], "Train", func(geo: Geo) -> void:
		const LONG := 18.0
		var red := Wear.lacquer(Color(0.5, 0.045, 0.03))
		var pale := Wear.lacquer(Color(0.75, 0.74, 0.7))
		var dark := Geo.material(Color(0.03, 0.032, 0.035), 0.6)
		var glass := Geo.material(Color(0.02, 0.025, 0.03), 0.06)
		var pane := Geo.material(Color(1.0, 0.8, 0.52), 0.3, 0.0, 0.9) if lit else glass
		for i in cars:
			var from := i * (LONG + 0.7)
			var to := from + LONG
			# Kopf und Schluss sind geneigt, dazwischen gerade
			var nose := 1.5 if i == 0 else 0.0
			var tail := 1.5 if i == cars - 1 else 0.0
			geo.hull(red, [Vector2(from, 0.75), Vector2(from, 1.5), Vector2(from + nose * 0.25, 2.1), Vector2(from + nose, 3.35), Vector2(from + nose + 0.5, 3.75), Vector2(to - tail - 0.5, 3.75), Vector2(to - tail, 3.35), Vector2(to - tail * 0.25, 2.1), Vector2(to, 1.5), Vector2(to, 0.75)],
					2.8, Vector3.ZERO, 0.22, 0.2)
			for side: float in [-1.0, 1.0]:
				var x := side * 1.402
				geo.box(pale, Vector3(0.01, 0.26, LONG - 0.5), Vector3(x, 1.42, from + LONG / 2))
				geo.box(glass, Vector3(0.012, 1.0, LONG - 5.0), Vector3(x, 2.55, from + LONG / 2), Vector3.ZERO, 0.004)
				for k in 9:
					var z := from + 3.4 + k * 1.4
					if k in [2, 6]:
						# Doppeltür
						geo.box(pale, Vector3(0.03, 2.2, 1.24), Vector3(x, 2.0, z), Vector3.ZERO, 0.01)
						for leaf: float in [-0.3, 0.3]:
							geo.box(pane, Vector3(0.036, 1.05, 0.42), Vector3(x, 2.45, z + leaf), Vector3.ZERO, 0.01)
						geo.box(dark, Vector3(0.036, 2.2, 0.02), Vector3(x, 2.0, z))
					else:
						geo.box(pane, Vector3(0.02, 0.86, 1.2), Vector3(x, 2.55, z), Vector3.ZERO, 0.006)
			geo.box(dark, Vector3(2.3, 0.5, LONG - 1.6), Vector3(0, 0.62, from + LONG / 2), Vector3.ZERO, 0.05)
			geo.box(dark, Vector3(1.7, 0.28, 5.0), Vector3(0, 3.86, from + LONG / 2), Vector3.ZERO, 0.08)
			for z: float in [from + 2.6, to - 2.6]:
				for axle: float in [-1.0, 1.0]:
					for side: float in [-1.0, 1.0]:
						geo.cylinder(dark, 0.42, 0.13, Vector3(side * 0.75, 0.46, z + axle), Vector3(0, 0, 90), -1.0, 18)
			if i < cars - 1:
				geo.box(dark, Vector3(2.2, 2.5, 0.8), Vector3(0, 2.2, to + 0.35))
		var last := cars * (LONG + 0.7) - 0.7
		for end: Array in [[0.0, -1.0, 0.0], [last, 1.0, 180.0]]:
			# Frontscheibe folgt der Neigung, darunter Lichter
			geo.box(glass, Vector3(2.2, 1.12, 0.03), Vector3(0, 2.78, end[0] - end[1] * 0.98), Vector3(end[1] * -42.0, 0, 0), 0.01)
			for side: float in [-1.0, 1.0]:
				geo.box(Geo.material(Color(1.0, 0.94, 0.8), 0.3, 0.0, 5.0) if end[1] < 0.0 else Geo.material(Color(1.0, 0.05, 0.03), 0.3, 0.0, 3.0), Vector3(0.34, 0.12, 0.04), Vector3(side * 0.95, 1.28, end[0] + end[1] * 0.01), Vector3.ZERO, 0.02)
			geo.box(dark, Vector3(0.3, 0.3, 0.4), Vector3(0, 0.85, end[0] + end[1] * 0.18), Vector3.ZERO, 0.03))


## Heißluftballon, Ursprung am Korbboden, 21 m hoch. Bei lit glimmt er von innen.
static func balloon(lit := false) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = "Balloon"
	node.mesh = _once(["ballon", lit], func() -> Mesh:
		const GORES := 24
		const TOP := 21.0
		# Umriss von der Öffnung bis zum Scheitel: Höhe, Halbmesser
		var line: Array[Vector2] = [Vector2(4.6, 1.1), Vector2(6.2, 2.1), Vector2(8.4, 3.9), Vector2(10.8, 5.7), Vector2(13.4, 6.9), Vector2(15.8, 7.0), Vector2(18.0, 6.0), Vector2(19.7, 4.1), Vector2(20.7, 1.9), Vector2(TOP, 0.0)]
		var tints: Array[Color] = [Color(0.62, 0.07, 0.035), Color(0.92, 0.6, 0.1), Color(0.86, 0.8, 0.66)]
		var skin := StandardMaterial3D.new()
		skin.vertex_color_use_as_albedo = true
		skin.roughness = 0.65
		skin.cull_mode = BaseMaterial3D.CULL_DISABLED
		skin.emission_enabled = lit
		skin.emission = Color(1.0, 0.5, 0.18)
		skin.emission_energy_multiplier = 0.3
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		tool.set_material(skin)
		tool.set_smooth_group(0)
		for gore in GORES:
			for i in line.size() - 1:
				for piece in 2:
					var a := TAU * (gore + piece * 0.5) / GORES
					var b := TAU * (gore + piece * 0.5 + 0.5) / GORES
					# Jede Bahn wölbt sich zwischen den Nähten.
					var ra := 1.0 + 0.03 * piece
					var rb := 1.0 + 0.03 * (1 - piece)
					var corner := func(at: Vector2, angle: float, bulge: float) -> Vector3: return Vector3(cos(angle) * at.y * bulge, at.x, sin(angle) * at.y * bulge)
					var quad := [corner.call(line[i], a, ra), corner.call(line[i], b, rb), corner.call(line[i + 1], b, rb), corner.call(line[i + 1], a, ra)]
					tool.set_color(tints[2] if i == 5 or i == 0 else tints[gore % 2])
					for k: int in [0, 1, 2, 0, 2, 3]:
						tool.add_vertex(quad[k])
		tool.generate_normals()
		var mesh := tool.commit()
		var geo := Geo.new()
		geo.box(Geo.textured("wood", Color(0.42, 0.26, 0.13), 1.2), Vector3(1.5, 1.15, 1.2), Vector3(0, 0.58, 0), Vector3.ZERO, 0.08)
		geo.box(Geo.material(Color(0.08, 0.04, 0.02), 0.7), Vector3(1.56, 0.1, 1.26), Vector3(0, 1.17, 0), Vector3.ZERO, 0.04)
		var rope := Geo.material(Color(0.12, 0.1, 0.08), 0.9)
		for x: float in [-1.0, 1.0]:
			for z: float in [-1.0, 1.0]:
				geo.rod(rope, 0.03, Vector3(x * 0.7, 1.15, z * 0.55), Vector3(x * 0.45, 2.4, z * 0.4), 6)
				geo.rod(rope, 0.015, Vector3(x * 0.45, 2.4, z * 0.4), Vector3(x * 0.8, 4.65, z * 0.8), 5)
			# Zwei Leute im Korb
			geo.sphere(Geo.material(Color(0.6, 0.4, 0.3), 0.7), 0.12, Vector3(x * 0.35, 1.78, 0.1), Vector3(1, 1.2, 1), 12)
			geo.cylinder(Geo.material([Color(0.1, 0.2, 0.35), Color(0.45, 0.3, 0.08)][int(x > 0)], 0.9), 0.2, 0.6, Vector3(x * 0.35, 1.35, 0.1), Vector3.ZERO, 0.15, 12)
		geo.box(Geo.material(Color(0.4, 0.42, 0.44), 0.3, 0.8), Vector3(0.9, 0.12, 0.3), Vector3(0, 2.4, 0), Vector3.ZERO, 0.03)
		if lit:
			geo.cylinder(Geo.material(Color(1.0, 0.6, 0.2), 0.5, 0.0, 6.0), 0.12, 1.5, Vector3(0, 3.2, 0), Vector3.ZERO, 0.02, 10)
		var basket := geo.mesh()
		for i in basket.get_surface_count():
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, basket.surface_get_arrays(i))
			mesh.surface_set_material(mesh.get_surface_count() - 1, basket.surface_get_material(i))
		return mesh)
	return node


# --- Gebäude ------------------------------------------------------------------------------------


## Wohnhaus mit Satteldach. Gleiche Zahl, gleiches Haus. dusk: 0 Tag, 1 Abend — so viele Fenster leuchten.
static func house(number: int, dusk := 0.0) -> MeshInstance3D:
	var dice := RandomNumberGenerator.new()
	dice.seed = hash(["haus", number])
	var shape := dice.randi() % HOUSES.size()
	return _building(["haus", shape], func() -> Mesh: return _house_mesh(HOUSES[shape]), dice, WALLS, ROOFS, 0.6 * dusk)


## Gewerbehalle mit Toren und Fensterband.
static func hall_block(number: int, dusk := 0.0) -> MeshInstance3D:
	var dice := RandomNumberGenerator.new()
	dice.seed = hash(["halle", number])
	var shape := dice.randi() % HALLS.size()
	return _building(["halle", shape], func() -> Mesh: return _hall_mesh(HALLS[shape]), dice,
			[Color(0.72, 0.74, 0.74), Color(0.55, 0.59, 0.61), Color(0.66, 0.62, 0.54)] as Array[Color], BANDS, 0.35 * dusk)


static func size_of(building: MeshInstance3D) -> Vector3:
	return building.mesh.get_aabb().size


static func _building(key: Array, make: Callable, dice: RandomNumberGenerator, walls: Array[Color], roofs: Array[Color], lit: float) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = "Building"
	node.mesh = _once(key, make)
	node.set_instance_shader_parameter("wall", walls[dice.randi() % walls.size()])
	node.set_instance_shader_parameter("roof", roofs[dice.randi() % roofs.size()])
	node.set_instance_shader_parameter("seed", dice.randf() * 40.0)
	node.set_instance_shader_parameter("shutters", float(dice.randf() < 0.4))
	node.set_instance_shader_parameter("lit", lit)
	return node


static func _house_look() -> ShaderMaterial:
	if not _cache.has("look"):
		var look := ShaderMaterial.new()
		look.shader = load("res://assets/shaders/house.gdshader")
		look.set_shader_parameter("stains", load("res://assets/textures/floor_stains.jpg"))
		_cache["look"] = look
	return _cache["look"]


static func _house_mesh(size: Vector3) -> Mesh:
	var tool := _begin()
	var half := size / 2
	var rise := tan(deg_to_rad(PITCH)) * half.z
	_wall(tool, Stuff.WALL, 1.0, Vector3(-half.x, 0, half.z), Vector3(half.x, 0, half.z), size.y)
	_wall(tool, Stuff.WALL, 0.0, Vector3(half.x, 0, -half.z), Vector3(-half.x, 0, -half.z), size.y)
	for side: float in [-1.0, 1.0]:
		var from := Vector3(side * half.x, 0, side * half.z)
		var to := Vector3(side * half.x, 0, -side * half.z)
		_wall(tool, Stuff.WALL, 0.5, from, to, size.y)
		# Giebeldreieck mit fortlaufenden Metern, damit das Dachfenster sitzt
		_face(tool, Stuff.WALL, 0.5, [from + Vector3(0, size.y, 0), to + Vector3(0, size.y, 0), Vector3(side * half.x, size.y + rise, 0)],
				[Vector2(0, size.y), Vector2(size.z, size.y), Vector2(half.z, size.y + rise)], Vector2(size.z, size.y))
	# Dachflächen mit Überstand, Unterseite als Holz
	var out := 0.45
	var low := size.y - tan(deg_to_rad(PITCH)) * out
	var reach := (half.z + out) / cos(deg_to_rad(PITCH))
	for side: float in [-1.0, 1.0]:
		var a := Vector3(-side * (half.x + 0.3), low + 0.14, side * (half.z + out))
		var b := Vector3(side * (half.x + 0.3), low + 0.14, side * (half.z + out))
		var top := size.y + rise + 0.14
		var c := Vector3(b.x, top, 0)
		var d := Vector3(a.x, top, 0)
		var wide := size.x + 0.6
		_quad(tool, Stuff.ROOF, 0.0, a, b, c, d, Vector2(wide, reach))
		var drop := Vector3(0, -0.16, 0)
		_quad(tool, Stuff.WOOD, 0.0, b + drop, a + drop, d + drop, c + drop, Vector2(wide, reach))
		_quad(tool, Stuff.WOOD, 0.0, a + drop, b + drop, b, a, Vector2(wide, 0.16))
		_quad(tool, Stuff.WOOD, 0.0, b + drop, c + drop, c, b, Vector2(reach, 0.16))
		_quad(tool, Stuff.WOOD, 0.0, d + drop, a + drop, a, d, Vector2(reach, 0.16))
		# Regenrinne
		_box(tool, Stuff.WOOD, a.lerp(b, 0.5) + Vector3(0, -0.12, side * 0.06), Vector3(wide, 0.1, 0.12))
	_box(tool, Stuff.CHIMNEY, Vector3(half.x * 0.45, size.y + rise + 0.05, -0.7), Vector3(0.6, 1.7, 0.6))
	_box(tool, Stuff.WOOD, Vector3(half.x * 0.45, size.y + rise + 0.95, -0.7), Vector3(0.74, 0.1, 0.74))
	# Stufe und Vordach sitzen vor der Tür, siehe house.gdshader
	var count := maxf(floorf(size.x / 2.6), 1.0)
	var door := (floorf(count * 0.5) + 0.5) * size.x / count - half.x
	_box(tool, Stuff.WOOD, Vector3(door, 0.12, half.z + 0.4), Vector3(1.6, 0.24, 0.8))
	_box(tool, Stuff.WOOD, Vector3(door, 2.75, half.z + 0.42), Vector3(1.7, 0.08, 0.84))
	return tool.commit()


static func _hall_mesh(size: Vector3) -> Mesh:
	var tool := _begin()
	var half := size / 2
	_wall(tool, Stuff.HALL, 1.0, Vector3(-half.x, 0, half.z), Vector3(half.x, 0, half.z), size.y)
	_wall(tool, Stuff.HALL, 0.0, Vector3(half.x, 0, -half.z), Vector3(-half.x, 0, -half.z), size.y)
	_wall(tool, Stuff.HALL, 0.5, Vector3(half.x, 0, half.z), Vector3(half.x, 0, -half.z), size.y)
	_wall(tool, Stuff.HALL, 0.5, Vector3(-half.x, 0, -half.z), Vector3(-half.x, 0, half.z), size.y)
	_quad(tool, Stuff.WOOD, 0.0, Vector3(-half.x, size.y - 0.3, half.z), Vector3(half.x, size.y - 0.3, half.z), Vector3(half.x, size.y - 0.3, -half.z), Vector3(-half.x, size.y - 0.3, -half.z), Vector2(size.x, size.z))
	for z: float in [-1.0, 1.0]:
		_box(tool, Stuff.WOOD, Vector3(0, size.y, z * half.z), Vector3(size.x + 0.2, 0.12, 0.2))
	for x: float in [-1.0, 1.0]:
		_box(tool, Stuff.WOOD, Vector3(x * half.x, size.y, 0), Vector3(0.2, 0.12, size.z + 0.2))
	_box(tool, Stuff.WOOD, Vector3(half.x * 0.4, size.y + 0.4, -half.z * 0.3), Vector3(2.4, 1.2, 1.8))
	return tool.commit()


static func _begin() -> SurfaceTool:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_material(_house_look())
	return tool


## Wand von from nach to, von vorn gesehen links nach rechts.
static func _wall(tool: SurfaceTool, stuff: Stuff, face: float, from: Vector3, to: Vector3, high: float) -> void:
	_quad(tool, stuff, face, from, to, to + Vector3(0, high, 0), from + Vector3(0, high, 0), Vector2(from.distance_to(to), high))


static func _quad(tool: SurfaceTool, stuff: Stuff, face: float, a: Vector3, b: Vector3, c: Vector3, d: Vector3, size: Vector2) -> void:
	_face(tool, stuff, face, [a, b, c], [Vector2.ZERO, Vector2(size.x, 0), size], size)
	_face(tool, stuff, face, [a, c, d], [Vector2.ZERO, size, Vector2(0, size.y)], size)


static func _face(tool: SurfaceTool, stuff: Stuff, face: float, points: Array, uvs: Array, size: Vector2) -> void:
	var normal: Vector3 = (points[1] - points[0]).cross(points[2] - points[0]).normalized()
	for i: int in [0, 2, 1]:
		tool.set_normal(normal)
		tool.set_uv(uvs[i])
		tool.set_uv2(size)
		# Blau unterscheidet die Seiten, damit nicht überall dieselben Fenster leuchten.
		tool.set_color(Color(stuff / 8.0, face, 0.5 + 0.25 * normal.x + 0.12 * normal.z))
		tool.add_vertex(points[i])


static func _box(tool: SurfaceTool, stuff: Stuff, at: Vector3, size: Vector3) -> void:
	for axis in 3:
		for side: float in [-1.0, 1.0]:
			var out := Vector3.ZERO
			out[axis] = side
			var right := Vector3.UP.cross(out) if axis != 1 else Vector3.RIGHT * side
			var up := out.cross(right)
			var middle := at + out * size / 2
			var r := right * size / 2
			var u := up * size / 2
			_quad(tool, stuff, 0.0, middle - r - u, middle + r - u, middle + r + u, middle - r + u, Vector2(r.length(), u.length()) * 2.0)


# --- Hilfen -------------------------------------------------------------------------------------


static func _once(key: Array, make: Callable) -> Mesh:
	if not _cache.has(key):
		_cache[key] = make.call()
	return _cache[key]


## lods false: Für lose Blätter, beim Vereinfachen verschwänden sie zuerst.
static func _piece(key: Array, title: String, make: Callable, lods := true) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = title
	node.mesh = _once(key, func() -> Mesh:
		var geo := Geo.new()
		make.call(geo)
		return geo.mesh_with_lods() if lods else geo.mesh())
	return node
