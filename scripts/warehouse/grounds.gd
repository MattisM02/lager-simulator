class_name Grounds
extends Node3D
## Gelände um die Halle: Ringstraße, Landstraße, Parkplatz und Bäume.
## Hält Abstand zur größten Ausbaustufe und muss deshalb nur einmal gebaut werden.

## Ringstraße: Mitte links, rechts (dahinter liegen Eingang und Bürohaus) und im Süden.
const RING_X := 70.0
const RING_EAST := 49.0
const ROAD_WIDTH := 7.0
## Die westliche Straße führt nur vom Hof nach Süden. Über sie kommen und gehen die Lkw, hier münden sie in die Landstraße.
const DRIVE_X := -RING_X
## Großer Parkplatz vor der Südwand, eben auf Hofhöhe. An der Westseite geht er in die Ringstraße über,
## nach Osten fällt er über Entrance.RAMP zu den Stellplätzen der Belegschaft ab.
const SOUTH_YARD := Rect2(-RING_X + ROAD_WIDTH / 2, Hall.MAX_SOUTH + 0.94, 8.0 + RING_X - ROAD_WIDTH / 2, 86.0 - Hall.MAX_SOUTH - 0.94)
const ISLAND := Rect2(-19.0, 63.2, 25.5, 4.4)
## Stellplätze am Südrand: erster von Westen, Abstand, Anzahl.
const SOUTH_BAYS := Vector3(-43.6, 2.7, 12)
const PUBLIC_ROAD := 92.0
## Straße hinter dem Zaun, an der auch die Nachbarn im Norden liegen.
const NORTH_ROAD := -99.0
const BRAKE_RED := Color(0.85, 0.012, 0.006)
const PARKING := Rect2(-103.1, 51.2, 29.6, 34.0)
## Südende des Lkw-Hofs.
const YARD_SOUTH := 51.0
const TREES := 260
## Abstellplatz für Auflieger im Osten.
const TRAILER_LOT := Rect2(52.4, -4.0, 25.2, 46.0)
const TRAILER := Vector3(2.5, 2.75, 13.4)
## Äcker: Fläche, Farbe.
const FIELDS := [
	[Rect2(62, 50, 134, 36), Color(0.25, 0.33, 0.14)],
	[Rect2(-190, -92, 92, 84), Color(0.5, 0.42, 0.23)],
	[Rect2(-190, 0, 102, 46), Color(0.36, 0.29, 0.21), "concrete"],
]
## Kühlaggregate: Gehäuse und Maße.
const COOLER := Color(0.8, 0.81, 0.82)
const COOLER_SIZE := Vector3(2.0, 1.7, 0.46)
## So viel heller als ihre Farbe ist die Dachkante der Nachbarhallen, der Schmutz nimmt es wieder weg.
const ATTIC := 1.9
## Abstand der Fallrohre an den Nachbarhallen.
const PIPE_STEP := 12.0
## Nachbarhallen: Mitte (x/z), Größe, Drehung in Grad (0 = Tore nach Süden), Farbe, Schriftzug.
const NEIGHBOURS := [
	[Vector2(-36, -122), Vector3(58, 10, 26), 0.0, Color(0.13, 0.3, 0.5), "KÜHLHAUS WEST"],
	[Vector2(34, -125), Vector3(46, 8.5, 24), 0.0, Color(0.55, 0.16, 0.08), "MÖBEL-DEPOT"],
	[Vector2(108, 14), Vector3(64, 11, 30), -90.0, Color(0.12, 0.36, 0.24), "PAKETZENTRUM"],
	[Vector2(-52, 122), Vector3(52, 9, 26), 180.0, Color(0.5, 0.33, 0.06), "BAUSTOFFE"],
	[Vector2(44, 124), Vector3(60, 10, 28), 180.0, Color(0.2, 0.24, 0.3), "GETRÄNKELOGISTIK"],
]
## Bäume werden feldweise gezeichnet, damit nur die sichtbaren Felder Leistung kosten.
const TREE_FIELD := 50.0
const ISLAND_TREES: Array[Vector2] = [Vector2(-17.0, 65.4), Vector2(-9.6, 65.6), Vector2(-4.0, 65.2), Vector2(4.8, 65.4)]


## Weiche Schatten direkt unter Bäumen und Autos, alle in einem Modell.
var _shade := Geo.new()


## Mitte der Ringstraße auf einer Seite der Halle: -1 = Westen, 1 = Osten.
static func ring_x(side: float) -> float:
	return RING_EAST if side > 0.0 else -RING_X


func _ready() -> void:
	_build_lawn()
	_build_roads()
	_build_trailers()
	_build_road_signs()
	_build_fields()
	_build_neighbours()
	_build_flags()
	_build_street_lamps()
	_build_masts()
	_build_road_lamps()
	_build_cars()
	_build_trees()
	add_child(Landmarks.new())
	add_child(Tufts.new())
	Geo.join_shadows(self)
	_shade.instance(self, "Shade").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Himmel in Fenstern und Autoscheiben: links und rechts der Halle und an den Straßen davor und dahinter. Drinnen spiegelt er nicht.
	_mirror(Vector3(Hall.EAST + 40.1, 15, 37), Vector3(80, 40, 110), Vector3(-28, -10, -30))
	_mirror(Vector3(Hall.WEST - 40.1, 15, 37), Vector3(80, 40, 110), Vector3(28, -10, -30))
	_mirror(Vector3(-10, 15, Hall.NORTH - 50.6), Vector3(300, 40, 100), Vector3(0, -8, -4))
	_mirror(Vector3(-10, 15, Hall.MAX_SOUTH + 50.6), Vector3(300, 40, 100), Vector3(0, -8, -10))


func _mirror(at: Vector3, size: Vector3, eye: Vector3) -> void:
	var probe := ReflectionProbe.new()
	probe.size = size
	probe.position = at
	probe.origin_offset = eye
	probe.blend_distance = 0.05
	probe.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
	probe.cull_mask = Layers.MIRRORED | Layers.OUTSIDE
	probe.add_to_group("sky_probes")
	add_child(probe)


## Wiese bis zum Horizont und der Boden darunter, ausgespart um Parkplatz und Zufahrt: Die liegen tiefer.
func _build_lawn() -> void:
	var look := _grass()
	var geo := Geo.new()
	var body := _body()
	for part in _around(Rect2(-500, -500, 1000, 1000), [Entrance.PIT, Entrance.RAMP]):
		var at := part.get_center()
		geo.sheet(look, part.size, Vector3(at.x, -0.02, at.y), Vector3(-90, 0, 0))
		Geo.collider(body, Vector3(part.size.x, 2.0, part.size.y), Vector3(at.x, -1.004, at.y))
	var lawn := geo.instance(self, "Lawn")
	lawn.layers = Layers.OUTDOOR
	lawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Zerlegt eine Fläche in Rechtecke, die alle Löcher frei lassen.
static func _around(area: Rect2, holes: Array[Rect2]) -> Array[Rect2]:
	var result: Array[Rect2] = [area]
	for hole in holes:
		var next: Array[Rect2] = []
		for part in result:
			var cut := part.intersection(hole)
			if not cut.has_area():
				next.append(part)
				continue
			for rest: Rect2 in [Rect2(part.position, Vector2(part.size.x, cut.position.y - part.position.y)),
					Rect2(part.position.x, cut.end.y, part.size.x, part.end.y - cut.end.y),
					Rect2(part.position.x, cut.position.y, cut.position.x - part.position.x, cut.size.y),
					Rect2(cut.end.x, cut.position.y, part.end.x - cut.end.x, cut.size.y)]:
				if rest.has_area():
					next.append(rest)
		result = next
	return result


