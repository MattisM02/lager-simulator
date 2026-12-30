class_name KitchenParts
## Möbel und Geräte für Küche und Kantine. Wie in RoomParts: Rückseite bei z = 0, vorn ist +Z, y ab Fußboden.

const WORKTOP := 0.9

static var _clear := {}


static func steel() -> Material:
	return Geo.material(Color(0.66, 0.68, 0.69), 0.32, 0.75)


## Durchsichtiges in einer Farbe: Flaschen, Folie, Wasser.
static func clear(color: Color, rough := 0.06) -> StandardMaterial3D:
	if not _clear.has(color):
		var look := StandardMaterial3D.new()
		look.albedo_color = color
		look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		look.roughness = rough
		_clear[color] = look
	return _clear[color]


static func plate_white() -> Material:
	return Geo.material(Color(0.87, 0.87, 0.85), 0.15)


## Offener Behälter für Speisen, top: Oberkante. food: Farbe, leer ohne Alpha.
static func pan(geo: Geo, at: Vector3, size: Vector2, food: Color, turn := 0.0) -> void:
	var place := RoomParts.at(at.x, at.y, at.z, Vector3(0, turn, 0))
	RoomParts.loft(geo, steel(), [[0.0, size.x / 2 + 0.012, size.y / 2 + 0.012], [0.004, size.x / 2, size.y / 2], [-0.09, size.x / 2 - 0.015, size.y / 2 - 0.015], [-0.09, 0.001, 0.001]], place, 28, 8.0)
	if food.a > 0.0:
		RoomParts.loft(geo, Geo.material(food, 0.45), [[-0.035, size.x / 2 - 0.004, size.y / 2 - 0.004], [-0.022, size.x * 0.36, size.y * 0.34, 0.01], [-0.016, size.x * 0.16, size.y * 0.15, -0.02], [-0.015, 0.001, 0.001, -0.02]], place, 28, 6.0, 0.05)


## Topf mit Deckel oder ohne.
static func pot(geo: Geo, at: Vector3, radius: float, high: float, lid: bool) -> void:
	var place := RoomParts.at(at.x, at.y, at.z)
	RoomParts.loft(geo, steel(), [[0.0, radius * 0.95, radius * 0.95], [0.01, radius, radius], [high, radius, radius], [high + 0.004, radius + 0.004, radius + 0.004], [high, radius - 0.004, radius - 0.004], [high * 0.4, radius - 0.004, radius - 0.004], [high * 0.4, 0.001, 0.001]], place, 28)
	for side: float in [-1.0, 1.0]:
		var x := side * radius
		geo.hose(steel(), 0.006, [at + Vector3(x, high * 0.8, -0.04), at + Vector3(x + side * 0.035, high * 0.82, -0.03), at + Vector3(x + side * 0.035, high * 0.82, 0.03), at + Vector3(x, high * 0.8, 0.04)], 3)
	if lid:
		RoomParts.loft(geo, steel(), [[high + 0.004, radius + 0.006, radius + 0.006], [high + 0.014, radius * 0.9, radius * 0.9], [high + 0.028, 0.02, 0.02], [high + 0.045, 0.018, 0.018], [high + 0.05, 0.03, 0.03], [high + 0.06, 0.028, 0.028], [high + 0.061, 0.001, 0.001]], place, 28)


## Unterbau aus Edelstahl mit Ablage: length breit, drawers Schubladen links.
static func worktop(length: float, drawers := 0, deep := 0.7) -> Geo:
	var geo := Geo.new()
	var mat := steel()
	geo.box(mat, Vector3(length, 0.04, deep), Vector3(0, WORKTOP - 0.02, deep / 2), Vector3.ZERO, 0.008)
	geo.box(mat, Vector3(length, 0.09, 0.015), Vector3(0, WORKTOP + 0.045, 0.008), Vector3.ZERO, 0.003)
	geo.box(mat, Vector3(length - 0.08, 0.025, deep - 0.1), Vector3(0, 0.24, deep / 2), Vector3.ZERO, 0.004)
	var legs := maxi(int(length / 1.3), 1)
	for i in legs + 1:
		var x := lerpf(-length / 2 + 0.05, length / 2 - 0.05, float(i) / legs)
		for z: float in [0.06, deep - 0.06]:
			geo.box(mat, Vector3(0.04, 0.84, 0.04), Vector3(x, 0.45, z), Vector3.ZERO, 0.004)
			geo.cylinder(RoomParts.dark(), 0.022, 0.04, Vector3(x, 0.02, z), Vector3.ZERO, -1.0, 10)
	for i in drawers:
		var y := 0.76 - i * 0.17
		geo.box(mat, Vector3(0.46, 0.155, deep - 0.08), Vector3(-length / 2 + 0.32, y, deep / 2 + 0.01), Vector3.ZERO, 0.004)
		geo.box(RoomParts.dark(), Vector3(0.36, 0.016, 0.004), Vector3(-length / 2 + 0.32, y + 0.06, deep - 0.027))
	return geo


## Herd mit sechs Flammen und Backofen.
static func stove() -> Geo:
	var geo := Geo.new()
	var mat := steel()
	var dark := RoomParts.dark()
	const WIDE := 1.2
	geo.box(mat, Vector3(WIDE, 0.78, 0.72), Vector3(0, 0.49, 0.37), Vector3.ZERO, 0.008)
	geo.box(dark, Vector3(WIDE - 0.06, 0.09, 0.64), Vector3(0, 0.045, 0.35))
	geo.box(dark, Vector3(WIDE - 0.03, 0.012, 0.68), Vector3(0, 0.884, 0.37), Vector3.ZERO, 0.004)
	geo.box(mat, Vector3(WIDE, 0.16, 0.03), Vector3(0, 0.95, 0.015), Vector3.ZERO, 0.004)
	var iron := Geo.material(Color(0.035, 0.035, 0.038), 0.75, 0.3)
	for i in 6:
		var at := Vector3((i % 3 - 1) * 0.39, 0.89, 0.2 + (i / 3) * 0.33)
		geo.cylinder(iron, 0.055, 0.02, at + Vector3.UP * 0.01, Vector3.ZERO, 0.045, 20)
		geo.cylinder(steel(), 0.03, 0.008, at + Vector3.UP * 0.024, Vector3.ZERO, -1.0, 16)
		for side: float in [-1.0, 1.0]:
			geo.box(iron, Vector3(0.36, 0.014, 0.014), at + Vector3(0, 0.043, side * 0.145), Vector3.ZERO, 0.004)
			geo.box(iron, Vector3(0.014, 0.014, 0.3), at + Vector3(side * 0.172, 0.043, 0), Vector3.ZERO, 0.004)
			geo.box(iron, Vector3(0.11, 0.014, 0.014), at + Vector3(side * 0.115, 0.043, 0), Vector3.ZERO, 0.004)
			geo.box(iron, Vector3(0.014, 0.014, 0.09), at + Vector3(0, 0.043, side * 0.1), Vector3.ZERO, 0.004)
			geo.box(iron, Vector3(0.014, 0.036, 0.014), at + Vector3(side * 0.172, 0.02, side * 0.145))
	# Blende mit Knebeln
	for i in 7:
		var x := -0.48 + i * 0.16
		geo.cylinder(dark, 0.026, 0.02, Vector3(x, 0.8, 0.738), Vector3(90, 0, 0), -1.0, 18)
		geo.box(dark, Vector3(0.011, 0.046, 0.018), Vector3(x, 0.8, 0.752), Vector3(0, 0, [0, 40, 0, 0, -60, 0, 0][i]), 0.003)
		geo.box(RoomParts.white(), Vector3(0.003, 0.012, 0.001), Vector3(x, 0.833, 0.7305))
	geo.box(mat, Vector3(0.8, 0.52, 0.02), Vector3(-0.17, 0.42, 0.738), Vector3.ZERO, 0.006)
	geo.box(Geo.material(Color(0.03, 0.025, 0.02), 0.08), Vector3(0.56, 0.26, 0.004), Vector3(-0.17, 0.42, 0.749), Vector3.ZERO, 0.002)
	geo.rod(mat, 0.011, Vector3(-0.52, 0.63, 0.785), Vector3(0.18, 0.63, 0.785), 10)
	for x: float in [-0.5, 0.16]:
		geo.rod(mat, 0.008, Vector3(x, 0.63, 0.745), Vector3(x, 0.63, 0.785), 8)
	geo.box(mat, Vector3(0.32, 0.52, 0.02), Vector3(0.41, 0.42, 0.738), Vector3.ZERO, 0.006)
	geo.rod(mat, 0.009, Vector3(0.29, 0.3, 0.77), Vector3(0.29, 0.55, 0.77), 8)
	pot(geo, Vector3(-0.39, 0.94, 0.2), 0.16, 0.24, true)
	pot(geo, Vector3(0.39, 0.94, 0.53), 0.12, 0.13, false)
	geo.cylinder(Geo.material(Color(0.55, 0.16, 0.05), 0.35), 0.115, 0.004, Vector3(0.39, 1.03, 0.53), Vector3.ZERO, -1.0, 24)
	# Pfanne
	RoomParts.loft(geo, iron, [[0.0, 0.11, 0.11], [0.045, 0.145, 0.145], [0.048, 0.145, 0.145], [0.008, 0.108, 0.108], [0.007, 0.001, 0.001]], RoomParts.at(0, 0.94, 0.53), 28)
	geo.box(iron, Vector3(0.028, 0.012, 0.22), Vector3(0, 0.985, 0.77), Vector3(-6, 0, 0), 0.005)
	return geo


