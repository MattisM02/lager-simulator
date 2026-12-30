class_name WearParts
## Die Teile aus dem Automaten zum Anhängen. Gebaut wird wie in Avatar._add_gear in Metern in der Ruhepose:
## x zur linken Hand, y nach oben, z nach vorn.

## Knochen, an dem jedes hängt.
const BONES := {
	&"kopfhoerer": "Bip01 Head",
	&"paketkopf": "Bip01 Head",
	&"klebebandkrone": "Bip01 Head",
	&"strickmuetze": "Bip01 Head",
	&"schirmkappe": "Bip01 Head",
	&"bleistift": "Bip01 Head",
	&"pflaster": "Bip01 Head",
	&"obstschale": "Bip01 Head",
	&"propeller": "Bip01 Head",
	&"zollstock": "Bip01 Pelvis",
	&"trinkflasche": "Bip01 Pelvis",
	&"rollenturm": "Bip01 Spine2",
	&"rote_nase": "Bip01 Head",
	&"einzelhoerer": "Bip01 Head",
	&"sternbrille": "Bip01 Head",
	&"zylinder": "Bip01 Head",
	&"quietscheente": "Bip01 Head",
	&"feuerloescher": "Bip01 Spine2",
	&"kleinregal": "Bip01 Spine2",
	&"kleinpalette": "Bip01 Spine2",
	&"sonnenbrille": "Bip01 Head",
	&"stirnlampe": "Bip01 Head",
	&"rundumleuchte": "Bip01 Head",
	&"pylonhut": "Bip01 Head",
	&"abroller": "Bip01 Pelvis",
	&"obstkiste": "Bip01 Spine2",
	&"kartonfluegel": "Bip01 Spine2",
	&"sackkarre": "Bip01 Spine2",
	&"bierhelm": "Bip01 Head",
	&"seifenblasenhelm": "Bip01 Head",
}


static var _golds := {}


## Glänzt auch in der grauen Halle, siehe gold.gdshaderinc.
static func _gold(rough: float) -> ShaderMaterial:
	if not _golds.has(rough):
		var made := ShaderMaterial.new()
		made.shader = preload("res://assets/shaders/gold.gdshader")
		made.set_shader_parameter("rough", rough)
		_golds[rough] = made
	return _golds[rough]


static func build(item: StringName, geo: Geo, tint: Color, skin: Callable, ear := Vector3.ZERO, body := Vector3.ZERO) -> void:
	match item:
		&"kopfhoerer": _headphones(geo, tint, skin)
		&"paketkopf": _box_head(geo)
		&"klebebandkrone": _tape_crown(geo)
		&"obstkiste": _fruit_box(geo, body)
		&"strickmuetze": _beanie(geo, tint)
		&"schirmkappe": _cap(geo, tint)
		&"pflaster": _plaster(geo, skin)
		&"zollstock": _ruler(geo)
		&"trinkflasche": _bottle(geo)
		&"rollenturm": _roll_tower(geo, body)
		&"kleinpalette": _small_pallet(geo, body)
		&"obstschale": _fruit_bowl(geo)
		&"propeller": _propeller(geo)
		&"rote_nase": _red_nose(geo, skin)
		&"einzelhoerer": _ear_bud(geo, ear, skin)
		&"sternbrille": _star_glasses(geo)
		&"zylinder": _top_hat(geo)
		&"feuerloescher": _extinguisher(geo, body)
		&"quietscheente": _duck(geo)
		&"kleinregal": _small_rack(geo, body)
		&"bleistift": _pencil(geo)
		&"sonnenbrille": _shades(geo)
		&"stirnlampe": _headlamp(geo)
		&"rundumleuchte": _beacon(geo)
		&"pylonhut": _cone(geo)
		&"abroller": _dispenser(geo)
		&"kartonfluegel": _wings(geo, body)
		&"sackkarre": _hand_truck(geo, body)
		&"bierhelm", &"seifenblasenhelm": FunHelmets.build(item, geo, tint, skin)


static func _headphones(geo: Geo, tint: Color, skin: Callable) -> void:
	# Auf kleinen Köpfen sind Bügel und Muscheln enger gestellt, sonst schweben sie.
	var high: float = 0.103 + minf((skin.call(Vector3(0, 1.7, -0.012), Vector3.UP) as Vector3).y - 1.803, 0.0)
	var wide := clampf((skin.call(Vector3(0, 1.72, -0.012), Vector3.RIGHT) as Vector3).x / 0.08, 0.86, 1.0)
	var shell := Geo.material(tint, 0.35)
	var dark := Geo.material(Color(0.05, 0.055, 0.06), 0.7)
	var steel := Geo.material(Color(0.7, 0.72, 0.74), 0.3, 0.8)
	var band: Array[Vector3] = []
	for i in 13:
		var turn := lerpf(-1.35, 1.35, i / 12.0)
		band.append(Vector3(sin(turn) * 0.106 * wide, 1.722 + cos(turn) * high, -0.012))
	geo.hose(shell, 0.0095, band, 3, 10)
	for i in range(3, 9):
		geo.rod(dark, 0.0085, band[i] * Vector3(0.95, 1, 1) - Vector3(0, 0.0075, 0), band[i + 1] * Vector3(0.95, 1, 1) - Vector3(0, 0.0075, 0), 10)
	for side: float in [-wide, wide]:
		geo.rod(steel, 0.0035, Vector3(side * 0.1035, 1.755, -0.012), Vector3(side * 0.112, 1.69, -0.012), 8)
		geo.cylinder(dark, 0.042, 0.024, Vector3(side * 0.086, 1.668, -0.012), Vector3(0, 0, 90 + signf(side) * 5), -1.0, 28)
		geo.cylinder(shell, 0.044, 0.02, Vector3(side * 0.108, 1.668, -0.012), Vector3(0, 0, 90 + signf(side) * 5), 0.036 if side < 0.0 else 0.044, 28)
		geo.cylinder(steel, 0.02, 0.003, Vector3(side * 0.1185, 1.668, -0.012), Vector3(0, 0, 90 + signf(side) * 5), -1.0, 24)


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
	var gold := _gold(0.22)
	var edge := _gold(0.12)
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
static func _fruit_box(geo: Geo, body: Vector3) -> void:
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
	_straps(geo, strap, body)


