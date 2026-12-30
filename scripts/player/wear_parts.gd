class_name WearParts
## Die Teile aus dem Automaten zum Anhängen. Gebaut wird wie in Avatar._add_gear in Metern in der Ruhepose:
## x zur linken Hand, y nach oben, z nach vorn.

## Knochen, an dem jedes hängt.
const BONES := {
	&"kopfhoerer": "Bip01 Head",
	&"paketkopf": "Bip01 Head",
	&"klebebandkrone": "Bip01 Head",
	&"bleistift": "Bip01 Head",
	&"sonnenbrille": "Bip01 Head",
	&"stirnlampe": "Bip01 Head",
	&"rundumleuchte": "Bip01 Head",
	&"pylonhut": "Bip01 Head",
	&"abroller": "Bip01 Pelvis",
	&"obstkiste": "Bip01 Spine2",
	&"kartonfluegel": "Bip01 Spine2",
	&"sackkarre": "Bip01 Spine2",
}


static func build(item: StringName, geo: Geo, tint: Color) -> void:
	match item:
		&"kopfhoerer": _headphones(geo, tint)
		&"paketkopf": _box_head(geo)
		&"klebebandkrone": _tape_crown(geo)
		&"obstkiste": _fruit_box(geo)
		&"bleistift": _pencil(geo)
		&"sonnenbrille": _shades(geo)
		&"stirnlampe": _headlamp(geo)
		&"rundumleuchte": _beacon(geo)
		&"pylonhut": _cone(geo)
		&"abroller": _dispenser(geo)
		&"kartonfluegel": _wings(geo)
		&"sackkarre": _hand_truck(geo)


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
	_straps(geo, strap)


## Riemen über die Schultern nach vorn und unter den Armen zurück
static func _straps(geo: Geo, strap: Material) -> void:
	for side: float in [-1.0, 1.0]:
		var way: Array[Vector3] = [Vector3(0.095, 1.29, -0.176), Vector3(0.105, 1.42, -0.135), Vector3(0.108, 1.478, -0.04), Vector3(0.108, 1.452, 0.055), Vector3(0.112, 1.35, 0.128),
				Vector3(0.128, 1.22, 0.135), Vector3(0.166, 1.13, 0.06), Vector3(0.168, 1.11, -0.05), Vector3(0.12, 1.13, -0.176)]
		var line: Array[Vector3] = []
		for at in way:
			line.append(at * Vector3(side, 1, 1))
		geo.hose(strap, 0.011, line, 5, 8)


## Zimmermannsbleistift hinter dem linken Ohr.
static func _pencil(geo: Geo) -> void:
	var back := Vector3(0.09, 1.699, -0.05)
	var tip := Vector3(0.087, 1.679, 0.07)
	var way := (tip - back).normalized()
	geo.rod(Geo.material(Color(0.75, 0.07, 0.04), 0.4), 0.0042, back, tip, 6)
	geo.rod(Geo.material(Color(0.8, 0.62, 0.4), 0.8), 0.0034, tip, tip + way * 0.007, 6)
	geo.rod(Geo.material(Color(0.05, 0.05, 0.06), 0.5), 0.0017, tip + way * 0.007, tip + way * 0.012, 6)
	geo.rod(Geo.material(Color(0.85, 0.85, 0.82), 0.6), 0.0044, back, back - way * 0.007, 6)


## Runde dunkle Gläser in feinem Rahmen.
static func _shades(geo: Geo) -> void:
	var frame := Geo.material(Color(0.72, 0.5, 0.2), 0.25, 0.8)
	var glass := Geo.material(Color(0.05, 0.035, 0.03), 0.06, 0.3)
	for side: float in [-1.0, 1.0]:
		var turn := Vector3(90, side * 25, 0)
		var at := Vector3(side * 0.037, 1.684, 0.1385)
		geo.cylinder(glass, 0.0245, 0.0025, at, turn, -1.0, 32)
		geo.ring(frame, 0.0245, 0.0014, at, turn)
		geo.rod(frame, 0.0014, Vector3(side * 0.058, 1.692, 0.127), Vector3(side * 0.083, 1.692, 0.085), 8)
		geo.rod(frame, 0.0014, Vector3(side * 0.083, 1.692, 0.085), Vector3(side * 0.089, 1.688, -0.002), 8)
	geo.hose(frame, 0.0015, [Vector3(-0.0145, 1.688, 0.147), Vector3(0, 1.692, 0.151), Vector3(0.0145, 1.688, 0.147)] as Array[Vector3], 4, 8)