## Dunstabzug, Unterkante bei Höhe 0, hängt an der Wand.
static func hood(length: float) -> Geo:
	var geo := Geo.new()
	var mat := steel()
	geo.hull(mat, PackedVector2Array([Vector2(0, 0), Vector2(0.95, 0), Vector2(0.95, 0.12), Vector2(0.45, 0.5), Vector2(0, 0.5)]), length, Vector3(0, 0, 0), 0.01, 0.01)
	return geo


## Spülmaschine mit hochgeschobener Haube, daneben Körbe.
static func dishwasher() -> Geo:
	var geo := Geo.new()
	var mat := steel()
	geo.box(mat, Vector3(0.64, 0.74, 0.68), Vector3(0, 0.45, 0.36), Vector3.ZERO, 0.006)
	for x: float in [-0.29, 0.29]:
		for z: float in [0.06, 0.66]:
			geo.cylinder(RoomParts.dark(), 0.022, 0.09, Vector3(x, 0.045, z), Vector3.ZERO, -1.0, 10)
	geo.box(RoomParts.dark(), Vector3(0.58, 0.02, 0.6), Vector3(0, 0.83, 0.37))
	for x: float in [-0.3, 0.3]:
		geo.box(mat, Vector3(0.04, 0.95, 0.04), Vector3(x, 1.28, 0.05), Vector3.ZERO, 0.004)
	# Haube oben
	geo.box(mat, Vector3(0.64, 0.02, 0.64), Vector3(0, 1.83, 0.38), Vector3.ZERO, 0.004)
	for x: float in [-0.31, 0.31]:
		geo.box(mat, Vector3(0.018, 0.42, 0.64), Vector3(x, 1.62, 0.38), Vector3.ZERO, 0.004)
	for z: float in [0.07, 0.69]:
		geo.box(mat, Vector3(0.62, 0.42, 0.018), Vector3(0, 1.62, z), Vector3.ZERO, 0.004)
	geo.hose(mat, 0.012, [Vector3(-0.36, 1.5, 0.1), Vector3(-0.36, 1.48, 0.8), Vector3(0.36, 1.48, 0.8), Vector3(0.36, 1.5, 0.1)], 4)
	geo.box(RoomParts.dark(), Vector3(0.24, 0.06, 0.006), Vector3(0.14, 0.76, 0.7015), Vector3.ZERO, 0.002)
	for i in 3:
		geo.cylinder(Geo.material([Color(0.2, 0.7, 0.3), Color(0.8, 0.8, 0.8), Color(0.8, 0.8, 0.8)][i], 0.4, 0.0, 1.0 if i == 0 else 0.0), 0.009, 0.004, Vector3(0.07 + i * 0.06, 0.76, 0.706), Vector3(90, 0, 0), -1.0, 12)
	rack(geo, Vector3(0, 0.845, 0.38), true)
	return geo


## Spülkorb mit Tellern oder Gläsern.
static func rack(geo: Geo, at: Vector3, plates: bool) -> void:
	var mat := Geo.material(Color(0.14, 0.3, 0.5), 0.6)
	for side: float in [-1.0, 1.0]:
		for y: float in [0.01, 0.09]:
			geo.box(mat, Vector3(0.5, 0.014, 0.012), at + Vector3(0, y, side * 0.244), Vector3.ZERO, 0.003)
			geo.box(mat, Vector3(0.012, 0.014, 0.5), at + Vector3(side * 0.244, y, 0), Vector3.ZERO, 0.003)
	for i in 7:
		geo.box(mat, Vector3(0.5, 0.008, 0.008), at + Vector3(0, 0.005, -0.21 + i * 0.07))
		geo.box(mat, Vector3(0.012, 0.08, 0.012), at + Vector3(-0.244, 0.05, -0.21 + i * 0.07))
		geo.box(mat, Vector3(0.012, 0.08, 0.012), at + Vector3(0.244, 0.05, -0.21 + i * 0.07))
	if plates:
		for i in 9:
			geo.cylinder(plate_white(), 0.12, 0.012, at + Vector3(-0.2 + i * 0.05, 0.13, 0.02), Vector3(0, 0, 78), 0.075, 24)
	else:
		for i in 16:
			RoomParts.loft(geo, Entrance.clear_glass(), [[0.0, 0.034, 0.034], [0.11, 0.027, 0.027], [0.112, 0.001, 0.001]], RoomParts.at(at.x - 0.17 + (i % 4) * 0.113, at.y + 0.012, at.z - 0.17 + (i / 4) * 0.113), 14)


## Doppelspüle im Arbeitstisch mit Geschirrbrause.
static func wash_table(length: float) -> Geo:
	var geo := Geo.new()
	var mat := steel()
	var dark := Geo.material(Color(0.3, 0.31, 0.32), 0.4, 0.7)
	# Platte um die Becken herum
	geo.box(mat, Vector3(length, 0.04, 0.12), Vector3(0, WORKTOP - 0.02, 0.06), Vector3.ZERO, 0.004)
	geo.box(mat, Vector3(length, 0.04, 0.08), Vector3(0, WORKTOP - 0.02, 0.66), Vector3.ZERO, 0.008)
	geo.box(mat, Vector3(length, 0.09, 0.015), Vector3(0, WORKTOP + 0.045, 0.008), Vector3.ZERO, 0.003)
	geo.box(mat, Vector3(0.06, 0.04, 0.5), Vector3(0, WORKTOP - 0.02, 0.37))
	for side: float in [-1.0, 1.0]:
		geo.box(mat, Vector3(length / 2 - 0.53, 0.04, 0.5), Vector3(side * (length / 2 + 0.53) / 2, WORKTOP - 0.02, 0.37))
		# Becken: vier Wände und ein Boden
		var x := side * 0.28
		geo.box(dark, Vector3(0.5, 0.01, 0.5), Vector3(x, 0.6, 0.37))
		for z: float in [0.12, 0.62]:
			geo.box(mat, Vector3(0.5, 0.3, 0.01), Vector3(x, 0.75, z))
		for off: float in [-0.25, 0.25]:
			geo.box(mat, Vector3(0.01, 0.3, 0.5), Vector3(x + off, 0.75, 0.37))
		geo.cylinder(RoomParts.dark(), 0.03, 0.006, Vector3(x, 0.607, 0.37), Vector3.ZERO, -1.0, 16)
	for x: float in [-length / 2 + 0.05, length / 2 - 0.05]:
		for z: float in [0.06, 0.64]:
			geo.box(mat, Vector3(0.04, 0.88, 0.04), Vector3(x, 0.44, z), Vector3.ZERO, 0.004)
	geo.box(mat, Vector3(length - 0.08, 0.025, 0.58), Vector3(0, 0.24, 0.35), Vector3.ZERO, 0.004)
	# Brause an der Feder
	geo.cylinder(mat, 0.02, 0.62, Vector3(0, 1.22, 0.07), Vector3.ZERO, -1.0, 12)
	geo.hose(mat, 0.015, [Vector3(0, 1.5, 0.07), Vector3(0, 1.72, 0.12), Vector3(0, 1.72, 0.3), Vector3(0.02, 1.45, 0.36), Vector3(0.02, 1.25, 0.36)], 7)
	for i in 12:
		geo.ring(mat, 0.018, 0.003, Vector3(0.02, 1.27 + i * 0.016, 0.36))
	geo.cylinder(RoomParts.dark(), 0.024, 0.09, Vector3(0.02, 1.21, 0.36), Vector3.ZERO, 0.032, 16)
	for side: float in [-1.0, 1.0]:
		geo.cylinder(Geo.paint(Color(0.7, 0.1, 0.08) if side < 0.0 else Color(0.1, 0.3, 0.65)), 0.018, 0.02, Vector3(side * 0.07, 0.96, 0.09), Vector3.ZERO, -1.0, 12)
		geo.box(mat, Vector3(0.05, 0.01, 0.014), Vector3(side * 0.095, 0.975, 0.09), Vector3.ZERO, 0.003)
	pot(geo, Vector3(0.28, 0.61, 0.4), 0.17, 0.2, false)
	geo.box(Geo.material(Color(0.9, 0.75, 0.1), 0.95), Vector3(0.1, 0.035, 0.065), Vector3(-0.03, 0.917, 0.655), Vector3(0, 14, 0), 0.006)
	return geo