## Riemen über die Schultern nach vorn und unter den Armen zurück. Sie liegen auf der Weste, gemessen an der Form aus tools/fit_vests.gd.
## body: x = 1 für kleine Körper, y = Bauchumfang, z = weite Kleidung, beide in Metern wie in worker.gdshader.
const STRAP_WAY: Array[Vector3] = [Vector3(0.095, 1.29, -0.176), Vector3(0.1, 1.4, -0.153), Vector3(0.105, 1.465, -0.133), Vector3(0.108, 1.515, -0.1),
		Vector3(0.108, 1.543, -0.04), Vector3(0.108, 1.535, -0.004), Vector3(0.108, 1.487, 0.055), Vector3(0.108, 1.4, 0.104), Vector3(0.112, 1.35, 0.119),
		Vector3(0.116, 1.28, 0.128), Vector3(0.124, 1.2, 0.124), Vector3(0.142, 1.15, 0.112), Vector3(0.169, 1.122, 0.06), Vector3(0.18, 1.118, 0.0),
		Vector3(0.168, 1.118, -0.06), Vector3(0.142, 1.122, -0.105), Vector3(0.12, 1.13, -0.176)]
const STRAP_WAY_SLIM: Array[Vector3] = [Vector3(0.095, 1.29, -0.176), Vector3(0.1, 1.4, -0.161), Vector3(0.105, 1.465, -0.156), Vector3(0.108, 1.518, -0.115),
		Vector3(0.108, 1.525, -0.07), Vector3(0.108, 1.492, -0.01), Vector3(0.108, 1.455, 0.027), Vector3(0.108, 1.4, 0.055), Vector3(0.112, 1.35, 0.079),
		Vector3(0.116, 1.28, 0.077), Vector3(0.124, 1.2, 0.068), Vector3(0.138, 1.15, 0.056), Vector3(0.158, 1.12, 0.025), Vector3(0.164, 1.115, -0.02),
		Vector3(0.154, 1.115, -0.06), Vector3(0.133, 1.118, -0.1), Vector3(0.12, 1.13, -0.176)]


static func _straps(geo: Geo, strap: Material, body: Vector3) -> void:
	for side: float in [-1.0, 1.0]:
		var line: Array[Vector3] = []
		for at in STRAP_WAY_SLIM if body.x > 0.0 else STRAP_WAY:
			# Wie der Stoff im Shader nach außen rückt
			var belly := body.y * exp(-pow((at.y - 1.06) / 0.17, 2.0)) * lerpf(1.0, 0.45, smoothstep(0.05, -0.08, at.z))
			var out := Vector3(at.x, 0, at.z + 0.02).normalized() * belly + Vector3(at.x, 1.3 * maxf(at.y - 1.3, 0.0), at.z + 0.02).normalized() * body.z
			line.append((at + out) * Vector3(side, 1, 1))
		geo.hose(strap, 0.011, line, 3, 8)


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
static func _wings(geo: Geo, body: Vector3) -> void:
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
	_straps(geo, strap, body)


## Kleine goldene Sackkarre, hochkant auf dem Rücken, unten ein Paket auf der Schaufel.
static func _hand_truck(geo: Geo, body: Vector3) -> void:
	var gold := _gold(0.2)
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
	_straps(geo, strap, body)


