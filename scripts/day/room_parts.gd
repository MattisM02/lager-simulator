class_name RoomParts
## Einzelteile für Lagerraum, Vorrat, Umkleiden und WC. Jedes Teil steht im Ursprung auf dem Boden, die Wand
## liegt bei z = 0 dahinter, vorn ist +Z. Aufgestellt werden sie in RoomDetails.

const LOCKER := Vector3(0.4, 1.8, 0.48)
const STEEL := Color(0.68, 0.7, 0.71)
const DARK := Color(0.06, 0.06, 0.065)
const WHITE := Color(0.84, 0.85, 0.83)
const CARD: Array[Color] = [Color(0.62, 0.45, 0.28), Color(0.55, 0.4, 0.25), Color(0.68, 0.52, 0.34)]
## Jacken, Taschen, Handtücher
const CLOTHS: Array[Color] = [Color(0.1, 0.14, 0.24), Color(0.3, 0.1, 0.08), Color(0.17, 0.2, 0.13), Color(0.16, 0.16, 0.17), Color(0.35, 0.33, 0.3)]
const TOWELS: Array[Color] = [Color(0.2, 0.42, 0.62), Color(0.75, 0.73, 0.68), Color(0.55, 0.16, 0.15), Color(0.25, 0.45, 0.35)]
const VEST := Color(1.0, 0.35, 0.02)
const VEST_YELLOW := Color(0.75, 0.95, 0.05)


static func steel() -> Material:
	return Geo.material(STEEL, 0.3, 0.8)


static func dark() -> Material:
	return Geo.material(DARK, 0.6)


static func white() -> Material:
	return Geo.material(WHITE, 0.3)


static func cloth(color: Color) -> Material:
	return Geo.material(color, 0.95)


static func card(kind: int) -> Material:
	return Geo.textured("concrete", CARD[kind % CARD.size()], 0.8)


## Runder Körper aus Ringen von unten nach oben: [Höhe, halbe Breite, halbe Tiefe, Versatz z, Versatz x].
## null trennt an einer harten Kante. square: 2 = Ellipse, größer = eckiger. ripple: Falten im Stoff.
static func loft(geo: Geo, mat: Material, rings: Array, place := Transform3D.IDENTITY, segments := 18, square := 2.0, ripple := 0.0) -> void:
	var strips: Array[Array] = [[]]
	for ring: Variant in rings:
		if ring == null:
			strips.append([])
		else:
			strips[-1].append(ring)
	for strip in strips:
		var points := PackedVector3Array()
		var count := segments + 1
		for ring: Array in strip:
			for j in count:
				var angle := TAU * j / segments
				var x := signf(cos(angle)) * pow(absf(cos(angle)), 2.0 / square)
				var z := signf(sin(angle)) * pow(absf(sin(angle)), 2.0 / square)
				var fold := 1.0 + ripple * sin(angle * 7.0 + float(ring[0]) * 5.0)
				points.append(Vector3(x * ring[1] * fold + (ring[4] if ring.size() > 4 else 0.0), ring[0], z * ring[2] * fold + (ring[3] if ring.size() > 3 else 0.0)))
		var normals := PackedVector3Array()
		var indices := PackedInt32Array()
		for i in strip.size():
			for j in count:
				var around := points[i * count + (j + 1) % segments] - points[i * count + (j + segments - 1) % segments]
				var up := points[mini(i + 1, strip.size() - 1) * count + j] - points[maxi(i - 1, 0) * count + j]
				normals.append(up.cross(around).normalized())
				if i > 0 and j < segments:
					var a := (i - 1) * count + j
					indices.append_array([a, a + 1, a + count + 1, a, a + count + 1, a + count])
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_INDEX] = indices
		geo.append(mat, arrays, place, place.basis.orthonormalized())


static func at(x: float, y: float, z: float, turn := Vector3.ZERO) -> Transform3D:
	return Transform3D(Basis.from_euler(turn * (PI / 180.0)), Vector3(x, y, z))


# --- Umkleide -----------------------------------------------------------------------------------


## Spind. kind wählt Farbton, Schloss, Aufkleber und Delle; Kind 5 steht einen Spalt offen.
## tone: Lack der Türen, 0 blaugrau, 1 ziegelrot, 2 grün.
static func locker(kind: int, tone := 0) -> Geo:
	var geo := Geo.new()
	var body := Wear.lacquer(Color(0.62, 0.64, 0.65))
	var door := Wear.lacquer([[Color(0.36, 0.46, 0.54), Color(0.33, 0.43, 0.51), Color(0.4, 0.48, 0.55)], [Color(0.56, 0.28, 0.21), Color(0.52, 0.25, 0.19), Color(0.58, 0.31, 0.23)],
			[Color(0.33, 0.47, 0.38), Color(0.3, 0.43, 0.35), Color(0.36, 0.49, 0.4)]][tone][kind % 3])
	var ajar := kind == 5
	geo.box(dark(), Vector3(0.37, 0.08, 0.42), Vector3(0, 0.04, 0.22))
	# Hinter dem Türblatt bleibt Luft, damit Dellen Platz haben.
	var front := LOCKER.z - 0.022
	var deep := front - 0.05
	var tall := LOCKER.y - 0.07
	geo.box(body, Vector3(LOCKER.x - 0.004, tall, deep), Vector3(0, 0.07 + tall / 2, deep / 2))
	for side: float in [-1.0, 1.0]:
		geo.box(body, Vector3(0.014, tall, 0.05), Vector3(side * (LOCKER.x / 2 - 0.009), 0.07 + tall / 2, deep + 0.025))
	for y: float in [0.085, LOCKER.y - 0.017]:
		geo.box(body, Vector3(LOCKER.x - 0.02, 0.034, 0.05), Vector3(0, y, deep + 0.025))
	geo.box(dark(), Vector3(0.376, 1.67, 0.003), Vector3(0, 0.93, deep + 0.0005))
	# Türblatt in eigenen Achsen, Angel links
	var leaf := Geo.new()
	var wide := 0.37
	leaf.box(door, Vector3(wide, 1.66, 0.017), Vector3(wide / 2, 0.93, 0.0105), Vector3.ZERO, 0.004)
	for y: float in [1.66, 0.2]:
		for i in 4:
			leaf.box(dark(), Vector3(0.2, 0.007, 0.003), Vector3(wide / 2, y - i * 0.024, 0.0185))
			leaf.box(door, Vector3(0.21, 0.004, 0.01), Vector3(wide / 2, y + 0.007 - i * 0.024, 0.021), Vector3(28, 0, 0))
	for y: float in [0.3, 0.93, 1.58]:
		leaf.cylinder(steel(), 0.006, 0.07, Vector3(0.002, y, 0.02), Vector3.ZERO, -1.0, 8)
	# Griffmulde
	leaf.box(dark(), Vector3(0.046, 0.13, 0.004), Vector3(wide - 0.05, 0.99, 0.0185), Vector3.ZERO, 0.002)
	leaf.box(steel(), Vector3(0.018, 0.09, 0.014), Vector3(wide - 0.046, 0.99, 0.024), Vector3.ZERO, 0.004)
	if kind % 2 == 0:
		leaf.cylinder(steel(), 0.012, 0.012, Vector3(wide - 0.05, 0.88, 0.024), Vector3(90, 0, 0), -1.0, 14)
		leaf.box(dark(), Vector3(0.003, 0.012, 0.002), Vector3(wide - 0.05, 0.88, 0.0305))
	elif not ajar:
		# Vorhängeschloss am Überwurf
		var brass := Geo.material(Color(0.78, 0.6, 0.25), 0.35, 0.8)
		leaf.box(steel(), Vector3(0.05, 0.03, 0.006), Vector3(wide - 0.035, 0.885, 0.022), Vector3.ZERO, 0.002)
		leaf.hose(steel(), 0.0035, [Vector3(wide - 0.052, 0.845, 0.034), Vector3(wide - 0.052, 0.872, 0.034), Vector3(wide - 0.04, 0.886, 0.034), Vector3(wide - 0.028, 0.872, 0.034), Vector3(wide - 0.028, 0.845, 0.034)], 4)
		leaf.box(brass if kind == 1 else Geo.material(Color(0.12, 0.2, 0.5), 0.4), Vector3(0.042, 0.036, 0.016), Vector3(wide - 0.04, 0.826, 0.034), Vector3.ZERO, 0.005)
	leaf.box(white(), Vector3(0.085, 0.045, 0.003), Vector3(wide / 2, 1.5, 0.0195), Vector3.ZERO, 0.001)
	if kind in [1, 4]:
		leaf.dent(Vector3(0.14, 0.52, 0.019), 0.17, Vector3(0, 0, -0.03))
	if kind == 4:
		leaf.dent(Vector3(0.25, 1.2, 0.019), 0.1, Vector3(0, 0, -0.018))
	merge(geo, leaf, at(-wide / 2, 0, front, Vector3(0, -13.0 if ajar else 0.0, 0)))
	return geo


## Nur Mitte und Höhe des Nummernschilds, für RoomDetails.
const LOCKER_NUMBER := Vector3(0, 1.5, 0.4797)