func _build_roads() -> void:
	var asphalt := Geo.asphalt()
	var concrete := Geo.textured("concrete", Color(0.7, 0.7, 0.68), 0.3, 1.0, 0.0, true)
	var line := Geo.material(Color(0.8, 0.8, 0.77), 0.8)
	var geo := Geo.new()
	var end := PUBLIC_ROAD - 4.0
	for side: float in [-1.0, 1.0]:
		var north := Hall.NORTH - 0.3 if side > 0.0 else YARD_SOUTH
		var inner := absf(ring_x(side)) - ROAD_WIDTH / 2
		var outer := inner + ROAD_WIDTH
		geo.box(asphalt, Vector3(ROAD_WIDTH, 0.02, end - north), Vector3(ring_x(side), -0.014, (end + north) / 2))
		# Bordsteine mit Lücken für die Plätze: [Abstand der Kante, Anfang und Ende der Lücke]
		var lot := TRAILER_LOT if side > 0.0 else PARKING
		var gaps: Array[Array] = [[outer, lot.position.y, lot.end.y]]
		if side < 0.0:
			gaps.append([inner, SOUTH_YARD.position.y, SOUTH_YARD.end.y])
		else:
			geo.box(concrete, Vector3(0.2, 0.14, end - north), Vector3(inner, 0.04, (end + north) / 2))
		for gap: Array in gaps:
			for part: Vector2 in [Vector2(north, gap[1]), Vector2(gap[2], end)]:
				geo.box(concrete, Vector3(0.2, 0.14, part.y - part.x), Vector3(side * gap[0], 0.04, (part.x + part.y) / 2))
		for i in int((end - north - 4.0) / 6.0):
			geo.box(line, Vector3(0.12, 0.004, 2.6), Vector3(ring_x(side), 0.0, north + 4.0 + i * 6.0))
	_build_south_yard(geo)
	# Landstraßen
	for road: float in [PUBLIC_ROAD, NORTH_ROAD]:
		geo.box(asphalt, Vector3(700, 0.02, 8.0), Vector3(0, -0.014, road))
		for side: float in [-1.0, 1.0]:
			geo.box(line, Vector3(700, 0.004, 0.14), Vector3(0, 0.0, road + side * 3.7))
		for i in 60:
			geo.box(line, Vector3(4.0, 0.004, 0.14), Vector3(-236.0 + i * 8.0, 0.0, road))
	# Ladehöfe der beiden Nachbarn im Norden
	for entry: Array in NEIGHBOURS.slice(0, 2):
		var front: float = entry[0].y + entry[1].z / 2
		var yard := NORTH_ROAD - 4.0 - front
		geo.box(asphalt, Vector3(entry[1].x, 0.02, yard), Vector3(entry[0].x, -0.014, front + yard / 2))
	# Parkplatz: zwei Reihen mit Fahrgasse
	var middle := PARKING.get_center()
	geo.box(asphalt, Vector3(PARKING.size.x, 0.02, PARKING.size.y), Vector3(middle.x, -0.015, middle.y))
	for side: float in [-1.0, 1.0]:
		geo.box(concrete, Vector3(PARKING.size.x, 0.14, 0.2), Vector3(middle.x, 0.04, middle.y + side * PARKING.size.y / 2))
		for i in 11:
			geo.box(line, Vector3(0.12, 0.004, 5.2), Vector3(PARKING.position.x + 1.2 + i * 2.7, 0.0, middle.y + side * 14.0))
	geo.box(concrete, Vector3(0.2, 0.14, PARKING.size.y), Vector3(PARKING.position.x, 0.04, middle.y))
	geo.instance(self, "Roads").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Haltelinie, Stoppschild, Wegweiser und Leitpfosten an den Straßen.
## Der große Parkplatz vor der Südwand: Asphalt, Insel, Gefälle zu den Stellplätzen der Belegschaft.
func _build_south_yard(geo: Geo) -> void:
	var asphalt := Geo.asphalt()
	var concrete := Geo.textured("concrete", Color(0.7, 0.7, 0.68), 0.3, 1.0, 0.0, true)
	var line := Geo.material(Color(0.8, 0.8, 0.77), 0.8)
	var steel := Geo.material(Color(0.5, 0.52, 0.54), 0.45, 0.6)
	var ramp := Entrance.RAMP
	for part in _around(SOUTH_YARD, [ramp]):
		var at := part.get_center()
		geo.box(asphalt, Vector3(part.size.x, 0.02, part.size.y), Vector3(at.x, -0.014, at.y))
	var body := _body()
	# Gefälle nach Osten
	var drop := Entrance.PARKING_Y - Hall.YARD_Y
	var tilt := atan2(drop, ramp.size.x)
	var normal := Basis(Vector3.BACK, tilt) * Vector3.UP
	var middle := Vector3(ramp.get_center().x, drop / 2, ramp.get_center().y)
	var long := Vector2(ramp.size.x, drop).length()
	geo.box(asphalt, Vector3(long, 0.02, ramp.size.y), middle - normal * 0.014, Vector3(0, 0, rad_to_deg(tilt)))
	var slope := StaticBody3D.new()
	slope.collision_layer = Layers.SLOPE
	slope.collision_mask = 0
	slope.position = middle - normal * 0.154
	slope.rotation.z = tilt
	add_child(slope)
	Geo.collider(slope, Vector3(long + 0.3, 0.3, ramp.size.y), Vector3.ZERO)
	# Stützmauern beiderseits des Gefälles, wo es tief genug ist mit Geländer
	for side: float in [-1.0, 1.0]:
		var z := ramp.position.y - 0.15 if side < 0.0 else ramp.end.y + 0.15
		geo.box(concrete, Vector3(ramp.size.x, 0.12 - drop, 0.3), Vector3(middle.x, (0.12 + drop) / 2, z))
		var from := Vector3(ramp.position.x + 1.0, 0.1, z)
		var to := Vector3(ramp.end.x, 0.1, z)
		for y: float in [0.5, 1.0]:
			geo.rod(steel, 0.022, from + Vector3.UP * y, to + Vector3.UP * y, 8)
		for i in 11:
			var at := from.lerp(to, i / 10.0)
			geo.rod(steel, 0.022, at, at + Vector3.UP, 8)
		Geo.collider(body, Vector3(ramp.size.x, 1.2, 0.3), Vector3(middle.x, 0.6, z), "Rail")
	# Bordstein am Südrand bis zum Gefälle
	var width := ramp.position.x - SOUTH_YARD.position.x
	geo.box(concrete, Vector3(width, 0.14, 0.2), Vector3(SOUTH_YARD.position.x + width / 2, 0.04, SOUTH_YARD.end.y))
	# Insel: Rasen im Bordstein
	var at := Vector3(ISLAND.get_center().x, 0, ISLAND.get_center().y)
	geo.box(concrete, Vector3(ISLAND.size.x, 0.16, ISLAND.size.y), at + Vector3.UP * 0.04, Vector3.ZERO, 0.03)
	var green := Vector2(ISLAND.size.x - 0.5, ISLAND.size.y - 0.5)
	var sheet := Geo.new()
	sheet.sheet(_grass(), green, at + Vector3.UP * 0.13, Vector3(-90, 0, 0))
	sheet.instance(self, "Island").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Geo.collider(body, Vector3(ISLAND.size.x, 0.2, ISLAND.size.y), at + Vector3.UP * 0.02, "Island")
	# Stellplätze am Südrand, die Autos stehen mit der Nase zum Bordstein
	for i in int(SOUTH_BAYS.z) + 1:
		geo.box(line, Vector3(0.12, 0.004, 5.0), Vector3(SOUTH_BAYS.x + (i - 0.5) * SOUTH_BAYS.y, 0.0, SOUTH_YARD.end.y - 2.7))


func _grass() -> ShaderMaterial:
	var look := ShaderMaterial.new()
	look.shader = load("res://assets/shaders/grass.gdshader")
	look.set_shader_parameter("grass", load("res://assets/textures/grass_diff.jpg"))
	look.set_shader_parameter("bumps", load("res://assets/textures/grass_nor.jpg"))
	look.set_shader_parameter("patches", load("res://assets/textures/floor_stains.jpg"))
	return look


