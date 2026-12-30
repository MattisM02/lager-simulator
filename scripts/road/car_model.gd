class_name CarModel
extends MeshInstance3D
## Autos für Straße und Parkplatz, erfundene Modelle, Front nach −Z, Ursprung am Boden in der Wagenmitte.
##   var car := CarModel.make(&"kombi", CarModel.COLORS[2])   fertig zum Einhängen, ein Zeichenaufruf
##   car.braking = true; car.lights = true; car.blinker = -1   (−1 links, 1 rechts, 2 Warnblinker, 0 aus)
##   car.roll(meter)                                Räder drehen sich
## Dazu &"trecker" mit Heuwagen, siehe Tractor.
## Alle Maße einer Art stehen in KINDS; eine neue Zeile ist ein neues Auto.

enum Stuff { BODY, TRIM, CHROME, PAINT, HAY, WOOD, TYRE, RIM, BOX, TAIL, AMBER, GLASS, LAMP, SHIRT, SKIN }

const COLORS: Array[Color] = [Color(0.52, 0.54, 0.56), Color(0.028, 0.03, 0.036), Color(0.05, 0.12, 0.3), Color(0.8, 0.81, 0.79),
	Color(0.42, 0.03, 0.03), Color(0.06, 0.2, 0.13), Color(0.55, 0.27, 0.05), Color(0.3, 0.42, 0.47)]
## Blinker: Sekunden je Takt.
const BLINK := 0.76