static func bench(length: float, hooks: bool) -> Geo:
	var geo := Geo.new()
	var wood := Wear.wood(Color(0.9, 0.74, 0.54), 0.9)
	for i in 3:
		geo.box(wood, Vector3(length, 0.03, 0.1), Vector3(0, 0.45, (i - 1) * 0.115), Vector3.ZERO, 0.008)
	for end: float in [-1.0, 0.0, 1.0] if length > 3.0 else [-1.0, 1.0]:
		var x := end * (length / 2 - 0.15)
		for edge: float in [-0.14, 0.14]:
			geo.box(steel(), Vector3(0.03, 0.43, 0.03), Vector3(x, 0.215, edge), Vector3.ZERO, 0.004)
			geo.cylinder(dark(), 0.022, 0.012, Vector3(x, 0.006, edge), Vector3.ZERO, -1.0, 10)
		geo.box(steel(), Vector3(0.03, 0.03, 0.3), Vector3(x, 0.42, 0), Vector3.ZERO, 0.004)
		if hooks and end != 0.0:
			geo.box(steel(), Vector3(0.035, 1.35, 0.035), Vector3(x, 1.1, 0), Vector3.ZERO, 0.004)
	# Schuhrost
	for z: float in [-0.13, -0.065, 0.0, 0.065, 0.13]:
		geo.rod(steel(), 0.007, Vector3(-length / 2 + 0.15, 0.15, z), Vector3(length / 2 - 0.15, 0.15, z), 6)
	if hooks:
		geo.box(wood, Vector3(length - 0.2, 0.1, 0.03), Vector3(0, 1.66, 0), Vector3.ZERO, 0.006)
		for i in int((length - 0.4) / 0.3) + 1:
			for edge: float in [-1.0, 1.0]:
				_hook(geo, Vector3(-length / 2 + 0.25 + i * 0.3, 1.66, edge * 0.016), edge)
	return geo


static func _hook(geo: Geo, spot: Vector3, out := 1.0) -> void:
	geo.box(steel(), Vector3(0.022, 0.06, 0.005), spot, Vector3.ZERO, 0.002)
	geo.hose(steel(), 0.0045, [spot + Vector3(0, -0.015, 0), spot + Vector3(0, -0.035, out * 0.03), spot + Vector3(0, -0.02, out * 0.055), spot + Vector3(0, 0.0, out * 0.058)], 3)
	geo.hose(steel(), 0.0045, [spot + Vector3(0, 0.015, 0), spot + Vector3(0, 0.02, out * 0.05), spot + Vector3(0, 0.045, out * 0.07)], 3)


static func hook_rail(length: float) -> Geo:
	var geo := Geo.new()
	geo.box(Wear.wood(Color(0.9, 0.74, 0.54), 0.9), Vector3(length, 0.1, 0.022), Vector3(0, 1.7, 0.011), Vector3.ZERO, 0.006)
	for i in int((length - 0.1) / 0.22) + 1:
		_hook(geo, Vector3(-length / 2 + 0.1 + i * 0.22, 1.7, 0.023))
	return geo


## Jacke am Haken: Der Haken ist der Ursprung, die Wand liegt bei z = -0.06. vest: Warnweste ohne Ärmel.
static func jacket(color: Color, vest := false) -> Geo:
	var geo := Geo.new()
	var mat := cloth(color)
	var low := -0.62 if vest else -0.74
	var slim := 0.0 if vest else 0.04
	loft(geo, mat, [[low, 0.2 - slim, 0.055], [low + 0.02, 0.21 - slim, 0.062], [-0.45, 0.2 - slim, 0.07], [-0.24, 0.195 - slim, 0.075], [-0.12, 0.185 - slim * 0.5, 0.07], [-0.055, 0.12, 0.055],
			[-0.01, 0.055, 0.045], [0.01, 0.035, 0.03], [0.005, 0.01, 0.01]], Transform3D.IDENTITY, 22, 2.6, 0.06)
	geo.box(dark() if not vest else mat, Vector3(0.008, 0.5, 0.006), Vector3(0.015, low + 0.3, 0.073), Vector3(-1, 0, 1.5))
	if vest:
		var stripe := Geo.material(Color(0.82, 0.84, 0.82), 0.3)
		for y: float in [-0.48, -0.34]:
			loft(geo, stripe, [[y, 0.204, 0.074], [y + 0.05, 0.204, 0.076]], Transform3D.IDENTITY, 22, 2.6, 0.06)
	else:
		for side: float in [-1.0, 1.0]:
			loft(geo, mat, [[-0.67, 0.03, 0.03, 0.045, side * 0.228], [-0.68, 0.043, 0.042, 0.045, side * 0.228], [-0.62, 0.044, 0.044, 0.042, side * 0.228], [-0.4, 0.05, 0.05, 0.03, side * 0.226],
					[-0.18, 0.056, 0.055, 0.008, side * 0.19], [-0.08, 0.045, 0.05, 0.0, side * 0.135]], Transform3D.IDENTITY, 12, 2.0, 0.05)
			geo.box(mat, Vector3(0.09, 0.012, 0.008), Vector3(side * 0.1, low + 0.2, 0.072), Vector3(0, 0, side * 12), 0.003)
			# Bündchen
			loft(geo, cloth(color.darkened(0.45)), [[-0.685, 0.045, 0.044, 0.045, side * 0.228], [-0.63, 0.046, 0.046, 0.042, side * 0.228]], Transform3D.IDENTITY, 12)
		loft(geo, cloth(color.darkened(0.45)), [[low - 0.005, 0.168, 0.062], [low + 0.05, 0.173, 0.067]], Transform3D.IDENTITY, 22, 2.6, 0.06)
		# Kragen
		geo.hose(mat, 0.02, [Vector3(-0.07, -0.04, 0.03), Vector3(-0.04, -0.005, -0.02), Vector3(0.04, -0.005, -0.02), Vector3(0.07, -0.04, 0.03)], 4)
	return geo


## Ein Paar: 0 Sicherheitsschuhe, 1 Turnschuhe, 2 Badelatschen. Die Spitzen zeigen nach +Z.
static func shoes(kind: int) -> Geo:
	var geo := Geo.new()
	for side: float in [-1.0, 1.0]:
		var spot := Vector3(side * 0.06, 0, side * 0.012)
		if kind == 2:
			geo.box(Geo.material(Color(0.1, 0.25, 0.5), 0.7), Vector3(0.095, 0.022, 0.27), spot + Vector3(0, 0.011, 0), Vector3.ZERO, 0.01)
			geo.hose(white(), 0.012, [spot + Vector3(-0.046, 0.015, 0.03), spot + Vector3(-0.03, 0.055, 0.03), spot + Vector3(0.03, 0.055, 0.03), spot + Vector3(0.046, 0.015, 0.03)], 4)
			continue
		var upper := cloth(Color(0.22, 0.15, 0.1) if kind == 0 else Color(0.3, 0.36, 0.45))
		var high := 0.15 if kind == 0 else 0.085
		geo.box(dark() if kind == 0 else white(), Vector3(0.096, 0.026, 0.29), spot + Vector3(0, 0.013, 0), Vector3.ZERO, 0.01)
		geo.hull(upper, PackedVector2Array([Vector2(-0.135, 0.02), Vector2(-0.13, high), Vector2(-0.045, high), Vector2(-0.01, 0.09), Vector2(0.09, 0.07), Vector2(0.135, 0.05), Vector2(0.137, 0.02)]), 0.084, spot, 0.02, 0.018)
		loft(geo, dark(), [[high - 0.004, 0.028, 0.034, -0.088], [high + 0.002, 0.02, 0.026, -0.088], [high - 0.01, 0.001, 0.001, -0.088]], at(spot.x, 0, spot.z), 12)
		for i in 3:
			geo.box(Geo.material(Color(0.85, 0.82, 0.7), 0.9), Vector3(0.05, 0.005, 0.007), spot + Vector3(0, 0.096 + (2 - i) * (0.02 if kind == 0 else 0.004), -0.012 + i * 0.024), Vector3(35, 0, 0))
	return geo


static func sports_bag(color: Color) -> Geo:
	var geo := Geo.new()
	var mat := cloth(color)
	loft(geo, mat, [[-0.24, 0.01, 0.01], [-0.24, 0.11, 0.11], [-0.2, 0.135, 0.13], [0.0, 0.142, 0.138], [0.2, 0.135, 0.13], [0.24, 0.11, 0.11], [0.24, 0.01, 0.01]],
			at(0, 0.135, 0, Vector3(0, 0, 90)), 18, 2.8, 0.012)
	geo.box(dark(), Vector3(0.38, 0.006, 0.014), Vector3(0, 0.274, 0), Vector3.ZERO, 0.002)
	var strap := cloth(color.darkened(0.5))
	for x: float in [-0.12, 0.12]:
		geo.box(strap, Vector3(0.03, 0.2, 0.006), Vector3(x, 0.13, 0.14))
	for z: float in [-0.07, 0.07]:
		geo.hose(strap, 0.01, [Vector3(-0.12, 0.23, z * 1.7), Vector3(-0.09, 0.33, z), Vector3(0.09, 0.32, z * 0.8), Vector3(0.12, 0.23, z * 1.7)], 5)
	return geo


static func backpack(color: Color) -> Geo:
	var geo := Geo.new()
	var mat := cloth(color)
	loft(geo, mat, [[0.0, 0.12, 0.07], [0.02, 0.15, 0.09], [0.2, 0.155, 0.1], [0.36, 0.14, 0.085], [0.43, 0.09, 0.05], [0.445, 0.01, 0.01]], Transform3D.IDENTITY, 18, 3.0, 0.015)
	loft(geo, cloth(color.lightened(0.12)), [[0.03, 0.1, 0.03, 0.09], [0.05, 0.115, 0.045, 0.09], [0.18, 0.11, 0.045, 0.09], [0.21, 0.09, 0.02, 0.09]], Transform3D.IDENTITY, 14, 3.4)
	geo.box(steel(), Vector3(0.012, 0.03, 0.004), Vector3(0.06, 0.19, 0.137), Vector3(0, 0, 10))
	geo.hose(dark(), 0.008, [Vector3(-0.03, 0.44, 0), Vector3(0, 0.49, -0.01), Vector3(0.03, 0.44, 0)], 5)
	return geo