## Heißluftofen auf Untergestell, Bleche drin.
static func oven() -> Geo:
	var geo := Geo.new()
	var mat := steel()
	const WIDE := 0.85
	for x: float in [-0.38, 0.38]:
		for z: float in [0.06, 0.7]:
			geo.box(mat, Vector3(0.04, 0.7, 0.04), Vector3(x, 0.35, z), Vector3.ZERO, 0.004)
	for i in 4:
		geo.box(mat, Vector3(0.7, 0.012, 0.6), Vector3(0, 0.16 + i * 0.13, 0.38), Vector3.ZERO, 0.003)
	geo.box(mat, Vector3(WIDE, 0.92, 0.72), Vector3(0, 1.17, 0.37), Vector3.ZERO, 0.01)
	geo.box(Geo.material(Color(0.03, 0.025, 0.02), 0.06), Vector3(0.56, 0.76, 0.01), Vector3(-0.1, 1.17, 0.735), Vector3.ZERO, 0.004)
	geo.box(Geo.material(Color(1.0, 0.6, 0.2), 0.5, 0.0, 0.7), Vector3(0.012, 0.5, 0.002), Vector3(-0.33, 1.17, 0.7405))
	for i in 5:
		geo.box(Geo.material(Color(0.2, 0.17, 0.14), 0.4), Vector3(0.48, 0.006, 0.002), Vector3(-0.09, 0.92 + i * 0.125, 0.7405))
	geo.box(RoomParts.dark(), Vector3(0.2, 0.84, 0.008), Vector3(0.3, 1.17, 0.733), Vector3.ZERO, 0.003)
	geo.box(Geo.material(Color(0.9, 0.3, 0.1), 0.4, 0.0, 1.6), Vector3(0.11, 0.035, 0.002), Vector3(0.3, 1.5, 0.738))
	for y: float in [1.35, 1.2]:
		geo.cylinder(mat, 0.032, 0.025, Vector3(0.3, y, 0.745), Vector3(90, 0, 0), -1.0, 18)
	geo.rod(mat, 0.012, Vector3(0.17, 0.85, 0.79), Vector3(0.17, 1.48, 0.79), 10)
	for y: float in [0.9, 1.43]:
		geo.rod(mat, 0.009, Vector3(0.17, y, 0.735), Vector3(0.17, y, 0.79), 8)
	return geo


## Leiste mit Kellen, Sieb und Pfannen, Mitte bei Höhe 0.
static func tool_rail(length: float) -> Geo:
	var geo := Geo.new()
	var mat := steel()
	geo.rod(mat, 0.009, Vector3(-length / 2, 0, 0.06), Vector3(length / 2, 0, 0.06), 10)
	for x: float in [-length / 2 + 0.05, length / 2 - 0.05]:
		geo.rod(mat, 0.008, Vector3(x, 0, 0), Vector3(x, 0, 0.06), 8)
	var count := int(length / 0.14)
	for i in count:
		var x := -length / 2 + 0.12 + i * 0.14
		geo.hose(mat, 0.0025, [Vector3(x, -0.03, 0.06), Vector3(x, 0.013, 0.06), Vector3(x, 0.013, 0.075), Vector3(x, -0.035, 0.078)], 3)
		var swing := Vector3(0, 0, sin(i * 4.0) * 3.0)
		var hang := RoomParts.at(x, -0.035, 0.078, swing)
		var tall := 0.24 + 0.04 * (i % 3)
		geo.box(mat, Vector3(0.017, tall, 0.004), hang * Vector3(0, -tall / 2, 0), swing, 0.0015)
		match i % 4:
			0:
				RoomParts.loft(geo, mat, [[0.0, 0.01, 0.01], [0.006, 0.035, 0.035], [0.035, 0.05, 0.05], [0.036, 0.047, 0.047], [0.01, 0.033, 0.033]], hang * RoomParts.at(0, -tall - 0.03, 0.03), 18)
			1:
				geo.box(mat, Vector3(0.08, 0.11, 0.003), hang * Vector3(0, -tall - 0.05, 0), swing, 0.001)
			2:
				geo.cylinder(mat, 0.055, 0.006, hang * Vector3(0, -tall - 0.05, 0), Vector3(90, 0, swing.z), -1.0, 24)
			3:
				for k in 5:
					var out := (k - 2) * 0.014
					geo.hose(mat, 0.0018, [hang * Vector3(0, -tall, 0), hang * Vector3(out * 1.6, -tall - 0.06, 0), hang * Vector3(out, -tall - 0.12, 0)] as Array[Vector3], 3)
	return geo


## Bunte Schneidbretter im Ständer und eins mit Messer davor.
static func boards() -> Geo:
	var geo := Geo.new()
	var tones: Array[Color] = [Color(0.8, 0.15, 0.12), Color(0.15, 0.55, 0.25), Color(0.15, 0.35, 0.7), Color(0.9, 0.75, 0.15), Color(0.92, 0.92, 0.9)]
	for i in 4:
		geo.box(Geo.material(tones[i], 0.7), Vector3(0.012, 0.28, 0.38), Vector3(-0.3 + i * 0.035, 0.15, 0.25), Vector3(0, 0, -3), 0.004)
	geo.box(steel(), Vector3(0.17, 0.03, 0.2), Vector3(-0.247, 0.015, 0.25), Vector3.ZERO, 0.004)
	geo.box(Geo.material(tones[1], 0.7), Vector3(0.44, 0.014, 0.3), Vector3(0.12, 0.007, 0.38), Vector3(0, 6, 0), 0.004)
	geo.box(steel(), Vector3(0.2, 0.0015, 0.036), Vector3(0.18, 0.016, 0.46), Vector3(0, 14, 0))
	geo.box(RoomParts.dark(), Vector3(0.11, 0.016, 0.022), Vector3(0.33, 0.021, 0.423), Vector3(0, 14, 0), 0.005)
	var greens := [Color(0.85, 0.35, 0.05), Color(0.7, 0.08, 0.05), Color(0.15, 0.4, 0.1)]
	for i in 3:
		RoomParts.loft(geo, Geo.material(greens[i], 0.35), [[0.0, 0.012, 0.012], [0.012, 0.033, 0.033], [0.035, 0.038, 0.038], [0.06, 0.026, 0.026], [0.066, 0.001, 0.001]], RoomParts.at(0.0 + i * 0.085, 0.014, 0.31 + (i % 2) * 0.03), 18)
	return geo


