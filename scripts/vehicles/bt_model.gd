class_name BtModel
## Aussehen des großen BT: hoher Niederhubwagen mit Quersitz und langer Gabel für mehrere Paletten.
## Nur Netze und Ankerpunkte; Fahren, Kollision und Gabelhub macht das Fahrzeug.
##   var parts := BtModel.build(body, fork, "85")
##   parts.knob.rotation.y = lenkkurbel; parts.drive.rotation.y = lenkung; Räder in parts.rollers drehen um x
##   parts.lever.rotation.z (Gabelhebel), parts.pedals[i].rotation.z (Pedale, links nach vorn, rechts zur Gabel)
##   parts.lens.emission_energy_multiplier (Scheinwerfer), parts.tail_lens (Rücklicht)
## Achsen: Ursprung am Boden, -Z Stirnseite mit Trittstufe, +Z Gabel. Der Fahrer sitzt quer und schaut nach +X.

const PLACES := 3
const SPACING := 1.22

# --- Größe: hier umstellen ---
## Oberkante Sitzpolster über dem Boden. Kabine, Rand, Haube und alle Ankerpunkte wandern mit.
const SEAT_HEIGHT := 1.8
const WIDTH := 1.0

# --- Ankerpunkte ---
## Mitte des Sitzpolsters, Ursprung des ganzen Fahrerplatzes
const SEAT := Vector3(-0.13, SEAT_HEIGHT, -0.95)
const HIP := SEAT + Vector3(-0.04, 0.105, 0)
## Links, rechts. Links vom Fahrer liegt die Stirnseite.
const FEET: Array[Vector3] = [SEAT + Vector3(0.38, -0.325, -0.19), SEAT + Vector3(0.38, -0.325, 0.07)]
## Beides vor dem linken Arm, damit man es auch beim Blick in Fahrtrichtung sieht.
const HANDS: Array[Vector3] = [SEAT + Vector3(0.31, 0.42, -0.36), SEAT + Vector3(0.33, 0.312, -0.08)]
const EYE := SEAT + Vector3(0.07, 0.885, 0)
## So weit ist die Figur gegenüber der Fahrtrichtung gedreht (um Y).
const SEAT_TURN := -PI / 2
const KNOB := SEAT + Vector3(0.31, 0.35, -0.36)
## Der Knauf sitzt am Rand der Kurbel; so liegt seine Mitte in ihrem Raum.
const CRANK := Vector3(0, 0.07, -0.078)
## Gelenk des Gabelhebels und der Kugel darauf; Ferse und Sohle auf den Pedalen, links geht es zur Stirnseite, rechts zur Gabel.
const LEVER := SEAT + Vector3(0.33, 0.25, -0.08)
const LEVER_BALL := Vector3(0, 0.064, 0)
const PEDAL_BACK := 0.07
const DRIVE := Vector3(0, 0.14, -1.05)
const BEAM := Vector3(0, 0.75, FRONT - 0.03)
const TAIL := Vector3(0, HOOD - 0.52, BACK + 0.02)
## Trittstufen von unten nach oben, gleichmäßig bis zum Boden der Kabine
const FIRST_STEP := 0.47
const STEP_RISE := (FLOOR - FIRST_STEP) / 3
const STEPS: Array[Vector3] = [Vector3(0, FIRST_STEP, FRONT + 0.1), Vector3(0, FIRST_STEP + STEP_RISE, FRONT + 0.12),
		Vector3(0, FIRST_STEP + STEP_RISE * 2, FRONT + 0.14)]
const STEP := Vector3(0, FIRST_STEP, FRONT + 0.1)
## Mitte der Paletten auf der Gabel, die innerste zuerst.
const LOADS: Array[float] = [0.86, 0.86 + SPACING, 0.86 + SPACING * 2]
const FORK_TIP := 1.5 + SPACING * (PLACES - 1)
const SCREEN_SIZE := Vector2(0.14, 0.105)
const BOARD_SIZE := Vector2(0.23, 0.31)
## Mitte von Bildschirm und Klemmbrett, +Z zum Kopf.
static var SCREEN := _facing(Vector3(0.25, HOOD + 0.036, -0.33), 18.0)
static var BOARD := _facing(Vector3(-HALF + 0.21, HOOD + 0.03, -0.3), 42.0)

# --- Maße ---
const HALF := WIDTH / 2
const FRONT := -1.55
const BACK := 0.20
## Rundung der Ecken vorn und an der Gabel
const ROUND := 0.17
const ROUND_BACK := 0.045
const THICK := 0.05
const SKIRT_LOW := 0.07
const SKIRT := 0.44
const FLOOR := SEAT_HEIGHT - 0.345
## Trennwand zwischen Fahrer und Akku
const WALL := -0.47
## Rand um den Sitz und höchste Stelle der Haube dahinter
const RIM := SEAT_HEIGHT + 0.205
const HOOD := RIM + 0.02
## So viel fällt die Haube zur Gabel hin ab, damit man vom Sitz auf die Spitzen sieht.
const HOOD_DROP := 0.37
const HOOD_FROM := -0.15
## Halbe Breite der Tür mit der Nische darunter
const DOOR := HALF - 0.19
const NICHE_TOP := FLOOR - 0.1
const NICHE_DEEP := 0.3
## Hier wechselt an der Seite Grau zu Gelb.
const SEAM := -0.56

const YELLOW := Color(1.0, 0.64, 0.02)
const GREY := Color(0.36, 0.37, 0.39)
const PALE := Color(0.62, 0.64, 0.66)
const DARK := Color(0.13, 0.15, 0.18)
const SCRAPED := Color(0.72, 0.73, 0.74)

## [Ort, Umkreis, Stoß], wie stark sagt Wear.
const DENTS := [
	[Vector3(-HALF + 0.03, 0.28, FRONT + 0.06), 0.24, Vector3(0.05, 0.0, 0.05)],
	[Vector3(HALF, 0.34, -0.8), 0.22, Vector3(-0.035, 0.0, 0.0)],
	[Vector3(HALF - 0.04, 1.02, FRONT + 0.06), 0.16, Vector3(-0.025, 0.0, 0.03)],
	[Vector3(-HALF, 0.28, -0.1), 0.2, Vector3(0.03, 0.0, 0.0)],
]