## Über eine Kante gehängtes Handtuch, die Kante liegt im Ursprung quer (x).
static func towel(color: Color, wide := 0.42) -> Geo:
	var geo := Geo.new()
	var mat := cloth(color)
	geo.box(mat, Vector3(wide, 0.42, 0.012), Vector3(0, -0.2, 0.027), Vector3(1.5, 0, 0.8), 0.005)
	geo.box(mat, Vector3(wide, 0.3, 0.012), Vector3(0.008, -0.14, -0.027), Vector3(-1.5, 0, 0), 0.005)
	geo.box(mat, Vector3(wide, 0.012, 0.062), Vector3(0, 0.011, 0), Vector3.ZERO, 0.005)
	for y: float in [-0.33, -0.36]:
		geo.box(cloth(color.lightened(0.35)), Vector3(wide * 0.98, 0.012, 0.013), Vector3(0, y, 0.031), Vector3(1.5, 0, 0.8))
	return geo


static func folded_towels(count: int) -> Geo:
	var geo := Geo.new()
	for i in count:
		geo.box(cloth(TOWELS[i % TOWELS.size()]), Vector3(0.34 - (i % 2) * 0.02, 0.045, 0.25), Vector3((i % 3 - 1) * 0.006, 0.0225 + i * 0.045, 0), Vector3(0, (i * 37) % 7 - 3, 0), 0.018)
	return geo


## Fahrbarer Wäschekorb: Drahtgestell mit Stoffsack und einem Haufen Wäsche.
static func laundry() -> Geo:
	var geo := Geo.new()
	for x: float in [-0.24, 0.24]:
		for z: float in [-0.19, 0.19]:
			geo.rod(steel(), 0.011, Vector3(x, 0.09, z), Vector3(x, 0.82, z), 8)
			_castor(geo, Vector3(x, 0, z))
	for y: float in [0.1, 0.82]:
		for z: float in [-0.19, 0.19]:
			geo.rod(steel(), 0.011, Vector3(-0.24, y, z), Vector3(0.24, y, z), 8)
		for x: float in [-0.24, 0.24]:
			geo.rod(steel(), 0.011, Vector3(x, y, -0.19), Vector3(x, y, 0.19), 8)
	loft(geo, cloth(Color(0.25, 0.38, 0.55)), [[0.13, 0.01, 0.01], [0.13, 0.16, 0.12], [0.2, 0.2, 0.155], [0.55, 0.215, 0.165], [0.8, 0.225, 0.175], [0.84, 0.25, 0.2], [0.81, 0.255, 0.205], null,
			[0.84, 0.25, 0.2], [0.8, 0.215, 0.165], [0.62, 0.2, 0.15]], Transform3D.IDENTITY, 24, 4.0, 0.02)
	loft(geo, cloth(TOWELS[1]), [[0.6, 0.2, 0.15], [0.76, 0.18, 0.13], [0.84, 0.09, 0.08, 0.02, -0.03], [0.86, 0.005, 0.005, 0.02, -0.03]], Transform3D.IDENTITY, 20, 2.4, 0.12)
	loft(geo, cloth(VEST), [[0.7, 0.1, 0.09, 0.03, 0.1], [0.82, 0.08, 0.07, 0.03, 0.1], [0.86, 0.01, 0.01, 0.03, 0.09]], Transform3D.IDENTITY, 14, 2.2, 0.15)
	merge(geo, towel(TOWELS[0], 0.2), at(-0.08, 0.84, 0.2))
	return geo


static func _castor(geo: Geo, spot: Vector3, radius := 0.035) -> void:
	geo.cylinder(dark(), radius, 0.022, spot + Vector3(0, radius, 0), Vector3(0, 0, 90), -1.0, 14)
	geo.box(steel(), Vector3(0.034, 0.03, 0.03), spot + Vector3(0, radius * 2 + 0.01, 0), Vector3.ZERO, 0.004)


## Waschbecken an der Wand mit Hahn, Siphon und Spiegel.
static func sink(mirror := true) -> Geo:
	var geo := Geo.new()
	var clay := Geo.material(Color(0.85, 0.85, 0.83), 0.14)
	loft(geo, clay, [[0.7, 0.05, 0.05, 0.16], [0.7, 0.12, 0.1, 0.18], [0.76, 0.22, 0.17, 0.2], [0.83, 0.262, 0.205, 0.208], [0.868, 0.27, 0.212, 0.212], [0.878, 0.262, 0.204, 0.212],
			[0.876, 0.215, 0.14, 0.24], [0.85, 0.2, 0.128, 0.24], [0.79, 0.14, 0.09, 0.235], [0.765, 0.03, 0.03, 0.23], [0.765, 0.001, 0.001, 0.23]], Transform3D.IDENTITY, 32, 3.2)
	geo.box(clay, Vector3(0.5, 0.16, 0.05), Vector3(0, 0.79, 0.025), Vector3.ZERO, 0.012)
	geo.cylinder(steel(), 0.021, 0.004, Vector3(0, 0.768, 0.23), Vector3.ZERO, -1.0, 14)
	geo.cylinder(dark(), 0.012, 0.005, Vector3(0, 0.769, 0.23), Vector3.ZERO, -1.0, 10)
	# Einhandhahn
	geo.cylinder(steel(), 0.022, 0.1, Vector3(0, 0.925, 0.065), Vector3.ZERO, 0.019, 16)
	geo.hose(steel(), 0.012, [Vector3(0, 0.945, 0.07), Vector3(0, 0.965, 0.13), Vector3(0, 0.945, 0.185), Vector3(0, 0.925, 0.19)], 4)
	# Siphon und Eckventile
	geo.hose(steel(), 0.016, [Vector3(0, 0.72, 0.17), Vector3(0, 0.56, 0.17), Vector3(0, 0.51, 0.13), Vector3(0, 0.55, 0.09), Vector3(0, 0.58, 0.05), Vector3(0, 0.58, 0.0)], 4)
	geo.cylinder(steel(), 0.032, 0.008, Vector3(0, 0.58, 0.004), Vector3(90, 0, 0), -1.0, 16)
	for x: float in [-0.09, 0.09]:
		geo.cylinder(steel(), 0.01, 0.05, Vector3(x, 0.55, 0.025), Vector3(90, 0, 0), -1.0, 10)
		geo.hose(steel(), 0.005, [Vector3(x, 0.55, 0.05), Vector3(x * 0.8, 0.64, 0.06), Vector3(x * 0.3, 0.74, 0.06)], 4)
	if mirror:
		geo.box(Geo.material(Color(0.7, 0.75, 0.77), 0.04, 1.0), Vector3(0.52, 0.72, 0.006), Vector3(0, 1.52, 0.006), Vector3.ZERO, 0.002)
		for x: float in [-0.2, 0.2]:
			for y: float in [1.17, 1.87]:
				geo.box(steel(), Vector3(0.025, 0.022, 0.014), Vector3(x, y, 0.007), Vector3.ZERO, 0.003)
		geo.box(clay, Vector3(0.5, 0.014, 0.11), Vector3(0, 1.09, 0.055), Vector3.ZERO, 0.005)
	return geo


static func soap_dispenser() -> Geo:
	var geo := Geo.new()
	geo.box(white(), Vector3(0.1, 0.2, 0.09), Vector3(0, 1.22, 0.046), Vector3.ZERO, 0.02)
	geo.box(Geo.material(Color(0.2, 0.5, 0.35), 0.2), Vector3(0.03, 0.09, 0.004), Vector3(0, 1.24, 0.092), Vector3.ZERO, 0.002)
	geo.cylinder(dark(), 0.007, 0.012, Vector3(0, 1.117, 0.075), Vector3.ZERO, -1.0, 8)
	return geo


## Papierhandtücher, eins hängt heraus.
static func towel_dispenser() -> Geo:
	var geo := Geo.new()
	geo.box(white(), Vector3(0.28, 0.36, 0.11), Vector3(0, 1.4, 0.055), Vector3.ZERO, 0.018)
	geo.box(Geo.material(Color(0.12, 0.2, 0.28), 0.2), Vector3(0.03, 0.16, 0.003), Vector3(0, 1.45, 0.11), Vector3.ZERO, 0.001)
	geo.box(dark(), Vector3(0.2, 0.012, 0.07), Vector3(0, 1.219, 0.055))
	geo.cylinder(steel(), 0.009, 0.004, Vector3(0, 1.56, 0.111), Vector3(90, 0, 0), -1.0, 10)
	return geo


## Händetrockner: Gehäuse mit Düse unten, darunter ein feuchter Fleck an der Wand.
static func hand_dryer() -> Geo:
	var geo := Geo.new()
	geo.box(white(), Vector3(0.27, 0.25, 0.15), Vector3(0, 1.22, 0.075), Vector3.ZERO, 0.03)
	geo.box(steel(), Vector3(0.2, 0.03, 0.09), Vector3(0, 1.09, 0.08), Vector3.ZERO, 0.008)
	geo.box(dark(), Vector3(0.15, 0.004, 0.03), Vector3(0, 1.074, 0.08))
	for i in 5:
		geo.box(dark(), Vector3(0.004, 0.09, 0.005), Vector3(-0.1345, 1.24, 0.05 + i * 0.012))
	geo.sheet(Rooms.stain(Color(0.2, 0.18, 0.13), 0.35), Vector2(0.35, 0.5), Vector3(0, 0.85, 0.002))
	return geo


## Rollwagen mit Ladefläche und Schiebebügel, Bügel bei -X.
static func trolley(color: Color) -> Geo:
	var geo := Geo.new()
	var frame := Geo.material(Color(0.55, 0.57, 0.6), 0.35, 0.6)
	geo.box(Wear.plastic(color), Vector3(0.9, 0.045, 0.55), Vector3(0, 0.185, 0), Vector3.ZERO, 0.016)
	geo.box(Geo.material(Color(0.1, 0.1, 0.11), 0.95), Vector3(0.84, 0.004, 0.49), Vector3(0, 0.209, 0))
	for x: float in [-0.36, 0.36]:
		for z: float in [-0.2, 0.2]:
			_castor(geo, Vector3(x, 0, z), 0.06)
	geo.hose(frame, 0.014, [Vector3(-0.42, 0.2, -0.24), Vector3(-0.43, 0.85, -0.24), Vector3(-0.45, 0.96, -0.2), Vector3(-0.45, 0.96, 0.2), Vector3(-0.43, 0.85, 0.24), Vector3(-0.42, 0.2, 0.24)], 5)
	geo.rod(frame, 0.01, Vector3(-0.425, 0.55, -0.24), Vector3(-0.425, 0.55, 0.24), 8)
	return geo