## Lampe vorn am Helm, das Band einmal herum.
static func _headlamp(geo: Geo) -> void:
	var band := Geo.material(Color(0.06, 0.065, 0.075), 0.8)
	var shell := Geo.material(Color(0.16, 0.17, 0.19), 0.4)
	var line: Array[Vector3] = []
	for i in 33:
		var turn := i * TAU / 32
		var front := cos(turn)
		line.append(Vector3(sin(turn) * 0.094, 1.752 + front * 0.006, front * (0.144 if front > 0.0 else 0.104)))
	geo.hose(band, 0.0065, line, 2, 6)
	geo.box(shell, Vector3(0.062, 0.042, 0.03), Vector3(0, 1.762, 0.152), Vector3(-14, 0, 0), 0.006)
	geo.cylinder(shell, 0.021, 0.018, Vector3(0, 1.766, 0.172), Vector3(76, 0, 0), 0.023, 24)
	geo.cylinder(Geo.material(Color(1.0, 0.95, 0.82), 0.2, 0.0, 3.0), 0.0185, 0.004, Vector3(0, 1.7685, 0.1815), Vector3(76, 0, 0), -1.0, 24)


## Orange Rundumleuchte oben auf dem Helm, mit Sockel und zwei hellen Streifen.
static func _beacon(geo: Geo) -> void:
	var dark := Geo.material(Color(0.06, 0.065, 0.075), 0.5)
	var amber := Geo.material(Color(1.0, 0.3, 0.01), 0.18, 0.0, 0.35)
	geo.cylinder(dark, 0.047, 0.03, Vector3(0, 1.842, -0.012), Vector3.ZERO, 0.04, 28)
	geo.cylinder(amber, 0.036, 0.045, Vector3(0, 1.879, -0.012), Vector3.ZERO, 0.033, 28)
	geo.sphere(amber, 0.033, Vector3(0, 1.901, -0.012), Vector3(1, 0.55, 1), 24)
	for y: float in [1.868, 1.888]:
		geo.ring(Geo.material(Color(1.0, 0.75, 0.35), 0.3, 0.0, 2.5), 0.0352, 0.0012, Vector3(0, y, -0.012))


## Kleiner Leitkegel als Hut: Platte als Krempe, zwei Reflexringe.
static func _cone(geo: Geo) -> void:
	var orange := Geo.material(Color(1.0, 0.24, 0.02), 0.55)
	var white := Geo.material(Color(0.94, 0.94, 0.92), 0.35)
	geo.box(orange, Vector3(0.275, 0.014, 0.295), Vector3(0, 1.728, -0.002), Vector3.ZERO, 0.006)
	const BASE := 1.734
	const HIGH := 0.27
	var wide := func(part: float) -> float: return lerpf(0.121, 0.022, part)
	var at := 0.0
	for piece: Array in [[0.3, orange], [0.5, white], [0.65, orange], [0.8, white], [1.0, orange]]:
		var to: float = piece[0]
		geo.cylinder(piece[1], wide.call(at), (to - at) * HIGH, Vector3(0, BASE + (at + to) / 2 * HIGH, -0.002), Vector3.ZERO, wide.call(to), 32)
		at = to
	geo.cylinder(Geo.material(Color(0.05, 0.04, 0.04), 1.0), 0.016, 0.002, Vector3(0, BASE + HIGH + 0.0005, -0.002), Vector3.ZERO, -1.0, 24)


## Handabroller mit Rolle hinten am Gürtel.
static func _dispenser(geo: Geo) -> void:
	var red := Geo.material(Color(0.62, 0.05, 0.04), 0.35)
	var dark := Geo.material(Color(0.05, 0.055, 0.06), 0.6)
	var tape := Geo.material(Color(0.62, 0.44, 0.22), 0.3)
	# Hinten, damit die Hand beim Gehen nicht hindurchschwingt
	var at := Vector3(-0.085, 0.9, -0.2)
	geo.box(dark, Vector3(0.03, 0.09, 0.012), at + Vector3(0, 0.055, 0.02), Vector3.ZERO, 0.003)
	geo.cylinder(tape, 0.046, 0.036, at, Vector3(90, 0, 0), -1.0, 32)
	geo.cylinder(dark, 0.028, 0.039, at, Vector3(90, 0, 0), -1.0, 24)
	geo.cylinder(red, 0.018, 0.043, at, Vector3(90, 0, 0), -1.0, 24)
	geo.box(red, Vector3(0.105, 0.03, 0.005), at + Vector3(0.035, 0, -0.0225), Vector3.ZERO, 0.002)
	geo.box(red, Vector3(0.006, 0.034, 0.045), at + Vector3(0.088, 0, 0), Vector3(0, 0, -18), 0.002)
	geo.box(Geo.material(Color(0.75, 0.76, 0.78), 0.3, 0.8), Vector3(0.003, 0.007, 0.042), at + Vector3(0.095, 0.019, 0), Vector3(0, 0, -18))
	geo.rod(red, 0.011, at + Vector3(-0.03, -0.03, 0), at + Vector3(-0.052, -0.1, 0), 14)