func _build_road_signs() -> void:
	var geo := Geo.new()
	var line := Geo.material(Color(0.8, 0.8, 0.77), 0.8)
	var steel := Geo.material(Color(0.5, 0.52, 0.54), 0.45, 0.6)
	var white := Geo.material(Color(0.88, 0.88, 0.86), 0.6)
	var black := Geo.material(Color(0.02, 0.02, 0.022), 0.7)
	var red := Geo.material(Color(0.6, 0.015, 0.02), 0.45)
	var body := _body()
	var stop := Truck.GIVE_WAY + 0.5
	for drive: float in [DRIVE_X, RING_EAST]:
		geo.box(line, Vector3(3.2, 0.004, 0.5), Vector3(drive - 1.8, 0.0, stop))
		var post := Vector3(drive - 4.3, 0, stop)
		geo.cylinder(steel, 0.035, 2.7, post + Vector3.UP * 1.35)
		for ring: Array in [[white, 0.44, 0.0], [red, 0.41, 0.008]]:
			# Achteck mit gerader Oberkante
			var turned := Basis(Vector3.BACK, PI / 8) * Basis(Vector3.RIGHT, PI / 2)
			geo.append(ring[0], Geo._cylinder(ring[1], ring[1], 0.02, 8), Transform3D(turned, post + Vector3(0, 2.4, -0.05 - ring[2])), turned)
		Geo.sign_text(self, "STOP", post + Vector3(0, 2.4, -0.075), Lettering.GATE, Color(0.95, 0.95, 0.93), 180.0)
		Geo.collider(body, Vector3(0.12, 2.8, 0.12), post + Vector3.UP * 1.4)
	# Wegweiser für beide Richtungen, je am rechten Rand
	var board := Geo.material(Color(0.95, 0.62, 0.02), 0.5)
	for way: float in [-1.0, 1.0]:
		var at := Vector3(DRIVE_X - way * 34.0, 0, PUBLIC_ROAD + way * 5.6)
		for x: float in [-0.9, 0.9]:
			geo.cylinder(steel, 0.045, 2.6, at + Vector3(0, 1.3, x))
			Geo.collider(body, Vector3(0.14, 2.6, 0.14), at + Vector3(0, 1.3, x))
		geo.box(black, Vector3(0.04, 0.86, 2.86), at + Vector3(0, 2.2, 0), Vector3.ZERO, 0.01)
		geo.box(board, Vector3(0.05, 0.8, 2.8), at + Vector3(0, 2.2, 0), Vector3.ZERO, 0.01)
		var face := at + Vector3(-way * 0.03, 2.2, 0)
		Geo.sign_text(self, "NORDHUB", face + Vector3(0, 0, 0.36), Lettering.GATE, Color(0.03, 0.03, 0.035), -way * 90.0)
		# Pfeil zur Einfahrt: Sie liegt für die einen links, für die anderen rechts, beides Mal nach Norden.
		var tip := face + Vector3(0, 0, -1.2)
		geo.box(black, Vector3(0.012, 0.07, 0.42), tip + Vector3(0, 0, 0.22))
		for up: float in [-1.0, 1.0]:
			geo.box(black, Vector3(0.012, 0.07, 0.26), tip + Vector3(0, up * 0.075, 0.09), Vector3(up * -40, 0, 0))
	# Leitpfosten mit schwarzem Band und Rückstrahler
	for road: float in [PUBLIC_ROAD, NORTH_ROAD]:
		for i in range(-9, 10):
			for side: float in [-1.0, 1.0]:
				var x := i * 25.0 + 12.5
				var yard := road == NORTH_ROAD and side < 0.0 and NEIGHBOURS.slice(0, 2).any(func(entry: Array) -> bool:
					return absf(x - entry[0].x) < entry[1].x / 2 + 1.0)
				if yard or (road == PUBLIC_ROAD and (absf(x - DRIVE_X) < 6.0 or absf(x - RING_EAST) < 6.0)):
					continue
				var at := Vector3(x, 0, road + side * 4.6)
				geo.box(white, Vector3(0.12, 1.0, 0.1), at + Vector3.UP * 0.5, Vector3.ZERO, 0.02)
				geo.box(black, Vector3(0.125, 0.2, 0.105), at + Vector3.UP * 0.8)
				geo.box(Geo.material(Color(0.95, 0.8, 0.5), 0.2, 0.0, 0.6), Vector3(0.13, 0.12, 0.05), at + Vector3.UP * 0.8)
	geo.instance(self, "RoadSigns", true)


## Wem die abgestellten Auflieger gehören: Name, Farbe des Aufbaus, Schrift, Plane oder Kühlkoffer.
const TRAILERS: Array[Array] = [
	["NORDHUB", Color(0.84, 0.85, 0.85), Color(0.05, 0.13, 0.4), false],
	["RAPSFELD", Color(0.83, 0.6, 0.06), Color(0.12, 0.14, 0.1), true],
	["KALTFRISCH", Color(0.86, 0.88, 0.9), Color(0.0, 0.36, 0.5), false],
	["WALDWEG", Color(0.05, 0.22, 0.12), Color(0.9, 0.92, 0.86), true],
]


## Abgestellte Auflieger schräg in einer Reihe, daneben leere Plätze.
func _build_trailers() -> void:
	const TURN := 62.0
	var geo := Geo.new()
	var concrete := Geo.textured("concrete", Color(0.7, 0.7, 0.68), 0.3, 1.0, 0.0, true)
	var line := Geo.material(Color(0.8, 0.8, 0.77), 0.8)
	var middle := TRAILER_LOT.get_center()
	geo.box(Geo.asphalt(), Vector3(TRAILER_LOT.size.x, 0.02, TRAILER_LOT.size.y), Vector3(middle.x, -0.015, middle.y))
	for side: float in [-1.0, 1.0]:
		geo.box(concrete, Vector3(TRAILER_LOT.size.x, 0.14, 0.2), Vector3(middle.x, 0.04, middle.y + side * TRAILER_LOT.size.y / 2))
	geo.box(concrete, Vector3(0.2, 0.14, TRAILER_LOT.size.y), Vector3(TRAILER_LOT.end.x, 0.04, middle.y))
	var body := _body()
	var shade := Geo.shade()
	var meshes := TRAILERS.map(func(firm: Array) -> ArrayMesh: return trailer(true, firm[2], firm[1], firm[3]))
	for i in 9:
		var at := Vector3(middle.x + 3.5, 0, TRAILER_LOT.position.y + 5.5 + i * 4.3)
		var turn := deg_to_rad(TURN)
		var side := Vector3(2.0, 0, 0).rotated(Vector3.UP, turn)
		geo.box(line, Vector3(0.12, 0.004, 14.0), at + side, Vector3(0, TURN, 0))
		if i in [2, 6]:
			continue
		var trailer := MeshInstance3D.new()
		var firm: Array = TRAILERS[[0, 1, 0, 2, 3, 0, 0, 1, 2][i]]
		trailer.mesh = meshes[TRAILERS.find(firm)]
		trailer.position = at
		trailer.rotation.y = turn
		trailer.layers = Layers.OUTDOOR
		add_child(trailer)
		letter(trailer, firm, 0.0)
		_shade.sheet(shade, Vector2(TRAILER.x + 1.4, TRAILER.z + 1.2), at + Vector3(0, 0.012, 0), Vector3(-90, TURN, 0))
		Geo.collider(body, Vector3(TRAILER.x, 4.0, TRAILER.z), at + Vector3(0, 2.0, 0), "Trailer").rotation.y = turn
	geo.instance(self, "TrailerLot").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Firmenname auf beiden Längsseiten, z = Mitte des Aufliegers.
static func letter(parent: Node3D, firm: Array, z: float) -> void:
	for face: float in [-1.0, 1.0]:
		var label := Geo.sign_text(parent, firm[0], Vector3(face * (TRAILER.x / 2 + 0.03), 2.95, z), Lettering.GROUND, firm[2], face * 90.0)
		label.shaded = true
		label.layers = Layers.OUTDOOR