static func hair_dryer() -> Geo:
	var geo := Geo.new()
	geo.box(white(), Vector3(0.14, 0.2, 0.08), Vector3(0, 1.45, 0.04), Vector3.ZERO, 0.02)
	geo.cylinder(white(), 0.036, 0.17, Vector3(0.0, 1.54, 0.12), Vector3(90, 0, 14), 0.03, 16)
	geo.cylinder(dark(), 0.026, 0.004, Vector3(0.0, 1.54, 0.207), Vector3(90, 0, 14), -1.0, 14)
	geo.cylinder(white(), 0.017, 0.13, Vector3(0.0, 1.47, 0.115), Vector3(8, 0, 0), -1.0, 12)
	geo.box(Geo.material(Color(0.7, 0.06, 0.05), 0.4), Vector3(0.012, 0.018, 0.006), Vector3(0, 1.49, 0.135))
	var coil: Array[Vector3] = []
	for i in 17:
		coil.append(Vector3(0.012 * cos(i * 2.1), 1.4 - 0.2 * sin(i / 16.0 * PI), 0.12 - i * 0.004 + 0.012 * sin(i * 2.1)))
	geo.hose(dark(), 0.004, coil, 2)
	return geo


## Mülleimer mit Beutel. lid: Schwingdeckel.
static func bin(color: Color, lid := false) -> Geo:
	var geo := Geo.new()
	var mat := Geo.material(color, 0.55)
	loft(geo, mat, [[0.0, 0.01, 0.01], [0.0, 0.13, 0.13], [0.02, 0.145, 0.145], [0.55, 0.18, 0.18], [0.58, 0.185, 0.185], [0.58, 0.17, 0.17], [0.4, 0.16, 0.16], [0.4, 0.001, 0.001]], Transform3D.IDENTITY, 20, 3.0)
	loft(geo, Geo.material(Color(0.12, 0.13, 0.15), 0.3), [[0.48, 0.182, 0.182], [0.54, 0.19, 0.19], [0.588, 0.189, 0.189], [0.585, 0.165, 0.165]], Transform3D.IDENTITY, 20, 3.0, 0.02)
	if lid:
		loft(geo, mat, [[0.585, 0.19, 0.19], [0.62, 0.19, 0.19], [0.7, 0.15, 0.15], [0.74, 0.07, 0.07], [0.745, 0.001, 0.001]], Transform3D.IDENTITY, 20, 3.4)
		geo.box(dark(), Vector3(0.22, 0.1, 0.006), Vector3(0, 0.668, 0.178), Vector3(-26, 0, 0), 0.003)
	else:
		for i in 3:
			loft(geo, Geo.material(Color(0.85, 0.84, 0.8), 0.95), [[-0.03, 0.02, 0.02], [0.0, 0.045, 0.04], [0.03, 0.02, 0.02]], at((i - 1) * 0.07, 0.43, (i % 2) * 0.07 - 0.03), 8, 2.0, 0.25)
	return geo


static func radiator(length: float) -> Geo:
	var geo := Geo.new()
	var mat := Geo.material(Color(0.84, 0.84, 0.8), 0.5)
	geo.box(mat, Vector3(length, 0.5, 0.07), Vector3(0, 0.45, 0.075), Vector3.ZERO, 0.012)
	for i in int(length / 0.05) - 1:
		geo.box(mat, Vector3(0.022, 0.44, 0.012), Vector3(-length / 2 + 0.05 + i * 0.05, 0.45, 0.113), Vector3.ZERO, 0.005)
	geo.cylinder(white(), 0.022, 0.07, Vector3(length / 2 + 0.05, 0.64, 0.08), Vector3(0, 0, 90), 0.018, 14)
	for x: float in [length / 2 + 0.03, length / 2 - 0.05]:
		geo.rod(mat, 0.01, Vector3(x, 0.0, 0.07), Vector3(x, 0.24 if x < length / 2 else 0.62, 0.07), 8)
	return geo


static func tall_mirror() -> Geo:
	var geo := Geo.new()
	# Alt und blind: Er spiegelt nichts, also soll er auch nicht so tun.
	geo.box(Geo.material(Color(0.6, 0.65, 0.66), 0.42, 0.35), Vector3(0.42, 0.68, 0.006), Vector3(0, 1.58, 0.012))
	for spot: Array in [[-0.12, 1.36, 0.3, 0.2], [0.1, 1.78, 0.24, 0.26], [0.12, 1.34, 0.22, 0.16], [-0.14, 1.65, 0.14, 0.4]]:
		geo.sheet(Rooms.stain(Color(0.2, 0.17, 0.13), 0.28), Vector2(spot[2], spot[3]).min(Vector2(0.42 - absf(spot[0]) * 2.0, 0.4)), Vector3(spot[0], spot[1], 0.0156))
	for x: float in [-0.215, 0.215]:
		geo.box(steel(), Vector3(0.02, 0.72, 0.022), Vector3(x, 1.58, 0.011), Vector3.ZERO, 0.003)
	for y: float in [1.23, 1.93]:
		geo.box(steel(), Vector3(0.45, 0.02, 0.022), Vector3(0, y, 0.011), Vector3.ZERO, 0.003)
	return geo


# --- WC -----------------------------------------------------------------------------------------


## Hängendes WC mit Vorwand und Drückerplatte, dazu Rollenhalter und Bürste.
static func toilet(open_lid: bool) -> Geo:
	var geo := Geo.new()
	var clay := Geo.material(Color(0.85, 0.85, 0.83), 0.14)
	loft(geo, clay, [[0.07, 0.04, 0.08, 0.16], [0.08, 0.09, 0.14, 0.17], [0.18, 0.13, 0.19, 0.22], [0.3, 0.165, 0.245, 0.27], [0.385, 0.182, 0.265, 0.285], [0.4, 0.178, 0.26, 0.285], [0.4, 0.135, 0.19, 0.31],
			[0.36, 0.125, 0.18, 0.31], [0.26, 0.09, 0.13, 0.29], [0.22, 0.05, 0.07, 0.26]], Transform3D.IDENTITY, 28, 2.3)
	loft(geo, Geo.material(Color(0.55, 0.62, 0.64), 0.05), [[0.262, 0.092, 0.132, 0.29], [0.263, 0.001, 0.001, 0.29]], Transform3D.IDENTITY, 18, 2.3)
	var seat := Geo.material(Color(0.88, 0.88, 0.86), 0.3)
	loft(geo, seat, [[0.403, 0.183, 0.225, 0.315], [0.42, 0.182, 0.224, 0.315], [0.425, 0.17, 0.212, 0.315], [0.425, 0.125, 0.165, 0.32], [0.418, 0.115, 0.155, 0.32], [0.403, 0.115, 0.155, 0.32]], Transform3D.IDENTITY, 28, 2.3)
	var lid := [[0.0, 0.18, 0.222, 0.225], [0.014, 0.18, 0.222, 0.225], [0.02, 0.16, 0.2, 0.225], [0.022, 0.001, 0.001, 0.225]]
	loft(geo, seat, lid, at(0, 0.43, 0.095, Vector3(-96 if open_lid else 0, 0, 0)), 28, 2.3)
	if open_lid:
		loft(geo, seat, [[0.0, 0.001, 0.001, -0.225], [0.0, 0.18, 0.222, -0.225]], at(0, 0.43, 0.095, Vector3(84, 0, 0)), 28, 2.3)
	for x: float in [-0.08, 0.08]:
		geo.cylinder(steel(), 0.013, 0.04, Vector3(x, 0.422, 0.09), Vector3(0, 0, 90), -1.0, 10)
	# Drückerplatte
	geo.box(white(), Vector3(0.24, 0.16, 0.012), Vector3(0, 0.98, 0.006), Vector3.ZERO, 0.005)
	geo.box(steel(), Vector3(0.12, 0.11, 0.008), Vector3(-0.04, 0.98, 0.014), Vector3.ZERO, 0.003)
	# Bürste im Halter
	loft(geo, white(), [[0.0, 0.045, 0.045], [0.12, 0.05, 0.05], [0.13, 0.045, 0.045], [0.12, 0.02, 0.02]], at(0.33, 0, 0.09), 14)
	geo.rod(white(), 0.008, Vector3(0.33, 0.1, 0.09), Vector3(0.335, 0.4, 0.085), 8)
	geo.sphere(white(), 0.013, Vector3(0.335, 0.405, 0.085))
	return geo


## Rollenhalter mit großer Rolle an der Trennwand, das Blatt hängt herab.
static func paper_holder() -> Geo:
	var geo := Geo.new()
	var roll := Geo.material(Color(0.92, 0.91, 0.88), 0.95)
	geo.box(steel(), Vector3(0.14, 0.05, 0.006), Vector3(0, 0.79, 0.003), Vector3.ZERO, 0.002)
	geo.hose(steel(), 0.005, [Vector3(-0.065, 0.785, 0.004), Vector3(-0.065, 0.76, 0.06), Vector3(0.06, 0.76, 0.06)], 4)
	geo.cylinder(roll, 0.052, 0.1, Vector3(0, 0.735, 0.062), Vector3(0, 0, 90), -1.0, 20)
	geo.cylinder(Geo.material(CARD[0], 0.9), 0.02, 0.102, Vector3(0, 0.735, 0.062), Vector3(0, 0, 90), -1.0, 12)
	geo.box(roll, Vector3(0.1, 0.13, 0.002), Vector3(0, 0.67, 0.113), Vector3(-3, 0, 0))
	# Ersatzrolle daneben
	geo.cylinder(roll, 0.055, 0.1, Vector3(0.17, 0.05, 0.08), Vector3.ZERO, -1.0, 20)
	return geo