## top: Umriss von der Seite als [z, Höhe] von vorn nach hinten. belt: Gürtellinie, roof: halbe Dachbreite,
## bow: Rundung von Bug und Heck in der Draufsicht. Der Rest geht an car.gdshader.
const KINDS := {
	&"klein": {
		"size": Vector2(1.7, 3.72), "sill": 0.24, "belt": 0.95, "roof": 0.56, "bow": 0.2,
		"top": [[-1.86, 0.66], [-1.72, 0.79], [-1.12, 0.96], [-0.36, 1.43], [0.2, 1.5], [1.05, 1.47], [1.42, 1.38], [1.78, 0.98], [1.86, 0.84]],
		"wheel": 0.3, "axles": Vector2(-1.18, 1.22),
		"side_glass": Vector4(-0.86, 1.36, 0.36, 9.0), "end_glass": Vector4(-1.08, -0.34, 1.4, 1.76), "seams": Vector4(-0.82, 0.4, 9.0, 9.0), "lids": Vector2(-1.13, 9.0),
		"front_lamp": Vector4(0.4, 0.74, 0.58, 0.77), "rear_lamp": Vector4(0.5, 0.76, 0.68, 0.98), "grille": Vector4(0.3, 0.6, 0.66, 1.0), "intake": Vector4(0.52, 0.3, 0.44, 0.62), "skirt": 0.31},
	&"limousine": {
		"size": Vector2(1.82, 4.56), "sill": 0.22, "belt": 0.94, "roof": 0.57, "bow": 0.22,
		"top": [[-2.28, 0.66], [-2.16, 0.81], [-1.2, 0.94], [-0.38, 1.36], [0.25, 1.43], [0.95, 1.36], [1.62, 1.03], [2.14, 0.99], [2.28, 0.86]],
		"wheel": 0.32, "axles": Vector2(-1.42, 1.38),
		"side_glass": Vector4(-0.88, 1.42, 0.3, 1.14), "end_glass": Vector4(-1.16, -0.36, 0.98, 1.6), "seams": Vector4(-0.86, 0.3, 1.16, 9.0), "lids": Vector2(-1.21, 1.68),
		"front_lamp": Vector4(0.44, 0.8, 0.56, 0.7), "rear_lamp": Vector4(0.42, 0.82, 0.74, 0.89), "grille": Vector4(0.38, 0.46, 0.64, 4.0), "intake": Vector4(0.66, 0.26, 0.36, 0.62), "skirt": 0.27},
	&"kombi": {
		"size": Vector2(1.82, 4.62), "sill": 0.22, "belt": 0.94, "roof": 0.59, "bow": 0.2,
		"top": [[-2.31, 0.62], [-2.16, 0.76], [-1.22, 0.94], [-0.4, 1.39], [0.25, 1.47], [1.5, 1.44], [1.85, 1.36], [2.22, 1.0], [2.31, 0.86]],
		"wheel": 0.32, "axles": Vector2(-1.42, 1.38),
		"side_glass": Vector4(-0.9, 1.92, 0.3, 1.16), "end_glass": Vector4(-1.18, -0.38, 1.83, 2.2), "seams": Vector4(-0.88, 0.3, 1.18, 9.0), "lids": Vector2(-1.23, 9.0),
		"front_lamp": Vector4(0.42, 0.8, 0.58, 0.73), "rear_lamp": Vector4(0.58, 0.82, 0.66, 1.0), "grille": Vector4(0.34, 0.6, 0.68, 2.0), "intake": Vector4(0.5, 0.28, 0.44, 0.6), "skirt": 0.27},
	&"transporter": {
		"size": Vector2(1.96, 5.1), "sill": 0.26, "belt": 1.16, "roof": 0.76, "bow": 0.14,
		"top": [[-2.55, 0.84], [-2.42, 1.02], [-1.86, 1.2], [-1.02, 1.9], [-0.6, 2.06], [0.6, 2.1], [2.3, 2.08], [2.5, 2.0], [2.55, 1.9]],
		"wheel": 0.34, "axles": Vector2(-1.68, 1.5),
		"side_glass": Vector4(-1.5, -0.42, 9.0, 9.0), "end_glass": Vector4(-1.82, -1.0, 9.0, 9.5), "seams": Vector4(-1.42, -0.3, 0.86, 9.0), "lids": Vector2(-1.87, 9.0),
		"front_lamp": Vector4(0.52, 0.88, 0.72, 0.94), "rear_lamp": Vector4(0.8, 0.94, 0.9, 1.4), "grille": Vector4(0.42, 0.72, 0.84, 2.0), "intake": Vector4(0.7, 0.32, 0.5, 0.72), "skirt": 0.42},
	&"lkw": {
		"size": Vector2(2.2, 1.9), "sill": 0.42, "belt": 1.36, "roof": 0.98, "bow": 0.12, "middle": -2.6,
		"top": [[-3.55, 1.24], [-3.5, 1.42], [-3.2, 2.2], [-3.02, 2.42], [-2.3, 2.5], [-1.75, 2.48], [-1.65, 2.4]],
		"wheel": 0.42, "axles": Vector2(-2.62, 1.75),
		"side_glass": Vector4(-3.16, -2.06, 9.0, 9.0), "end_glass": Vector4(-3.47, -3.1, 9.0, 9.5), "seams": Vector4(-3.1, -1.92, 9.0, 9.0), "lids": Vector2(-9.0, 9.0),
		"front_lamp": Vector4(0.62, 0.96, 0.62, 0.82), "rear_lamp": Vector4(9.0, 9.1, 0.7, 0.9), "grille": Vector4(0.7, 0.9, 1.16, 3.0), "intake": Vector4(0.5, 0.52, 0.64, 9.0), "skirt": 0.56},
}
## Länge des Kofferaufbaus und seine Maße.
const BOX := AABB(Vector3(-1.15, 0.92, -1.5), Vector3(2.3, 2.3, 5.05))

static var _meshes := {}

var braking := false:
	set(value):
		braking = value
		set_instance_shader_parameter("brake", 1.0 if value else 0.0)
var lights := false:
	set(value):
		lights = value
		set_instance_shader_parameter("lights", 1.0 if value else 0.0)
## Schein der Scheinwerfer auf der Straße, gemalt statt gerechnet. Nur bei Dunkelheit einschalten.
var beam := false:
	set(value):
		beam = value
		if value and not _beam:
			_beam = RoadKit.pool(6.0, Vector3(0, 0.06, -5.6), 0.12, Color(1.0, 0.9, 0.74))
			_beam.scale = Vector3(0.75, 1, 1.5)
			add_child(_beam)
		if _beam:
			_beam.visible = value