## Kühlaggregat an der Stirnwand eines Aufliegers, at ist die Mitte seiner Rückseite, vorn ist -Z.
static func cooler(geo: Geo, at: Vector3) -> void:
	var case := Geo.material(COOLER, 0.4)
	var dark := Geo.material(Color(0.05, 0.05, 0.055), 0.7)
	var steel := Geo.material(Color(0.55, 0.57, 0.6), 0.4, 0.7)
	var s := COOLER_SIZE
	var face := at.z - s.z
	geo.box(case, s, at + Vector3(0, 0, -s.z / 2), Vector3.ZERO, 0.1)
	# Oben zwei Lüfter unter Schutzgittern
	var high := at.y + s.y * 0.23
	for x: float in [-0.46, 0.46]:
		geo.cylinder(dark, 0.33, 0.02, Vector3(at.x + x, high, face - 0.004), Vector3(90, 0, 0), -1.0, 24)
		for r: float in [0.33, 0.22, 0.11]:
			geo.ring(steel, r, 0.012, Vector3(at.x + x, high, face - 0.022), Vector3(90, 0, 0))
		for i in 4:
			geo.box(steel, Vector3(0.66, 0.014, 0.012), Vector3(at.x + x, high, face - 0.026), Vector3(0, 0, i * 45.0 + 20.0))
	# Unten der Verflüssiger hinter schrägen Lamellen, daneben die Klappe mit der Anzeige
	var low := at.y - s.y * 0.24
	geo.box(dark, Vector3(1.24, 0.66, 0.02), Vector3(at.x - 0.24, low, face - 0.004), Vector3.ZERO, 0.008)
	for i in 7:
		geo.box(case, Vector3(1.2, 0.055, 0.014), Vector3(at.x - 0.24, low - 0.27 + i * 0.09, face - 0.022), Vector3(35, 0, 0))
	geo.box(dark, Vector3(0.3, 0.2, 0.02), Vector3(at.x + 0.68, low + 0.2, face - 0.004), Vector3.ZERO, 0.008)
	geo.box(Geo.material(Color(0.25, 0.9, 0.4), 0.4, 0.0, 1.2), Vector3(0.16, 0.06, 0.01), Vector3(at.x + 0.66, low + 0.22, face - 0.018))
	# Fugen der Klappen, Scharniere und seitliche Schlitze
	geo.box(dark, Vector3(s.x - 0.16, 0.014, 0.01), Vector3(at.x, at.y - 0.02, face - 0.002))
	geo.box(dark, Vector3(0.014, s.y * 0.44, 0.01), Vector3(at.x + 0.46, low, face - 0.002))
	for side: float in [-1.0, 1.0]:
		geo.box(steel, Vector3(0.05, 0.12, 0.03), Vector3(at.x + side * (s.x / 2 - 0.12), at.y - 0.02, face - 0.01), Vector3.ZERO, 0.01)
		for i in 5:
			geo.box(dark, Vector3(0.01, 0.035, s.z * 0.55), Vector3(at.x + side * (s.x / 2 + 0.001), low - 0.2 + i * 0.09, at.z - s.z / 2))
	# Dieseltank und Leitung darunter
	geo.rod(steel, 0.03, Vector3(at.x + 0.7, at.y - s.y / 2 - 0.25, at.z - 0.12), Vector3(at.x + 0.7, at.y - s.y / 2 + 0.05, at.z - 0.12), 8)


## Auflieger, Heck nach +Z. Ohne Räder ist er für einen fahrenden Lkw. Mit Plane und Gurten oder als Kühlkoffer mit Aggregat an der Stirn.
static func trailer(wheels := true, stripe := Color(0.05, 0.13, 0.4), color := Color(0.84, 0.85, 0.85), tarp := false) -> ArrayMesh:
	var geo := Geo.new()
	var skin := ShaderMaterial.new()
	skin.shader = load("res://assets/shaders/trailer_skin.gdshader")
	skin.set_shader_parameter("stains", load("res://assets/textures/floor_stains.jpg"))
	skin.set_shader_parameter("color", color)
	skin.set_shader_parameter("folds", 1.0 if tarp else 0.0)
	var dark := Geo.material(Color(0.05, 0.05, 0.055), 0.7)
	var steel := Geo.material(Color(0.55, 0.57, 0.6), 0.4, 0.7)
	var red := Geo.material(Color(0.6, 0.03, 0.02), 0.3)
	var amber := Geo.material(Color(1.0, 0.45, 0.03), 0.3, 0.0, 0.25)
	var top := 1.15 + TRAILER.y / 2
	var half := TRAILER.x / 2
	var back := TRAILER.z / 2
	geo.box(skin, TRAILER, Vector3(0, top, 0), Vector3.ZERO, 0.04)
	if not tarp:
		geo.box(Geo.material(stripe, 0.4), Vector3(TRAILER.x + 0.012, 0.35, TRAILER.z - 0.6), Vector3(0, 1.85, 0))
	for x: float in [-1.0, 1.0]:
		# Rahmen: Boden- und Dachholm, Eckpfosten
		for y: float in [1.2, 1.1 + TRAILER.y]:
			geo.box(steel, Vector3(0.05, 0.13, TRAILER.z + 0.02), Vector3(x * half, y, 0), Vector3.ZERO, 0.012)
		for z: float in [-back, back]:
			geo.box(steel, Vector3(0.07, TRAILER.y, 0.1), Vector3(x * (half - 0.015), top, z * 0.997), Vector3.ZERO, 0.012)
		geo.box(dark, Vector3(0.14, 0.3, TRAILER.z - 0.4), Vector3(x * 0.5, 1.0, 0))
		# Stützen mit Teller, während der Fahrt hochgekurbelt
		var foot := 0.0 if wheels else 0.45
		geo.box(steel, Vector3(0.12, 1.0 - foot, 0.12), Vector3(x * 0.85, (1.05 + foot) / 2, -3.6))
		geo.box(steel, Vector3(0.26, 0.05, 0.26), Vector3(x * 0.85, 0.03 + foot, -3.6))
		# Seitlicher Unterfahrschutz, Palettenkasten, Begrenzungsleuchten
		for y: float in [0.62, 0.92]:
			geo.box(steel, Vector3(0.03, 0.11, 4.5), Vector3(x * (half - 0.05), y, -0.6), Vector3.ZERO, 0.01)
		for z: float in [-2.6, -0.6, 1.4]:
			geo.box(dark, Vector3(0.05, 0.6, 0.06), Vector3(x * (half - 0.1), 0.87, z))
		for i in 5:
			geo.box(amber, Vector3(0.025, 0.05, 0.11), Vector3(x * (half + 0.025), 1.2, -5.4 + i * 2.6), Vector3.ZERO, 0.006)
		# Kotflügel und Schmutzfänger
		geo.box(dark, Vector3(0.4, 0.04, 3.95), Vector3(x, 1.07, 3.9))
		geo.box(dark, Vector3(0.38, 0.55, 0.02), Vector3(x, 0.6, 5.95))
		if tarp:
			for i in 15:
				var z := -back + 0.45 + i * (TRAILER.z - 0.9) / 14
				geo.box(dark, Vector3(0.012, 0.75, 0.045), Vector3(x * (half + 0.006), 1.5, z))
				geo.box(steel, Vector3(0.025, 0.09, 0.06), Vector3(x * (half + 0.016), 1.36, z), Vector3.ZERO, 0.008)
		# Hecktür: Stangen, Hebel, Scharniere, Rückleuchten, Warntafel
		for rod: float in [0.25, 0.8]:
			geo.rod(steel, 0.018, Vector3(x * rod, 1.22, back + 0.035), Vector3(x * rod, 1.05 + TRAILER.y, back + 0.035), 6)
			geo.box(steel, Vector3(0.24, 0.035, 0.03), Vector3(x * (rod + 0.1), 1.75, back + 0.045), Vector3.ZERO, 0.008)
		for i in 4:
			geo.box(steel, Vector3(0.14, 0.07, 0.03), Vector3(x * (half - 0.1), 1.45 + i * 0.7, back + 0.015), Vector3.ZERO, 0.008)
		geo.box(red, Vector3(0.36, 0.12, 0.04), Vector3(x * 0.95, 1.02, back + 0.01))
		geo.box(amber, Vector3(0.1, 0.12, 0.042), Vector3(x * 1.16, 1.02, back + 0.01))
	geo.box(dark, Vector3(0.03, TRAILER.y - 0.2, 0.02), Vector3(0, top, back + 0.005))
	geo.box(dark, Vector3(TRAILER.x - 0.1, 0.12, 0.1), Vector3(0, 0.62, back - 0.1))
	if not tarp:
		cooler(geo, Vector3(0, 2.7, -back))
	for i in 3 if wheels else 0:
		for x: float in [-1.0, 1.0]:
			geo.cylinder(dark, 0.5, 0.34, Vector3(x, 0.5, 2.6 + i * 1.3), Vector3(0, 0, 90), -1.0, 18)
			geo.cylinder(steel, 0.27, 0.36, Vector3(x, 0.5, 2.6 + i * 1.3), Vector3(0, 0, 90), -1.0, 12)
	return geo.mesh_with_lods()


## Äcker mit Fahrgassen, nur aus der Luft gut zu erkennen.
func _build_fields() -> void:
	var geo := Geo.new()
	for field: Array in FIELDS:
		geo.sheet(earth(field[0], field[1], 0.0 if field.size() > 2 else 1.0), field[0].size,
				Vector3(field[0].get_center().x, 0.0, field[0].get_center().y), Vector3(-90, 0, 0))
	var fields := geo.instance(self, "Fields")
	fields.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fields.layers = Layers.OUTDOOR