static func urinal() -> Geo:
	var geo := Geo.new()
	var clay := Geo.material(Color(0.85, 0.85, 0.83), 0.14)
	# Liegende Schale: Die Ringe wachsen von der Wand weg.
	loft(geo, clay, [[0.0, 0.15, 0.3, 0.0], [0.03, 0.17, 0.33, 0.0], [0.16, 0.178, 0.325, 0.015], [0.25, 0.172, 0.27, 0.05], [0.262, 0.162, 0.255, 0.05], [0.255, 0.135, 0.215, 0.05], [0.2, 0.125, 0.21, 0.03],
			[0.07, 0.1, 0.17, 0.0], [0.055, 0.001, 0.001, 0.0]], Transform3D(Basis(Vector3.RIGHT, Vector3(0, 0.0, 1), Vector3(0, -1, 0)), Vector3(0, 0.88, 0)), 28, 2.5)
	geo.cylinder(steel(), 0.024, 0.005, Vector3(0, 0.74, 0.098), Vector3(70, 0, 0), -1.0, 14)
	for i in 5:
		geo.cylinder(dark(), 0.003, 0.006, Vector3(0.012 * cos(i * TAU / 5), 0.74 + 0.012 * sin(i * TAU / 5), 0.099), Vector3(70, 0, 0), -1.0, 6)
	geo.cylinder(steel(), 0.012, 0.14, Vector3(0, 1.26, 0.05), Vector3.ZERO, -1.0, 12)
	geo.box(steel(), Vector3(0.09, 0.09, 0.03), Vector3(0, 1.38, 0.02), Vector3.ZERO, 0.008)
	geo.hose(steel(), 0.016, [Vector3(0, 0.56, 0.07), Vector3(0, 0.46, 0.08), Vector3(0, 0.43, 0.05), Vector3(0, 0.46, 0.0)], 4)
	return geo


## Trennwand oder Tür aus Schichtstoff, unten offen. wide in x, mittig.
static func panel(wide: float, color: Color, low := 0.15, high := 2.0) -> Geo:
	var geo := Geo.new()
	geo.box(Geo.material(color, 0.35), Vector3(wide, high - low, 0.028), Vector3(0, (high + low) / 2, 0), Vector3.ZERO, 0.004)
	return geo


## Kabinentür, Angel links im Ursprung. busy: Riegel steht auf besetzt.
static func stall_door(wide: float) -> Geo:
	var geo := Geo.new()
	geo.box(Geo.material(Color(0.5, 0.63, 0.64), 0.35), Vector3(wide, 1.82, 0.028), Vector3(wide / 2, 1.06, 0), Vector3.ZERO, 0.004)
	for side: float in [-1.0, 1.0]:
		geo.cylinder(steel(), 0.028, 0.012, Vector3(wide - 0.06, 1.05, side * 0.02), Vector3(90, 0, 0), -1.0, 18)
	geo.cylinder(steel(), 0.018, 0.006, Vector3(wide - 0.06, 1.1, 0.0125), Vector3(90, 0, 0), -1.0, 16)
	for y: float in [0.4, 1.7]:
		geo.cylinder(steel(), 0.01, 0.09, Vector3(0.0, y, 0.016), Vector3.ZERO, -1.0, 10)
	return geo


static func floor_drain() -> Geo:
	var geo := Geo.new()
	geo.box(steel(), Vector3(0.18, 0.005, 0.18), Vector3(0, 0.0025, 0), Vector3.ZERO, 0.001)
	for i in 6:
		geo.box(dark(), Vector3(0.13, 0.002, 0.009), Vector3(0, 0.0052, -0.055 + i * 0.022))
	loft(geo, Rooms.stain(Color(0.12, 0.11, 0.1), 0.5), [[0.0012, 0.26, 0.26], [0.0013, 0.001, 0.001]], Transform3D.IDENTITY, 16)
	return geo


## Lüfter in der Decke, y = 0 ist die Decke.
static func fan() -> Geo:
	var geo := Geo.new()
	geo.box(white(), Vector3(0.3, 0.02, 0.3), Vector3(0, -0.01, 0), Vector3.ZERO, 0.006)
	geo.cylinder(dark(), 0.12, 0.004, Vector3(0, -0.021, 0), Vector3.ZERO, -1.0, 24)
	for radius: float in [0.05, 0.085, 0.12]:
		geo.ring(white(), radius, 0.008, Vector3(0, -0.024, 0))
	for i in 4:
		geo.box(white(), Vector3(0.24, 0.006, 0.008), Vector3(0, -0.024, 0), Vector3(0, i * 45, 0))
	geo.box(Geo.material(Color(0.4, 0.38, 0.34), 1.0), Vector3(0.31, 0.001, 0.31), Vector3(0, -0.0005, 0))
	return geo


# --- Lager und Vorrat ---------------------------------------------------------------------------


const BOARDS: Array[float] = [0.14, 0.62, 1.08, 1.52, 1.94]
const SHELF_DEEP := 0.45


## Leeres Fachbodenregal: gelochte Pfosten, Böden mit Kante, Kreuz an der Rückseite.
static func shelf(length: float) -> Geo:
	var geo := Geo.new()
	var post := Wear.lacquer(Color(0.2, 0.32, 0.5))
	var board := Wear.lacquer(Color(0.66, 0.68, 0.69))
	var high := BOARDS[-1] + 0.06
	for x: float in [-1.0, 1.0]:
		for z: float in [0.02, SHELF_DEEP - 0.02]:
			geo.box(post, Vector3(0.036, high, 0.036), Vector3(x * (length / 2 - 0.018), high / 2, z), Vector3.ZERO, 0.004)
			geo.box(dark(), Vector3(0.05, 0.01, 0.05), Vector3(x * (length / 2 - 0.018), 0.005, z))
		for i in 12:
			geo.box(dark(), Vector3(0.008, 0.022, 0.002), Vector3(x * (length / 2 - 0.018), 0.25 + i * 0.145, SHELF_DEEP - 0.001))
	for y in BOARDS:
		geo.box(board, Vector3(length - 0.04, 0.03, SHELF_DEEP - 0.02), Vector3(0, y - 0.015, SHELF_DEEP / 2), Vector3.ZERO, 0.004)
	for side: float in [-1.0, 1.0]:
		geo.rod(steel(), 0.005, Vector3(side * (length / 2 - 0.03), 0.2, 0.008), Vector3(-side * (length / 2 - 0.03), 1.85, 0.008), 6)
	return geo


## Karton mit Klebestreifen und Etikett vorn. open: offen, mit Klappen.
static func carton(size: Vector3, kind: int, label: String, open := false) -> Geo:
	var geo := Geo.new()
	var mat := card(kind)
	geo.box(mat, size - Vector3(0, 0.02 if open else 0.0, 0), Vector3(0, size.y / 2 - (0.01 if open else 0.0), 0), Vector3.ZERO, 0.004)
	if open:
		geo.box(dark(), Vector3(size.x - 0.02, 0.002, size.z - 0.02), Vector3(0, size.y - 0.019, 0))
		for side: float in [-1.0, 1.0]:
			geo.box(mat, Vector3(size.x * 0.48, 0.004, size.z), Vector3(side * size.x * 0.68, size.y - 0.05, 0), Vector3(0, 0, side * -32))
	else:
		var tape := Geo.material(Color(0.72, 0.58, 0.36), 0.25)
		geo.box(tape, Vector3(0.05, 0.0015, size.z + 0.001), Vector3(0, size.y, 0))
		geo.box(tape, Vector3(0.05, 0.05, 0.0015), Vector3(0, size.y - 0.025, size.z / 2))
	if label:
		RoomPrint.put(geo, label, minf(size.y * 0.4, size.x * 0.3), at(-size.x * 0.08, size.y * 0.45, size.z / 2 + 0.0015))
	return geo


## Rollen Stretchfolie, stehend, halb durchsichtig über dem Kern.
static func film_rolls(count: int) -> Geo:
	var geo := Geo.new()
	for i in count:
		var spot := Vector3((i - (count - 1) / 2.0) * 0.13, 0, (i % 2) * 0.12 - 0.06)
		geo.cylinder(Geo.material(Color(0.7, 0.76, 0.78), 0.12), 0.058, 0.3, spot + Vector3(0, 0.17, 0), Vector3.ZERO, -1.0, 20)
		geo.cylinder(Geo.material(CARD[0], 0.9), 0.028, 0.34, spot + Vector3(0, 0.17, 0), Vector3.ZERO, -1.0, 14)
		geo.cylinder(dark(), 0.022, 0.002, spot + Vector3(0, 0.3405, 0), Vector3.ZERO, -1.0, 12)
	return geo


## Stapel Klebebandrollen, eine liegt lose daneben.
static func tape_rolls(count: int, color := Color(0.6, 0.42, 0.2)) -> Geo:
	var geo := Geo.new()
	var mat := Geo.material(color, 0.25)
	for i in count + 1:
		var spot := Vector3((i % 3) * 0.004, 0.025 + i * 0.05, 0) if i < count else Vector3(0.13, 0.025, 0.04)
		loft(geo, mat, [[-0.024, 0.055, 0.055], [0.024, 0.055, 0.055], null, [0.024, 0.055, 0.055], [0.024, 0.038, 0.038], null, [0.024, 0.038, 0.038], [-0.024, 0.038, 0.038]], at(spot.x, spot.y, spot.z), 20)
		loft(geo, Geo.material(CARD[2], 0.9), [[0.0245, 0.04, 0.04], [0.0245, 0.036, 0.036], [-0.02, 0.036, 0.036]], at(spot.x, spot.y, spot.z), 16)
	return geo


static func label_rolls() -> Geo:
	var geo := Geo.new()
	for i in 4:
		var spot := Vector3(-0.08 + (i % 2) * 0.16, 0.05 + (i / 2) * 0.1, (i / 2) * 0.01)
		geo.cylinder(Geo.material(Color(0.93, 0.93, 0.9), 0.8), 0.07, 0.098, spot, Vector3.ZERO, -1.0, 22)
		geo.cylinder(dark(), 0.02, 0.0995, spot, Vector3.ZERO, -1.0, 12)
	return geo