var blinker := 0:
	set(value):
		if value != blinker:
			_clock = 0.0
		blinker = value
		set_process(value != 0)
		if value == 0:
			set_instance_shader_parameter("blink", Vector2.ZERO)
var _rolled := 0.0
var _clock := 0.0
var _beam: MeshInstance3D


## dirt: 0 frisch gewaschen, 1 lange nicht mehr.
static func make(sort: StringName, color := COLORS[0], dirt := 0.4) -> CarModel:
	var car := CarModel.new()
	car.name = "Car"
	car.mesh = body(sort)
	car.set_instance_shader_parameter("coat", color)
	car.set_instance_shader_parameter("dirt", dirt)
	return car


static func length_of(sort: StringName) -> float:
	if sort == &"trecker":
		return Tractor.LENGTH
	return BOX.end.z + 3.55 if sort == &"lkw" else KINDS[sort].size.y


func _ready() -> void:
	set_process(blinker != 0)


func _process(delta: float) -> void:
	_clock += delta
	var on := 1.0 if is_blinking() else 0.0
	set_instance_shader_parameter("blink", Vector2(on if blinker in [-1, 2] else 0.0, on if blinker in [1, 2] else 0.0))


## Leuchtet der Blinker gerade? Für das Ticken und die Kontrollleuchte.
func is_blinking() -> bool:
	return blinker != 0 and fmod(_clock, BLINK) < BLINK * 0.5


func roll(meters: float) -> void:
	_rolled = fposmod(_rolled + meters, 1000.0)
	set_instance_shader_parameter("roll", _rolled)


## Das Netz einer Art, einmal gebaut und von allen geteilt.
static func body(sort: StringName) -> ArrayMesh:
	if not _meshes.has(sort):
		_meshes[sort] = _build(sort)
	return _meshes[sort]


static func _build(sort: StringName) -> ArrayMesh:
	var look := ShaderMaterial.new()
	look.shader = load("res://assets/shaders/car.gdshader")
	look.set_shader_parameter("stains", load("res://assets/textures/floor_stains.jpg"))
	if sort == &"trecker":
		return Tractor.build(look)
	var kind: Dictionary = KINDS[sort]
	var top: Array = kind.top
	for part: String in ["side_glass", "end_glass", "seams", "lids", "front_lamp", "rear_lamp", "grille", "intake", "skirt"]:
		look.set_shader_parameter(part, kind[part])
	look.set_shader_parameter("axles", Vector4(kind.axles.x, kind.axles.y, kind.wheel, kind.size.x / 2))
	look.set_shader_parameter("ends", Vector2(top[0][0], top[-1][0]))
	var geo := Geo.new()
	geo.append(look, _shell(kind), Transform3D.IDENTITY, Basis.IDENTITY)
	_add_wheels(geo, look, kind, sort)
	_add_parts(geo, look, kind, sort)
	return geo.mesh_with_lods()


# --- Karosserie ---------------------------------------------------------------------------------


