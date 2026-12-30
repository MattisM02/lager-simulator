class_name WearParts
## Die Teile aus dem Automaten zum Anhängen. Gebaut wird wie in Avatar._add_gear in Metern in der Ruhepose:
## x zur linken Hand, y nach oben, z nach vorn.

## Knochen, an dem jedes hängt.
const BONES := {
	&"kopfhoerer": "Bip01 Head",
	&"paketkopf": "Bip01 Head",
	&"klebebandkrone": "Bip01 Head",
	&"obstkiste": "Bip01 Spine2",
}


static func build(item: StringName, geo: Geo, tint: Color) -> void:
	match item:
		&"kopfhoerer": _headphones(geo, tint)
		&"paketkopf": _box_head(geo)
		&"klebebandkrone": _tape_crown(geo)
		&"obstkiste": _fruit_box(geo)


static func _headphones(geo: Geo, tint: Color) -> void:
	var shell := Geo.material(tint, 0.35)
	var dark := Geo.material(Color(0.05, 0.055, 0.06), 0.7)
	var steel := Geo.material(Color(0.7, 0.72, 0.74), 0.3, 0.8)
	var band: Array[Vector3] = []
	for i in 13:
		var turn := lerpf(-1.35, 1.35, i / 12.0)
		band.append(Vector3(sin(turn) * 0.106, 1.722 + cos(turn) * 0.103, -0.012))
	geo.hose(shell, 0.0095, band, 3, 10)
	for i in range(3, 9):
		geo.rod(dark, 0.0085, band[i] * Vector3(0.95, 1, 1) - Vector3(0, 0.0075, 0), band[i + 1] * Vector3(0.95, 1, 1) - Vector3(0, 0.0075, 0), 10)
	for side: float in [-1.0, 1.0]:
		geo.rod(steel, 0.0035, Vector3(side * 0.1035, 1.755, -0.012), Vector3(side * 0.112, 1.69, -0.012), 8)
		geo.cylinder(dark, 0.042, 0.024, Vector3(side * 0.086, 1.668, -0.012), Vector3(0, 0, 90 + side * 5), -1.0, 28)
		geo.cylinder(shell, 0.044, 0.02, Vector3(side * 0.108, 1.668, -0.012), Vector3(0, 0, 90 + side * 5), 0.036 if side < 0.0 else 0.044, 28)
		geo.cylinder(steel, 0.02, 0.003, Vector3(side * 0.1185, 1.668, -0.012), Vector3(0, 0, 90 + side * 5), -1.0, 24)


## Umzugskarton mit Gucklöchern, die Laschen oben halb offen.
static func _box_head(geo: Geo) -> void:
	var card := Geo.material(Color(0.52, 0.36, 0.2), 0.95)
	var inside := Geo.material(Color(0.36, 0.24, 0.13), 1.0)
	var hole := Geo.material(Color(0.015, 0.013, 0.012), 1.0)
	var tape := Geo.material(Color(0.72, 0.58, 0.36), 0.35)
	var size := Vector3(0.262, 0.262, 0.286)
	var middle := Vector3(0, 1.713, 0.012)
	for side: float in [-1.0, 1.0]:
		geo.box(card, Vector3(0.006, size.y, size.z), middle + Vector3(side * size.x / 2, 0, 0), Vector3.ZERO, 0.0015)
		geo.box(card, Vector3(size.x, size.y, 0.006), middle + Vector3(0, 0, side * size.z / 2), Vector3.ZERO, 0.0015)
		# Laschen: zwei zu, zwei stehen ab
		geo.box(card, Vector3(size.x * 0.5, 0.005, size.z), middle + Vector3(side * size.x * 0.25, size.y / 2 - 0.002, 0), Vector3.ZERO, 0.001)
		geo.box(inside, Vector3(size.x * 0.96, 0.005, 0.11), middle + Vector3(0, size.y / 2 + 0.034, side * (size.z / 2 + 0.034)), Vector3(side * -45.0, 0, 0), 0.001)
	geo.box(tape, Vector3(0.045, 0.0015, size.z + 0.004), middle + Vector3(0, size.y / 2 + 0.0015, 0))
	geo.box(tape, Vector3(0.045, 0.07, 0.0015), middle + Vector3(0, size.y / 2 - 0.035, size.z / 2 + 0.0035))
	var front := middle.z + size.z / 2 + 0.0033
	for side: float in [-1.0, 1.0]:
		geo.box(hole, Vector3(0.046, 0.032, 0.0012), Vector3(side * 0.045, 1.692, front), Vector3(0, 0, side * -4.0), 0.0004)
	# Mit dem Filzstift gemalt: ein schiefes Lächeln, hinten die Pfeile für oben
	var pen: Array[Vector3] = []
	for i in 9:
		var part := i / 8.0 * 2.0 - 1.0
		pen.append(Vector3(part * 0.05, 1.632 + 0.016 * part * part + 0.004 * part, front))
	geo.hose(hole, 0.0022, pen, 3, 6)
	for side: float in [-1.0, 1.0]:
		var at := Vector3(side * 0.04, 1.70, middle.z - size.z / 2 - 0.0034)
		geo.box(hole, Vector3(0.007, 0.06, 0.001), at)
		for lean: float in [-1.0, 1.0]:
			geo.box(hole, Vector3(0.007, 0.032, 0.001), at + Vector3(lean * 0.0095, 0.024, 0), Vector3(0, 0, lean * 42.0))