## Zum Kopf gedreht und um flat Grad flacher gelegt, damit der Blick auf die Gabel frei bleibt.
static func _facing(at: Vector3, flat: float) -> Transform3D:
	return Transform3D(Basis.looking_at(at - EYE, Vector3.UP) * Basis(Vector3.RIGHT, deg_to_rad(-flat)), at)


## Baut alles in die übergebenen Knoten. fork ist nur, was sich hebt; die Lastrollen bleiben in body am Boden.
static func build(body: Node3D, fork: Node3D, number := "85") -> Dictionary:
	var salt := number.to_float()
	var look := {
		"yellow": Wear.lacquer(YELLOW, 0.0, {"reach": 1.0, "salt": salt}),
		"grey": Wear.lacquer(GREY, 0.0, {"reach": 0.7, "tender": 1.25, "soil": 0.8, "rubber": 0.45, "bare": SCRAPED, "salt": salt}),
		"pale": Wear.lacquer(PALE, 0.0, {"reach": 1.0, "soil": 0.8, "salt": salt}),
		"dark": Wear.plastic(DARK, 0.6, {"reach": 0.5, "salt": salt}),
		"rubber": Wear.plastic(Color(0.04, 0.04, 0.045), 0.9, {"reach": 0.4, "soil": 2.0}),
		"steel": Wear.lacquer(Color(0.7, 0.71, 0.73), 0.85, {"reach": 0.4, "coat": 0.0}),
		"seat": Wear.plastic(Color(0.05, 0.052, 0.058), 0.72, {"reach": 0.4, "soil": 0.7}),
		"seam": Geo.material(Color(0.03, 0.03, 0.03), 0.9),
	}
	var lens: StandardMaterial3D = Geo.material(Color(1.0, 0.95, 0.85), 0.2, 0.0, 2.0).duplicate()
	var tail: StandardMaterial3D = Geo.material(Color(0.9, 0.05, 0.03), 0.3, 0.0, 0.8).duplicate()
	var hull := Geo.new()
	_shell(hull, look)
	_front(hull, look, lens)
	_sides(hull, look)
	_fork_side(hull, look, tail)
	_cabin(hull, look)
	var place := Geo.new()
	_seat(place, look)
	_desk(place, look)
	for mat: Material in place._surfaces:
		hull.append(mat, place._arrays(mat), Transform3D(Basis.IDENTITY, SEAT), Basis.IDENTITY)
	_panels(hull, look)
	_prints(hull, number)
	_load_rollers(hull, look)
	Wear.dent(hull, DENTS)
	hull.instance(body, "Hull")
	_forks(fork, look, salt)
	var parts := _moving(body, look)
	parts.merge({"lens": lens, "tail_lens": tail})
	return parts


# --- Hülle --------------------------------------------------------------------------------------


## Oberkante der Hülle: hinten hohe Haube, zur Stirnseite hin niedriger, zur Gabel abgeschrägt.
static func _rim(z: float) -> float:
	if z > HOOD_FROM:
		return HOOD - pow((z - HOOD_FROM) / (BACK - HOOD_FROM), 1.5) * HOOD_DROP
	return lerpf(HOOD, RIM, smoothstep(WALL, WALL - 0.2, z))


## Umriss von oben (x, z), halbe Seite: von der Gabel nach vorn bis zur Tür. side spiegelt.
static func _outline(side: float, out := 0.0) -> PackedVector2Array:
	var points := PackedVector2Array()
	var half := HALF + out
	points.append(Vector2(side * (half - ROUND_BACK), BACK + out))
	for i in 5:
		var turn := (i / 4.0) * PI / 2
		points.append(Vector2(side * (half - ROUND_BACK + ROUND_BACK * sin(turn)), BACK + out - ROUND_BACK + ROUND_BACK * cos(turn)))
	for z: float in [0.15, 0.1, 0.05, 0.0, -0.07, HOOD_FROM, -0.3, WALL, WALL - 0.04, SEAM, SEAM - 0.004, WALL - 0.15, WALL - 0.2, -0.9, -1.15]:
		points.append(Vector2(side * half, z))
	for i in 9:
		var turn := (i / 8.0) * PI / 2
		points.append(Vector2(side * (half - ROUND + ROUND * cos(turn)), FRONT - out + ROUND - ROUND * sin(turn)))
	points.append(Vector2(side * DOOR, FRONT - out))
	return points


## Teil des Umrisses zwischen zwei Stellen auf z; ab der Rundung vorn zählt alles zum gelben Teil.
static func _cut(points: PackedVector2Array, from: float, to: float) -> PackedVector2Array:
	var result := PackedVector2Array()
	for point in points:
		if point.y <= from + 0.0001 and point.y >= to - 0.0001:
			result.append(point)
	return result