## Glatte Hülle: Querschnitte entlang des Umrisses, vorn und hinten gerundet geschlossen.
static func _shell(kind: Dictionary) -> Array:
	var outline := PackedVector2Array()
	for point: Array in kind.top:
		outline.append(Vector2(point[0], point[1]))
	outline = _spread(_smooth(_smooth(_smooth(outline))), 0.125)
	var front := outline[0].x
	var back := outline[-1].x
	var rows: Array[PackedVector3Array] = []
	var maps: Array[PackedVector2Array] = []
	var crowns: Array[Vector2] = []
	# Bug: von der Mitte der Fläche nach außen, dann um die Kante
	for inner: float in [0.0, 0.34, 0.68, 0.9]:
		_row(kind, outline[0], front, inner, 0.0, rows, maps, crowns)
	for i in outline.size():
		var end := minf(outline[i].x - front, back - outline[i].x)
		_row(kind, outline[i], outline[i].x, 1.0, end, rows, maps, crowns)
	for inner: float in [0.9, 0.68, 0.34, 0.0]:
		_row(kind, outline[-1], back, inner, 0.0, rows, maps, crowns)
	var middle := (front + back) / 2.0
	var half := (back - front) / 2.0
	var bow: float = kind.bow
	var wide: float = kind.size.x / 2
	# In der Draufsicht biegen sich Bug und Heck nach hinten weg.
	for row in rows:
		for i in row.size():
			var reach := clampf((absf(row[i].z - middle) - half * 0.55) / (half * 0.45), 0.0, 1.0)
			row[i].z -= signf(row[i].z - middle) * bow * pow(absf(row[i].x) / wide, 2.4) * reach * reach
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var marks := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var across := rows[0].size()
	for side: float in [1.0, -1.0]:
		var base := points.size()
		for r in rows.size():
			for i in across:
				var along := rows[mini(r + 1, rows.size() - 1)][i] - rows[maxi(r - 1, 0)][i]
				var up := rows[r][mini(i + 1, across - 1)] - rows[r][maxi(i - 1, 0)]
				if i == across - 1:
					up = Vector3(-1, 0, 0)
				if along.length_squared() < 1e-8:
					along = Vector3(1, 0, 0) if r < 4 else Vector3(-1, 0, 0)
				var normal := up.cross(along).normalized()
				var mirror := Vector3(side, 1, 1)
				points.append(rows[r][i] * mirror)
				normals.append(normal * mirror)
				uvs.append(maps[r][i])
				marks.append(crowns[r])
				colors.append(Color(0, 0, 0))
		for r in rows.size() - 1:
			for i in across - 1:
				var a := base + r * across + i
				for corner: int in ([0, across, 1, 1, across, across + 1] if side > 0.0 else [0, 1, across, 1, across + 1, across]):
					indices.append(a + corner)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = marks
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	return arrays


## Ein halber Querschnitt vom Schweller bis zur Dachmitte. inner: 1 = voll, 0 = zur Mitte zusammengezogen.
## end: Abstand zum Bug oder Heck, dort wird die Kante rund.
static func _row(kind: Dictionary, crown: Vector2, z: float, inner: float, end: float, rows: Array[PackedVector3Array],
		maps: Array[PackedVector2Array], crowns: Array[Vector2]) -> void:
	const EDGE := 0.1
	var wide: float = kind.size.x / 2
	var round_off := 0.0 if end >= EDGE else 1.0 - sqrt(1.0 - pow(1.0 - end / EDGE, 2.0))
	wide -= 0.05 * round_off
	var high := crown.y - 0.03 * round_off
	var sill: float = kind.sill + 0.05 * round_off
	var belt := minf(kind.belt, high - 0.045)
	var share := clampf((high - kind.belt) / (_highest(kind) - kind.belt), 0.0, 1.0)
	var roof := lerpf(wide * 0.9, kind.roof, share)
	var row := PackedVector3Array()
	var map := PackedVector2Array()
	var body_high := belt - sill
	# Flanke: Schweller eingezogen, Bauch, Kante unter der Scheibe
	for step: Array in [[0.0, 0.86], [0.05, 0.945], [0.16, 0.975], [0.32, 0.99], [0.5, 1.0], [0.66, 0.998], [0.76, 0.985], [0.82, 0.982], [0.93, 0.972], [1.0, 0.945]]:
		row.append(Vector3(wide * step[1], sill + body_high * step[0], z))
		map.append(Vector2(z, step[0]))
	var edge := maxf(high - 0.07, belt + 0.005)
	for i in range(1, 6):
		var t := i / 5.0
		# Leicht gewölbte Scheiben
		row.append(Vector3(lerpf(wide * 0.945, roof, t) + 0.025 * sin(t * PI) * share, lerpf(belt, edge, t), z))
		map.append(Vector2(z, 1.0 + t))
	for i in range(1, 8):
		var t := i / 7.0
		row.append(Vector3(roof * (1.0 - t), edge + (high - edge) * (1.0 - pow(1.0 - t, 3.2)), z))
		map.append(Vector2(z, 2.0 + t))
	if inner < 1.0:
		for i in row.size():
			row[i].x *= inner
	rows.append(row)
	maps.append(map)
	crowns.append(Vector2(high, belt))