## Aus Klebeband gedreht: ein Reif mit fünf Zacken, unten und in der Mitte je eine umgeschlagene Kante, auf den Spitzen Kugeln.
static func _tape_crown(geo: Geo) -> void:
	var gold := Geo.material(Color(1.0, 0.66, 0.12), 0.28, 0.6)
	var edge := Geo.material(Color(0.9, 0.46, 0.04), 0.35, 0.5)
	const STEPS := 100
	const POINTS := 5
	var spot := func(turn: float, high: float, out := 0.0) -> Vector3:
		# Nach oben etwas weiter
		var wide := Vector2(0.104, 0.122) + Vector2.ONE * (out + high * 0.12)
		return Vector3(sin(turn) * wide.x, 1.738 + high, cos(turn) * wide.y - 0.004)
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	for side in 2:
		var out := 0.0 if side == 0 else -0.004
		for i in STEPS + 1:
			var turn := i * TAU / STEPS
			var part := absf(fposmod(float(i) * POINTS / STEPS, 1.0) - 0.5) * 2.0
			var way := Vector3(sin(turn), -0.12, cos(turn)).normalized() * (1.0 if side == 0 else -1.0)
			points.append_array([spot.call(turn, 0.0, out), spot.call(turn, 0.036 + 0.06 * (1.0 - part), out)])
			normals.append_array([way, way])
			if i < STEPS:
				var at := (side * (STEPS + 1) + i) * 2
				indices.append_array([at, at + 1, at + 3, at, at + 3, at + 2] if side == 0 else [at, at + 3, at + 1, at, at + 2, at + 3])
	# Oberkante
	for i in STEPS:
		var at := i * 2 + 1
		var inner := (STEPS + 1) * 2 + at
		indices.append_array([at, inner, inner + 2, at, inner + 2, at + 2])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	geo.append(gold, arrays, Transform3D.IDENTITY, Basis.IDENTITY)
	for high: float in [0.003, 0.03]:
		var line: Array[Vector3] = []
		for i in 41:
			line.append(spot.call(i * TAU / 40, high, 0.001))
		geo.hose(edge, 0.0032, line, 2, 6)
	for i in POINTS:
		geo.sphere(edge, 0.0085, spot.call((i + 0.5) * TAU / POINTS, 0.1, -0.002), Vector3.ONE, 14)


## Kleine Obstkiste an zwei Riemen auf dem Rücken, obenauf Äpfel.
static func _fruit_box(geo: Geo) -> void:
	var wood := Geo.textured("wood", Color(0.86, 0.66, 0.42), 3.0)
	var strap := Geo.material(Color(0.10, 0.075, 0.05), 0.8)
	var size := Vector3(0.30, 0.2, 0.17)
	var middle := Vector3(0, 1.21, -0.262)
	for side: float in [-1.0, 1.0]:
		for level in 3:
			geo.box(wood, Vector3(size.x, 0.052, 0.009), middle + Vector3(0, (level - 1) * 0.068, side * size.z / 2), Vector3(0, 0, side * (level - 1) * 0.6), 0.002)
		geo.box(wood, Vector3(0.012, size.y, size.z), middle + Vector3(side * size.x / 2, 0, 0), Vector3.ZERO, 0.002)
		for deep: float in [-1.0, 1.0]:
			geo.box(wood, Vector3(0.022, size.y + 0.012, 0.022), middle + Vector3(side * (size.x / 2 - 0.016), 0.003, deep * (size.z / 2 - 0.016)), Vector3.ZERO, 0.002)
	geo.box(wood, Vector3(size.x, 0.01, size.z), middle + Vector3(0, -size.y / 2 + 0.005, 0))
	var reds: Array[Material] = [Geo.material(Color(0.62, 0.05, 0.03), 0.3), Geo.material(Color(0.70, 0.22, 0.04), 0.3), Geo.material(Color(0.34, 0.5, 0.06), 0.3)]
	for x in 5:
		for z in 3:
			var odd := fposmod((x * 3 + z) * 0.618, 1.0)
			var at := middle + Vector3((x - 2) * 0.054, size.y / 2 - 0.018 + odd * 0.012, (z - 1) * 0.05)
			geo.sphere(reds[(x * 2 + z) % 3], 0.029, at, Vector3(1, 0.92, 1), 14)
			geo.rod(strap, 0.0012, at + Vector3(0, 0.022, 0), at + Vector3(0.004 * odd, 0.036, 0.002), 4)
	# Riemen über die Schultern nach vorn und unter den Armen zurück
	for side: float in [-1.0, 1.0]:
		var way: Array[Vector3] = [Vector3(0.095, 1.29, -0.176), Vector3(0.105, 1.42, -0.135), Vector3(0.108, 1.478, -0.04), Vector3(0.108, 1.452, 0.055), Vector3(0.112, 1.35, 0.128),
				Vector3(0.128, 1.22, 0.135), Vector3(0.166, 1.13, 0.06), Vector3(0.168, 1.11, -0.05), Vector3(0.12, 1.13, -0.176)]
		var line: Array[Vector3] = []
		for at in way:
			line.append(at * Vector3(side, 1, 1))
		geo.hose(strap, 0.011, line, 5, 8)