## Senkrechte Wand entlang path mit Dicke, runder Oberkante und weichen Normalen.
## high(z) oder low(z) sind Höhen; in zeigt, auf welcher Seite des Weges innen liegt.
static func _wall(geo: Geo, mat: Material, path: PackedVector2Array, low: float, high: Callable, inward: float, thick := THICK) -> void:
	const BEVEL := 0.008
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	var rows := 7
	for i in path.size():
		var ahead := (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
		var out := Vector2(ahead.y, -ahead.x) * -inward
		var top: float = high.call(path[i].y)
		var side := Vector3(out.x, 0, out.y)
		var base := Vector3(path[i].x, 0, path[i].y)
		var up := Vector3.UP
		points.append_array([base + up * low, base + up * (top - BEVEL), base - side * BEVEL + up * top,
				base - side * (thick - BEVEL) + up * top, base - side * thick + up * (top - BEVEL), base - side * thick + up * low, base + up * low])
		normals.append_array([side, side, up, up, -side, -side, -up])
	for i in path.size() - 1:
		for row in rows - 1:
			var a := i * rows + row
			var b := a + rows
			indices.append_array([a, b, a + 1, a + 1, b, b + 1] if inward < 0.0 else [a, a + 1, b, a + 1, b + 1, b])
	# Beide Enden schließen
	for end: int in [0, path.size() - 1]:
		var first := points.size()
		var face := (path[1] - path[0] if end == 0 else path[-2] - path[-1]).normalized()
		for row in [0, 1, 4, 5]:
			points.append(points[end * rows + row])
			normals.append(Vector3(-face.x, 0, -face.y))
		var flip := (end == 0) == (inward < 0.0)
		indices.append_array([first, first + 1, first + 2, first, first + 2, first + 3] if flip else [first, first + 2, first + 1, first, first + 3, first + 2])
	_put(geo, mat, points, normals, indices)


static func _put(geo: Geo, mat: Material, points: PackedVector3Array, normals: PackedVector3Array, indices: PackedInt32Array) -> void:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	geo.append(mat, arrays, Transform3D.IDENTITY, Basis.IDENTITY)


static func _shell(hull: Geo, look: Dictionary) -> void:
	var skirt := func(_z: float) -> float: return SKIRT
	var gap := func(_z: float) -> float: return SKIRT + 0.012
	for side: float in [-1.0, 1.0]:
		var line := _outline(side)
		_wall(hull, look.grey, line, SKIRT_LOW, skirt, side)
		_wall(hull, look.seam, _outline(side, -0.006), SKIRT - 0.02, gap, side, 0.03)
		_wall(hull, look.pale, _cut(line, BACK, SEAM), SKIRT + 0.008, _rim, side)
		_wall(hull, look.yellow, _cut(line, SEAM - 0.004, FRONT), SKIRT + 0.008, _rim, side)
		# Fuge zwischen Grau und Gelb
		hull.box(look.seam, Vector3(0.02, RIM - SKIRT - 0.02, 0.008), Vector3(side * (HALF - 0.012), (RIM + SKIRT) / 2, SEAM - 0.002))
	# Schürze vorn geschlossen, darüber die Tür
	hull.box(look.grey, Vector3(DOOR * 2 + 0.004, SKIRT - SKIRT_LOW, THICK), Vector3(0, (SKIRT + SKIRT_LOW) / 2, FRONT + THICK / 2))
	hull.box(look.yellow, Vector3(DOOR * 2 - 0.008, RIM - NICHE_TOP, THICK), Vector3(0, (RIM + NICHE_TOP) / 2, FRONT + THICK / 2 - 0.006), Vector3.ZERO, 0.01)
	hull.box(look.seam, Vector3(DOOR * 2 + 0.02, RIM - NICHE_TOP - 0.02, 0.01), Vector3(0, (RIM + NICHE_TOP) / 2 - 0.005, FRONT + THICK - 0.004))
	# Boden unter allem
	hull.box(look.dark, Vector3(HALF * 2 - 0.06, 0.04, BACK - FRONT - 0.1), Vector3(0, SKIRT_LOW + 0.03, (BACK + FRONT) / 2))


## Stirnseite: Trittnische, Tür mit Scharnieren und Griff, Stoßleiste, Licht.
static func _front(hull: Geo, look: Dictionary, lens: Material) -> void:
	var middle := (SKIRT + NICHE_TOP) / 2
	var high := NICHE_TOP - SKIRT
	hull.box(look.dark, Vector3(DOOR * 2, high, 0.02), Vector3(0, middle, FRONT + NICHE_DEEP))
	for side: float in [-1.0, 1.0]:
		hull.box(look.dark, Vector3(0.02, high, NICHE_DEEP), Vector3(side * (DOOR - 0.002), middle, FRONT + NICHE_DEEP / 2 + 0.004))
	hull.box(look.dark, Vector3(DOOR * 2, 0.02, NICHE_DEEP), Vector3(0, NICHE_TOP - 0.006, FRONT + NICHE_DEEP / 2 + 0.01))
	hull.box(look.dark, Vector3(DOOR * 2, 0.02, NICHE_DEEP), Vector3(0, SKIRT, FRONT + NICHE_DEEP / 2 + 0.01))
	# Trittstufen: Platte mit Riffeln, blanker Kante und Konsolen. Die unterste steht am weitesten vor.
	for step in STEPS:
		var back := FRONT + NICHE_DEEP - 0.01
		var edge := step.z - 0.125
		var deep := back - edge
		var z := (back + edge) / 2
		hull.box(look.grey, Vector3(DOOR * 2 - 0.05, 0.032, deep), Vector3(0, step.y, z), Vector3.ZERO, 0.008)
		for i in int((deep - 0.02) / 0.038):
			hull.box(look.rubber, Vector3(DOOR * 2 - 0.09, 0.008, 0.016), Vector3(0, step.y + 0.018, edge + 0.025 + i * 0.038))
		hull.box(look.steel, Vector3(DOOR * 2 - 0.05, 0.012, 0.006), Vector3(0, step.y + 0.007, edge - 0.002))
		for side: float in [-1.0, 1.0]:
			hull.hull(look.dark, [Vector2(edge + 0.03, 0.0), Vector2(edge + 0.03, 0.03), Vector2(back, 0.03), Vector2(back, -0.05)],
					0.02, Vector3(side * (DOOR - 0.07), step.y - 0.045, 0), 0.004, 0.004)
	# Haltegriffe beiderseits, von der zweiten Stufe bis zum Rand
	for side: float in [-1.0, 1.0]:
		var x := side * (DOOR + 0.035)
		var from := FIRST_STEP + 0.52
		hull.hose(look.rubber, 0.016, [Vector3(x, from, FRONT + 0.012), Vector3(x, from + 0.03, FRONT - 0.045), Vector3(x, from + 0.09, FRONT - 0.055),
				Vector3(x, RIM - 0.17, FRONT - 0.055), Vector3(x, RIM - 0.11, FRONT - 0.045), Vector3(x, RIM - 0.08, FRONT + 0.012)])
	# Lüfter hinten in der Nische
	hull.ring(look.steel, 0.05, 0.005, Vector3(0.17, 0.68, FRONT + NICHE_DEEP - 0.014), Vector3(90, 0, 0))
	for i in 5:
		var along := 2.0 * sqrt(0.0025 - pow((i - 2) * 0.018, 2))
		hull.box(look.steel, Vector3(along, 0.004, 0.004), Vector3(0.17, 0.68 + (i - 2) * 0.018, FRONT + NICHE_DEEP - 0.013))
	# Scharniere an der einen, Griffmulde an der anderen Seite
	for y: float in [NICHE_TOP + 0.1, (NICHE_TOP + RIM) / 2, RIM - 0.1]:
		hull.cylinder(look.steel, 0.009, 0.06, Vector3(-DOOR, y, FRONT - 0.01), Vector3.ZERO, -1.0, 12)
		hull.box(look.steel, Vector3(0.05, 0.04, 0.005), Vector3(-DOOR, y, FRONT - 0.007), Vector3.ZERO, 0.002)
	_recess(hull, look, Vector3(DOOR - 0.09, NICHE_TOP + 0.3, FRONT - 0.008), Vector2(0.1, 0.085), Vector3(0, 180, 0))
	# Klappe zum Antrieb in der Schürze
	for x: float in [-0.2, 0.2]:
		hull.box(look.seam, Vector3(0.005, 0.1, 0.004), Vector3(x, 0.375, FRONT - 0.0005))
	hull.box(look.seam, Vector3(0.405, 0.005, 0.004), Vector3(0, 0.325, FRONT - 0.0005))
	# Stoßleiste mit Schrauben, um die Ecken gezogen
	var low := func(_z: float) -> float: return 0.28
	for side: float in [-1.0, 1.0]:
		var line := _cut(_outline(side, 0.022), FRONT + 0.24, FRONT - 0.05)
		_wall(hull, look.rubber, line, 0.12, low, side, 0.022)
		for spot: Vector3 in [Vector3(HALF - 0.035, 0.0, -45), Vector3(0.27, 0.0, 0), Vector3(0.1, 0.0, 0)]:
			var z := FRONT - 0.024 if spot.z == 0.0 else FRONT + 0.034
			hull.cylinder(look.steel, 0.011, 0.008, Vector3(side * spot.x, 0.2, z), Vector3(90, side * spot.z, 0), -1.0, 10)
	hull.box(look.rubber, Vector3(DOOR * 2 + 0.004, 0.16, 0.022), Vector3(0, 0.2, FRONT - 0.011))
	# Leuchtstreifen in den Eckpfosten
	for side: float in [-1.0, 1.0]:
		hull.box(look.dark, Vector3(0.055, 0.28, 0.02), Vector3(side * (HALF - 0.105), 0.7, FRONT + 0.021), Vector3(0, side * -27, 0), 0.008)
		hull.box(lens, Vector3(0.03, 0.25, 0.008), Vector3(side * (HALF - 0.101), 0.7, FRONT + 0.011), Vector3(0, side * -27, 0), 0.003)


## Griffmulde: dunkles Loch mit Rahmen und Lippe. Schaut ohne Drehung nach +Z.
static func _recess(hull: Geo, look: Dictionary, at: Vector3, size: Vector2, turn: Vector3) -> void:
	var basis := Basis.from_euler(turn * (PI / 180.0))
	hull.box(look.dark, Vector3(size.x, size.y, 0.008), at, turn, 0.004)
	hull.box(look.seam, Vector3(size.x - 0.02, size.y - 0.02, 0.004), at + basis.z * 0.0035, turn)
	hull.box(look.dark, Vector3(size.x - 0.02, 0.012, 0.012), at + basis * Vector3(0, size.y / 2 - 0.016, 0.004), turn, 0.003)


## Lange Seiten: Akkufach mit Griffmulden, Lüftungsschlitze, Schrauben.
static func _sides(hull: Geo, look: Dictionary) -> void:
	var middle := middle_of_side()
	var long := BACK - SEAM - 0.1
	# Akkufach von der Schürze bis hier, darüber die Leiste mit den Griffmulden
	var top := HOOD - 0.945
	for side: float in [-1.0, 1.0]:
		var x := side * (HALF + 0.001)
		var turn := Vector3(0, side * 90, 0)
		hull.box(look.seam, Vector3(0.006, top + 0.13 - SKIRT, long + 0.012), Vector3(x, (top + 0.12 + SKIRT) / 2, middle))
		hull.box(look.dark, Vector3(0.012, top - SKIRT - 0.03, long), Vector3(x, (top + SKIRT) / 2 + 0.004, middle), Vector3.ZERO, 0.004)
		hull.box(look.dark, Vector3(0.018, 0.11, long), Vector3(x, top + 0.052, middle), Vector3.ZERO, 0.005)
		for z: float in [-0.19, 0.19]:
			_recess(hull, look, Vector3(x + side * 0.009, top + 0.052, middle + z), Vector2(0.135, 0.078), turn)
		# Lange schräge Schlitze oben, kurze unten im gelben Teil
		for i in 4:
			hull.box(look.seam, Vector3(0.006, 0.028, 0.32), Vector3(x, top + 0.24 + i * 0.085, middle), Vector3(9, 0, 0), 0.002)
		for i in 6:
			hull.box(look.seam, Vector3(0.006, 0.015, 0.17), Vector3(x, 0.58 + i * 0.05, SEAM - 0.2), Vector3.ZERO, 0.002)
		hull.box(look.seam, Vector3(0.004, 0.007, SEAM - FRONT - ROUND), Vector3(x, top + 0.12, (SEAM + FRONT + ROUND) / 2))
		for spot: Vector2 in [Vector2(0.5, SEAM - 0.05), Vector2(top + 0.07, SEAM - 0.05), Vector2(0.5, FRONT + 0.2), Vector2(top + 0.07, FRONT + 0.2),
				Vector2(HOOD - 0.42, 0.14), Vector2(HOOD - 0.42, SEAM + 0.05)]:
			hull.cylinder(look.steel, 0.009, 0.006, Vector3(x, spot.x, spot.y), Vector3(0, 0, 90), -1.0, 8)


## Rückwand zur Last: Führungen und Zylinder für den Gabelrücken, Rücklichter.
static func _fork_side(hull: Geo, look: Dictionary, tail: Material) -> void:
	hull.box(look.pale, Vector3(HALF * 2 - 0.08, HOOD - HOOD_DROP - SKIRT, 0.04), Vector3(0, (HOOD - HOOD_DROP + SKIRT) / 2, BACK - 0.02), Vector3.ZERO, 0.006)
	hull.box(look.grey, Vector3(HALF * 2 - 0.08, SKIRT - SKIRT_LOW, 0.03), Vector3(0, (SKIRT + SKIRT_LOW) / 2, BACK - 0.03))
	# Haube über Akku und Technik
	var profile: Array[Vector2] = [Vector2(WALL, HOOD - HOOD_DROP - 0.06), Vector2(WALL, HOOD - 0.004)]
	for i in 8:
		var z := lerpf(HOOD_FROM, BACK - 0.012, i / 7.0)
		profile.append(Vector2(z, _rim(z) - 0.004))
	profile.append(Vector2(BACK - 0.012, HOOD - HOOD_DROP - 0.06))
	hull.hull(look.dark, profile, (HALF - THICK) * 2 + 0.01, Vector3.ZERO, 0.004, 0.004)
	# Runder Wulst als Abschluss zur Last
	hull.cylinder(look.rubber, 0.016, (HALF - THICK) * 2, Vector3(0, HOOD - HOOD_DROP + 0.004, BACK - 0.018), Vector3(0, 0, 90), -1.0, 14)
	var chrome := Geo.material(Color(0.8, 0.82, 0.85), 0.12, 1.0)
	for side: float in [-1.0, 1.0]:
		hull.box(look.grey, Vector3(0.08, 0.6, 0.03), Vector3(side * (HALF - 0.14), 0.42, BACK + 0.012), Vector3.ZERO, 0.006)
		hull.cylinder(look.dark, 0.024, 0.18, Vector3(side * 0.12, 0.5, BACK + 0.02), Vector3.ZERO, -1.0, 16)
		hull.cylinder(chrome, 0.013, 0.24, Vector3(side * 0.12, 0.36, BACK + 0.02), Vector3.ZERO, -1.0, 12)
		hull.box(look.dark, Vector3(0.1, 0.044, 0.012), Vector3(side * (HALF - 0.12), TAIL.y, BACK + 0.001), Vector3.ZERO, 0.004)
		hull.box(tail, Vector3(0.084, 0.028, 0.006), Vector3(side * (HALF - 0.12), TAIL.y, BACK + 0.007), Vector3.ZERO, 0.003)
	hull.hose(look.rubber, 0.009, [Vector3(0.05, 0.62, BACK + 0.01), Vector3(0.055, 0.5, BACK + 0.04), Vector3(0.04, 0.36, BACK + 0.04), Vector3(0.05, 0.26, BACK + 0.015)])


# --- Fahrerplatz --------------------------------------------------------------------------------


static func _cabin(hull: Geo, look: Dictionary) -> void:
	var middle := (WALL + FRONT) / 2
	hull.box(look.dark, Vector3(HALF * 2 - 0.08, 0.03, WALL - FRONT - 0.06), Vector3(0, FLOOR - 0.02, middle))
	hull.box(look.rubber, Vector3(0.5, 0.012, WALL - FRONT - 0.12), Vector3(0.17, FLOOR + 0.001, middle), Vector3.ZERO, 0.004)
	for i in 9:
		hull.box(look.rubber, Vector3(0.46, 0.006, 0.012), Vector3(0.17, FLOOR + 0.009, middle - 0.4 + i * 0.1))
	hull.box(look.dark, Vector3(HALF * 2 - 0.08, HOOD - FLOOR, 0.03), Vector3(0, (HOOD + FLOOR) / 2 - 0.006, WALL + 0.005))
	# Innenverkleidung und Polster auf dem Rand, wo die Ellbogen liegen
	for side: float in [-1.0, 1.0]:
		hull.box(look.dark, Vector3(0.012, RIM - FLOOR - 0.02, WALL - FRONT - 0.36), Vector3(side * (HALF - THICK - 0.004), (RIM + FLOOR) / 2 - 0.01, middle + 0.06))
	hull.box(look.dark, Vector3(DOOR * 2, RIM - FLOOR - 0.03, 0.01), Vector3(0, (RIM + FLOOR) / 2 - 0.02, FRONT + THICK + 0.006))
	hull.box(look.rubber, Vector3(0.055, 0.022, 0.56), Vector3(HALF - 0.022, RIM + 0.006, middle + 0.05), Vector3.ZERO, 0.01)


## Der Sitz schaut nach +X. Ursprung ist die Mitte des Polsters (SEAT).
static func _seat(hull: Geo, look: Dictionary) -> void:
	var z := 0.0
	# Federung mit Faltenbalg
	hull.box(look.dark, Vector3(0.36, 0.05, 0.36), Vector3(-0.03, -0.345 + 0.03, z), Vector3.ZERO, 0.01)
	for i in 5:
		hull.box(look.rubber, Vector3(0.3 - (i % 2) * 0.03, 0.04, 0.32 - (i % 2) * 0.03), Vector3(-0.03, -0.345 + 0.07 + i * 0.036, z), Vector3.ZERO, 0.012)
	hull.box(look.dark, Vector3(0.4, 0.04, 0.42), Vector3(-0.01, -0.1, z), Vector3.ZERO, 0.015)
	# Polster: Mitte, zwei Wangen, runde Vorderkante
	hull.box(look.seat, Vector3(0.42, 0.085, 0.3), Vector3(0.0, -0.045, z), Vector3(0, 0, 3), 0.03)
	for side: float in [-1.0, 1.0]:
		hull.box(look.seat, Vector3(0.42, 0.11, 0.1), Vector3(0.0, -0.04, z + side * 0.185), Vector3(side * 8, 0, 3), 0.035)
	hull.cylinder(look.seat, 0.045, 0.42, Vector3(0.205, -0.043, z), Vector3(90, 0, 0), -1.0, 18)
	# Lehne: leicht nach hinten, nach oben schmaler, Wangen nach vorn
	hull.box(look.seat, Vector3(0.09, 0.5, 0.3), Vector3(-0.215, 0.295, z), Vector3(0, 0, 9), 0.035)
	for side: float in [-1.0, 1.0]:
		hull.box(look.seat, Vector3(0.11, 0.46, 0.09), Vector3(-0.198, 0.285, z + side * 0.175), Vector3(side * 3, side * -14, 9), 0.035)
	hull.box(look.seat, Vector3(0.085, 0.3, 0.36), Vector3(-0.28, 0.635, z), Vector3(0, 0, 9), 0.038)
	hull.box(look.dark, Vector3(0.03, 0.72, 0.36), Vector3(-0.285, 0.435, z), Vector3(0, 0, 9), 0.012)
	for y: float in [0.485, 0.135]:
		hull.box(look.seam, Vector3(0.004, 0.006, 0.27), Vector3(-0.17 - (y - 0.295) * 0.158 + 0.002, y, z), Vector3(0, 0, 9))
	# Armlehnen, zur Tür hin hochgeklappt wäre im Weg: beide liegen flach
	for side: float in [-1.0, 1.0]:
		var at := z + side * 0.262
		hull.box(look.seat, Vector3(0.3, 0.045, 0.065), Vector3(-0.05, 0.227, at), Vector3(0, 0, 2), 0.02)
		hull.rod(look.dark, 0.014, Vector3(-0.18, 0.215, at), Vector3(-0.21, -0.005, at), 10)
	# Gurt: Schloss und Rolle
	hull.box(look.dark, Vector3(0.05, 0.05, 0.03), Vector3(-0.13, 0.015, z - 0.235), Vector3(0, 0, 20), 0.008)
	hull.box(Geo.material(Color(0.75, 0.05, 0.04), 0.45), Vector3(0.024, 0.014, 0.022), Vector3(-0.12, 0.044, z - 0.235), Vector3(0, 0, 20), 0.004)


## Bedienung: links die Konsole mit dem Lenkknauf, rechts die mit Hebel und Tasten. Achsen wie beim Sitz.
static func _desk(hull: Geo, look: Dictionary) -> void:
	# Schmal gehalten, damit man zwischen ihnen auf Füße und Pedale sieht.
	var crank := HANDS[0] - SEAT
	hull.cylinder(look.dark, 0.05, 0.05, Vector3(crank.x, KNOB.y - SEAT.y - 0.033, crank.z), Vector3.ZERO, 0.036, 24)
	hull.cylinder(look.dark, 0.03, 0.1, Vector3(crank.x, 0.25, crank.z), Vector3.ZERO, -1.0, 20)
	hull.box(look.dark, Vector3(0.2, 0.04, 0.085), Vector3(crank.x + 0.1, 0.2, crank.z), Vector3.ZERO, 0.016)
	hull.box(look.dark, Vector3(0.24, 0.05, 0.15), Vector3(0.42, 0.22, HANDS[1].z - SEAT.z), Vector3.ZERO, 0.02)
	for z: float in [crank.z, HANDS[1].z - SEAT.z]:
		hull.box(look.dark, Vector3(0.04, 0.4, 0.12), Vector3(HALF - THICK - 0.024 - SEAT.x, 0.015, z), Vector3.ZERO, 0.012)
	hull.box(look.rubber, Vector3(0.2, 0.006, 0.115), Vector3(0.42, 0.246, HANDS[1].z - SEAT.z), Vector3.ZERO, 0.003)
	# Hebel für die Gabel mit Manschette, daneben Not-Halt, Hupe und Schlüssel
	var lever := HANDS[1] - SEAT
	hull.cylinder(look.rubber, 0.03, 0.03, Vector3(lever.x, 0.258, lever.z), Vector3.ZERO, 0.016, 16)
	hull.cylinder(Geo.material(YELLOW, 0.4), 0.021, 0.008, Vector3(0.49, 0.25, lever.z - 0.05), Vector3.ZERO, -1.0, 16)
	hull.cylinder(Geo.material(Color(0.75, 0.05, 0.04), 0.45), 0.017, 0.022, Vector3(0.49, 0.262, lever.z - 0.05), Vector3.ZERO, 0.02, 18)
	hull.cylinder(look.steel, 0.011, 0.01, Vector3(0.49, 0.25, lever.z + 0.045), Vector3.ZERO, -1.0, 12)
	hull.box(look.steel, Vector3(0.016, 0.026, 0.004), Vector3(0.49, 0.265, lever.z + 0.045))
	for i in 3:
		hull.box(Geo.material(Color(0.2, 0.9, 0.35) if i < 2 else Color(1.0, 0.6, 0.1), 0.4, 0.0, 1.0), Vector3(0.012, 0.004, 0.018), Vector3(0.52, 0.249, lever.z - 0.012 + i * 0.024))


## Haube hinter dem Fahrer: Ablage mit Gummimatte und Rand, daneben Bildschirm und Klemmbrett, zum Kopf geneigt.
static func _panels(hull: Geo, look: Dictionary) -> void:
	var tray := Vector3(0.0, HOOD, (WALL + HOOD_FROM) / 2)
	hull.box(Geo.material(Color(0.05, 0.05, 0.055), 0.95), Vector3(0.2, 0.006, 0.17), tray + Vector3(0, 0.001, 0), Vector3.ZERO, 0.003)
	for side: float in [-1.0, 1.0]:
		hull.box(look.dark, Vector3(0.012, 0.02, 0.194), tray + Vector3(side * 0.106, 0.004, 0), Vector3.ZERO, 0.005)
		hull.box(look.dark, Vector3(0.224, 0.02, 0.012), tray + Vector3(0, 0.004, side * 0.091), Vector3.ZERO, 0.005)
	var turn := func(at: Transform3D) -> Vector3: return at.basis.get_euler() * (180.0 / PI)
	var tilt: Vector3 = turn.call(SCREEN)
	hull.box(look.dark, Vector3(SCREEN_SIZE.x + 0.026, SCREEN_SIZE.y + 0.026, 0.024), SCREEN * Vector3(0, 0, -0.0145), tilt, 0.008)
	hull.box(Geo.material(Color(0.02, 0.09, 0.14), 0.25, 0.0, 0.6), Vector3(SCREEN_SIZE.x, SCREEN_SIZE.y, 0.003), SCREEN * Vector3(0, 0, -0.0025), tilt)
	hull.cylinder(look.dark, 0.02, 0.05, Vector3(SCREEN.origin.x, HOOD, SCREEN.origin.z + 0.01), Vector3.ZERO, 0.015, 14)
	tilt = turn.call(BOARD)
	hull.box(look.dark, Vector3(BOARD_SIZE.x + 0.03, BOARD_SIZE.y + 0.04, 0.012), BOARD * Vector3(0, 0, -0.0085), tilt, 0.004)
	hull.sheet(Geo.material(Color(0.93, 0.93, 0.9), 0.8), BOARD_SIZE, BOARD * Vector3(0, 0, -0.0015), tilt)
	hull.box(look.steel, Vector3(0.12, 0.026, 0.02), BOARD * Vector3(0, BOARD_SIZE.y / 2 + 0.004, 0.004), tilt, 0.005)


static func _prints(hull: Geo, number: String) -> void:
	# Helles Feld oben an der Tür, darauf der Name
	VehiclePrint.put(hull, "nordhub_dunkel", 0.075, Vector3(0, RIM - 0.13, FRONT - 0.0075), Vector3(0, 180, 0))
	for side: float in [-1.0, 1.0]:
		var x := side * (HALF + 0.002)
		var turn := Vector3(0, side * 90, 0)
		VehiclePrint.number(hull, number, 0.22, Vector3(x, RIM - 0.4, -0.98), turn)
		VehiclePrint.put(hull, "nordhub_dunkel", 0.07, Vector3(x, HOOD - 0.28, middle_of_side() - 0.05), turn)
		VehiclePrint.put(hull, "warnung_strom", 0.055, Vector3(side * (HALF + 0.0085), HOOD - 1.105, 0.07), turn)
		VehiclePrint.put(hull, "pruefung", 0.05, Vector3(x, HOOD - 0.745, -1.24), turn)
	VehiclePrint.put(hull, "typenschild", 0.07, Vector3(-HALF + 0.17, HOOD - 0.775, BACK + 0.0015))
	VehiclePrint.put(hull, "warnung_fuss", 0.075, Vector3(0.24, HOOD - 0.775, BACK + 0.0015))
	VehiclePrint.put(hull, "verbot_mitfahren", 0.075, Vector3(HALF - 0.14, HOOD - 0.775, BACK + 0.0015))
	VehiclePrint.put(hull, "nordhub_dunkel", 0.095, Vector3(0, TAIL.y, BACK + 0.0015))
	VehiclePrint.put(hull, "liion", 0.14, Vector3(HALF + 0.0085, 0.72, -0.3), Vector3(0, 90, 0))
	Wear.sticker(hull, Geo.paper(true), Vector2(0.12, 0.07), Vector3(-HALF - 0.002, HOOD - 0.675, -0.9), Vector3(0, -90, 0), 0.4)
	Wear.sticker(hull, Geo.paper(false), Vector2(0.08, 0.11), Vector3(0.05, HOOD - 0.805, BACK + 0.0015), Vector3.ZERO, 0.3)


static func middle_of_side() -> float:
	return (SEAM + BACK) / 2


# --- Gabel und Räder ----------------------------------------------------------------------------


static func _forks(fork: Node3D, look: Dictionary, salt: float) -> void:
	const REACH := SPACING * (PLACES - 1)
	var forks := Geo.new()
	var paint := Wear.lacquer(GREY, 0.0, {"reach": 0.3, "tender": 1.2, "salt": salt, "rubbed": Vector2(0.75 + REACH, 1.45 + REACH)})
	for side: float in [-0.19, 0.19]:
		forks.box(paint, Vector3(0.16, 0.05, 1.18 + REACH), Vector3(side, 0.07, 0.79 + REACH / 2), Vector3.ZERO, 0.015)
		forks.hull(look.steel, [Vector2(1.36, 0.047), Vector2(1.36, 0.094), Vector2(1.42, 0.09), Vector2(1.5, 0.066), Vector2(1.5, 0.05)],
				0.158, Vector3(side, 0, REACH), 0.004, 0.004)
		forks.box(look.steel, Vector3(0.05, 0.003, 1.0 + REACH), Vector3(side, 0.0955, 0.86 + REACH / 2))
		# Aussparung über den Lastrollen, Marken für die Plätze der Paletten
		forks.box(look.seam, Vector3(0.1, 0.004, 0.2), Vector3(side, 0.096, 1.16 + REACH), Vector3.ZERO, 0.001)
		for i in range(1, PLACES):
			forks.box(Geo.material(YELLOW, 0.6), Vector3(0.15, 0.002, 0.025), Vector3(side, 0.0966, 0.25 + SPACING * i))
		forks.rod(paint, 0.008, Vector3(side - 0.075, 0.097, 0.264), Vector3(side + 0.075, 0.097, 0.264), 6)
		for x: float in [-0.05, 0.05]:
			forks.cylinder(look.steel, 0.011, 0.01, Vector3(side + x, 0.2, 0.263), Vector3(90, 0, 0), -1.0, 6)
	forks.box(paint, Vector3(0.6, 0.2, 0.04), Vector3(0, 0.155, 0.24), Vector3.ZERO, 0.012)
	VehiclePrint.put(forks, "quetschgefahr", 0.045, Vector3(0, 0.17, 0.2615))
	VehiclePrint.put(forks, "max_2000", 0.035, Vector3(0, 0.115, 0.2615))
	forks.instance(fork, "Forks")


## Lastrollen nahe der Spitze. Sie bleiben am Boden, wenn die Gabel steigt.
static func _load_rollers(hull: Geo, look: Dictionary) -> void:
	const AT := 1.16 + SPACING * (PLACES - 1)
	var roller := Geo.material(Color(0.82, 0.74, 0.55), 0.5)
	for side: float in [-0.19, 0.19]:
		for z: float in [AT - 0.04, AT + 0.04]:
			hull.cylinder(roller, 0.035, 0.1, Vector3(side, 0.035, z), Vector3(0, 0, 90), -1.0, 20)
			hull.cylinder(look.steel, 0.012, 0.13, Vector3(side, 0.035, z), Vector3(0, 0, 90))
		for x: float in [-0.058, 0.058]:
			hull.box(look.dark, Vector3(0.01, 0.03, 0.12), Vector3(side + x, 0.035, AT))


static func _moving(body: Node3D, look: Dictionary) -> Dictionary:
	var knob := Node3D.new()
	knob.name = "Knob"
	knob.position = KNOB
	body.add_child(knob)
	var disc := Geo.new()
	disc.cylinder(look.rubber, 0.026, 0.03, Vector3(0, -0.008, 0), Vector3.ZERO, 0.018, 16)
	# Kleines Lenkrad: Kranz, drei Speichen, Nabe mit gelber Marke
	var rim := Geo.material(Color(0.05, 0.053, 0.06), 0.42)
	disc.ring(rim, 0.085, 0.016, Vector3(0, 0.014, 0))
	disc.cylinder(look.dark, 0.03, 0.02, Vector3(0, 0.012, 0), Vector3.ZERO, 0.026, 24)
	for i in 3:
		var way := Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 3)
		disc.rod(look.steel, 0.006, way * 0.02 + Vector3.UP * 0.014, way * 0.082 + Vector3.UP * 0.014, 8)
	disc.cylinder(Geo.material(YELLOW, 0.4), 0.014, 0.003, Vector3(0, 0.0235, 0), Vector3.ZERO, -1.0, 18)
	# Drehknauf, den die Hand umfasst
	disc.cylinder(look.steel, 0.008, 0.04, Vector3(0, 0.034, CRANK.z), Vector3.ZERO, -1.0, 10)
	disc.cylinder(rim, 0.019, 0.026, Vector3(0, CRANK.y - 0.006, CRANK.z), Vector3.ZERO, 0.025, 20)
	disc.sphere(rim, 0.025, CRANK + Vector3(0, 0.007, 0), Vector3(1, 0.66, 1), 20)
	disc.instance(knob, "Disc")
	var lever := Node3D.new()
	lever.name = "Lever"
	lever.position = LEVER
	body.add_child(lever)
	var stick := Geo.new()
	stick.cylinder(look.steel, 0.008, 0.06, Vector3(0, 0.03, 0), Vector3.ZERO, -1.0, 10)
	stick.sphere(rim, 0.023, LEVER_BALL, Vector3(1.0, 1.0, 1.3), 20)
	stick.instance(lever)
	var pedals: Array[Node3D] = []
	for i in 2:
		var pedal := Node3D.new()
		pedal.name = "Pedal%d" % i
		pedal.position = Vector3(FEET[i].x - PEDAL_BACK, FLOOR + 0.012, FEET[i].z)
		body.add_child(pedal)
		var plate := Geo.new()
		plate.box(look.steel, Vector3(0.24, 0.008, 0.1), Vector3(0.11, 0, 0), Vector3.ZERO, 0.003)
		plate.box(Geo.material(YELLOW, 0.5), Vector3(0.014, 0.01, 0.1), Vector3(0.226, 0.003, 0))
		plate.box(look.rubber, Vector3(0.225, 0.008, 0.09), Vector3(0.112, 0.007, 0), Vector3.ZERO, 0.003)
		for k in 6:
			plate.box(rim, Vector3(0.008, 0.004, 0.08), Vector3(0.03 + k * 0.034, 0.012, 0))
		plate.instance(pedal)
		pedals.append(pedal)

	var rollers: Array[Node3D] = []
	var drive := Node3D.new()
	drive.name = "Drive"
	drive.position = DRIVE
	body.add_child(drive)
	rollers.append(_wheel(drive, look, DRIVE.y, 0.12, Vector3.ZERO))
	for side: float in [-1.0, 1.0]:
		rollers.append(_wheel(body, look, 0.065, 0.055, Vector3(side * (HALF - 0.13), 0.065, -1.27)))
	return {"knob": knob, "drive": drive, "rollers": rollers, "lever": lever, "pedals": pedals}


static func _wheel(parent: Node3D, look: Dictionary, radius: float, wide: float, at: Vector3) -> Node3D:
	var node := Node3D.new()
	node.name = "Wheel"
	node.position = at
	parent.add_child(node, true)
	var tyre := Geo.new()
	tyre.cylinder(look.rubber, radius, wide, Vector3.ZERO, Vector3(0, 0, 90), -1.0, 24)
	tyre.cylinder(look.steel, radius * 0.55, wide + 0.006, Vector3.ZERO, Vector3(0, 0, 90), -1.0, 18)
	for i in 5:
		tyre.cylinder(look.seam, radius * 0.08, wide + 0.009, Vector3(0, radius * 0.35, 0).rotated(Vector3.RIGHT, TAU * i / 5.0), Vector3(0, 0, 90), -1.0, 6)
	tyre.instance(node, "Tyre")
	return node