## Bündel Arbeitshandschuhe mit Banderole.
static func gloves(count: int) -> Geo:
	var geo := Geo.new()
	for i in count:
		var tone: Color = [Color(0.18, 0.2, 0.22), Color(0.55, 0.42, 0.15)][i % 2]
		var y := 0.016 + i * 0.03
		geo.box(cloth(tone), Vector3(0.1, 0.026, 0.15), Vector3(0, y, 0), Vector3.ZERO, 0.012)
		for k in 4:
			geo.box(cloth(tone), Vector3(0.02, 0.02, 0.08), Vector3(-0.036 + k * 0.024, y, 0.1 + (0.008 if k in [1, 2] else 0.0)), Vector3.ZERO, 0.009)
		geo.box(cloth(tone), Vector3(0.02, 0.02, 0.07), Vector3(0.062, y, 0.03), Vector3(0, 32, 0), 0.009)
	geo.box(white(), Vector3(0.108, count * 0.03 + 0.006, 0.04), Vector3(0, count * 0.015, -0.03), Vector3.ZERO, 0.004)
	return geo


static func folded_vests(count: int) -> Geo:
	var geo := Geo.new()
	for i in count:
		var y := 0.02 + i * 0.035
		geo.box(cloth(VEST if i % 3 else VEST_YELLOW), Vector3(0.26, 0.033, 0.3), Vector3(0, y, 0), Vector3(0, (i * 53) % 9 - 4, 0), 0.013)
		geo.box(Geo.material(Color(0.82, 0.84, 0.82), 0.3), Vector3(0.04, 0.034, 0.302), Vector3(0.05, y, 0.001), Vector3(0, (i * 53) % 9 - 4, 0), 0.008)
	return geo


static func canister(color: Color, label: String) -> Geo:
	var geo := Geo.new()
	var mat := Geo.material(color, 0.35)
	geo.box(mat, Vector3(0.18, 0.24, 0.13), Vector3(0, 0.12, 0), Vector3.ZERO, 0.022)
	geo.hose(mat, 0.012, [Vector3(-0.06, 0.235, 0), Vector3(-0.05, 0.285, 0), Vector3(0.0, 0.285, 0), Vector3(0.015, 0.235, 0)], 4)
	geo.cylinder(dark(), 0.022, 0.035, Vector3(0.055, 0.255, 0), Vector3.ZERO, -1.0, 14)
	RoomPrint.put(geo, label, 0.13, at(0, 0.115, 0.0655))
	return geo


## Sprühflasche
static func spray(color: Color, label: String) -> Geo:
	var geo := Geo.new()
	var mat := Geo.material(color, 0.3)
	loft(geo, mat, [[0.0, 0.03, 0.022], [0.005, 0.042, 0.03], [0.13, 0.042, 0.03], [0.175, 0.016, 0.016], [0.2, 0.014, 0.014]], Transform3D.IDENTITY, 14, 2.6)
	geo.box(white(), Vector3(0.022, 0.032, 0.075), Vector3(0, 0.215, 0.015), Vector3.ZERO, 0.006)
	geo.box(Geo.material(Color(0.75, 0.1, 0.06), 0.4), Vector3(0.01, 0.04, 0.008), Vector3(0, 0.185, 0.035), Vector3(20, 0, 0), 0.003)
	RoomPrint.put(geo, label, 0.085, at(0, 0.075, 0.0312))
	return geo


## Putzwagen: zwei Eimer, Presse, Müllsack, Ablage mit Flaschen und Lappen, Mopp.
static func mop_cart() -> Geo:
	var geo := Geo.new()
	var frame := Geo.material(Color(0.55, 0.57, 0.6), 0.35, 0.6)
	geo.box(Geo.material(Color(0.25, 0.28, 0.32), 0.6), Vector3(0.95, 0.05, 0.46), Vector3(0, 0.13, 0), Vector3.ZERO, 0.02)
	for x: float in [-0.42, 0.42]:
		for z: float in [-0.18, 0.18]:
			_castor(geo, Vector3(x, 0, z), 0.04)
			geo.rod(frame, 0.012, Vector3(x * 0.98 if x < 0 else 0.08, 0.15, z), Vector3(x * 0.98 if x < 0 else 0.08, 0.96, z), 8)
	for z: float in [-0.18, 0.18]:
		geo.rod(frame, 0.012, Vector3(-0.41, 0.96, z), Vector3(0.08, 0.96, z), 8)
	for x: float in [-0.41, 0.08]:
		geo.rod(frame, 0.012, Vector3(x, 0.96, -0.18), Vector3(x, 0.96, 0.18), 8)
	# Müllsack hängt im Rahmen, darüber die Ablage
	loft(geo, Geo.material(Color(0.12, 0.3, 0.6), 0.3), [[0.22, 0.01, 0.01], [0.22, 0.13, 0.1], [0.3, 0.18, 0.13], [0.6, 0.185, 0.14], [0.86, 0.2, 0.155], [0.965, 0.215, 0.17], [0.95, 0.225, 0.185], [0.9, 0.225, 0.185], null, [0.965, 0.215, 0.17], [0.85, 0.19, 0.145], [0.62, 0.17, 0.12], [0.62, 0.001, 0.001]],
			at(-0.165, 0, 0), 24, 3.4, 0.035)
	for part: Array in [[0.2, Color(0.1, 0.28, 0.62)], [0.0, Color(0.72, 0.08, 0.06)]]:
		merge(geo, bucket(part[1]), at(0.29, 0.155, part[0] * 1.05 - 0.105))
	# Presse über dem roten Eimer
	geo.box(Geo.material(Color(0.9, 0.7, 0.06), 0.5), Vector3(0.2, 0.17, 0.15), Vector3(0.29, 0.47, -0.1), Vector3.ZERO, 0.02)
	geo.box(dark(), Vector3(0.15, 0.004, 0.1), Vector3(0.29, 0.556, -0.1))
	geo.rod(frame, 0.01, Vector3(0.39, 0.5, -0.1), Vector3(0.44, 0.78, -0.1), 8)
	geo.cylinder(dark(), 0.015, 0.09, Vector3(0.446, 0.81, -0.1), Vector3(0, 0, -10), -1.0, 10)
	# Mopp lehnt am Rahmen
	geo.rod(Geo.material(Color(0.75, 0.77, 0.79), 0.3, 0.7), 0.011, Vector3(0.29, 0.5, -0.1), Vector3(0.12, 1.5, -0.14), 10)
	geo.cylinder(Geo.material(Color(0.1, 0.28, 0.62), 0.5), 0.014, 0.16, Vector3(0.131, 1.43, -0.137), Vector3(2.3, 0, 9.7), -1.0, 10)
	merge(geo, spray(Color(0.75, 0.85, 0.9), "reiniger"), at(0.12, 0.16, 0.13, Vector3(0, 20, 0)))
	merge(geo, spray(Color(0.8, 0.9, 0.75), "seife"), at(0.13, 0.16, 0.02, Vector3(0, -15, 0)))
	merge(geo, towel(Color(0.85, 0.75, 0.2), 0.2), at(-0.16, 0.97, 0.19))
	return geo


static func bucket(color: Color) -> Geo:
	var geo := Geo.new()
	loft(geo, Geo.material(color, 0.45), [[0.0, 0.001, 0.001], [0.0, 0.085, 0.085], null, [0.0, 0.085, 0.085], [0.24, 0.115, 0.115], [0.245, 0.122, 0.122], [0.23, 0.122, 0.122], null, [0.245, 0.12, 0.12], [0.244, 0.108, 0.108], [0.1, 0.092, 0.092], null,
			[0.13, 0.095, 0.095], [0.13, 0.001, 0.001]], Transform3D.IDENTITY, 22)
	geo.hose(steel(), 0.004, [Vector3(-0.12, 0.225, 0), Vector3(-0.1, 0.17, 0.09), Vector3(0, 0.14, 0.128), Vector3(0.1, 0.17, 0.09), Vector3(0.12, 0.225, 0)], 5)
	return geo


## Besen (0), Schrubber (1) oder Kehrschaufel (2), hängt an der Wand.
static func broom(kind: int) -> Geo:
	var geo := Geo.new()
	var stick := Wear.wood(Color(0.9, 0.74, 0.54), 0.9)
	geo.box(dark(), Vector3(0.05, 0.05, 0.03), Vector3(0, 1.55, 0.015), Vector3.ZERO, 0.006)
	geo.rod(stick if kind != 1 else Geo.material(Color(0.7, 0.72, 0.74), 0.3, 0.7), 0.012, Vector3(0, 0.36, 0.045), Vector3(0, 1.72, 0.045), 10)
	if kind == 2:
		geo.box(Geo.material(Color(0.5, 0.52, 0.54), 0.4, 0.7), Vector3(0.24, 0.26, 0.008), Vector3(0, 0.23, 0.05), Vector3(-6, 0, 0), 0.002)
		for x: float in [-0.12, 0.12]:
			geo.box(Geo.material(Color(0.5, 0.52, 0.54), 0.4, 0.7), Vector3(0.006, 0.24, 0.05), Vector3(x, 0.24, 0.07), Vector3(-6, 0, 0))
		return geo
	var wide := 0.4 if kind == 0 else 0.26
	geo.box(stick if kind == 0 else Geo.material(Color(0.1, 0.3, 0.6), 0.5), Vector3(wide, 0.045, 0.06), Vector3(0, 0.36, 0.045), Vector3.ZERO, 0.01)
	var bristle := cloth(Color(0.5, 0.12, 0.08) if kind == 0 else Color(0.8, 0.8, 0.75))
	for i in int(wide / 0.022):
		for z: float in [0.028, 0.062]:
			geo.box(bristle, Vector3(0.017, 0.09, 0.02), Vector3(-wide / 2 + 0.013 + i * 0.022, 0.295, z), Vector3((z - 0.045) * -500, 0, 0))
	return geo