## Gebogene Fläche: spot(quer 0–1, hoch 0–1) gibt den Punkt, die Außenseite liegt links von quer nach hoch. back dreht sie um.
static func _shell(geo: Geo, mat: Material, spot: Callable, columns: int, rows: int, back := false) -> void:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	const NEAR := 0.002
	for row in rows + 1:
		for column in columns + 1:
			var u := float(column) / columns
			var v := minf(float(row) / rows, 0.998)
			points.append(spot.call(u, v))
			var across: Vector3 = spot.call(u + NEAR, v) - spot.call(u - NEAR, v)
			var up: Vector3 = spot.call(u, minf(v + NEAR, 0.999)) - spot.call(u, maxf(v - NEAR, 0.0))
			var out := across.cross(up).normalized()
			normals.append(-out if back else out)
			if row < rows and column < columns:
				var at := row * (columns + 1) + column
				var over := at + columns + 1
				indices.append_array([at, at + 1, over + 1, at, over + 1, over] if back else [at, over, over + 1, at, over + 1, at + 1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	geo.append(mat, arrays, Transform3D.IDENTITY, Basis.IDENTITY)


## Grob gestrickte Mütze mit umgeschlagenem Rand und Bommel.
static func _beanie(geo: Geo, tint: Color) -> void:
	var wool := Geo.material(tint, 1.0)
	var light := Geo.material(tint.lightened(0.1), 1.0)
	const RIBS := 34.0
	_shell(geo, wool, func(u: float, v: float) -> Vector3:
		var lean := v * PI / 2.0
		var wide := pow(cos(lean), 0.75) + 0.014 * cos(u * TAU * RIBS) * (1.0 - v)
		return Vector3(sin(u * TAU) * 0.094 * wide, 1.728 + 0.115 * sin(lean), cos(u * TAU) * 0.114 * wide), 204, 14)
	_shell(geo, light, func(u: float, v: float) -> Vector3:
		# Der Umschlag: außen hoch und oben wieder an die Mütze heran
		var bulge := sin(PI * clampf(v * 0.94 + 0.03, 0.0, 1.0))
		var wide := 0.985 + 0.075 * pow(bulge, 0.45) + 0.016 * cos(u * TAU * RIBS) * bulge
		return Vector3(sin(u * TAU) * 0.094 * wide, 1.71 + 0.046 * v, cos(u * TAU) * 0.114 * wide), 204, 8)
	_shell(geo, light, func(u: float, v: float) -> Vector3:
		var lean := (v - 0.5) * PI
		var fluff := 0.026 * (1.0 + 0.07 * sin(u * TAU * 11.0 + v * 9.0) * cos(v * 31.0))
		return Vector3(sin(u * TAU) * cos(lean) * fluff, 1.862 + sin(lean) * fluff, cos(u * TAU) * cos(lean) * fluff), 66, 24)


## Schirmkappe aus sechs Bahnen, der Schirm gewölbt.
static func _cap(geo: Geo, tint: Color) -> void:
	var cotton := Geo.material(tint, 0.9)
	var dark := Geo.material(tint.darkened(0.35), 0.9)
	_shell(geo, cotton, func(u: float, v: float) -> Vector3:
		var lean := v * PI / 2.0
		var seam := absf(fposmod(u * 6.0 + 0.5, 1.0) - 0.5)
		var wide := pow(cos(lean), 0.82) - 0.012 * exp(-pow(seam / 0.03, 2.0)) * (1.0 - v)
		return Vector3(sin(u * TAU) * 0.0955 * wide, 1.716 + 0.108 * sin(lean), cos(u * TAU) * 0.1165 * wide), 180, 14)
	for under in 2:
		_shell(geo, dark if under else cotton, func(u: float, v: float) -> Vector3:
			var turn := (u - 0.5) * 2.0 * deg_to_rad(66.0)
			var reach := 0.078 * pow(cos(turn * PI / 2.0 / deg_to_rad(66.5)), 0.6) * v
			var x := sin(turn) * (0.0945 - 0.012 * v)
			return Vector3(x, 1.7265 - 0.014 * v - 1.25 * x * x * (0.5 + 0.5 * v) - 0.0035 * under, cos(turn) * 0.1155 + reach), 40, 8, under == 0)
	geo.sphere(cotton, 0.0075, Vector3(0, 1.824, 0), Vector3(1, 0.6, 1), 14)


## Pflaster quer über dem Nasenrücken, genau auf der Haut. skin(von, Richtung) gibt den Punkt darauf.
static func _plaster(geo: Geo, skin: Callable) -> void:
	var ridge: Vector3 = skin.call(Vector3(0.0015, 1.661, 0.3), Vector3.FORWARD)
	for layer in 2:
		var half := 0.019 if layer == 0 else 0.0065
		var high := 0.0062 if layer == 0 else 0.0048
		var lift := 0.0007 + 0.0006 * layer
		_shell(geo, Geo.material(Color(0.78, 0.5, 0.32) if layer == 0 else Color(0.9, 0.72, 0.55), 0.9), func(u: float, v: float) -> Vector3:
			var x := (u * 2.0 - 1.0)
			var tall := high * (sqrt(maxf(1.0 - pow(absf(x), 6.0), 0.0)) if layer == 0 else 1.0)
			var at := Vector3(x * half, 1.661 + (v * 2.0 - 1.0) * tall, 0.3)
			var hit: Vector3 = skin.call(at, Vector3.FORWARD)
			# Neben der Nase geht mancher Strahl durch die Augenhöhle: So tief liegt das Pflaster nie.
			at.z = clampf(hit.z, ridge.z - 1.5 * absf(at.x) - 0.004, ridge.z + 0.006)
			return at + Vector3(x * 0.4 * lift, 0, lift), 24, 6)


## Gelber Zollstock in der Schlaufe hinten links.
static func _ruler(geo: Geo) -> void:
	var yellow := Geo.material(Color(0.86, 0.6, 0.05), 0.5)
	var dark := Geo.material(Color(0.05, 0.055, 0.06), 0.7)
	var at := Vector3(0.1, 0.905, -0.186)
	geo.box(dark, Vector3(0.05, 0.07, 0.022), at + Vector3(0, 0.03, 0.004), Vector3(0, -12, 0), 0.004)
	for i in 5:
		geo.box(yellow if i % 2 == 0 else Geo.material(Color(0.93, 0.92, 0.86), 0.5), Vector3(0.0034, 0.17 - 0.002 * (i % 2), 0.016), at + Vector3((i - 2) * 0.0037, -0.01, -0.006 - (i - 2) * 0.0008), Vector3(0, -12, 0), 0.0008)
	for y: float in [0.068, -0.088]:
		geo.rod(Geo.material(Color(0.7, 0.71, 0.73), 0.3, 0.8), 0.0032, at + Vector3(-0.01, y, -0.004), at + Vector3(0.01, y, -0.008), 10)


## Edelstahlflasche im Halter hinten.
static func _bottle(geo: Geo) -> void:
	var steel := Geo.material(Color(0.1, 0.42, 0.45), 0.3, 0.4)
	var bare := Geo.material(Color(0.7, 0.71, 0.73), 0.28, 0.85)
	var dark := Geo.material(Color(0.05, 0.055, 0.06), 0.7)
	var at := Vector3(-0.085, 0.895, -0.205)
	geo.cylinder(steel, 0.031, 0.15, at, Vector3.ZERO, -1.0, 28)
	geo.cylinder(steel, 0.031, 0.022, at + Vector3(0, 0.086, 0), Vector3.ZERO, 0.019, 28)
	geo.cylinder(bare, 0.0312, 0.008, at + Vector3(0, -0.076, 0), Vector3.ZERO, -1.0, 28)
	geo.cylinder(bare, 0.019, 0.006, at + Vector3(0, 0.1, 0), Vector3.ZERO, -1.0, 24)
	geo.cylinder(dark, 0.021, 0.026, at + Vector3(0, 0.116, 0), Vector3.ZERO, 0.019, 24)
	geo.cylinder(dark, 0.0335, 0.02, at + Vector3(0, 0.02, 0), Vector3.ZERO, -1.0, 28)
	geo.box(dark, Vector3(0.026, 0.075, 0.014), at + Vector3(0, 0.05, 0.034), Vector3.ZERO, 0.003)


## Fünf Klebebandrollen übereinander auf dem Rücken.
static func _roll_tower(geo: Geo, body: Vector3) -> void:
	var tapes: Array[Color] = [Color(0.62, 0.44, 0.22), Color(0.75, 0.07, 0.05), Color(0.85, 0.82, 0.74), Color(0.85, 0.6, 0.04), Color(0.1, 0.35, 0.6)]
	var strap := Geo.material(Color(0.10, 0.075, 0.05), 0.8)
	for i in tapes.size():
		var at := Vector3(sin(i * 2.4) * 0.006, 1.09 + i * 0.068, -0.262 + cos(i * 1.7) * 0.004)
		geo.cylinder(Geo.material(tapes[i], 0.3), 0.078, 0.062, at, Vector3.ZERO, -1.0, 40)
		geo.cylinder(Geo.material(tapes[i].darkened(0.25), 0.6), 0.0765, 0.0655, at, Vector3.ZERO, -1.0, 40)
	geo.cylinder(Geo.material(Color(0.5, 0.36, 0.2), 0.95), 0.04, 0.35, Vector3(0, 1.231, -0.262), Vector3.ZERO, -1.0, 28)
	geo.cylinder(Geo.material(Color(0.08, 0.06, 0.045), 1.0), 0.034, 0.3515, Vector3(0, 1.231, -0.262), Vector3.ZERO, -1.0, 28)
	geo.box(Geo.material(Color(0.3, 0.2, 0.11), 0.9), Vector3(0.15, 0.36, 0.01), Vector3(0, 1.23, -0.18), Vector3.ZERO, 0.003)
	geo.box(Geo.material(Color(0.3, 0.2, 0.11), 0.9), Vector3(0.15, 0.01, 0.165), Vector3(0, 1.052, -0.258), Vector3.ZERO, 0.003)
	_straps(geo, strap, body)


## Eine Holzpalette im Kleinen, hochkant.
static func _small_pallet(geo: Geo, body: Vector3) -> void:
	var wood := Geo.textured("wood", Color(0.95, 0.78, 0.55), 2.2)
	var strap := Geo.material(Color(0.10, 0.075, 0.05), 0.8)
	var steel := Geo.material(Color(0.4, 0.4, 0.42), 0.4, 0.8)
	const MIDDLE := 1.25
	for i in 5:
		var wide := 0.052 if i % 2 == 0 else 0.038
		geo.box(wood, Vector3(wide, 0.44, 0.009), Vector3((i - 2) * 0.063, MIDDLE, -0.249), Vector3.ZERO, 0.0015)
	for y: float in [-0.19, 0.0, 0.19]:
		geo.box(wood, Vector3(0.304, 0.054, 0.009), Vector3(0, MIDDLE + y, -0.24), Vector3.ZERO, 0.0015)
		geo.box(wood, Vector3(0.304, 0.05, 0.009), Vector3(0, MIDDLE + y, -0.182), Vector3.ZERO, 0.0015)
		for x: float in [-0.126, 0.0, 0.126]:
			geo.box(wood, Vector3(0.052, 0.054, 0.049), Vector3(x, MIDDLE + y, -0.211), Vector3.ZERO, 0.0015)
			for off: float in [-0.012, 0.012]:
				geo.cylinder(steel, 0.0024, 0.0015, Vector3(x + off, MIDDLE + y + off, -0.2541), Vector3(90, 0, 0), -1.0, 10)
	_straps(geo, strap, body)


## Holzschale mit Obst, sitzt wie ein Hut.
static func _fruit_bowl(geo: Geo) -> void:
	var wood := Geo.material(Color(0.42, 0.24, 0.11), 0.5)
	var inside := Geo.material(Color(0.3, 0.16, 0.07), 0.7)
	_shell(geo, wood, func(u: float, v: float) -> Vector3:
		var wide := 0.094 + 0.068 * pow(v, 0.6)
		return Vector3(sin(u * TAU) * wide, 1.728 + 0.085 * v, cos(u * TAU) * (wide + 0.02 * (1.0 - v))), 48, 12)
	geo.cylinder(inside, 0.157, 0.004, Vector3(0, 1.8, 0), Vector3.ZERO, -1.0, 40)
	var rim: Array[Vector3] = []
	for i in 41:
		rim.append(Vector3(sin(i * TAU / 40), 0, cos(i * TAU / 40)) * 0.16 + Vector3(0, 1.8125, 0))
	geo.hose(wood, 0.005, rim, 2, 8)
	var red := Geo.material(Color(0.6, 0.04, 0.03), 0.3)
	var green := Geo.material(Color(0.3, 0.5, 0.06), 0.35)
	var orange := Geo.material(Color(0.95, 0.36, 0.02), 0.55)
	var stem := Geo.material(Color(0.2, 0.12, 0.05), 0.9)
	var looks: Array[Material] = [red, orange, green, orange, red, green, orange]
	for i in 7:
		var at := Vector3(sin(i * TAU / 7) * 0.105, 1.826, cos(i * TAU / 7) * 0.105)
		geo.sphere(looks[i], 0.043, at, Vector3(1, 0.93, 1), 20)
		if looks[i] != orange:
			geo.rod(stem, 0.0018, at + Vector3(0, 0.036, 0), at + Vector3(0.004, 0.054, 0.002), 6)
	geo.sphere(red, 0.045, Vector3(-0.03, 1.868, -0.02), Vector3(1, 0.93, 1), 20)
	geo.rod(stem, 0.0018, Vector3(-0.03, 1.906, -0.02), Vector3(-0.026, 1.924, -0.018), 6)
	geo.sphere(orange, 0.041, Vector3(0.035, 1.864, -0.045), Vector3.ONE, 20)
	# Banane vorn, gebogen und zu den Enden dünner
	var skin := Geo.material(Color(0.9, 0.66, 0.05), 0.5)
	for i in 14:
		var part := i / 13.0
		var turn := lerpf(-1.05, 1.05, part)
		var thick := 0.0175 * pow(sin(PI * lerpf(0.13, 0.87, part)), 0.5)
		geo.sphere(skin, thick, Vector3(sin(turn) * 0.09 + 0.01, 1.925 - cos(turn) * 0.058, 0.055), Vector3(1.25, 1, 1), 14)
	for side: float in [-1.0, 1.0]:
		geo.sphere(stem, 0.0075, Vector3(sin(1.12 * side) * 0.09 + 0.01, 1.925 - cos(1.12) * 0.058 + 0.004, 0.055), Vector3.ONE, 10)


## Propeller auf dem Helm, zwei Blätter in Rot und Gelb.
static func _propeller(geo: Geo) -> void:
	var steel := Geo.material(Color(0.62, 0.63, 0.65), 0.3, 0.85)
	geo.cylinder(Geo.material(Color(0.06, 0.065, 0.075), 0.5), 0.024, 0.02, Vector3(0, 1.845, -0.012), Vector3.ZERO, 0.017, 24)
	geo.rod(steel, 0.0045, Vector3(0, 1.85, -0.012), Vector3(0, 1.905, -0.012), 12)
	geo.sphere(steel, 0.0125, Vector3(0, 1.906, -0.012), Vector3(1, 0.8, 1), 18)
	for side: float in [-1.0, 1.0]:
		var paint := Geo.material(Color(0.8, 0.06, 0.04) if side < 0.0 else Color(0.95, 0.66, 0.04), 0.3)
		for under in 2:
			_shell(geo, paint, func(u: float, v: float) -> Vector3:
				var wide := 0.021 * pow(sin(PI * clampf(0.12 + u * 0.83, 0.0, 1.0)), 0.6)
				var tilt := lerpf(0.6, 0.25, u)
				var off := (v * 2.0 - 1.0) * wide
				return Vector3(side * (0.008 + 0.125 * u), 1.905 + side * off * sin(tilt) - 0.0022 * under, -0.012 - off * cos(tilt)), 24, 6, (under == 1) == (side > 0.0))


## Tiefste Stelle der rechten Ohrmuschel je Kopf, in den Achsen der angehängten Teile (gemessen am Netz).
const EARS := {
	"m107": Vector3(-0.077, 1.661, 0.010), "m102": Vector3(-0.0757, 1.656, 0.015), "m105": Vector3(-0.0746, 1.648, 0.013),
	"m108": Vector3(-0.0728, 1.656, 0.015), "m101": Vector3(-0.081, 1.661, 0.019), "f101": Vector3(-0.0727, 1.663, 0.015),
	"f170": Vector3(-0.0686, 1.660, 0.021), "sf003": Vector3(-0.0675, 1.658, 0.021), "sf004": Vector3(-0.067, 1.660, 0.021),
}


## Größe des Einzelhörers und Länge seines Stiels in Metern, zum schnellen Nachstellen.
const BUD_SIZE := 0.8
const BUD_STEM := 0.023
## Neigung des Stiels nach vorn zum Kiefer (Grad), gedreht um den Kopf im Gehörgang.
const BUD_TILT := 26.0
## So tief steckt der Kopf in der Ohrmuschel, in Metern.
const BUD_DEEP := 0.0045
## So weit rückt er nach vorn, bis der Knorpel vor dem Gehörgang ihn etwas verdeckt.
const BUD_FORWARD := 0.0035


## Einzelner weißer Funkhörer in der rechten Ohrmuschel: runder Kopf, kurzer Stiel nach unten und leicht nach vorn.
static func _ear_bud(geo: Geo, ear: Vector3, skin: Callable) -> void:
	# Ein Hauch Eigenlicht, sonst ist Weiß im Schatten des Helms grau.
	var white := Geo.material(Color(0.93, 0.93, 0.94), 0.1, 0.0, 0.12)
	var thick := 0.0041 * BUD_SIZE
	ear += Vector3(BUD_DEEP, 0, BUD_FORWARD)
	# Gebaut ist er mit 16 Grad Neigung.
	var turn := Basis(Vector3.RIGHT, deg_to_rad(16.0 - BUD_TILT))
	var slope := Vector3.DOWN.rotated(Vector3.RIGHT, -deg_to_rad(BUD_TILT)) * BUD_STEM
	var top := ear + turn * Vector3(-0.0075, -0.001, 0.003) * BUD_SIZE
	# Der Stiel liegt so nah an Ohrläppchen und Wange, wie es geht: Erst rückt sein Ansatz nach außen, dann neigt sich das Ende nach innen.
	var room: Array[float] = []
	for i in 9:
		room.append(INF)
		for aside: float in [-0.8, 0.0, 0.8]:
			var hit: Vector3 = skin.call(top + slope * (0.2 + i * 0.1) + Vector3(-0.2, 0, aside * thick), Vector3.RIGHT)
			if hit.x < -0.04 and hit.x > -0.115:
				room[i] = minf(room[i], hit.x - thick - 0.0003)
	top.x = maxf(minf(top.x, room.slice(0, 4).min()), ear.x - 0.017 - BUD_DEEP)
	var lean := 0.006
	for i in 9:
		lean = minf(lean, (room[i] - top.x) / (0.2 + i * 0.1))
	var end := top + slope + Vector3(maxf(lean, -0.008), 0, 0)
	_bud_body(geo, white, ear + Vector3(-0.0045, 0.0005, 0) * BUD_SIZE, top, end, thick)


## Abstand zur Außenhaut des Hörers, innen negativ. Kopf, Hals und Stiel gehen weich ineinander über.
static func _bud_skin(p: Vector3, head: Vector3, top: Vector3, end: Vector3, thick: float) -> float:
	var wide := 0.0082 * BUD_SIZE
	var neck := top - head
	var along := clampf((p - head).dot(neck) / neck.length_squared(), 0.0, 1.0)
	var ball := p.distance_to(head + neck * along) - lerpf(wide * 0.88, thick * 1.25, along)
	var way := end - top
	var t := clampf((p - top).dot(way) / way.length_squared(), 0.0, 1.0)
	var off := p - top - way * t
	# Breit nur von der Seite gesehen, zur Wange hin bleibt er flach.
	var across := lerpf(thick * 0.86, wide * 0.84, pow(1.0 - t, 2.0))
	off.x *= across / (thick * lerpf(1.2, 0.86, t))
	var stem := off.length() - across
	const SOFT := 0.005
	var near := maxf(SOFT - absf(ball - stem), 0.0) / SOFT
	return minf(ball, stem) - near * near * SOFT * 0.25


## Der Hörer als ein durchgehendes Netz: Ein Gitter tastet die Form ab, jeder Punkt rückt danach genau auf die Außenhaut.
static func _bud_body(geo: Geo, white: Material, head: Vector3, top: Vector3, end: Vector3, thick: float) -> void:
	const CELL := 0.0014
	var skin := _bud_skin.bind(head, top, end, thick)
	var room := AABB(head, Vector3.ZERO).expand(top).expand(end).grow(0.0082 * BUD_SIZE + 2.5 * CELL)
	var nx := ceili(room.size.x / CELL)
	var ny := ceili(room.size.y / CELL)
	var nz := ceili(room.size.z / CELL)
	var steps: Array[int] = [1, nx, nx * ny]
	var deep := PackedFloat32Array()
	for z in nz:
		for y in ny:
			for x in nx:
				deep.append(_bud_skin(room.position + Vector3(x, y, z) * CELL, head, top, end, thick))
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	var known := {}
	for z in nz - 1:
		for y in ny - 1:
			for x in nx - 1:
				var here := x + y * nx + z * nx * ny
				var inside := 0
				for corner in 8:
					inside += int(deep[here + (corner & 1) + (corner >> 1 & 1) * nx + (corner >> 2) * nx * ny] < 0.0)
				if inside == 0 or inside == 8:
					continue
				var at := room.position + (Vector3(x, y, z) + Vector3.ONE * 0.5) * CELL
				for again in 3:
					at -= _bud_normal(skin, at) * float(skin.call(at))
				known[here] = points.size()
				points.append(at)
				normals.append(_bud_normal(skin, at))
	# Um jede Gitterkante, die durch die Außenhaut stößt, liegt ein Viereck.
	for here: int in known:
		for axis in 3:
			var one := steps[(axis + 1) % 3]
			var two := steps[(axis + 2) % 3]
			var starts := deep[here] < 0.0
			if starts == (deep[here + steps[axis]] < 0.0):
				continue
			var a: int = known[here]
			var b: int = known[here - one]
			var c: int = known[here - one - two]
			var d: int = known[here - two]
			indices.append_array([a, c, b, a, d, c] if starts else [a, b, c, a, c, d])
	_bud_add(geo, white, points, normals, indices)
	# Die Öffnung sitzt bündig im Gehäuse: ein gefaster Rand, darin der dunkle Grund.
	var up := (top - end).normalized()
	var look := Vector3(-1.0, 0.3, 0.05).normalized()
	var wide := look.cross(up).normalized()
	var long := wide.cross(look)
	const ROUND := 24
	points = PackedVector3Array()
	normals = PackedVector3Array()
	indices = PackedInt32Array()
	for ring: float in [1.0, 0.62]:
		for i in ROUND:
			var angle := TAU * i / ROUND
			var flat := (wide * cos(angle) + long * sin(angle) * 2.1) * 0.0011 * BUD_SIZE * ring
			var at := head + flat + look * 0.004
			at += look * (_bud_reach(skin, at, look) + 0.00015)
			points.append(at)
			var out := _bud_normal(skin, at)
			normals.append(out if ring == 1.0 else (out - flat.normalized() * 0.9).normalized())
			var next := (i + 1) % ROUND
			if ring == 1.0:
				indices.append_array([i, next + ROUND, i + ROUND, i, next, next + ROUND])
	_bud_add(geo, white, points, normals, indices)
	var hole := points.slice(ROUND)
	# In Streifen quer zur Öffnung, damit der Grund der Wölbung folgt.
	var strips := PackedInt32Array()
	for i in ROUND / 2:
		var right := posmod(i - ROUND / 4, ROUND)
		var left := posmod(ROUND / 2 - i + ROUND / 4, ROUND)
		strips.append_array([right, (right + 1) % ROUND, posmod(left - 1, ROUND), right, posmod(left - 1, ROUND), left])
	var flat_normals := PackedVector3Array()
	flat_normals.resize(ROUND)
	flat_normals.fill(look)
	_bud_add(geo, Geo.material(Color(0.02, 0.02, 0.024), 0.75), hole, flat_normals, strips)


## Wie weit es von einem Punkt im Hörer bis zur Außenhaut ist.
static func _bud_reach(skin: Callable, from: Vector3, way: Vector3) -> float:
	var far := 0.0
	for step in 9:
		far -= skin.call(from + way * far)
	return far


static func _bud_normal(skin: Callable, at: Vector3) -> Vector3:
	const NEAR := 0.0002
	var here: float = skin.call(at)
	return Vector3(skin.call(at + Vector3(NEAR, 0, 0)) - here, skin.call(at + Vector3(0, NEAR, 0)) - here, skin.call(at + Vector3(0, 0, NEAR)) - here).normalized()


static func _bud_add(geo: Geo, mat: Material, points: PackedVector3Array, normals: PackedVector3Array, indices: PackedInt32Array) -> void:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	geo.append(mat, arrays, Transform3D.IDENTITY, Basis.IDENTITY)


## Rote Schaumstoffnase, vorn auf der Nasenspitze.
static func _red_nose(geo: Geo, skin: Callable) -> void:
	var tip: Vector3 = skin.call(Vector3(0, 1.645, 0.3), Vector3.FORWARD)
	geo.sphere(Geo.material(Color(0.78, 0.03, 0.03), 0.42), 0.0185, Vector3(0, 1.645, tip.z - 0.003), Vector3.ONE, 32)


## Zwei Sterne als Gläser, mit gelbem Rahmen.
static func _star_glasses(geo: Geo) -> void:
	var frame := Geo.material(Color(0.95, 0.6, 0.04), 0.25)
	var glass := Geo.material(Color(0.42, 0.02, 0.16), 0.06, 0.2)
	for side: float in [-1.0, 1.0]:
		var middle := Vector3(side * 0.037, 1.684, 0.1405)
		var turn := Basis(Vector3.UP, side * deg_to_rad(20))
		var corners: Array[Vector3] = []
		for i in 11:
			var angle := PI / 2 + i * TAU / 10
			var far := 0.0315 if i % 2 == 0 else 0.0185
			corners.append(middle + turn * Vector3(cos(angle) * far, sin(angle) * far, 0))
		for back: bool in [false, true]:
			_shell(geo, glass, func(u: float, v: float) -> Vector3:
				var at := u * 10.0
				var i := mini(int(at), 9)
				return middle.lerp(corners[i].lerp(corners[i + 1], at - i), v), 10, 1, back)
		for i in 10:
			geo.rod(frame, 0.0024, corners[i], corners[i + 1], 8)
			geo.sphere(frame, 0.0024, corners[i], Vector3.ONE, 8)
		geo.rod(frame, 0.0018, Vector3(side * 0.062, 1.692, 0.131), Vector3(side * 0.084, 1.692, 0.085), 8)
		geo.rod(frame, 0.0018, Vector3(side * 0.084, 1.692, 0.085), Vector3(side * 0.089, 1.688, -0.002), 8)
	geo.rod(frame, 0.002, Vector3(-0.016, 1.691, 0.148), Vector3(0.016, 1.691, 0.148), 8)


## Aus Wellpappe gerollt, das Hutband ist Klebeband.
static func _top_hat(geo: Geo) -> void:
	var card := Geo.material(Color(0.5, 0.35, 0.19), 0.92)
	var edge := Geo.material(Color(0.36, 0.24, 0.125), 0.95)
	var tape := Geo.material(Color(0.7, 0.06, 0.05), 0.3)
	geo.cylinder(card, 0.166, 0.006, Vector3(0, 1.730, -0.006), Vector3.ZERO, -1.0, 48)
	geo.cylinder(edge, 0.1665, 0.003, Vector3(0, 1.730, -0.006), Vector3.ZERO, -1.0, 48)
	geo.cylinder(card, 0.114, 0.19, Vector3(0, 1.826, -0.006), Vector3.ZERO, 0.117, 48)
	geo.cylinder(edge, 0.1175, 0.005, Vector3(0, 1.922, -0.006), Vector3.ZERO, -1.0, 48)
	geo.cylinder(tape, 0.1125, 0.034, Vector3(0, 1.754, -0.006), Vector3.ZERO, 0.1135, 48)
	# Die Naht der gerollten Pappe
	geo.box(edge, Vector3(0.004, 0.185, 0.02), Vector3(0.112, 1.826, -0.03), Vector3(0, 12, -1.8), 0.001)


## Roter Behälter mit Griff, Schlauch und Druckanzeige.
static func _extinguisher(geo: Geo, body: Vector3) -> void:
	var red := Geo.material(Color(0.72, 0.03, 0.025), 0.22)
	var dark := Geo.material(Color(0.03, 0.03, 0.035), 0.55)
	var steel := Geo.material(Color(0.62, 0.63, 0.65), 0.3, 0.85)
	var at := Vector3(0, 1.19, -0.262)
	geo.cylinder(red, 0.074, 0.3, at, Vector3.ZERO, -1.0, 40)
	geo.sphere(red, 0.074, at + Vector3(0, 0.15, 0), Vector3(1, 0.62, 1), 40)
	geo.cylinder(dark, 0.076, 0.03, at - Vector3(0, 0.15, 0), Vector3.ZERO, -1.0, 40)
	geo.cylinder(Geo.material(Color(0.9, 0.9, 0.88), 0.4), 0.0745, 0.1, at + Vector3(0, 0.02, 0), Vector3.ZERO, -1.0, 40)
	geo.cylinder(steel, 0.02, 0.04, at + Vector3(0, 0.205, 0), Vector3.ZERO, -1.0, 24)
	geo.box(dark, Vector3(0.026, 0.012, 0.11), at + Vector3(0, 0.23, -0.025), Vector3(-10, 0, 0), 0.004)
	geo.box(dark, Vector3(0.026, 0.01, 0.1), at + Vector3(0, 0.255, -0.03), Vector3(12, 0, 0), 0.004)
	geo.cylinder(steel, 0.014, 0.012, at + Vector3(0.024, 0.205, 0), Vector3(0, 0, 90), -1.0, 24)
	geo.hose(dark, 0.0085, [at + Vector3(-0.02, 0.205, 0), at + Vector3(-0.075, 0.2, -0.005), at + Vector3(-0.098, 0.12, -0.01), at + Vector3(-0.09, 0.0, -0.012),
			at + Vector3(-0.088, -0.07, -0.012)] as Array[Vector3], 6, 10)
	geo.cylinder(dark, 0.017, 0.06, at + Vector3(-0.088, -0.095, -0.012), Vector3.ZERO, 0.01, 20)
	geo.box(dark, Vector3(0.12, 0.3, 0.012), Vector3(0, 1.2, -0.182), Vector3.ZERO, 0.003)
	_straps(geo, dark, body)


## Eine gelbe Ente aus Gummi, oben auf dem Helm.
static func _duck(geo: Geo) -> void:
	var yellow := Geo.material(Color(0.96, 0.67, 0.03), 0.28)
	var beak := Geo.material(Color(0.9, 0.25, 0.02), 0.35)
	var black := Geo.material(Color(0.02, 0.02, 0.02), 0.2)
	var white := Geo.material(Color(0.93, 0.93, 0.9), 0.3)
	geo.sphere(yellow, 0.05, Vector3(0, 1.862, -0.018), Vector3(0.86, 0.68, 1.12), 36)
	geo.sphere(yellow, 0.026, Vector3(0, 1.880, -0.07), Vector3(0.7, 0.75, 1.1), 24)
	geo.sphere(yellow, 0.0335, Vector3(0, 1.912, 0.016), Vector3.ONE, 32)
	for side: float in [-1.0, 1.0]:
		geo.sphere(yellow, 0.03, Vector3(side * 0.037, 1.868, -0.024), Vector3(0.42, 0.62, 1.05), 24)
		geo.sphere(white, 0.0072, Vector3(side * 0.0145, 1.920, 0.0435), Vector3(1, 1.15, 0.6), 18)
		geo.sphere(black, 0.0044, Vector3(side * 0.0147, 1.920, 0.0472), Vector3(1, 1.15, 0.6), 16)
	geo.sphere(beak, 0.0165, Vector3(0, 1.905, 0.052), Vector3(1, 0.3, 1), 24)
	geo.sphere(beak, 0.014, Vector3(0, 1.900, 0.049), Vector3(1, 0.3, 1), 24)


## Blaue Ständer, orange Balken und auf jedem Boden ein paar Kartons, wie draußen in der Halle.
static func _small_rack(geo: Geo, body: Vector3) -> void:
	var blue := Geo.material(Color(0.03, 0.13, 0.42), 0.4, 0.2)
	var orange := Geo.material(Color(0.9, 0.28, 0.02), 0.4, 0.2)
	var card := Geo.material(Color(0.52, 0.36, 0.2), 0.9)
	var tape := Geo.material(Color(0.72, 0.55, 0.33), 0.4)
	for side: float in [-1.0, 1.0]:
		for deep: float in [-0.195, -0.325]:
			geo.box(blue, Vector3(0.014, 0.46, 0.014), Vector3(side * 0.158, 1.25, deep), Vector3.ZERO, 0.002)
		for step in 3:
			geo.rod(blue, 0.0035, Vector3(side * 0.158, 1.05 + step * 0.14, -0.195), Vector3(side * 0.158, 1.17 + step * 0.14, -0.325), 8)
	for level in 3:
		var high := 1.06 + level * 0.15
		for deep: float in [-0.195, -0.325]:
			geo.box(orange, Vector3(0.302, 0.02, 0.012), Vector3(0, high, deep), Vector3.ZERO, 0.002)
		geo.box(Geo.material(Color(0.55, 0.56, 0.58), 0.4, 0.6), Vector3(0.3, 0.004, 0.12), Vector3(0, high + 0.01, -0.26), Vector3.ZERO, 0.001)
		for i in 3:
			if level == 2 and i == 1:
				continue
			var size := Vector3(0.082, 0.062 + 0.022 * ((level + i) % 3), 0.095)
			var at := Vector3((i - 1) * 0.096, high + 0.012 + size.y / 2, -0.26)
			geo.box(card, size, at, Vector3(0, (i * 5 + level * 3) % 7 - 3.0, 0), 0.002)
			geo.box(tape, Vector3(0.016, size.y + 0.0012, 0.0965), at, Vector3(0, (i * 5 + level * 3) % 7 - 3.0, 0), 0.001)
	_straps(geo, Geo.material(Color(0.10, 0.075, 0.05), 0.8), body)