static func _highest(kind: Dictionary) -> float:
	return kind.top.map(func(point: Array) -> float: return point[1]).max()


## Rundet die Ecken eines Linienzugs, die Enden bleiben.
static func _smooth(points: PackedVector2Array) -> PackedVector2Array:
	var result := PackedVector2Array([points[0]])
	for i in points.size() - 1:
		if i > 0:
			result.append(points[i].lerp(points[i + 1], 0.25))
		if i < points.size() - 2:
			result.append(points[i].lerp(points[i + 1], 0.75))
	result.append(points[-1])
	return result


## Verteilt Punkte gleichmäßig, an den Enden dichter.
static func _spread(points: PackedVector2Array, gap: float) -> PackedVector2Array:
	var curve := Curve2D.new()
	for point in points:
		curve.add_point(point)
	var whole := curve.get_baked_length()
	var result := PackedVector2Array()
	for near: float in [0.0, 0.008, 0.025, 0.05, 0.08]:
		result.append(curve.sample_baked(near))
	var count := int((whole - 0.24) / gap)
	for i in count + 1:
		result.append(curve.sample_baked(0.12 + (whole - 0.24) * i / count))
	for near: float in [0.08, 0.05, 0.025, 0.008, 0.0]:
		result.append(curve.sample_baked(whole - near))
	return result


# --- Anbauteile ---------------------------------------------------------------------------------