## Erde von oben. growth 1 = bewachsen, rows 0 = ohne Saatreihen und Fahrgassen.
static func earth(area: Rect2, color: Color, growth: float, rows := 1.0) -> ShaderMaterial:
	var look := ShaderMaterial.new()
	look.shader = load("res://assets/shaders/field.gdshader")
	look.set_shader_parameter("stains", load("res://assets/textures/floor_stains.jpg"))
	var kind := "grass" if growth > 0.0 else "soil"
	look.set_shader_parameter("grain", load("res://assets/textures/%s_diff.jpg" % kind))
	look.set_shader_parameter("bumps", load("res://assets/textures/%s_nor.jpg" % kind))
	look.set_shader_parameter("ground", color)
	look.set_shader_parameter("growth", growth)
	look.set_shader_parameter("rows", rows)
	look.set_shader_parameter("area", Vector4(area.position.x, area.position.y, area.size.x, area.size.y))
	return look


## Laternen an der Ringstraße. Nachts leuchten sie.
func _build_street_lamps() -> void:
	const TALL := 7.2
	var steel := Geo.material(Color(0.42, 0.44, 0.46), 0.5, 0.6)
	var foot := Geo.textured("concrete", Color(0.62, 0.62, 0.6), 0.5)
	var lens := Daylight.lens(Color(1.0, 0.86, 0.62), 6.0)
	var body := _body()
	for side: float in [-1.0, 1.0]:
		var geo := Geo.new()
		# Im Westen steht nur eine, zwischen Hof und Parkplatz.
		for z: float in ([52.0] if side < 0.0 else [-32.0, -10.0, 12.0, 34.0, 56.0]):
			var at := Vector3(ring_x(side) - side * (ROAD_WIDTH / 2 + 0.8), 0, z)
			var head := at + Vector3(side * 1.7, TALL + 0.25, 0)
			geo.cylinder(foot, 0.2, 0.24, at + Vector3.UP * 0.1)
			geo.cylinder(steel, 0.085, TALL, at + Vector3.UP * TALL / 2, Vector3.ZERO, 0.05)
			geo.rod(steel, 0.035, at + Vector3.UP * (TALL - 0.05), head - Vector3(side * 0.3, 0.02, 0))
			geo.box(steel, Vector3(0.72, 0.09, 0.26), head, Vector3.ZERO, 0.03)
			geo.box(lens, Vector3(0.56, 0.02, 0.18), head + Vector3.DOWN * 0.05)
			Geo.collider(body, Vector3(0.22, 3.0, 0.22), at + Vector3.UP * 1.5)
			# Eng genug, dass der Kegel vor der Hallenwand endet: Er wirft keinen Schatten.
			_spot(head + Vector3.DOWN * 0.1, -90, 44, 14, Color(1.0, 0.82, 0.56))
		geo.instance(self, "StreetLamps")
	# Flutlicht von der Hallenwand auf den Hof
	var docks := Node3D.new()
	docks.transform = Hall.DOCKS
	add_child(docks)
	for x: float in [-15.0, 0.0, 15.0]:
		_spot(Vector3(x, 6.6, Hall.FRONT - 0.8), -42, 62, 30, Color(0.95, 0.96, 1.0), 16.0, docks)
	# Warmes Licht aus den Leuchten neben jedem Tor, an der Wand entlang nach unten
	for x: float in Hall.INBOUND_GATES + Hall.outbound_gates():
		for side: float in [-1.5, 1.5]:
			_spot(Vector3(x + side, 4.4, Hall.FRONT - 0.75), -84, 50, 6.5, Color(1.0, 0.78, 0.5), 3.0, docks, 0.2)


## Flutlichtmasten an Hof, Parkplatz und Aufliegerplatz: [Fuß, worauf sie zielen].
const MASTS := [
	[Vector3(-80.4, 0, 36), Vector3(-60, 0, 25)], [Vector3(-80.4, 0, -4), Vector3(-60, 0, 7)],
	[Vector3(-88, 0, 50.3), Vector3(-88, 0, 68)], [Vector3(65, 0, -5.5), Vector3(64, 0, 13)],
]


## Laternen an der Landstraße, der Ausfahrt und den Plätzen: Fuß (x, z) und Richtung des Auslegers in Grad.
const ROAD_LAMPS := [
	[Vector2(-100, PUBLIC_ROAD - 5.6), 180.0], [Vector2(-61, PUBLIC_ROAD - 5.6), 180.0], [Vector2(-40, PUBLIC_ROAD - 5.6), 180.0],
	[Vector2(-11, PUBLIC_ROAD - 5.6), 180.0], [Vector2(20, PUBLIC_ROAD - 5.6), 180.0], [Vector2(57, PUBLIC_ROAD - 5.6), 180.0],
	[Vector2(80, PUBLIC_ROAD - 5.6), 180.0], [Vector2(-50, 74), 0.0],
	[Vector2(-14, 64.3), 0.0], [Vector2(1.5, 66.5), 180.0],
	[Vector2(-81, 86.1), 0.0], [Vector2(65, 42.9), 0.0],
]


func _build_road_lamps() -> void:
	const TALL := 7.6
	const REACH := 1.7
	var steel := Geo.material(Color(0.4, 0.42, 0.44), 0.5, 0.6)
	var head := Geo.material(Color(0.2, 0.21, 0.23), 0.5, 0.4)
	var lens := Daylight.lens(Color(1.0, 0.88, 0.68), 10.0)
	# Der Ausleger zeigt nach -Z
	var geo := Geo.new()
	geo.cylinder(steel, 0.13, 1.1, Vector3(0, 0.55, 0), Vector3.ZERO, 0.12, 14)
	geo.cylinder(steel, 0.085, TALL - 1.0, Vector3(0, 1.0 + (TALL - 1.0) / 2, 0), Vector3.ZERO, 0.055, 14)
	geo.box(head, Vector3(0.09, 0.34, 0.02), Vector3(0, 0.75, 0.125))
	geo.rod(steel, 0.045, Vector3(0, TALL - 0.03, 0.03), Vector3(0, TALL + 0.22, -REACH + 0.3), 10)
	geo.box(head, Vector3(0.3, 0.09, 0.78), Vector3(0, TALL + 0.24, -REACH), Vector3(-4, 0, 0), 0.03)
	geo.box(lens, Vector3(0.22, 0.02, 0.58), Vector3(0, TALL + 0.19, -REACH), Vector3(-4, 0, 0))
	var mesh := geo.mesh_with_lods()
	var body := _body()
	for spot: Array in ROAD_LAMPS:
		var lamp := MeshInstance3D.new()
		lamp.name = "RoadLamp"
		lamp.mesh = mesh
		lamp.layers = Layers.OUTDOOR
		lamp.position = Vector3(spot[0].x, 0, spot[0].y)
		lamp.rotation_degrees.y = spot[1]
		add_child(lamp, true)
		Geo.collider(body, Vector3(0.3, 3.0, 0.3), lamp.position + Vector3.UP * 1.5)
		flood(lamp, Vector3(0, TALL + 0.1, -REACH), Vector3(0, -1, -0.12), 68.0, 20.0, Color(1.0, 0.84, 0.6), 13.0)


func _build_masts() -> void:
	const TALL := 12.0
	var steel := Geo.material(Color(0.42, 0.44, 0.46), 0.5, 0.6)
	var foot := Geo.textured("concrete", Color(0.62, 0.62, 0.6), 0.5)
	var lens := Daylight.lens(Color(0.9, 0.95, 1.0), 9.0)
	var body := _body()
	for mast: Array in MASTS:
		var at: Vector3 = mast[0]
		var top := at + Vector3.UP * TALL
		var way: Vector3 = mast[1] - top
		var geo := Geo.new()
		geo.cylinder(foot, 0.38, 0.5, at + Vector3.UP * 0.2)
		geo.cylinder(steel, 0.17, TALL, at + Vector3.UP * TALL / 2, Vector3.ZERO, 0.09)
		# Drei Strahler, die nach unten auf den Platz blicken
		var level := Vector3(way.x, 0, way.z)
		var tilt := rad_to_deg(atan2(way.y, level.length()))
		var turn := rad_to_deg(atan2(-way.x, -way.z))
		var facing := Basis(Vector3.UP, deg_to_rad(turn))
		geo.box(steel, Vector3(2.6, 0.12, 0.12), top, Vector3(0, turn, 0))
		for x: float in [-0.95, 0.0, 0.95]:
			var head := top + facing * Vector3(x, 0.12, -0.16)
			geo.box(steel, Vector3(0.72, 0.5, 0.16), head, Vector3(tilt, turn, 0), 0.03)
			geo.box(lens, Vector3(0.62, 0.4, 0.02), head + way.normalized() * 0.09, Vector3(tilt, turn, 0))
		geo.instance(self, "Mast")
		Geo.collider(body, Vector3(0.5, 3.0, 0.5), at + Vector3.UP * 1.5)
		flood(self, top + way.normalized() * 0.3, way, 48.0, 46.0, Color(0.86, 0.92, 1.0), 30.0)