## Theke der Ausgabe: außen (+Z) Tablettrutsche und Hustenschutz, innen (-Z) Behälter. Steht um ihre Mitte.
static func counter(length: float) -> Geo:
	var geo := Geo.new()
	var mat := steel()
	var front := Wear.lacquer(Color(0.55, 0.13, 0.08), 0.3)
	geo.box(mat, Vector3(length, 0.04, 0.8), Vector3(0, 0.98, 0), Vector3.ZERO, 0.008)
	geo.box(mat, Vector3(length - 0.06, 0.9, 0.5), Vector3(0, 0.5, -0.05))
	var panels := maxi(int(length / 0.95), 1)
	for i in panels:
		geo.box(front, Vector3(length / panels - 0.012, 0.78, 0.018), Vector3(-length / 2 + (i + 0.5) * length / panels, 0.52, 0.215), Vector3.ZERO, 0.004)
	geo.box(RoomParts.dark(), Vector3(length - 0.08, 0.1, 0.46), Vector3(0, 0.05, -0.05))
	# Tablettrutsche
	for z: float in [0.47, 0.56, 0.65]:
		geo.rod(mat, 0.012, Vector3(-length / 2 + 0.02, 0.88, z), Vector3(length / 2 - 0.02, 0.88, z), 10)
	var arms := maxi(int(length / 1.2), 1)
	for i in arms + 1:
		var x := lerpf(-length / 2 + 0.12, length / 2 - 0.12, float(i) / arms)
		geo.box(mat, Vector3(0.03, 0.03, 0.46), Vector3(x, 0.855, 0.44), Vector3.ZERO, 0.004)
	# Hustenschutz auf Stützen
	for i in arms + 1:
		var x := lerpf(-length / 2 + 0.12, length / 2 - 0.12, float(i) / arms)
		geo.rod(mat, 0.011, Vector3(x, 1.0, 0.14), Vector3(x, 1.38, 0.2), 10)
	geo.box(clear(Color(0.6, 0.72, 0.74, 0.1)), Vector3(length - 0.16, 0.3, 0.008), Vector3(0, 1.3, 0.24), Vector3(-20, 0, 0))
	geo.box(clear(Color(0.6, 0.72, 0.74, 0.1)), Vector3(length - 0.16, 0.008, 0.3), Vector3(0, 1.44, 0.09))
	geo.box(mat, Vector3(length - 0.14, 0.014, 0.014), Vector3(0, 1.44, 0.24), Vector3.ZERO, 0.003)
	var foods := [Color(0.55, 0.3, 0.08), Color(0.22, 0.38, 0.1), Color(0.78, 0.64, 0.36), Color(0.62, 0.16, 0.06), Color(0, 0, 0, 0)]
	var hot := mini(int((length - 1.4) / 0.46), 5)
	for i in hot:
		pan(geo, Vector3(-length / 2 + 0.95 + i * 0.44, 1.045, -0.1), Vector2(0.4, 0.5), foods[i])
		if foods[i].a > 0.0:
			geo.rod(mat, 0.005, Vector3(-length / 2 + 0.95 + i * 0.44, 1.03, -0.15), Vector3(-length / 2 + 1.05 + i * 0.44, 1.12, -0.38), 8)
	# Tabletts, Teller, Besteck, Gläser
	var tray := Geo.material(Color(0.5, 0.24, 0.12), 0.6)
	for i in 11:
		geo.box(tray, Vector3(0.44, 0.01, 0.32), Vector3(-length / 2 + 0.36, 1.006 + i * 0.014, -0.05), Vector3(0, sin(i * 5.0) * 2.0, 0), 0.004)
	for stack in 2:
		for i in 9 - stack * 3:
			RoomParts.loft(geo, plate_white(), [[0.0, 0.07, 0.07], [0.006, 0.12, 0.12], [0.012, 0.13, 0.13], [0.009, 0.115, 0.115], [0.004, 0.001, 0.001]], RoomParts.at(length / 2 - 0.62 + stack * 0.29, 1.002 + i * 0.011, -0.16), 24)
	for i in 3:
		geo.box(RoomParts.dark(), Vector3(0.09, 0.12, 0.2), Vector3(length / 2 - 0.6 + i * 0.11, 1.06, 0.12), Vector3(8, 0, 0), 0.006)
		for k in 5:
			geo.box(mat, Vector3(0.012, 0.15, 0.003), Vector3(length / 2 - 0.62 + i * 0.11 + (k % 3) * 0.018, 1.12, 0.07 + k * 0.022), Vector3(-6 + k * 3, 20 * k, 4 - k * 2), 0.001)
	return geo


## Wärmelampe über der Ausgabe, hängt an der Decke. Aufhängung bei Höhe 0.
static func heat_lamp(drop: float) -> Geo:
	var geo := Geo.new()
	geo.rod(RoomParts.dark(), 0.004, Vector3.ZERO, Vector3(0, -drop, 0), 6)
	var shade := Geo.material(Color(0.55, 0.13, 0.08), 0.35)
	RoomParts.loft(geo, shade, [[0.0, 0.11, 0.11], [0.1, 0.08, 0.08], [0.17, 0.035, 0.035], [0.2, 0.02, 0.02], [0.201, 0.001, 0.001]], RoomParts.at(0, -drop - 0.2, 0), 24)
	geo.sphere(Geo.material(Color(1.0, 0.72, 0.4), 0.5, 0.0, 3.0), 0.045, Vector3(0, -drop - 0.17, 0), Vector3.ONE, 14)
	geo.cylinder(Geo.material(Color(0.9, 0.7, 0.45), 0.4), 0.108, 0.003, Vector3(0, -drop - 0.16, 0), Vector3.ZERO, -1.0, 24)
	return geo


## Wagen für benutzte Tabletts, count Fächer belegt.
static func tray_cart(count: int) -> Geo:
	var geo := Geo.new()
	var mat := steel()
	for x: float in [-0.27, 0.27]:
		for z: float in [0.05, 0.6]:
			geo.box(mat, Vector3(0.028, 1.5, 0.028), Vector3(x, 0.87, z), Vector3.ZERO, 0.004)
			RoomParts._castor(geo, Vector3(x, 0, z), 0.05)
		for i in 9:
			geo.box(mat, Vector3(0.022, 0.01, 0.56), Vector3(x * 0.94, 0.26 + i * 0.155, 0.325))
	geo.box(mat, Vector3(0.58, 0.02, 0.6), Vector3(0, 1.63, 0.325), Vector3.ZERO, 0.004)
	geo.box(mat, Vector3(0.58, 0.02, 0.6), Vector3(0, 0.15, 0.325), Vector3.ZERO, 0.004)
	var tray := Geo.material(Color(0.5, 0.24, 0.12), 0.6)
	for i in count:
		var level := (i * 4 + 2) % 9
		var y := 0.272 + level * 0.155
		geo.box(tray, Vector3(0.48, 0.012, 0.44), Vector3(0, y, 0.33 + 0.03 * sin(i * 3.0)), Vector3.ZERO, 0.005)
		RoomParts.loft(geo, plate_white(), [[0.0, 0.07, 0.07], [0.012, 0.12, 0.12], [0.02, 0.125, 0.125], [0.012, 0.11, 0.11], [0.008, 0.001, 0.001]], RoomParts.at(-0.08, y + 0.006, 0.36), 20)
		_leftovers(geo, Vector3(-0.08, y + 0.014, 0.36), i)
		geo.cylinder(plate_white(), 0.03, 0.08, Vector3(0.14, y + 0.045, 0.28 + 0.05 * (i % 2)), Vector3.ZERO, 0.036, 14)
		geo.box(mat, Vector3(0.012, 0.003, 0.17), Vector3(0.09, y + 0.009, 0.4), Vector3(0, 12, 0))
	StaffPrint.put(geo, "tablett", 0.16, RoomParts.at(0, 1.72, 0.32, Vector3(-12, 0, 0)))
	geo.box(RoomParts.white(), Vector3(0.38, 0.17, 0.006), Vector3(0, 1.719, 0.316), Vector3(-12, 0, 0), 0.002)
	return geo