## Zwei Flügel aus Wellpappe in drei Lagen, mit Klebeband am Rücken befestigt.
static func _wings(geo: Geo) -> void:
	var tones: Array[Material] = [Geo.material(Color(0.42, 0.28, 0.15), 1.0), Geo.material(Color(0.52, 0.36, 0.2), 0.95), Geo.material(Color(0.62, 0.45, 0.27), 0.95)]
	var strap := Geo.material(Color(0.10, 0.075, 0.05), 0.8)
	geo.box(tones[1], Vector3(0.17, 0.24, 0.012), Vector3(0, 1.28, -0.178), Vector3.ZERO, 0.003)
	geo.box(Geo.material(Color(0.72, 0.58, 0.36), 0.35), Vector3(0.174, 0.045, 0.014), Vector3(0, 1.31, -0.179), Vector3.ZERO, 0.002)
	for side: float in [-1.0, 1.0]:
		var root := Vector3(side * 0.06, 1.29, -0.19)
		for layer in 3:
			for i in 5:
				# Federn: oben lang und steil, unten kurz
				var part := i / 4.0
				var lean := deg_to_rad(lerpf(28.0, 112.0, part) + layer * 7.0)
				var far := lerpf(0.22, 0.34, part) * (1.0 - layer * 0.24)
				var way := Vector3(side * sin(PI / 2.0 + 0.45 - lean + 0.6), cos(PI / 2.0 + 0.45 - lean + 0.6), 0.0)
				var middle := root + way * far * 0.55 + Vector3(0, 0, -0.007 * layer - 0.0015 * i)
				geo.box(tones[layer], Vector3(0.062, far, 0.004), middle, Vector3(0, 0, rad_to_deg(-atan2(way.x, way.y))), 0.0015)
				geo.cylinder(tones[layer], 0.031, 0.004, middle + way * far * 0.5, Vector3(90, 0, 0), -1.0, 20)
	_straps(geo, strap)


## Kleine goldene Sackkarre, hochkant auf dem Rücken, unten ein Paket auf der Schaufel.
static func _hand_truck(geo: Geo) -> void:
	var gold := Geo.material(Color(1.0, 0.62, 0.1), 0.2, 0.8)
	var dark := Geo.material(Color(0.05, 0.055, 0.06), 0.7)
	var card := Geo.material(Color(0.52, 0.36, 0.2), 0.95)
	var strap := Geo.material(Color(0.10, 0.075, 0.05), 0.8)
	const BACK := -0.185
	for side: float in [-1.0, 1.0]:
		geo.rod(gold, 0.0095, Vector3(side * 0.088, 1.01, BACK), Vector3(side * 0.088, 1.5, BACK), 12)
		geo.hose(gold, 0.0095, [Vector3(side * 0.088, 1.5, BACK), Vector3(side * 0.086, 1.54, BACK - 0.008), Vector3(side * 0.07, 1.565, BACK - 0.03)] as Array[Vector3], 4, 10)
		geo.rod(dark, 0.0125, Vector3(side * 0.078, 1.556, BACK - 0.02), Vector3(side * 0.03, 1.572, BACK - 0.036), 12)
		geo.cylinder(dark, 0.042, 0.026, Vector3(side * 0.118, 1.045, BACK - 0.012), Vector3(0, 0, 90), -1.0, 28)
		geo.cylinder(gold, 0.021, 0.029, Vector3(side * 0.118, 1.045, BACK - 0.012), Vector3(0, 0, 90), -1.0, 20)
	for y: float in [1.12, 1.24, 1.36, 1.48]:
		geo.rod(gold, 0.007, Vector3(-0.088, y, BACK), Vector3(0.088, y, BACK), 10)
	geo.rod(gold, 0.007, Vector3(-0.115, 1.045, BACK - 0.012), Vector3(0.115, 1.045, BACK - 0.012), 10)
	geo.box(gold, Vector3(0.18, 0.006, 0.125), Vector3(0, 1.012, BACK - 0.066), Vector3.ZERO, 0.002)
	geo.box(card, Vector3(0.155, 0.13, 0.105), Vector3(0, 1.081, BACK - 0.07), Vector3.ZERO, 0.002)
	geo.box(Geo.material(Color(0.72, 0.58, 0.36), 0.35), Vector3(0.026, 0.1315, 0.1065), Vector3(0, 1.081, BACK - 0.07))
	_straps(geo, strap)