## Strahler ohne Schatten in eine beliebige Richtung. Weit weg wird er ausgeblendet.
static func flood(parent: Node3D, at: Vector3, way: Vector3, angle: float, reach: float, color: Color, energy: float) -> void:
	var light := SpotLight3D.new()
	light.add_to_group("floods")
	light.transform = Transform3D(Basis.looking_at(way, Vector3.UP if absf(way.normalized().y) < 0.99 else Vector3.BACK), at)
	light.light_color = color
	light.light_energy = energy
	light.light_cull_mask = ~Layers.INDOOR & 0xFFFFFFFF
	light.spot_range = reach
	light.spot_angle = angle
	light.spot_attenuation = 0.9
	light.light_specular = 0.35
	light.distance_fade_enabled = true
	light.distance_fade_begin = 130.0
	light.distance_fade_length = 30.0
	Daylight.lamp(light)
	parent.add_child(light)


## Abblendlicht eines fahrenden Wagens. Brennt mit den Hoflampen; ganz aus geht es über die Halterung.
static func headlights(parent: Node3D, at: Vector3) -> Node3D:
	var mount := Node3D.new()
	mount.name = "HeadlightMount"
	mount.position = at
	var beam := SpotLight3D.new()
	beam.name = "Headlights"
	beam.rotation_degrees.x = -7.0
	beam.light_color = Color(1.0, 0.94, 0.82)
	beam.light_energy = 9.0
	beam.light_cull_mask = ~Layers.INDOOR & 0xFFFFFFFF
	beam.spot_range = 24.0
	beam.spot_angle = 32.0
	beam.spot_attenuation = 0.9
	beam.distance_fade_enabled = true
	beam.distance_fade_begin = 90.0
	beam.distance_fade_length = 20.0
	Daylight.lamp(beam)
	mount.add_child(beam)
	parent.add_child(mount)
	return mount


func _spot(at: Vector3, tilt: float, angle: float, reach: float, color: Color, energy := 16.0, parent: Node3D = self, falloff := 0.8) -> void:
	var light := SpotLight3D.new()
	light.position = at
	light.rotation_degrees.x = tilt
	light.light_color = color
	light.light_energy = energy
	light.spot_range = reach
	light.spot_angle = angle
	# Hängt die Lampe dicht über etwas, muss der Wert klein sein, sonst brennt es dort weiß aus.
	light.spot_attenuation = falloff
	Daylight.lamp(light)
	parent.add_child(light)


## Drei Firmenfahnen hinter dem Hofzaun, in der Achse des großen Tors.
func _build_flags() -> void:
	var metal := Geo.material(Color(0.8, 0.81, 0.82), 0.3, 0.8)
	var concrete := Geo.textured("concrete", Color(0.7, 0.7, 0.68), 0.5, 1.0, 0.0, true)
	var cloth := PlaneMesh.new()
	cloth.orientation = PlaneMesh.FACE_Z
	cloth.size = Vector2(1.3, 3.4)
	cloth.subdivide_width = 18
	cloth.subdivide_depth = 6
	var geo := Geo.new()
	for i in 3:
		var at := Hall.from_docks(Vector3(-4.6 + i * 4.0, 0, Hall.FRONT - 43.0))
		geo.cylinder(concrete, 0.32, 0.24, at + Vector3(0, 0.08, 0), Vector3.ZERO, -1.0, 20)
		geo.cylinder(metal, 0.07, 9.0, at + Vector3(0, 4.5, 0), Vector3.ZERO, 0.04, 14)
		geo.sphere(metal, 0.09, at + Vector3(0, 9.05, 0))
		geo.rod(metal, 0.018, at + Vector3(0, 8.8, 0), at + Vector3(1.36, 8.8, 0), 8)
		var flag := MeshInstance3D.new()
		flag.mesh = cloth
		flag.position = at + Vector3(0.72, 7.08, 0)
		flag.extra_cull_margin = 0.4
		var fabric := ShaderMaterial.new()
		fabric.shader = load("res://assets/shaders/flag.gdshader")
		fabric.set_shader_parameter("offset", i * 1.7)
		flag.material_override = fabric
		add_child(flag)
	geo.instance(self, "Flagpoles")


func _build_neighbours() -> void:
	for entry: Array in NEIGHBOURS:
		var at: Vector2 = entry[0]
		var size: Vector3 = entry[1]
		var hall := StaticBody3D.new()
		hall.collision_layer = Layers.WORLD
		hall.collision_mask = 0
		hall.position = Vector3(at.x, 0, at.y)
		hall.rotation_degrees.y = entry[2]
		add_child(hall)
		Geo.collider(hall, size, Vector3(0, size.y / 2, 0))
		_neighbour(size, entry[3]).instance(hall).layers = Layers.TREES
		var label := Geo.sign_text(hall, entry[4], Vector3(-size.x * 0.22, size.y - 1.75, size.z / 2 + 0.2), Lettering.FACADE, Color(0.95, 0.95, 0.92))
		# Nachts leuchtet der Schriftzug
		label.shaded = not Site.value("night")
		if Site.value("night"):
			# Licht über den Rampen
			for x: float in [-0.36, -0.02]:
				flood(hall, Vector3(size.x * x, 6.6, size.z / 2 + 2.2), Vector3(0, -1, 0.1), 74.0, 22.0, Color(1.0, 0.84, 0.6), 14.0)