## Was auf dem Teller blieb: verwischte Soße, ein paar Erbsen, mal eine halbe Kartoffel, mal die Serviette.
static func _leftovers(geo: Geo, at: Vector3, kind: int) -> void:
	var sauce := Geo.material(Color(0.5, 0.27, 0.1), 0.5)
	var turn := Basis(Vector3.UP, kind * 1.9)
	for part: Array in [[Vector3(-0.03, 0, 0.01), 0.03], [Vector3(-0.008, 0, 0.024), 0.022], [Vector3(0.016, 0, 0.03), 0.014], [Vector3(-0.045, 0, -0.018), 0.012]]:
		geo.cylinder(sauce, part[1], 0.0014, at + turn * part[0], Vector3.ZERO, -1.0, 10)
	for i in 3 + kind % 3:
		var spot := Vector3(0.03, 0.0045, -0.03) + Vector3(sin(i * 2.3), 0, cos(i * 2.3)) * (0.012 + i * 0.006)
		geo.box(Geo.material(Color(0.3, 0.5, 0.12), 0.5), Vector3.ONE * 0.009, at + turn * spot, Vector3.ZERO, 0.004)
	if kind % 2:
		geo.box(Geo.material(Color(0.93, 0.92, 0.88), 0.95), Vector3(0.06, 0.022, 0.05), at + turn * Vector3(0.02, 0.011, 0.02), Vector3(6, 25, -8), 0.01)
	else:
		geo.box(Geo.material(Color(0.86, 0.7, 0.3), 0.7), Vector3(0.036, 0.018, 0.028), at + turn * Vector3(-0.012, 0.009, -0.034), Vector3(0, 40, 0), 0.008)


# --- Automaten und Geräte zum Benutzen. Was sich bewegt, baut StaffThings ------------------------


const MACHINE := Vector3(0.86, 1.86, 0.78)
## Unterkante des untersten Fachs, Abstand der Fächer, Spalten und Abstand
const SHELVES := Vector2(0.62, 0.235)
const COLUMNS := 6
const COLUMN := 0.098


## Automat für Getränke oder Riegel. Hinter der Scheibe ist es hell; Ware und Klappe kommen von StaffThings.Vending.
static func vending(snacks: bool) -> Geo:
	var geo := Geo.new()
	var body := Wear.lacquer(Color(0.35, 0.09, 0.05) if snacks else Color(0.07, 0.17, 0.32), 0.3)
	var dark := RoomParts.dark()
	var front := MACHINE.z
	geo.box(body, Vector3(MACHINE.x, MACHINE.y, 0.05), Vector3(0, MACHINE.y / 2, 0.025))
	for side: float in [-1.0, 1.0]:
		geo.box(body, Vector3(0.05, MACHINE.y - 0.06, front), Vector3(side * (MACHINE.x / 2 - 0.025), MACHINE.y / 2 + 0.03, front / 2), Vector3.ZERO, 0.012)
	geo.box(body, Vector3(MACHINE.x, 0.05, front), Vector3(0, MACHINE.y - 0.025, front / 2), Vector3.ZERO, 0.012)
	geo.box(dark, Vector3(MACHINE.x - 0.06, 0.06, front - 0.08), Vector3(0, 0.03, front / 2 - 0.02))
	geo.box(body, Vector3(MACHINE.x - 0.06, 0.13, front - 0.02), Vector3(0, 0.125, front / 2), Vector3.ZERO, 0.004)
	# Innen
	var inner := Geo.material(Color(0.75, 0.77, 0.78), 0.6)
	geo.box(inner, Vector3(0.62, 1.32, 0.02), Vector3(-0.09, 1.12, 0.24))
	geo.box(inner, Vector3(0.02, 1.32, 0.5), Vector3(-0.4, 1.12, 0.5))
	geo.box(inner, Vector3(0.02, 1.32, 0.5), Vector3(0.225, 1.12, 0.5))
	geo.box(Geo.material(Color(0.95, 0.98, 1.0), 0.5, 0.0, 2.0), Vector3(0.58, 0.012, 0.04), Vector3(-0.09, 1.765, 0.68))
	for level in 5:
		var y := SHELVES.x + level * SHELVES.y
		geo.box(RoomParts.steel(), Vector3(0.61, 0.01, 0.46), Vector3(-0.09, y, 0.49))
		geo.box(RoomParts.white(), Vector3(0.61, 0.028, 0.008), Vector3(-0.09, y - 0.004, 0.722))
		for i in COLUMNS:
			geo.box(dark, Vector3(0.022, 0.014, 0.002), Vector3(column(i), y - 0.004, 0.7275))
			for ring in 3 if snacks else 0:
				geo.ring(RoomParts.steel(), 0.036, 0.002, Vector3(column(i), y + 0.045, 0.69 - ring * 0.07), Vector3(90, 0, 0))
	# Rahmen, Scheibe, Entnahme
	geo.box(dark, Vector3(0.035, 1.4, 0.03), Vector3(-0.395, 1.12, front - 0.02), Vector3.ZERO, 0.004)
	geo.box(dark, Vector3(0.035, 1.4, 0.03), Vector3(0.215, 1.12, front - 0.02), Vector3.ZERO, 0.004)
	for y: float in [0.44, 1.8]:
		geo.box(dark, Vector3(0.64, 0.05, 0.03), Vector3(-0.09, y, front - 0.02), Vector3.ZERO, 0.004)
	geo.box(clear(Color(0.35, 0.42, 0.44, 0.07)), Vector3(0.58, 1.32, 0.006), Vector3(-0.09, 1.12, front - 0.016))
	geo.box(dark, Vector3(0.64, 0.24, 0.02), Vector3(-0.09, 0.3, 0.5))
	geo.box(body, Vector3(0.64, 0.04, 0.03), Vector3(-0.09, 0.2, front - 0.02), Vector3.ZERO, 0.004)
	for x: float in [-0.39, 0.21]:
		geo.box(body, Vector3(0.04, 0.24, 0.03), Vector3(x, 0.32, front - 0.02), Vector3.ZERO, 0.004)
	# Bedienfeld
	geo.box(body, Vector3(0.17, 1.62, 0.06), Vector3(0.315, 1.0, front - 0.03), Vector3.ZERO, 0.008)
	geo.box(dark, Vector3(0.13, 0.5, 0.008), Vector3(0.315, 1.28, front + 0.002), Vector3.ZERO, 0.003)
	geo.box(Geo.material(Color(0.25, 0.9, 0.55), 0.3, 0.0, 1.4), Vector3(0.09, 0.026, 0.002), Vector3(0.315, 1.485, front + 0.0065))
	for i in 12:
		geo.box(RoomParts.steel(), Vector3(0.024, 0.02, 0.006), Vector3(0.282 + (i % 3) * 0.033, 1.42 - (i / 3) * 0.03, front + 0.008), Vector3.ZERO, 0.003)
	geo.box(RoomParts.steel(), Vector3(0.07, 0.045, 0.012), Vector3(0.315, 1.24, front + 0.008), Vector3.ZERO, 0.003)
	geo.box(dark, Vector3(0.004, 0.028, 0.002), Vector3(0.315, 1.24, front + 0.0148))
	geo.box(RoomParts.steel(), Vector3(0.09, 0.014, 0.01), Vector3(0.315, 1.17, front + 0.008), Vector3.ZERO, 0.003)
	geo.box(RoomParts.steel(), Vector3(0.09, 0.1, 0.012), Vector3(0.315, 0.62, front + 0.002), Vector3.ZERO, 0.004)
	geo.box(dark, Vector3(0.07, 0.07, 0.003), Vector3(0.315, 0.62, front + 0.008))
	StaffPrint.put(geo, "hunger" if snacks else "durst", 0.15, RoomParts.at(-0.09, 0.0, front) * RoomParts.at(0, 1.72, 0.0065), true)
	geo.box(dark, Vector3(0.56, 0.16, 0.012), Vector3(-0.09, 1.72, front))
	return geo