## Zusammengeklappte Stufenleiter, lehnt an der Wand.
static func ladder() -> Geo:
	var geo := Geo.new()
	var mat := Geo.material(Color(0.72, 0.74, 0.76), 0.35, 0.7)
	var lean := at(0, 0, 0.42, Vector3(-9, 0, 0))
	var part := Geo.new()
	for x: float in [-1.0, 1.0]:
		part.box(mat, Vector3(0.026, 2.1, 0.065), Vector3(x * 0.22, 1.05, 0), Vector3(0, 0, x * 1.4), 0.004)
		part.box(mat, Vector3(0.022, 1.95, 0.035), Vector3(x * 0.19, 0.98, -0.06), Vector3(0, 0, x * 1.4), 0.004)
		part.box(dark(), Vector3(0.036, 0.05, 0.075), Vector3(x * 0.245, 0.025, 0), Vector3.ZERO, 0.006)
	for i in 7:
		part.box(mat, Vector3(0.44 - i * 0.008, 0.022, 0.08), Vector3(0, 0.27 + i * 0.255, 0.004), Vector3.ZERO, 0.004)
		for k in 3:
			part.box(dark(), Vector3(0.4 - i * 0.008, 0.002, 0.006), Vector3(0, 0.282 + i * 0.255, -0.02 + k * 0.022))
	part.box(Geo.material(Color(0.7, 0.07, 0.05), 0.5), Vector3(0.42, 0.04, 0.13), Vector3(0, 2.1, -0.02), Vector3.ZERO, 0.01)
	RoomPrint.put(part, "leiter", 0.05, at(0.222, 1.2, 0.0335, Vector3(0, 0, 88.6)))
	merge(geo, part, lean)
	return geo


## Sicherungskasten mit offener Tür, darunter und darüber Kabelkanäle.
static func fuse_box() -> Geo:
	var geo := Geo.new()
	var mat := Wear.lacquer(Color(0.72, 0.74, 0.73))
	geo.box(mat, Vector3(0.56, 0.62, 0.14), Vector3(0, 1.5, 0.07), Vector3.ZERO, 0.006)
	RoomPrint.put(geo, "sicherungen", 0.23, at(0, 1.56, 0.1415))
	geo.box(Geo.material(Color(0.93, 0.92, 0.88), 0.9), Vector3(0.3, 0.1, 0.002), Vector3(-0.08, 1.32, 0.141))
	var leaf := Geo.new()
	leaf.box(mat, Vector3(0.55, 0.61, 0.016), Vector3(0.275, 1.5, 0), Vector3.ZERO, 0.004)
	RoomPrint.put(leaf, "spannung", 0.14, at(0.275, 1.55, 0.0095))
	RoomPrint.put(leaf, "spannung", 0.14, at(0.275, 1.55, -0.0095, Vector3(0, 180, 0)))
	leaf.cylinder(dark(), 0.014, 0.014, Vector3(0.51, 1.5, 0.012), Vector3(90, 0, 0), -1.0, 12)
	merge(geo, leaf, at(-0.28, 0, 0.148, Vector3(0, -163, 0)))
	var duct := Geo.material(Color(0.82, 0.83, 0.81), 0.5)
	geo.box(duct, Vector3(0.12, 0.93, 0.05), Vector3(0.1, 2.28, 0.025), Vector3.ZERO, 0.004)
	geo.box(duct, Vector3(0.06, 1.18, 0.04), Vector3(-0.15, 0.59, 0.02), Vector3.ZERO, 0.004)
	geo.box(white(), Vector3(0.085, 0.085, 0.04), Vector3(-0.15, 0.35, 0.045), Vector3.ZERO, 0.006)
	geo.cylinder(dark(), 0.022, 0.003, Vector3(-0.15, 0.35, 0.066), Vector3(90, 0, 0), -1.0, 16)
	return geo


## Stapel leerer Paletten, quer 1,2 m breit und 0,8 m tief, die Rückkante bei z = 0.
static func pallets(count: int) -> Geo:
	var geo := Geo.new()
	var woods: Array[Material] = [Wear.wood(Color(0.86, 0.7, 0.5), 0.9), Wear.wood(Color(0.62, 0.52, 0.42), 0.9)]
	for i in count:
		var part := Geo.new()
		var wood := woods[i % 2]
		for z: float in [-0.35, 0.0, 0.35]:
			part.box(wood, Vector3(1.2, 0.022, 0.1), Vector3(0, 0.011, z))
			for x: float in [-0.53, 0.0, 0.53]:
				part.box(wood, Vector3(0.14, 0.078, 0.1), Vector3(x, 0.061, z))
		for x: float in [-0.53, 0.0, 0.53]:
			part.box(wood, Vector3(0.14, 0.022, 0.8), Vector3(x, 0.111, 0))
		for z: float in [-0.33, -0.165, 0.0, 0.165, 0.33]:
			part.box(wood, Vector3(1.2, 0.022, 0.13), Vector3(0, 0.133, z))
		merge(geo, part, at([0.0, 0.02, -0.015, 0.01][i % 4], i * 0.145, 0.42 + [0.0, -0.01, 0.015][i % 3], Vector3(0, [0.0, 1.2, -0.9, 0.5][i % 4], 0)))
	return geo


## Aufgestelltes Warnschild "nass"
static func wet_sign() -> Geo:
	var geo := Geo.new()
	for side: float in [-1.0, 1.0]:
		var place := at(0, 0, side * 0.12, Vector3(0, 0.0 if side > 0.0 else 180.0, 0)) * at(0, 0, 0, Vector3(-11, 0, 0))
		var part := Geo.new()
		part.box(Geo.material(Color(1.0, 0.76, 0.04), 0.45), Vector3(0.28, 0.6, 0.012), Vector3(0, 0.3, 0), Vector3.ZERO, 0.005)
		RoomPrint.put(part, "rutschig", 0.34, at(0, 0.33, 0.0068))
		merge(geo, part, place)
	return geo


## Getränkekiste mit zwölf Flaschen; empty: leere, durchscheinende Flaschen ohne Deckel.
static func crate(color: Color, empty: bool) -> Geo:
	var geo := Geo.new()
	var mat := Geo.material(color, 0.45)
	const WIDE := 0.4
	const DEEP := 0.3
	const HIGH := 0.27
	geo.box(mat, Vector3(WIDE - 0.02, 0.012, DEEP - 0.02), Vector3(0, 0.012, 0))
	for side: float in [-1.0, 1.0]:
		geo.box(mat, Vector3(WIDE, 0.15, 0.012), Vector3(0, 0.08, side * (DEEP / 2 - 0.006)), Vector3.ZERO, 0.004)
		geo.box(mat, Vector3(WIDE, 0.045, 0.014), Vector3(0, HIGH - 0.022, side * (DEEP / 2 - 0.007)), Vector3.ZERO, 0.004)
		geo.box(mat, Vector3(0.012, 0.15, DEEP), Vector3(side * (WIDE / 2 - 0.006), 0.08, 0), Vector3.ZERO, 0.004)
		geo.box(mat, Vector3(0.014, 0.035, DEEP), Vector3(side * (WIDE / 2 - 0.007), HIGH - 0.018, 0), Vector3.ZERO, 0.004)
		for z: float in [-1.0, 0.0, 1.0]:
			geo.box(mat, Vector3(0.014, HIGH, 0.03), Vector3(side * (WIDE / 2 - 0.007), HIGH / 2, z * (DEEP / 2 - 0.015)), Vector3.ZERO, 0.004)
			geo.box(mat, Vector3(0.03, HIGH, 0.014), Vector3(z * (WIDE / 2 - 0.09), HIGH / 2, side * (DEEP / 2 - 0.007)), Vector3.ZERO, 0.004)
	var glass := Geo.material(Color(0.28, 0.4, 0.34) if empty else Color(0.1, 0.24, 0.14), 0.12)
	for i in 12:
		if empty and i in [4, 9]:
			continue
		var spot := Vector3(-0.142 + (i % 4) * 0.095, 0.018, -0.095 + (i / 4) * 0.095)
		loft(geo, glass, [[0.0, 0.036, 0.036], [0.16, 0.036, 0.036], [0.21, 0.015, 0.015], [0.262, 0.013, 0.013], [0.262, 0.001, 0.001]], at(spot.x, spot.y, spot.z), 9)
		if not empty:
			geo.cylinder(Geo.material(Color(0.8, 0.8, 0.82), 0.3, 0.6), 0.0145, 0.012, spot + Vector3(0, 0.262, 0), Vector3.ZERO, -1.0, 9)
	return geo


## Sack Leergut: durchsichtig blau, mit Dosen und Flaschen, die sich abzeichnen.
static func sack_of_empties() -> Geo:
	var geo := Geo.new()
	loft(geo, Geo.material(Color(0.45, 0.6, 0.75), 0.18), [[0.0, 0.01, 0.01], [0.0, 0.2, 0.18], [0.1, 0.25, 0.22], [0.35, 0.24, 0.21], [0.52, 0.15, 0.13], [0.6, 0.04, 0.035], [0.64, 0.05, 0.05], [0.7, 0.09, 0.07], [0.69, 0.001, 0.001]], Transform3D.IDENTITY, 28, 2.3, 0.07)
	geo.cylinder(white(), 0.043, 0.012, Vector3(0, 0.605, 0), Vector3.ZERO, -1.0, 12)
	return geo