## Halle mit Blick nach +Z: Sockel, Fensterband, Laderampen, Dachkante und Lüftungsgeräte.
static func _neighbour(size: Vector3, color: Color) -> Geo:
	var wall := Hall.facade(size.y)
	var plinth := Geo.textured("concrete", Color(0.45, 0.46, 0.47), 0.3)
	var stripe := Hall.facade(size.y + 1.0, color.srgb_to_linear() * ATTIC)
	var roof := Geo.material(Color(0.3, 0.31, 0.32), 0.95)
	var pane := Site.lit_pane(size.y - 0.6)
	var steel := Geo.material(Color(0.55, 0.57, 0.59), 0.5, 0.5)
	var door := Geo.textured("shutter", Color(0.8, 0.82, 0.84), 0.5)
	var dark := Geo.material(Color(0.05, 0.05, 0.055), 0.9)
	var front := size.z / 2
	var geo := Geo.new()
	geo.box(wall, Vector3(size.x, size.y - 0.3, size.z), Vector3(0, (size.y - 0.3) / 2, 0))
	geo.box(plinth, Vector3(size.x + 0.1, 0.9, size.z + 0.1), Vector3(0, 0.45, 0))
	geo.box(roof, Vector3(size.x - 0.6, 0.1, size.z - 0.6), Vector3(0, size.y - 0.27, 0))
	# Farbige Dachkante mit Attika
	for side: float in [-1.0, 1.0]:
		geo.box(stripe, Vector3(size.x + 0.3, 2.6, 0.3), Vector3(0, size.y - 1.3, side * front))
		geo.box(stripe, Vector3(0.3, 2.6, size.z), Vector3(side * size.x / 2, size.y - 1.3, 0))
		geo.box(pane, Vector3(0.06, 1.0, size.z - 4), Vector3(side * (size.x / 2 + 0.02), size.y - 3.8, 0))
		for i in int(size.z / 3.0):
			geo.box(steel, Vector3(0.1, 1.0, 0.08), Vector3(side * (size.x / 2 + 0.02), size.y - 3.8, -size.z / 2 + 2.5 + i * 3.0))
		# Abdeckblech auf der Attika, Fallrohre
		geo.box(steel, Vector3(size.x + 0.4, 0.07, 0.42), Vector3(0, size.y + 0.02, side * front))
		geo.box(steel, Vector3(0.42, 0.07, size.z), Vector3(side * size.x / 2, size.y + 0.02, 0))
		for i in int(size.x / PIPE_STEP) + 1:
			var x := -size.x / 2 + 1.0 + i * (size.x - 2.0) / int(size.x / PIPE_STEP)
			geo.cylinder(steel, 0.08, size.y - 2.6, Vector3(x, (size.y - 2.6) / 2, side * (front + 0.12)), Vector3.ZERO, -1.0, 6)
	# Laderampen links, Büroteil mit Fenstern und Eingang rechts
	var docks := int(size.x * 0.6 / 5.5)
	var glow := Geo.material(Color(1.0, 0.84, 0.6), 0.3, 0.0, 6.0)
	for i in docks:
		var x := -size.x / 2 + 4.0 + i * 5.5
		# Torabdichtung mit Stahlrahmen, Rolltor mit Griffleiste, Rammpuffer, Lampe
		geo.box(dark, Vector3(3.5, 3.1, 0.5), Vector3(x, 2.6, front + 0.1), Vector3.ZERO, 0.08)
		geo.box(steel, Vector3(3.7, 0.12, 0.62), Vector3(x, 4.2, front + 0.16))
		geo.box(door, Vector3(2.7, 2.7, 0.1), Vector3(x, 2.45, front + 0.34))
		geo.box(steel, Vector3(2.7, 0.1, 0.03), Vector3(x, 1.15, front + 0.4))
		geo.box(steel, Vector3(2.4, 0.16, 0.5), Vector3(x, 0.98, front + 0.2))
		for side: float in [-1.0, 1.0]:
			geo.box(dark, Vector3(0.26, 0.5, 0.24), Vector3(x + side * 1.35, 0.72, front + 0.16), Vector3.ZERO, 0.03)
		geo.box(stripe, Vector3(0.8, 0.8, 0.08), Vector3(x, 4.85, front + 0.05))
		geo.box(steel, Vector3(0.5, 0.1, 0.3), Vector3(x + 1.5, 4.7, front + 0.2))
		if Site.value("night"):
			geo.box(glow, Vector3(1.5, 0.12, 0.3), Vector3(x, 5.6, front + 0.25))
	var office := size.x * 0.32
	var middle := size.x / 2 - office / 2 - 1.0
	for y: float in [2.0, 5.0]:
		if y + 1.6 < size.y - 2.6:
			geo.box(Site.lit_pane(y + 1.25, y - 1.5, 5.0, false), Vector3(office, 1.5, 0.1), Vector3(middle, y, front + 0.02))
			for i in int(office / 2.0) + 1:
				geo.box(steel, Vector3(0.09, 1.5, 0.16), Vector3(middle - office / 2 + i * 2.0, y, front + 0.02))
			# Fensterbank, Sturz und Kämpfer
			for edge: float in [-0.78, 0.4, 0.78]:
				geo.box(steel, Vector3(office + 0.1, 0.07, 0.2 if absf(edge) > 0.5 else 0.14), Vector3(middle, y + edge, front + 0.03))
	# Eingang: verglaste Doppeltür unter einem Vordach auf Stützen
	var entry := middle - office / 2 - 2.4
	geo.box(dark, Vector3(2.2, 2.6, 0.2), Vector3(entry, 1.3, front + 0.02))
	geo.box(Site.lit_pane(2.5, 0.1, 5.0, false), Vector3(1.9, 2.3, 0.06), Vector3(entry, 1.2, front + 0.12))
	for x: float in [-0.98, 0.0, 0.98]:
		geo.box(steel, Vector3(0.08, 2.4, 0.08), Vector3(entry + x, 1.2, front + 0.15))
	geo.box(stripe, Vector3(3.2, 0.22, 1.7), Vector3(entry, 2.85, front + 0.85))
	for x: float in [-1.45, 1.45]:
		geo.cylinder(steel, 0.05, 2.75, Vector3(entry + x, 1.37, front + 1.55), Vector3.ZERO, -1.0, 8)
	for i in 4:
		var x := size.x * (-0.36 + i * 0.24)
		var z := size.z * (0.18 if i % 2 else -0.2)
		geo.box(steel, Vector3(3.0, 1.3, 2.0), Vector3(x, size.y + 0.4, z), Vector3.ZERO, 0.06)
		geo.cylinder(dark, 0.7, 0.1, Vector3(x, size.y + 1.08, z))
	return geo


func _build_cars() -> void:
	const SORTS: Array[StringName] = [&"klein", &"limousine", &"kombi", &"klein", &"limousine", &"kombi", &"transporter"]
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	var shade := Geo.shade()
	var body := _body()
	var bays: Array[Vector3] = []
	for side: float in [-1.0, 1.0]:
		for i in 10:
			bays.append(Vector3(PARKING.position.x + 2.55 + i * 2.7, 0, PARKING.get_center().y + side * 14.0))
	for i in int(SOUTH_BAYS.z):
		bays.append(Vector3(SOUTH_BAYS.x + i * SOUTH_BAYS.y, 0, SOUTH_YARD.end.y - 2.8))
	for bay in bays:
		if rng.randf() < 0.35:
			continue
		var sort := SORTS[rng.randi() % SORTS.size()]
		var parked := CarModel.make(sort, CarModel.COLORS[rng.randi() % CarModel.COLORS.size()], rng.randf_range(0.1, 0.9))
		parked.position = bay + Vector3(rng.randf_range(-0.12, 0.12), 0, rng.randf_range(-0.25, 0.25))
		parked.rotation.y = (PI if rng.randf() < 0.3 else 0.0) + rng.randf_range(-0.02, 0.02)
		add_child(parked)
		_shade.sheet(shade, Vector2(3.0, 6.0), parked.position + Vector3(0, 0.012, 0), Vector3(-90, 0, 0))
		Geo.collider(body, Vector3(1.8, 1.4, CarModel.length_of(sort)), parked.position + Vector3(0, 0.7, 0), "Car")


func _body() -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	add_child(body)
	return body


## Wölbt den kantigen Wagen: bauchige Seiten, runder Bug, gebogenes Dach, nach oben schmaler.
static func _curve(at: Vector3, belt: float, roof: float) -> Vector3:
	var across := at.x / 0.9
	var end := maxf(0.0, absf(at.z) - 1.2)
	var bulge := (at.y - 0.62) / 0.5
	var cabin := maxf(0.0, (at.y - belt) / (roof - belt))
	var side := 1.0 - end * end * (0.13 if at.z < 0.0 else 0.09) - (0.03 * bulge * bulge if at.y < belt else 0.012 + 0.13 * cabin)
	return Vector3(at.x * side, at.y - 0.055 * across * across * smoothstep(0.66, belt, at.y),
			at.z - signf(at.z) * 0.17 * across * across * smoothstep(1.6, 2.2, absf(at.z)))


## Reifen mit Speichenfelgen links und rechts, um die Achsmitte gebaut.
static func wheel_pair(geo: Geo, radius: float, out: float, width: float, at := Vector3.ZERO) -> void:
	var tire := Geo.material(Color(0.03, 0.03, 0.034), 0.9)
	var hub := Geo.material(Color(0.012, 0.012, 0.014), 0.8)
	var rim := Geo.material(Color(0.6, 0.62, 0.64), 0.35, 0.8)
	for side: float in [-1.0, 1.0]:
		var face := side * (out + width / 2 + 0.006)
		geo.cylinder(tire, radius, width, at + Vector3(side * out, 0, 0), Vector3(0, 0, 90), -1.0, 20)
		geo.cylinder(hub, radius * 0.66, 0.006, at + Vector3(face, 0, 0), Vector3(0, 0, 90), -1.0, 18)
		geo.ring(rim, radius * 0.66, radius * 0.06, at + Vector3(face, 0, 0), Vector3(0, 0, 90))
		for i in 5:
			var angle := TAU * i / 5
			geo.box(rim, Vector3(0.02, radius * 0.62, radius * 0.17), at + Vector3(face, cos(angle) * radius * 0.33, sin(angle) * radius * 0.33),
					Vector3(rad_to_deg(angle), 0, 0))


## Frei von Straßen, Parkplatz, Hof und Nachbarhallen?
static func _is_free(at: Vector2) -> bool:
	if Rect2(-84, -64, 142, 152).has_point(at) or PARKING.grow(4.0).has_point(at) or TRAILER_LOT.grow(4.0).has_point(at) or Wing.PLOT.grow(4.0).has_point(at):
		return false
	if FIELDS.any(func(field: Array) -> bool: return field[0].grow(3.0).has_point(at)):
		return false
	if absf(at.y - PUBLIC_ROAD) < 8.0 or absf(at.y - NORTH_ROAD) < 8.0:
		return false
	return not NEIGHBOURS.any(func(entry: Array) -> bool:
		var size: Vector3 = entry[1]
		var half := (Vector2(size.z, size.x) if absf(entry[2]) == 90.0 else Vector2(size.x, size.z)) / 2 + Vector2(9, 9)
		return Rect2(entry[0] - half, half * 2).has_point(at))