static func column(i: int) -> float:
	return -0.09 + (i - (COLUMNS - 1) / 2.0) * COLUMN


## Eine Flasche, eine Dose oder ein Riegel, steht bei Höhe 0.
static func ware(snacks: bool, kind: int) -> Geo:
	var geo := Geo.new()
	var tones: Array[Color] = [Color(0.75, 0.1, 0.06), Color(0.1, 0.4, 0.65), Color(0.9, 0.6, 0.08), Color(0.12, 0.48, 0.22), Color(0.5, 0.2, 0.5)]
	var tone := tones[kind % 5]
	if snacks:
		var foil := Geo.material(tone, 0.3, 0.2)
		geo.box(foil, Vector3(0.07, 0.12, 0.022), Vector3(0, 0.07, 0), Vector3.ZERO, 0.009)
		for y: float in [0.006, 0.134]:
			geo.box(foil, Vector3(0.07, 0.012, 0.003), Vector3(0, y, 0))
		geo.box(Geo.material(Color(0.95, 0.93, 0.85), 0.5), Vector3(0.05, 0.03, 0.001), Vector3(0, 0.075, 0.0115), Vector3(0, 0, 8))
	elif kind % 2 == 0:
		RoomParts.loft(geo, Geo.material(tone, 0.12), [[0.0, 0.027, 0.027], [0.01, 0.031, 0.031], [0.13, 0.031, 0.031], [0.17, 0.013, 0.013], [0.19, 0.012, 0.012]], Transform3D.IDENTITY, 16)
		geo.cylinder(Geo.material(Color(0.93, 0.93, 0.9), 0.5), 0.0316, 0.05, Vector3(0, 0.075, 0), Vector3.ZERO, -1.0, 16)
		geo.cylinder(RoomParts.white(), 0.0145, 0.018, Vector3(0, 0.196, 0), Vector3.ZERO, -1.0, 14)
	else:
		RoomParts.loft(geo, Geo.material(tone, 0.25, 0.4), [[0.0, 0.024, 0.024], [0.008, 0.031, 0.031], [0.112, 0.031, 0.031], [0.122, 0.026, 0.026]], Transform3D.IDENTITY, 16)
		geo.cylinder(RoomParts.steel(), 0.026, 0.002, Vector3(0, 0.122, 0), Vector3.ZERO, -1.0, 16)
		geo.cylinder(Geo.material(Color(0.93, 0.93, 0.9), 0.5), 0.0313, 0.022, Vector3(0, 0.07, 0), Vector3.ZERO, -1.0, 16)
	return geo


## Unterschrank für die Kaffeemaschine mit Tassen, Zucker und Kaffeerändern.
static func coffee_counter(length: float) -> Geo:
	var geo := Geo.new()
	var body := OfficeParts.pale_wood()
	geo.box(body, Vector3(length, 0.78, 0.52), Vector3(0, 0.48, 0.27), Vector3.ZERO, 0.004)
	geo.box(RoomParts.dark(), Vector3(length - 0.04, 0.09, 0.46), Vector3(0, 0.045, 0.24))
	geo.box(Geo.textured("concrete", Color(0.3, 0.3, 0.31), 1.2, 0.45), Vector3(length + 0.02, 0.035, 0.58), Vector3(0, 0.887, 0.29), Vector3.ZERO, 0.006)
	var doors := maxi(int(length / 0.5), 1)
	for i in doors:
		var x := -length / 2 + (i + 0.5) * length / doors
		geo.box(body, Vector3(length / doors - 0.008, 0.74, 0.018), Vector3(x, 0.48, 0.537), Vector3.ZERO, 0.003)
		geo.box(RoomParts.steel(), Vector3(0.012, 0.13, 0.018), Vector3(x + (0.16 if i % 2 == 0 else -0.16), 0.72, 0.555), Vector3.ZERO, 0.004)
	# Tassen auf dem Kopf, Zucker, Löffelglas, Filtertüte
	var from := length / 2 - 0.12
	for i in 5:
		RoomParts.loft(geo, plate_white(), [[0.0, 0.038, 0.038], [0.08, 0.036, 0.036], [0.086, 0.03, 0.03], [0.086, 0.001, 0.001]], RoomParts.at(from - (i % 3) * 0.09, 0.905, 0.14 + (i / 3) * 0.1), 16)
	geo.cylinder(Entrance.clear_glass(), 0.04, 0.12, Vector3(from - 0.29, 0.965, 0.14), Vector3.ZERO, -1.0, 18)
	geo.cylinder(Geo.material(Color(0.95, 0.94, 0.9), 0.9), 0.036, 0.07, Vector3(from - 0.29, 0.942, 0.14), Vector3.ZERO, -1.0, 18)
	geo.cylinder(RoomParts.steel(), 0.042, 0.012, Vector3(from - 0.29, 1.03, 0.14), Vector3.ZERO, -1.0, 18)
	geo.sheet(Rooms.stain(Color(0.12, 0.06, 0.02), 0.55), Vector2(0.24, 0.2), Vector3(from - 0.2, 0.9052, 0.4), Vector3(-90, 0, 0))
	return geo


## Kaffeevollautomat, steht auf Höhe 0. Tasse und Strahl kommen von StaffThings.Coffee.
static func coffee_machine() -> Geo:
	var geo := Geo.new()
	var shell := Geo.material(Color(0.09, 0.09, 0.095), 0.3)
	var trim := RoomParts.steel()
	geo.box(shell, Vector3(0.32, 0.46, 0.28), Vector3(0, 0.24, 0.17), Vector3.ZERO, 0.012)
	geo.box(shell, Vector3(0.32, 0.2, 0.16), Vector3(0, 0.37, 0.36), Vector3.ZERO, 0.014)
	geo.box(trim, Vector3(0.3, 0.04, 0.17), Vector3(0, 0.03, 0.385), Vector3.ZERO, 0.006)
	geo.box(RoomParts.dark(), Vector3(0.26, 0.003, 0.13), Vector3(0, 0.0515, 0.385))
	for i in 9:
		geo.box(trim, Vector3(0.006, 0.003, 0.13), Vector3(-0.12 + i * 0.03, 0.0535, 0.385))
	geo.box(trim, Vector3(0.09, 0.05, 0.06), Vector3(0, 0.255, 0.39), Vector3.ZERO, 0.008)
	for x: float in [-0.018, 0.018]:
		geo.cylinder(trim, 0.007, 0.03, Vector3(x, 0.22, 0.39), Vector3.ZERO, 0.005, 12)
	StaffPrint.put(geo, "kaffee_schirm", 0.075, RoomParts.at(0, 0.41, 0.4415), true)
	# Bohnen und Wassertank
	geo.box(clear(Color(0.35, 0.36, 0.37, 0.45)), Vector3(0.24, 0.09, 0.18), Vector3(0, 0.515, 0.15), Vector3.ZERO, 0.012)
	geo.box(Geo.material(Color(0.12, 0.06, 0.03), 0.6), Vector3(0.22, 0.045, 0.16), Vector3(0, 0.495, 0.15), Vector3.ZERO, 0.004)
	geo.box(shell, Vector3(0.25, 0.012, 0.19), Vector3(0, 0.566, 0.15), Vector3.ZERO, 0.004)
	return geo