## Hängt an, was make in ein leeres Geo baut, und stempelt den Baustoff darauf.
static func stamp(geo: Geo, look: Material, stuff: Stuff, make: Callable, mark := Vector2.ZERO, radius := 0.0) -> void:
	var part := Geo.new()
	make.call(part, look)
	for arrays: Array in Geo.parts(part.mesh()):
		var count := (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		var colors := PackedColorArray()
		colors.resize(count)
		colors.fill(Color(stuff / 16.0, radius, 0))
		var marks := PackedVector2Array()
		marks.resize(count)
		marks.fill(mark)
		arrays = arrays.duplicate()
		arrays[Mesh.ARRAY_COLOR] = colors
		arrays[Mesh.ARRAY_TEX_UV2] = marks
		geo.append(look, arrays, Transform3D.IDENTITY, Basis.IDENTITY)


static func _add_wheels(geo: Geo, look: Material, kind: Dictionary, sort: StringName) -> void:
	var radius: float = kind.wheel
	var broad := 0.2 if sort != &"lkw" else 0.26
	for z: float in [kind.axles.x, kind.axles.y]:
		for side: float in [-1.0, 1.0]:
			var x: float = side * (kind.size.x / 2 - broad / 2 - 0.035)
			var hub := Vector2(radius, z)
			var laid := Vector3(0, 0, 90)
			stamp(geo, look, Stuff.TYRE, func(part: Geo, mat: Material) -> void:
				part.cylinder(mat, radius, broad * 0.72, Vector3(x, radius, z), laid, -1.0, 24)
				# Schultern: der Reifen ist an den Flanken schmaler
				for face: float in [-1.0, 1.0]:
					part.cylinder(mat, radius if face < 0.0 else radius * 0.92, broad * 0.14, Vector3(x + face * broad * 0.43, radius, z), laid, radius * 0.92 if face < 0.0 else radius, 24), hub)
			stamp(geo, look, Stuff.TRIM, func(part: Geo, mat: Material) -> void:
				part.cylinder(mat, radius * 0.66, 0.012, Vector3(x + side * (broad * 0.5 + 0.001), radius, z), laid, -1.0, 18), hub)
			stamp(geo, look, Stuff.RIM, func(part: Geo, mat: Material) -> void:
				var out := x + side * (broad * 0.5 + 0.008)
				part.ring(mat, radius * 0.65, 0.012, Vector3(out, radius, z), laid)
				part.cylinder(mat, radius * 0.17, 0.03, Vector3(out, radius, z), laid, -1.0, 14)
				var spokes: int = {&"klein": 6, &"limousine": 10, &"kombi": 5}.get(sort, 8)
				for i in spokes:
					var angle := TAU * i / spokes
					var way := Vector3(0, cos(angle), sin(angle))
					part.box(mat, Vector3(0.018, radius * 0.54, radius * (0.6 / spokes + 0.05)), Vector3(out, radius, z) + way * radius * 0.38, Vector3(rad_to_deg(angle), 0, 0), 0.004), hub)


static func _add_parts(geo: Geo, look: Material, kind: Dictionary, sort: StringName) -> void:
	var wide: float = kind.size.x / 2
	var front: float = kind.top[0][0]
	var back: float = kind.top[-1][0]
	var sill: float = kind.sill
	# Unterboden: ohne ihn sähe man durch die Radkästen hindurch.
	stamp(geo, look, Stuff.TRIM, func(part: Geo, mat: Material) -> void:
		part.box(mat, Vector3(wide * 1.1, 0.3, back - front - 0.4), Vector3(0, sill + 0.13, (front + back) / 2))
		part.box(mat, Vector3(wide * 1.7, 0.05, kind.axles.y - kind.axles.x - kind.wheel * 2.6 if sort != &"lkw" else 0.4), Vector3(0, sill + 0.03, (kind.axles.x + kind.axles.y) / 2 if sort != &"lkw" else kind.axles.x + 0.75)))
	# Spiegel: Gehäuse in Wagenfarbe gibt es nur über die Karosserie, darum dunkel mit Glas nach hinten
	var mirror := Vector3(wide + 0.1, kind.belt + 0.075, kind.side_glass.x + 0.12)
	if sort == &"lkw":
		mirror = Vector3(wide + 0.17, 1.9, -3.3)
	var size := Vector3(0.19, 0.13, 0.09) if sort != &"lkw" else Vector3(0.16, 0.42, 0.08)
	for side: float in [-1.0, 1.0]:
		var at := mirror * Vector3(side, 1, 1)
		stamp(geo, look, Stuff.TRIM, func(part: Geo, mat: Material) -> void:
			part.box(mat, size, at, Vector3(0, side * -8.0, 0), 0.03)
			part.rod(mat, 0.02, at + Vector3(side * -0.04, -size.y * 0.3, 0), Vector3(side * (wide - 0.06), kind.belt + 0.01, at.z - 0.02), 6))
		stamp(geo, look, Stuff.GLASS, func(part: Geo, mat: Material) -> void:
			part.box(mat, Vector3(size.x - 0.03, size.y - 0.03, 0.004), at + Vector3(0, 0, size.z / 2 + 0.001), Vector3(0, side * -8.0, 0), 0.001))
		# Griffe sitzen an der Hinterkante jeder Tür.
		for i in range(1, 4):
			if kind.seams[i] < 8.0:
				stamp(geo, look, Stuff.TRIM, func(part: Geo, mat: Material) -> void:
					part.box(mat, Vector3(0.022, 0.026, 0.17), Vector3(side * (wide * 0.978 + 0.012), kind.belt - 0.105, kind.seams[i] - 0.15), Vector3.ZERO, 0.008))
	# Scheibenwischer
	stamp(geo, look, Stuff.TRIM, func(part: Geo, mat: Material) -> void:
		var foot: float = kind.end_glass.x
		var rise := 0.07 if sort != &"lkw" else 0.16
		for x: float in [-0.5, 0.12]:
			part.rod(mat, 0.008, Vector3(x * wide, _height(kind, foot) + 0.012, foot), Vector3((x + 0.62) * wide, _height(kind, foot + rise) + 0.008, foot + rise), 5))
	if sort in [&"klein", &"limousine", &"kombi"]:
		stamp(geo, look, Stuff.CHROME, func(part: Geo, mat: Material) -> void:
			part.rod(mat, 0.026, Vector3(-wide * 0.55, sill + 0.03, back - 0.24), Vector3(-wide * 0.55, sill + 0.03, back - 0.03), 10))
	if sort == &"kombi":
		stamp(geo, look, Stuff.TRIM, func(part: Geo, mat: Material) -> void:
			for side: float in [-1.0, 1.0]:
				var x: float = side * kind.roof * 0.93
				part.bent(mat, 0.012, [Vector3(x, 1.4, 0.0), Vector3(x, 1.49, 0.12), Vector3(x, 1.495, 1.2), Vector3(x, 1.38, 1.5)] as Array[Vector3], 0.08, 6))
	if sort == &"lkw":
		_add_box(geo, look)


static func _add_box(geo: Geo, look: Material) -> void:
	var middle := BOX.get_center()
	stamp(geo, look, Stuff.BOX, func(part: Geo, mat: Material) -> void: part.box(mat, BOX.size, middle, Vector3.ZERO, 0.02))
	stamp(geo, look, Stuff.CHROME, func(part: Geo, mat: Material) -> void:
		for x: float in [-1.0, 1.0]:
			for y: float in [BOX.position.y, BOX.end.y]:
				part.box(mat, Vector3(0.05, 0.06, BOX.size.z + 0.01), Vector3(x * BOX.size.x / 2, y, middle.z), Vector3.ZERO, 0.008)
			part.box(mat, Vector3(0.05, BOX.size.y, 0.05), Vector3(x * BOX.size.x / 2, middle.y, BOX.end.z), Vector3.ZERO, 0.008)
			part.rod(mat, 0.014, Vector3(x * 0.12, BOX.position.y + 0.1, BOX.end.z + 0.03), Vector3(x * 0.12, BOX.end.y - 0.1, BOX.end.z + 0.03), 6))
	stamp(geo, look, Stuff.TRIM, func(part: Geo, mat: Material) -> void:
		for x: float in [-0.42, 0.42]:
			part.box(mat, Vector3(0.1, 0.2, 5.2), Vector3(x, 0.78, 0.95))
		part.box(mat, Vector3(2.1, 0.13, 0.1), Vector3(0, 0.6, BOX.end.z - 0.05), Vector3.ZERO, 0.02)
		for side: float in [-1.0, 1.0]:
			for y: float in [0.5, 0.72]:
				part.box(mat, Vector3(0.04, 0.09, 2.2), Vector3(side * 1.02, y, 0.05), Vector3.ZERO, 0.01)
			part.box(mat, Vector3(0.36, 0.5, 0.02), Vector3(side * 0.9, 0.55, 2.3)))
	for side: float in [-1.0, 1.0]:
		stamp(geo, look, Stuff.TAIL, func(part: Geo, mat: Material) -> void: part.box(mat, Vector3(0.2, 0.1, 0.04), Vector3(side * 0.82, 0.6, BOX.end.z + 0.01), Vector3.ZERO, 0.01))
		stamp(geo, look, Stuff.AMBER, func(part: Geo, mat: Material) -> void: part.box(mat, Vector3(0.1, 0.1, 0.04), Vector3(side * 0.98, 0.6, BOX.end.z + 0.01), Vector3.ZERO, 0.01))


## Höhe des Umrisses an dieser Stelle.
static func _height(kind: Dictionary, z: float) -> float:
	for i in kind.top.size() - 1:
		if z <= kind.top[i + 1][0]:
			return remap(z, kind.top[i][0], kind.top[i + 1][0], kind.top[i][1], kind.top[i + 1][1])
	return kind.top[-1][1]