func _plant(at: Vector2, size: float, sort: int, rng: RandomNumberGenerator, shade: Material, body: StaticBody3D, fields: Dictionary) -> void:
	var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(size, size * rng.randf_range(0.9, 1.15), size))
	_shade.sheet(shade, Vector2.ONE * 6.6 * size, Vector3(at.x, 0.15 if ISLAND.has_point(at) else 0.02, at.y), Vector3(-90, 0, 0))
	Geo.collider(body, Vector3(0.36, 3.0, 0.36) * size, Vector3(at.x, 1.5 * size, at.y), "Tree")
	var tint := Color.WHITE.lerp(Color(1.25, 1.02, 0.6), rng.randf() * 0.8) * rng.randf_range(0.8, 1.1)
	var field := Vector3i(floori(at.x / TREE_FIELD), floori(at.y / TREE_FIELD), sort)
	fields.get_or_add(field, []).append([Transform3D(basis, Vector3(at.x, -0.05, at.y)), tint])


func _build_trees() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var shade := Geo.shade()
	var body := _body()
	var fields := {}  # [Feld x, Feld z, Baumart] -> Bäume
	var spots: Array[Vector2] = []
	var tries := 0
	while spots.size() < TREES and tries < 6000:
		tries += 1
		# In Gruppen: jeder zweite Baum steht nahe bei einem anderen.
		var at := Vector2(rng.randf_range(-125, 125), rng.randf_range(-130, 140))
		if spots.size() > 12 and rng.randf() < 0.6:
			at = spots[rng.randi() % spots.size()] + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(5.0, 9.0)
		if not _is_free(at) or spots.any(func(other: Vector2) -> bool: return other.distance_to(at) < 4.6):
			continue
		spots.append(at)
		_plant(at, rng.randf_range(0.8, 1.35), spots.size() % 3, rng, shade, body, fields)
	for i in ISLAND_TREES.size():
		_plant(ISLAND_TREES[i], 0.62 + 0.08 * (i % 2), i % 3, rng, shade, body, fields)
	var models: Array[ArrayMesh] = [_tree(0), _tree(1), _tree(2)]
	for field: Vector3i in fields:
		var trees: Array = fields[field]
		var node := MultiMeshInstance3D.new()
		node.layers = Layers.TREES
		node.multimesh = MultiMesh.new()
		node.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		node.multimesh.use_colors = true
		node.multimesh.mesh = models[field.z]
		node.multimesh.instance_count = trees.size()
		for i in trees.size():
			node.multimesh.set_instance_transform(i, trees[i][0])
			node.multimesh.set_instance_color(i, trees[i][1])
		add_child(node)


static func _tree(variant: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 100 + variant
	var bark := _bark_material()
	var height: float = [6.5, 8.0, 5.4][variant]
	var width: float = [2.3, 2.0, 2.5][variant]
	var middle := Vector3(0, height * 0.62, 0)
	var geo := Geo.new()
	geo.rod(bark, 0.1, Vector3(0.05, height * 0.38, 0), Vector3(0, height * 0.75, 0.05), 5)
	for i in 5:
		var way := Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 5 + rng.randf())
		geo.rod(bark, 0.05, Vector3(0, height * (0.34 + i * 0.05), 0), middle + way * width * 0.7 + Vector3(0, rng.randf_range(-0.6, 0.8), 0), 4)
	var result := geo.mesh()
	_trunk(result, bark, height * 0.4, rng)

	# Krone aus Büscheln verschiedener Größe, jedes aus Laubkärtchen in wechselnder Neigung
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ball in 17:
		# Gleichmäßig rundum verteilt (goldener Winkel), dann verschoben: keine kahlen Seiten.
		var level := 1.0 - 2.0 * (ball + 0.5) / 17
		var way := Vector3(sqrt(1.0 - level * level), level, 0).rotated(Vector3.UP, ball * 2.4 + rng.randf() * 0.7)
		var center := middle + way * Vector3(width * 0.74, height * 0.28, width * 0.74) * rng.randf_range(0.6, 1.1)
		var reach := width * rng.randf_range(0.26, 0.44)
		var fresh := rng.randf_range(0.85, 1.15)
		for card in 17:
			var out := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.8, 1), rng.randf_range(-1, 1)).normalized()
			var at := center + out * reach * rng.randf_range(0.55, 1.1)
			var normal := ((at - middle) / Vector3(width, height * 0.3, width) + out * 0.7 + Vector3(0, 0.3, 0)).normalized()
			# Innen und unten dunkler, Spitzen heller und gelblicher
			var depth := clampf(((at - middle) / Vector3(width, height * 0.32, width)).length(), 0.0, 1.0)
			var shade := lerpf(0.55, 1.2, depth * depth) * remap(clampf(at.y, height * 0.3, height), height * 0.3, height, 0.8, 1.08)
			shade *= remap(out.y, -0.8, 1.0, 0.82, 1.08) * fresh
			var tilt := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * 0.75
			var facing := Basis.looking_at((out + tilt).normalized() + Vector3(0.01, 0, 0.02), Vector3.UP).rotated(out, rng.randf() * TAU)
			var half := rng.randf_range(0.32, 0.56)
			var corners: Array[Vector3] = []
			for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				corners.append(at + facing.x * corner.x * half + facing.y * corner.y * half)
			for i: int in [0, 1, 2, 0, 2, 3]:
				tool.set_normal(normal)
				tool.set_color(Color(shade * lerpf(0.88, 1.0, depth), shade, shade * lerpf(1.0, 0.75, depth)))
				tool.set_uv([Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)][i])
				tool.add_vertex(corners[i])
	tool.commit(result)
	result.surface_set_material(result.get_surface_count() - 1, leaf_material())
	return result


## Stamm, der sich unten zu Wurzeln weitet, statt wie ein Rohr im Boden zu stecken.
static func _trunk(into: ArrayMesh, bark: Material, height: float, rng: RandomNumberGenerator) -> void:
	const AROUND := 14
	const RINGS := [-0.02, 0.05, 0.16, 0.38, 0.8, 1.7]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var roots := rng.randi_range(4, 5)
	var turn := rng.randf() * TAU
	var lean := Vector2.from_angle(rng.randf() * TAU) * 0.05
	var levels := RINGS + [height]
	for ring in levels.size():
		var y: float = levels[ring]
		var flare := exp(-maxf(y, 0.0) * 5.5)
		var bend := sin(clampf(y / height, 0.0, 1.0) * PI) * lean
		for i in AROUND + 1:
			var angle := TAU * i / AROUND
			var lobe := pow(maxf(cos(angle * roots + turn), 0.0), 1.5)
			var radius := lerpf(0.19, 0.105, clampf(y / height, 0.0, 1.0)) * (1.0 + 0.05 * sin(angle * 3.0 + y)) + flare * (0.05 + 0.24 * lobe)
			tool.set_uv(Vector2(3.0 * i / AROUND, y * 1.6))
			tool.set_smooth_group(0)
			tool.add_vertex(Vector3(cos(angle) * radius + bend.x, y, sin(angle) * radius + bend.y))
	for ring in levels.size() - 1:
		for i in AROUND:
			var at := ring * (AROUND + 1) + i
			for index: int in [at, at + 1, at + AROUND + 1, at + 1, at + AROUND + 2, at + AROUND + 1]:
				tool.add_index(index)
	tool.generate_normals()
	tool.commit(into)
	into.surface_set_material(into.get_surface_count() - 1, bark)


static func _bark_material() -> ShaderMaterial:
	if not _bark:
		_bark = ShaderMaterial.new()
		_bark.shader = load("res://assets/shaders/bark.gdshader")
		_bark.set_shader_parameter("cracks", load("res://assets/textures/soil_diff.jpg"))
		_bark.set_shader_parameter("bumps", load("res://assets/textures/soil_nor.jpg"))
	return _bark


static var _bark: ShaderMaterial
static var _leaves: ShaderMaterial


static func leaf_material() -> ShaderMaterial:
	if _leaves:
		return _leaves
	_leaves = ShaderMaterial.new()
	_leaves.shader = load("res://assets/shaders/leaves.gdshader")
	_leaves.set_shader_parameter("leaves", load("res://assets/textures/leaves.png"))
	return _leaves