## Wasserspender mit großer Flasche. Hebel, Becher und Blasen kommen von StaffThings.Cooler.
static func cooler() -> Geo:
	var geo := Geo.new()
	var shell := Geo.material(Color(0.86, 0.87, 0.86), 0.35)
	geo.box(shell, Vector3(0.32, 0.72, 0.32), Vector3(0, 0.38, 0.17), Vector3.ZERO, 0.02)
	geo.box(shell, Vector3(0.32, 0.12, 0.32), Vector3(0, 1.0, 0.17), Vector3.ZERO, 0.02)
	geo.box(shell, Vector3(0.32, 0.24, 0.14), Vector3(0, 0.85, 0.08))
	for side: float in [-1.0, 1.0]:
		geo.box(shell, Vector3(0.025, 0.24, 0.3), Vector3(side * 0.1475, 0.85, 0.165), Vector3.ZERO, 0.004)
	geo.box(RoomParts.dark(), Vector3(0.24, 0.012, 0.14), Vector3(0, 0.744, 0.24), Vector3.ZERO, 0.004)
	geo.box(RoomParts.dark(), Vector3(0.26, 0.2, 0.004), Vector3(0, 0.85, 0.152))
	for side: float in [-1.0, 1.0]:
		geo.cylinder(shell, 0.014, 0.05, Vector3(side * 0.06, 0.925, 0.215), Vector3.ZERO, 0.01, 12)
	RoomParts.loft(geo, bottle_blue(), [[1.05, 0.03, 0.03], [1.07, 0.05, 0.05], [1.12, 0.12, 0.12], [1.16, 0.135, 0.135], [1.26, 0.135, 0.135], [1.27, 0.13, 0.13], [1.28, 0.135, 0.135], [1.4, 0.135, 0.135], [1.43, 0.12, 0.12], [1.435, 0.001, 0.001]], RoomParts.at(0, 0, 0.17), 28)
	geo.cylinder(clear(Color(0.4, 0.65, 0.8, 0.5)), 0.13, 0.2, Vector3(0, 1.24, 0.17), Vector3.ZERO, -1.0, 24)
	# Becherspender an der Seite
	geo.cylinder(RoomParts.steel(), 0.037, 0.3, Vector3(0.2, 0.8, 0.17), Vector3.ZERO, -1.0, 18)
	geo.cylinder(plate_white(), 0.034, 0.07, Vector3(0.2, 0.63, 0.17), Vector3.ZERO, 0.036, 18)
	return geo


static func bottle_blue() -> Material:
	return clear(Color(0.35, 0.6, 0.8, 0.32))


static func microwave() -> Geo:
	var geo := Geo.new()
	geo.box(Geo.material(Color(0.8, 0.81, 0.8), 0.4), Vector3(0.5, 0.29, 0.34), Vector3(0, 0.155, 0.19), Vector3.ZERO, 0.008)
	geo.box(RoomParts.dark(), Vector3(0.37, 0.27, 0.012), Vector3(-0.06, 0.155, 0.364), Vector3.ZERO, 0.005)
	geo.rod(RoomParts.steel(), 0.007, Vector3(0.105, 0.06, 0.39), Vector3(0.105, 0.25, 0.39), 8)
	geo.box(RoomParts.dark(), Vector3(0.1, 0.25, 0.004), Vector3(0.188, 0.155, 0.361))
	for i in 9:
		geo.box(RoomParts.white(), Vector3(0.02, 0.014, 0.003), Vector3(0.162 + (i % 3) * 0.026, 0.17 - (i / 3) * 0.024, 0.364), Vector3.ZERO, 0.002)
	return geo


## Drei Tonnen nebeneinander zum Trennen.
static func sorting_bins() -> Geo:
	var geo := Geo.new()
	for i in 3:
		var x := (i - 1) * 0.42
		var tone: Color = [Color(0.85, 0.65, 0.05), Color(0.1, 0.3, 0.6), Color(0.25, 0.26, 0.27)][i]
		RoomParts.loft(geo, Geo.material(Color(0.42, 0.43, 0.44), 0.6), [[0.0, 0.16, 0.15], [0.01, 0.17, 0.16], [0.66, 0.195, 0.185], [0.67, 0.001, 0.001]], RoomParts.at(x, 0, 0.22), 28, 6.0)
		RoomParts.loft(geo, Geo.material(tone, 0.5), [[0.65, 0.2, 0.19], [0.69, 0.2, 0.19], [0.75, 0.17, 0.15, -0.02], [0.755, 0.001, 0.001, -0.02]], RoomParts.at(x, 0, 0.22), 28, 6.0)
		geo.box(RoomParts.dark(), Vector3(0.22, 0.08, 0.02), Vector3(x, 0.72, 0.385), Vector3(-24, 0, 0), 0.004)
		geo.box(Geo.material(tone, 0.5), Vector3(0.12, 0.12, 0.002), Vector3(x, 0.45, 0.396), Vector3(-2, 0, 0))
	return geo


# --- Unter dem Chefbüro -------------------------------------------------------------------------


## Ladegerät für die Ameisen an der Wand, mit aufgewickeltem Kabel.
static func charger(busy: bool) -> Geo:
	var geo := Geo.new()
	var body := Wear.lacquer(Color(0.13, 0.32, 0.42), 0.4)
	geo.box(body, Vector3(0.44, 0.62, 0.24), Vector3(0, 1.25, 0.13), Vector3.ZERO, 0.01)
	for i in 6:
		geo.box(RoomParts.dark(), Vector3(0.3, 0.01, 0.003), Vector3(0, 1.02 + i * 0.024, 0.2515))
	geo.box(RoomParts.dark(), Vector3(0.2, 0.09, 0.004), Vector3(0, 1.43, 0.251), Vector3.ZERO, 0.001)
	var lamp := Color(1.0, 0.65, 0.1) if busy else Color(0.25, 0.9, 0.4)
	for i in 5:
		geo.box(Geo.material(lamp if i < (3 if busy else 5) else Color(0.12, 0.12, 0.12), 0.4, 0.0, 1.8 if i < (3 if busy else 5) else 0.0), Vector3(0.022, 0.045, 0.002), Vector3(-0.07 + i * 0.035, 1.43, 0.2535))
	geo.cylinder(Geo.paint(Color(0.75, 0.05, 0.04)), 0.024, 0.02, Vector3(0.13, 1.28, 0.26), Vector3(90, 0, 0), -1.0, 18)
	geo.cylinder(Geo.paint(Color(0.95, 0.75, 0.05)), 0.036, 0.004, Vector3(0.13, 1.28, 0.252), Vector3(90, 0, 0), -1.0, 20)
	var cable := Geo.material(Color(0.035, 0.035, 0.04), 0.6)
	# Haken mit Kabelrolle, Stecker hängt daran
	geo.rod(RoomParts.steel(), 0.01, Vector3(0.34, 1.32, 0), Vector3(0.34, 1.34, 0.14), 8)
	for i in 4:
		geo.ring(cable, 0.15 + 0.008 * (i % 2), 0.011, Vector3(0.34, 1.18 - i * 0.006, 0.05 + i * 0.022), Vector3(90, 0, 0))
	geo.hose(cable, 0.011, [Vector3(0.12, 0.95, 0.14), Vector3(0.16, 0.82, 0.14), Vector3(0.3, 0.9, 0.1), Vector3(0.36, 1.03, 0.08)], 5)
	geo.hose(cable, 0.011, [Vector3(0.44, 1.1, 0.12), Vector3(0.47, 0.9, 0.13), Vector3(0.45, 0.78, 0.13)], 4)
	geo.box(Geo.paint(Color(0.7, 0.08, 0.05)), Vector3(0.06, 0.1, 0.045), Vector3(0.45, 0.73, 0.13), Vector3.ZERO, 0.006)
	geo.box(RoomParts.steel(), Vector3(0.05, 1.0, 0.03), Vector3(-0.13, 0.46, 0.02))
	return geo