static func cans(count: int, color: Color) -> Geo:
	var geo := Geo.new()
	for i in count:
		var level := 0 if i < count * 2 / 3 else 1
		var column := i if level == 0 else i - count * 2 / 3
		var spot := Vector3((column / 2) * 0.105 - count * 0.017, 0.06 + level * 0.118, (column % 2) * 0.105 - 0.052)
		geo.cylinder(Geo.material(Color(0.75, 0.76, 0.77), 0.25, 0.85), 0.05, 0.116, spot, Vector3.ZERO, -1.0, 18)
		geo.cylinder(Geo.material(color, 0.6), 0.0505, 0.09, spot, Vector3.ZERO, -1.0, 18)
		geo.cylinder(Geo.material(Color(0.92, 0.9, 0.82), 0.6), 0.0508, 0.03, spot, Vector3.ZERO, -1.0, 18)
	return geo


## Säcke Mehl oder Zucker, übereinander.
static func flour(count: int) -> Geo:
	var geo := Geo.new()
	for i in count:
		loft(geo, cloth(Color(0.86, 0.82, 0.72)), [[-0.05, 0.01, 0.01], [-0.05, 0.2, 0.12], [-0.03, 0.23, 0.145], [0.0, 0.235, 0.15], [0.035, 0.22, 0.14], [0.05, 0.16, 0.1], [0.052, 0.001, 0.001]], at(0, 0.05 + i * 0.095, 0, Vector3(0, (i * 71) % 11 - 5, 0)), 24, 4.0, 0.012)
		RoomPrint.put(geo, ["MEHL", "ZUCKER"][i % 2], 0.06, at(0, 0.05 + i * 0.095, 0.158))
	return geo


static func paper_rolls(count: int) -> Geo:
	var geo := Geo.new()
	var mat := Geo.material(Color(0.93, 0.92, 0.89), 0.95)
	for i in count:
		var spot := Vector3((i % 3) * 0.13 - 0.13, 0.12 + (i / 3) * 0.24, 0)
		geo.cylinder(mat, 0.062, 0.235, spot, Vector3.ZERO, -1.0, 18)
		geo.cylinder(Geo.material(CARD[0], 0.9), 0.02, 0.237, spot, Vector3.ZERO, -1.0, 10)
	return geo


static func freezer() -> Geo:
	var geo := Geo.new()
	var mat := Geo.material(Color(0.86, 0.87, 0.87), 0.3)
	geo.box(dark(), Vector3(1.24, 0.06, 0.56), Vector3(0, 0.03, 0.33))
	geo.box(mat, Vector3(1.3, 0.76, 0.62), Vector3(0, 0.44, 0.33), Vector3.ZERO, 0.02)
	geo.box(mat, Vector3(1.31, 0.075, 0.64), Vector3(0, 0.865, 0.335), Vector3.ZERO, 0.02)
	geo.box(dark(), Vector3(1.29, 0.01, 0.61), Vector3(0, 0.824, 0.33))
	geo.box(Geo.material(Color(0.4, 0.42, 0.44), 0.4), Vector3(0.24, 0.035, 0.025), Vector3(0, 0.86, 0.662), Vector3.ZERO, 0.008)
	geo.box(dark(), Vector3(0.3, 0.14, 0.004), Vector3(0.42, 0.16, 0.641))
	for i in 5:
		geo.box(mat, Vector3(0.28, 0.008, 0.012), Vector3(0.42, 0.11 + i * 0.026, 0.645))
	geo.box(Geo.material(Color(0.2, 0.9, 0.35), 0.4, 0.0, 1.5), Vector3(0.012, 0.012, 0.004), Vector3(0.22, 0.2, 0.642))
	return geo


## Hoher Getränkekühlschrank mit Glastür und Licht.
static func fridge() -> Geo:
	var geo := Geo.new()
	var mat := Wear.lacquer(Color(0.2, 0.22, 0.25))
	const WIDE := 0.68
	for x: float in [-1.0, 1.0]:
		geo.box(mat, Vector3(0.05, 1.95, 0.62), Vector3(x * (WIDE / 2 - 0.025), 0.975, 0.33), Vector3.ZERO, 0.006)
	geo.box(mat, Vector3(WIDE, 0.22, 0.62), Vector3(0, 0.11, 0.33), Vector3.ZERO, 0.006)
	geo.box(mat, Vector3(WIDE, 0.2, 0.63), Vector3(0, 1.85, 0.335), Vector3.ZERO, 0.006)
	geo.box(white(), Vector3(WIDE - 0.08, 1.6, 0.02), Vector3(0, 1.0, 0.05))
	geo.box(Geo.material(Color(0.95, 0.98, 1.0), 0.5, 0.0, 1.6), Vector3(WIDE - 0.14, 0.02, 0.05), Vector3(0, 1.735, 0.56))
	var tones: Array[Color] = [Color(0.1, 0.35, 0.65), Color(0.75, 0.25, 0.05), Color(0.15, 0.5, 0.2), Color(0.8, 0.8, 0.82)]
	for level in 4:
		var y := 0.25 + level * 0.37
		geo.box(steel(), Vector3(WIDE - 0.1, 0.008, 0.5), Vector3(0, y, 0.32))
		for i in 6:
			if (i * 7 + level * 5) % 9 == 0:
				continue
			for z: float in [0.5, 0.4]:
				loft(geo, Geo.material(tones[(level + i / 3) % 4], 0.15), [[0.0, 0.032, 0.032], [0.16, 0.034, 0.034], [0.22, 0.014, 0.014], [0.25, 0.013, 0.013], [0.252, 0.001, 0.001]], at(-0.225 + i * 0.09, y + 0.004, z), 10)
	for x: float in [-1.0, 1.0]:
		geo.box(dark(), Vector3(0.045, 1.54, 0.03), Vector3(x * (WIDE / 2 - 0.03), 0.985, 0.655), Vector3.ZERO, 0.004)
	for y: float in [0.235, 1.735]:
		geo.box(dark(), Vector3(WIDE - 0.02, 0.045, 0.03), Vector3(0, y, 0.655), Vector3.ZERO, 0.004)
	geo.box(KitchenParts.clear(Color(0.35, 0.42, 0.44, 0.07)), Vector3(WIDE - 0.1, 1.46, 0.008), Vector3(0, 0.985, 0.655))
	geo.box(steel(), Vector3(0.018, 0.5, 0.022), Vector3(WIDE / 2 - 0.035, 1.05, 0.69), Vector3.ZERO, 0.006)
	RoomPrint.put(geo, "wasser", 0.17, at(0, 1.85, 0.6515))
	return geo


static func helmet(color: Color) -> Geo:
	var geo := Geo.new()
	var mat := Geo.material(color, 0.35)
	loft(geo, mat, [[0.0, 0.125, 0.155, 0.015], [0.006, 0.125, 0.155, 0.015], [0.012, 0.108, 0.132], [0.07, 0.102, 0.125], [0.11, 0.075, 0.095], [0.13, 0.035, 0.05], [0.133, 0.001, 0.001]], Transform3D.IDENTITY, 24)
	geo.box(mat, Vector3(0.03, 0.02, 0.2), Vector3(0, 0.12, 0), Vector3.ZERO, 0.009)
	return geo


# --- Zusammensetzen -----------------------------------------------------------------------------


## Hängt ein fertiges Teil an ein anderes. Farben der Eckpunkte bleiben für beide gültig.
static func merge(into: Geo, piece: Geo, place: Transform3D) -> void:
	for mat: Material in piece._surfaces:
		_level_colors(into, mat, not (piece._surfaces[mat] as Geo.Part).colors.is_empty())
		into.append(mat, _full(piece._arrays(mat), into, mat), place, place.basis)


## Wie merge, legt aber einfarbige Stoffe zusammen: Sie werden zu wenigen Flächen mit gefärbten Eckpunkten.
static func pour(into: Geo, piece: Geo, place: Transform3D) -> void:
	for mat: Material in piece._surfaces:
		var plain := mat as StandardMaterial3D
		if plain == null or plain.albedo_texture or plain.emission_energy_multiplier > 0.0 or plain.transparency or plain.has_meta(Geo.FLAT):
			_level_colors(into, mat, not (piece._surfaces[mat] as Geo.Part).colors.is_empty())
			into.append(mat, _full(piece._arrays(mat), into, mat), place, place.basis)
			continue
		var arrays := piece._arrays(mat)
		var colors := PackedColorArray()
		colors.resize((arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
		colors.fill(plain.albedo_color)
		arrays[Mesh.ARRAY_COLOR] = colors
		arrays[Mesh.ARRAY_TEX_UV2] = null
		into.append(_shared(plain), arrays, place, place.basis)


static var _tints := {}


## Gemeinsamer Stoff für alle Farben gleicher Rauheit und Metallart.
static func _shared(like: StandardMaterial3D) -> StandardMaterial3D:
	var rough: float = [0.05, 0.14, 0.3, 0.5, 0.95].reduce(func(best: float, step: float) -> float:
		return step if absf(step - like.roughness) < absf(best - like.roughness) else best)
	var key := Vector2(rough, 1.0 if like.metallic > 0.9 else 0.75 if like.metallic > 0.4 else 0.0)
	if not _tints.has(key):
		var look := StandardMaterial3D.new()
		look.vertex_color_use_as_albedo = true
		look.vertex_color_is_srgb = true
		look.roughness = key.x
		look.metallic = key.y
		Geo.like_all(look)
		look.emission = Color.BLACK
		_tints[key] = look
	return _tints[key]


static func _level_colors(into: Geo, mat: Material, wanted: bool) -> void:
	if wanted and into._surfaces.has(mat):
		var part: Geo.Part = into._surfaces[mat]
		if part.colors.size() < part.points.size():
			var had := part.colors.size()
			part.colors.resize(part.points.size())
			for i in range(had, part.points.size()):
				part.colors[i] = Color.WHITE


static func _full(arrays: Array, into: Geo, mat: Material) -> Array:
	if arrays[Mesh.ARRAY_COLOR] == null and into._surfaces.has(mat) and not (into._surfaces[mat] as Geo.Part).colors.is_empty():
		var colors := PackedColorArray()
		colors.resize((arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
		colors.fill(Color.WHITE)
		arrays[Mesh.ARRAY_COLOR] = colors
	return arrays