## Ballenpresse für Karton. Rahmen und Kammer; Stempel und Lampe baut StaffThings.Baler.
static func baler() -> Geo:
	var geo := Geo.new()
	var body := Wear.lacquer(Color(0.2, 0.48, 0.34), 0.5)
	var dark := RoomParts.dark()
	const WIDE := 1.3
	for side: float in [-1.0, 1.0]:
		var plate := Geo.new()
		plate.box(body, Vector3(0.06, 1.9, 0.9), Vector3(side * (WIDE / 2 - 0.03), 1.0, 0.5), Vector3.ZERO, 0.006)
		if side > 0.0:
			plate.dent(Vector3(WIDE / 2, 0.45, 0.6), 0.2, Vector3(-0.02, 0, 0))
		RoomParts.pour(geo, plate, Transform3D.IDENTITY)
		geo.box(body, Vector3(0.1, 0.7, 0.14), Vector3(side * (WIDE / 2 - 0.08), 2.2, 0.5), Vector3.ZERO, 0.006)
		for z: float in [0.12, 0.88]:
			geo.box(body, Vector3(0.09, 1.9, 0.07), Vector3(side * (WIDE / 2 + 0.01), 1.0, z), Vector3.ZERO, 0.006)
	geo.box(body, Vector3(WIDE, 1.9, 0.05), Vector3(0, 1.0, 0.07))
	geo.box(body, Vector3(WIDE, 0.12, 0.92), Vector3(0, 0.08, 0.5), Vector3.ZERO, 0.006)
	geo.box(body, Vector3(WIDE + 0.06, 0.16, 0.24), Vector3(0, 2.56, 0.5), Vector3.ZERO, 0.01)
	geo.box(dark, Vector3(0.34, 0.22, 0.3), Vector3(-0.3, 2.72, 0.5), Vector3.ZERO, 0.01)
	# Untere Tür mit Riegel
	geo.box(body, Vector3(WIDE - 0.08, 0.82, 0.05), Vector3(0, 0.57, 0.965), Vector3.ZERO, 0.006)
	for y: float in [0.26, 0.57, 0.88]:
		geo.box(body, Vector3(WIDE - 0.1, 0.06, 0.045), Vector3(0, y, 1.0), Vector3.ZERO, 0.006)
	geo.cylinder(RoomParts.steel(), 0.02, 0.5, Vector3(WIDE / 2 - 0.1, 0.57, 1.04), Vector3.ZERO, -1.0, 12)
	geo.box(RoomParts.steel(), Vector3(0.26, 0.03, 0.03), Vector3(WIDE / 2 - 0.2, 0.7, 1.05), Vector3(0, 0, -18), 0.006)
	# Karton in der Kammer
	var card := RoomParts.card(0)
	geo.box(card, Vector3(WIDE - 0.14, 0.82, 0.82), Vector3(0, 0.55, 0.51))
	for i in 9:
		geo.box(RoomParts.card(i % 3), Vector3(0.3 + 0.05 * (i % 4), 0.012, 0.3 + 0.04 * (i % 3)), Vector3(-0.42 + (i % 4) * 0.27, 0.98 + (i % 3) * 0.02, 0.32 + (i / 3) * 0.17), Vector3(sin(i * 2.0) * 13, i * 37, cos(i * 3.0) * 11))
	# Schaltkasten
	geo.box(RoomParts.steel(), Vector3(0.24, 0.34, 0.12), Vector3(WIDE / 2 + 0.17, 1.42, 0.72), Vector3.ZERO, 0.008)
	geo.cylinder(Geo.paint(Color(0.95, 0.75, 0.05)), 0.036, 0.006, Vector3(WIDE / 2 + 0.17, 1.33, 0.783), Vector3(90, 0, 0), -1.0, 20)
	geo.cylinder(Geo.paint(Color(0.75, 0.05, 0.04)), 0.026, 0.03, Vector3(WIDE / 2 + 0.17, 1.33, 0.795), Vector3(90, 0, 0), -1.0, 18)
	geo.hose(dark, 0.012, [Vector3(WIDE / 2 + 0.17, 1.6, 0.7), Vector3(WIDE / 2 + 0.17, 2.3, 0.65), Vector3(0.3, 2.74, 0.55), Vector3(-0.1, 2.72, 0.5)], 6)
	StaffPrint.put(geo, "presse", 0.24, RoomParts.at(-0.4, 0.57, 1.0235))
	return geo


## Fertiger Ballen aus Karton, mit Bändern. Steht um seine Mitte.
static func bale(kind: int) -> Geo:
	var geo := Geo.new()
	var size := Vector3(1.1, 0.78, 0.76)
	geo.box(RoomParts.card(kind % 3), size - Vector3.ONE * 0.05, Vector3(0, size.y / 2, 0), Vector3.ZERO, 0.02)
	for i in 13:
		var y := 0.04 + i * 0.056
		for side: float in [-1.0, 1.0]:
			geo.box(RoomParts.card((i + kind) % 3), Vector3(size.x * (0.86 + 0.12 * absf(sin(i * 3.7 + kind))), 0.03 + 0.014 * (i % 2), 0.03), Vector3(0.03 * sin(i * 2.3), y, side * (size.z / 2 - 0.02 + 0.012 * sin(i * 5.0))), Vector3(sin(i * 1.7) * 7, sin(i * 2.9) * 1.5, sin(i * 4.1) * 2), 0.004)
			geo.box(RoomParts.card((i + kind + 1) % 3), Vector3(0.03, 0.03 + 0.014 * (i % 2), size.z * (0.84 + 0.12 * absf(cos(i * 2.7)))), Vector3(side * (size.x / 2 - 0.02 + 0.012 * cos(i * 4.0)), y, 0), Vector3(sin(i * 4.1) * 2, 0, sin(i * 1.7) * 7), 0.004)
	for x: float in [-0.36, 0.0, 0.36]:
		for side: float in [-1.0, 1.0]:
			geo.box(RoomParts.white(), Vector3(0.014, size.y + 0.01, 0.004), Vector3(x, size.y / 2, side * (size.z / 2 + 0.012)))
		geo.box(RoomParts.white(), Vector3(0.014, 0.004, size.z + 0.03), Vector3(x, size.y + 0.0, 0))
	return geo


## Gitterwagen mit Leergut: Kisten, Folie, Säcke.
static func roll_cage(full: bool) -> Geo:
	var geo := Geo.new()
	var mat := Geo.material(Color(0.55, 0.57, 0.59), 0.4, 0.7)
	const WIDE := 0.8
	const DEEP := 0.68
	geo.box(mat, Vector3(WIDE, 0.03, DEEP), Vector3(0, 0.19, 0), Vector3.ZERO, 0.005)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			RoomParts._castor(geo, Vector3(x * 0.33, 0, z * 0.27), 0.06)
			geo.rod(mat, 0.013, Vector3(x * WIDE / 2, 0.2, z * DEEP / 2), Vector3(x * WIDE / 2, 1.65, z * DEEP / 2), 10)
		for i in 7:
			geo.rod(mat, 0.005, Vector3(x * WIDE / 2, 0.3 + i * 0.22, -DEEP / 2), Vector3(x * WIDE / 2, 0.3 + i * 0.22, DEEP / 2), 6)
		for i in 4:
			geo.rod(mat, 0.004, Vector3(x * WIDE / 2, 0.2, (i - 1.5) * 0.14), Vector3(x * WIDE / 2, 1.65, (i - 1.5) * 0.14), 6)
	for i in 7:
		geo.rod(mat, 0.005, Vector3(-WIDE / 2, 0.3 + i * 0.22, -DEEP / 2), Vector3(WIDE / 2, 0.3 + i * 0.22, -DEEP / 2), 6)
	for i in 5:
		geo.rod(mat, 0.004, Vector3((i - 2) * 0.14, 0.2, -DEEP / 2), Vector3((i - 2) * 0.14, 1.65, -DEEP / 2), 6)
	if full:
		var film := clear(Color(0.8, 0.86, 0.9, 0.6), 0.25)
		for i in 7:
			RoomParts.loft(geo, film, [[-0.16, 0.05, 0.05], [-0.12, 0.17, 0.14], [0.0, 0.22, 0.18], [0.12, 0.16, 0.15], [0.17, 0.04, 0.04], [0.171, 0.001, 0.001]], RoomParts.at(-0.16 + (i % 2) * 0.32, 0.38 + (i / 2) * 0.27, 0.08 - (i % 3) * 0.08, Vector3(i * 40, i * 70, 0)), 20, 2.6, 0.25)
	else:
		for i in 4:
			RoomParts.pour(geo, RoomParts.crate([Color(0.1, 0.3, 0.6), Color(0.12, 0.45, 0.25)][i % 2], true), RoomParts.at(-0.19, 0.205 + i * 0.27, 0.05))
			if i < 3:
				RoomParts.pour(geo, RoomParts.crate(Color(0.1, 0.3, 0.6), true), RoomParts.at(0.21, 0.205 + i * 0.27, 0.05))
	return geo
