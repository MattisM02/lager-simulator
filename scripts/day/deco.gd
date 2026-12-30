class_name Deco
extends RefCounted
## Zweite Lage der Einrichtung: was die Leute aufhängen, liegen lassen und abnutzen. Reine Zierde.
## RoomDetails ruft decorate() je Raum auf, alles landet in dessen Netz und ist nur in Raumnähe zu sehen.
## Kein Teil steht auf Laufwegen; was am Boden mehr als eine Handbreit vorsteht, hat ein Hindernis.

const FLOOR_LIFT := 0.0042

var _by: RoomDetails
var _dice := RandomNumberGenerator.new()


func _init(details: RoomDetails) -> void:
	_by = details


func decorate(title: StringName) -> void:
	# Je Raum eigene Würfel, so ändert ein neuer Raum die anderen nicht.
	_dice.seed = title.hash()
	match title:
		&"Corridor": _corridor()
		&"Canteen": _canteen()
		&"Kitchen": _kitchen()
		&"Office": _office()
		&"Larder": _larder()
		&"Porch": _porch()
		&"Store": _store()
		&"Men": _men()
		&"Women": _women()
		&"Toilet": _toilet()


# --- Bausteine ----------------------------------------------------------------------------------


func _hang(item: String, high: float, x: float, z: float, yaw: float, y: float, tilt := 0.0, frame := false) -> void:
	_by._put(DecoParts.framed.bind(item, high) if frame else DecoParts.taped.bind(item, high), x, z, yaw, y, Vector3(0, 0, tilt))


## Speckige Stelle an der Wand, wo man anfasst oder anlehnt.
func _smudge(x: float, y: float, z: float, yaw: float, size: Vector2, strength := 0.3) -> void:
	_by._geo.sheet(Rooms.stain(Color(0.12, 0.09, 0.06), strength), size, RoomParts.at(x, _by._floor + y, z, Vector3(0, yaw, 0)) * Vector3(0, 0, 0.0025), Vector3(0, yaw, 0))


## Was sich an einer viel benutzten Tür sammelt: Griffspuren neben der Klinke, Schuhspitzen darunter, grauer Tritt davor.
func _door_wear(x: float, z: float, yaw: float, latch: float, strength: float) -> void:
	var out := signf(sin(deg_to_rad(yaw)))
	_smudge(x, 1.08, z + latch * 0.72, yaw, Vector2(0.3, 0.5), strength)
	_smudge(x, 1.3, z + latch * 0.68, yaw, Vector2(0.16, 0.2), strength)
	_smudge(x, 0.2, z + latch * 0.8, yaw, Vector2(0.45, 0.26), strength * 0.8)
	_by._geo.sheet(Rooms.stain(Color(0.09, 0.085, 0.08), strength), Vector2(1.3, 1.1), Vector3(x + out * 0.55, _by._floor + FLOOR_LIFT, z), Vector3(-90, 0, 0))


## Schuhspuren, die mit jedem Schritt schwächer werden.
func _tracks(from: Vector2, to: Vector2, steps: int, strength: float) -> void:
	var way := (to - from).normalized()
	for i in steps:
		var fade := ceili(3.0 * (1.0 - float(i) / steps)) / 3.0
		var at := from.lerp(to, float(i) / maxi(steps - 1, 1)) + way.orthogonal() * (0.09 if i % 2 else -0.09)
		_by._geo.sheet(Rooms.sole(snappedf(strength * fade, 0.01)), Vector2(0.11, 0.29), Vector3(at.x, _by._floor + FLOOR_LIFT + 0.0002, at.y), Vector3(-90, rad_to_deg(atan2(-way.x, -way.y)) + _dice.randf_range(-9, 9), 0))


## Pfütze, spiegelt etwas.
func _puddle(x: float, z: float, size: Vector2) -> void:
	_by._geo.sheet(Rooms.stain(Color(0.05, 0.06, 0.07), 0.32), size, Vector3(x, _by._floor + FLOOR_LIFT, z), Vector3(-90, _dice.randf_range(0, 180), 0))


## Rand, den eine Tasse hinterlässt.
func _cup_ring(at: Vector3) -> void:
	_by._geo.sheet(ring_stain(), Vector2(0.078, 0.078), at, Vector3(-90, _dice.randf_range(0, 360), 0))


static var _ring: StandardMaterial3D


static func ring_stain() -> StandardMaterial3D:
	if _ring == null:
		var fade := Gradient.new()
		fade.offsets = [0.0, 0.72, 0.82, 0.9, 0.97]
		fade.colors = [Color(1, 1, 1, 0.07), Color(1, 1, 1, 0.09), Color(1, 1, 1, 0.55), Color(1, 1, 1, 0.4), Color(1, 1, 1, 0)]
		var spot := GradientTexture2D.new()
		spot.gradient = fade
		spot.fill = GradientTexture2D.FILL_RADIAL
		spot.fill_from = Vector2(0.5, 0.5)
		spot.fill_to = Vector2(1.0, 0.5)
		_ring = StandardMaterial3D.new()
		_ring.albedo_color = Color(0.22, 0.1, 0.04)
		_ring.albedo_texture = spot
		_ring.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_ring.roughness = 0.4
	return _ring


static var _paints := {}


## Putz des Flurs in anderen Farben
## Im Chefbüro ist frisch gestrichen, 1 wäre so abgenutzt wie der Flur.
const OFFICE_WEAR := 0.3

static func wall_paint(wall: Color, dado: Color, ground := Entrance.FLOOR, top := Entrance.CEILING) -> ShaderMaterial:
	var key := [wall, dado, ground]
	if not _paints.has(key):
		var look: ShaderMaterial = Entrance.plaster(true).duplicate()
		look.set_shader_parameter("tint", wall)
		look.set_shader_parameter("dado", dado)
		look.set_shader_parameter("ground", ground)
		look.set_shader_parameter("top", top)
		if ground == Office.FLOOR:
			look.set_shader_parameter("used", OFFICE_WEAR)
		_paints[key] = look
	return _paints[key]


static func floor_paint(tint: Color) -> ShaderMaterial:
	if not _paints.has(tint):
		_paints[tint] = Entrance._covering(tint, 0.0)
	return _paints[tint]


# --- Räume --------------------------------------------------------------------------------------


## Streicht ein Stück Wand vom Boden bis zur Decke in eigenen Farben, der Putz darunter bleibt derselbe.
## along_x: Wand läuft in x. at: Oberfläche der Wand, hole: Fenster darin als [von, bis, unten, oben].
func _paint(along_x: bool, from: float, to: float, at: float, wall: Color, dado: Color, hole := [], ground := Entrance.FLOOR, top := Entrance.CEILING, trims := [], low := 0.0) -> void:
	var look: ShaderMaterial = wall_paint(wall, dado, ground, top)
	var pieces := [[from, to, ground + low, top]]
	if hole:
		pieces = [[from, hole[0], ground, top], [hole[1], to, ground, top],
				[hole[0], hole[1], ground, hole[2]], [hole[0], hole[1], hole[3], top]]
	for part: Array in pieces:
		var size := Vector3(part[1] - part[0], part[3] - part[2], 0.003)
		var middle := Vector3((part[0] + part[1]) / 2, (part[2] + part[3]) / 2, at)
		if not along_x:
			size = Vector3(size.z, size.y, size.x)
			middle = Vector3(at, middle.y, middle.x)
		_by._geo.box(look, size, middle)
	# Leiste an den freien Enden, damit die Farbe nicht einfach aufhört
	for end: float in trims:
		var strip := Vector3(0.045, top - ground - 0.1, 0.016)
		var middle := Vector3(end, (ground + 0.1 + top) / 2, at)
		if not along_x:
			strip = Vector3(strip.z, strip.y, strip.x)
			middle = Vector3(at, middle.y, end)
		_by._geo.box(Geo.material(Color(0.85, 0.82, 0.74), 0.5), strip, middle, Vector3.ZERO, 0.004)


## Farbiges Feld im Bodenbelag quer durch den Flur.
func _floor_field(from: float, to: float, tint: Color) -> void:
	var area := Entrance.CORRIDOR
	_by._geo.sheet(floor_paint(tint), Vector2(area.size.x - 0.16, to - from), Vector3(area.get_center().x, Entrance.FLOOR + 0.0014, (from + to) / 2), Vector3(-90, 0, 0))
	# Trennschiene wie unter einer Tür
	for end: float in [from, to]:
		_by._geo.box(Geo.material(Color(0.62, 0.62, 0.6), 0.4, 0.8), Vector3(area.size.x - 0.16, 0.005, 0.045), Vector3(area.get_center().x, Entrance.FLOOR + 0.0025, end), Vector3.ZERO, 0.002)


## Jeder Abschnitt des Flurs hat seine Farbe, damit er nicht nur eine lange Röhre ist.
func _corridor_zones(west: float, east: float) -> void:
	const OCHRE := Color(0.87, 0.76, 0.56)
	const RUST := Color(0.5, 0.31, 0.21)
	const YELLOW := Color(0.88, 0.74, 0.4)
	const NIGHT := Color(0.16, 0.24, 0.34)
	const SALMON := Color(0.87, 0.74, 0.63)
	const RED := Color(0.47, 0.24, 0.2)
	west -= 0.005
	east += 0.005
	# Stirnwand im Norden, von überall zu sehen
	var window := [Entrance.HALLWAY - 1.36, Entrance.HALLWAY + 1.36, Entrance.FLOOR + 0.86, Entrance.FLOOR + 2.46]
	_paint(true, west, east, Entrance.NORTH + 0.1, YELLOW, NIGHT, window)
	# Sitzecke zwischen den Umkleiden und dem WC
	_paint(false, 28.7, 34.2, west, OCHRE, RUST, [], Entrance.FLOOR, Entrance.CEILING, [28.7, 34.2])
	_paint(false, 31.05, 34.2, east, OCHRE, RUST, [], Entrance.FLOOR, Entrance.CEILING, [34.2])
	_floor_field(28.7, 34.2, Color(0.42, 0.32, 0.23))
	# Vor Küche und Kantine
	_paint(false, 45.3, 48.75, west, SALMON, RED, [], Entrance.FLOOR, Entrance.CEILING, [45.3])
	_paint(false, 45.3, 49.58, east, SALMON, RED, [], Entrance.FLOOR, Entrance.CEILING, [45.3])
	_floor_field(45.3, 52.2, Color(0.36, 0.24, 0.21))
	# Nur eine schmale Polsterbank: An beiden Wänden entlang führen Wege des Wegweisers, ein Sofa hielt sie auf.
	var place := _by._put(DecoParts.wall_bench.bind(2.4, Color(0.13, 0.3, 0.29)), east, 32.35, -90.0)
	_by._solid(place, Vector3(2.4, 0.8, 0.36))
	_by._shade(place, 2.6, 0.6, 0.15)
	_by._put(DecoParts.rug.bind(Vector2(2.6, 1.5), Color(0.55, 0.4, 0.2)), east - 1.15, 32.4, 91.0)


func _corridor() -> void:
	var area := Entrance.CORRIDOR
	var west := area.position.x + 0.075
	var east := area.end.x - 0.075
	_corridor_zones(west, east)
	# Letzte Station vor der Halle: Wertfächer, Westen, Helme, Spiegel
	var place := _by._put(DecoParts.safes, east, 20.2, -90.0)
	_by._solid(place, DecoParts.SAFES)
	_by._shade(place, 1.5, 0.6, 0.2)
	RoomParts.pour(_by._geo, _by._part(RoomParts.helmet.bind(Color(0.9, 0.9, 0.88))), place * RoomParts.at(-0.35, DecoParts.SAFES.y, 0.15, Vector3(0, 25, 0)))
	RoomParts.pour(_by._geo, _by._part(RoomParts.gloves.bind(2)), place * RoomParts.at(0.3, DecoParts.SAFES.y, 0.14, Vector3(0, 70, 0)))
	var rail := _by._put(RoomParts.hook_rail.bind(1.5), east, 22.2, -90.0)
	for part: Array in [[-0.65, RoomParts.VEST], [-0.21, RoomParts.VEST_YELLOW], [0.45, RoomParts.VEST]]:
		RoomParts.pour(_by._geo, _by._part(RoomParts.jacket.bind(part[1], true)), rail * RoomParts.at(part[0], 1.695, 0.085, Vector3(0, 0, _dice.randf_range(-3, 3))))
	_by._put(RoomParts.tall_mirror, west, 21.5, 90.0)
	_smudge(east, 1.1, 22.2, -90.0, Vector2(1.6, 0.9), 0.2)
	# Bilder vom Tag der offenen Tür, von Kindern der Belegschaft
	var z := 26.2
	for part: Array in [["kind_stapler", 0.32, -2.0, 1.66], ["kind_katze", 0.32, 1.5, 1.61], ["kind_banane", 0.42, -1.0, 1.67], ["kind_lkw", 0.32, 3.0, 1.63], ["kind_haus", 0.32, -2.5, 1.65]]:
		_hang(part[0], part[1], east, z, -90.0, part[3], part[2])
		z += 0.68
	# Die Messlatte vom selben Tag hängt noch, jemand hat die Größen angestrichen.
	_hang("messlatte", 1.1, east, 29.62, -90.0, 1.05, 0.6)
	# Ein Handschuh sucht seinen Zwilling.
	_hang("handschuh", 0.09, west, 40.8, 90.0, 1.62, 3.0)
	_by._put(DecoParts.lost_glove, west, 40.78, 90.0, 1.5)
	# Jemand war mit vollem Becher von der Kantine zum Telefon unterwegs.
	for i in 13:
		var wide := _dice.randf_range(0.03, 0.075)
		var on_way := Vector2(28.7, 50.3).lerp(Vector2(25.2, 47.2), (i + _dice.randf() * 0.7) / 13.0)
		_by._geo.sheet(Rooms.stain(Color(0.16, 0.07, 0.03), 0.8), Vector2(wide, wide), Vector3(on_way.x, FLOOR_LIFT + 0.0003, on_way.y + _dice.randf_range(-0.09, 0.09)), Vector3(-90, 0, 0))
	# Neben dem Vorrat: Faltblätter, eine geflickte Stelle über den Schrammen des Wagens
	_by._put(DecoParts.leaflets, east, 37.75, -90.0, 1.15)
	_by._geo.box(Geo.material(Color(0.78, 0.76, 0.7), 0.95), Vector3(0.0016, 0.34, 0.46), Vector3(east - 0.0008, 1.32, 39.1), Vector3(1.5, 0, 0))
	# Betriebsmannschaft: Foto, Bord mit Pokal, Wimpel der Gegner
	_hang("mannschaft", 0.42, east, 43.2, -90.0, 1.92, 0.4, true)
	_by._put(DecoParts.team_shelf, east, 43.2, -90.0, 1.32)
	_by._put(DecoParts.pennant.bind(Color(0.08, 0.3, 0.55)), east, 42.62, -90.0, 2.05, Vector3(0, 0, -2))
	_hang("turnier", 0.56, east, 49.42, -90.0, 1.6, -0.8)
	# Post für die Verwaltung
	place = _by._put(DecoParts.pigeonholes, east, 53.1, -90.0, 0.75)
	_by._home._solid(Vector3(DecoParts.PIGEONS.z, DecoParts.PIGEONS.y, DecoParts.PIGEONS.x), place * Vector3(0, DecoParts.PIGEONS.y / 2, DecoParts.PIGEONS.z / 2))
	RoomParts.pour(_by._geo, _by._part(RoomParts.carton.bind(Vector3(0.3, 0.22, 0.32), 1, "TEE")), place * RoomParts.at(-0.38, DecoParts.PIGEONS.y, 0.16, Vector3(0, 8, 0)))
	RoomParts.pour(_by._geo, _by._part(DecoParts.lone_mug.bind(Color(0.1, 0.3, 0.5))), place * RoomParts.at(0.36, DecoParts.PIGEONS.y, 0.2, Vector3(0, 130, 0)))
	# Haustelefon mit Liste, daneben ein Zettel
	_by._put(DecoParts.phone, west, 47.0, 90.0, 1.42)
	_hang("telefonliste", 0.3, west, 47.27, 90.0, 1.5, 0.8)
	_hang("schichtplan", 0.38, west, 47.98, 90.0, 1.52, -0.7)
	_hang("zettel", 0.085, west, 46.78, 90.0, 1.55, -5.0)
	_hang("zettel_herz", 0.085, west, 46.66, 90.0, 1.47, 4.0)
	_smudge(west, 1.35, 47.0, 90.0, Vector2(0.5, 0.45), 0.28)
	# Die Decke ist undicht: Rand auf den Platten, Eimer darunter, Schild daneben
	for part: Array in [[Vector2(1.0, 0.8), 0.55], [Vector2(0.55, 0.45), 0.5]]:
		_by._geo.sheet(Rooms.stain(Color(0.42, 0.3, 0.14), part[1]), part[0], Vector3(west + 0.55, Entrance.CEILING - 0.004 - part[1] * 0.002, 37.2), Vector3(90, 20, 0))
	place = _by._put(DecoParts.drip_bucket, west + 0.55, 37.2, 30.0)
	_by._shade(place, 0.5, 0.5, 0.001)
	_by._geo.sheet(Rooms.stain(Color(0.05, 0.06, 0.07), 0.4), Vector2(0.8, 0.6), Vector3(west + 0.6, FLOOR_LIFT, 37.25), Vector3(-90, 30, 0))
	for at: float in [20.8, 29.0, 37.9, 46.0, 53.0]:
		_by._put(DecoParts.smoke_alarm, Entrance.HALLWAY + 0.6, at, 0.0, Entrance.CEILING)
	# Abnutzung: Türen nach Betrieb, Lehnen der Bänke, Handlauf
	for part: Array in [[Entrance.MEN_DOOR, 0.5], [Entrance.WOMEN_DOOR, 0.36], [Entrance.TOILET_DOOR, 0.55], [Entrance.LARDER_DOOR, 0.26], [Entrance.KITCHEN_DOOR, 0.42]]:
		_door_wear(east, part[0], -90.0, 1.0, part[1])
	_door_wear(west, Entrance.STORE_DOOR, 90.0, 1.0, 0.22)
	_smudge(east, 0.95, 33.3, -90.0, Vector2(1.9, 0.5), 0.22)
	for at: float in [30.4, 33.0, 38.4, 42.6]:
		_smudge(west, 0.98, at, 90.0, Vector2(1.7, 0.24), 0.2)


## Tischplatte: Rooms._table legt sie bei 0,735 auf, 3 cm dick.
const TABLE_TOP := 0.7505


func _canteen() -> void:
	var room := _by._inside(Entrance.CANTEEN)
	var west := room.position.x + 0.005
	var east := room.end.x
	var south := room.end.y - 0.045
	# Eigene Farbe für die Kantine: Rückwand und die Ecke neben dem Eingang, Emailleleuchten über den Tischen
	const CREAM := Color(0.8, 0.8, 0.62)
	const FOREST := Color(0.2, 0.36, 0.3)
	_paint(true, Entrance.HALLWAY_EAST + 0.07, Entrance.EAST - 0.1, Entrance.SOUTH - 0.1, CREAM, FOREST)
	_paint(false, Entrance.CANTEEN_DOOR + 1.35, Entrance.SOUTH - 0.1, Entrance.HALLWAY_EAST + 0.07, CREAM, FOREST)
	for x: float in Entrance.TABLES_X:
		for z: float in Entrance.TABLES_Z:
			_by._put(DecoParts.pendant.bind(1.05, FOREST), x, z, 0.0, Entrance.CEILING)
	# Tischkicker im freien Streifen vor den Ostfenstern, gespielt wird von Norden und Süden
	var place := _by._put(DecoParts.kicker, 41.0, 50.3)
	_by._solid(place, DecoParts.KICKER, 0.001)
	_by._shade(place, 1.6, 1.1, 0.001)
	for side: float in [-1.0, 1.0]:
		_by._geo.sheet(Rooms.stain(Color(0.09, 0.08, 0.07), 0.4), Vector2(1.5, 0.6), Vector3(41.0, FLOOR_LIFT, 50.3 + side * 0.68), Vector3(-90, 0, 0))
	# Regal mit Spielen und Heften neben der Tür
	_by._put(DecoParts.game_shelf, west, 53.0, 90.0, 1.2)
	# Auf den Tischen: Servietten überall, dazu was von der letzten Pause blieb
	for x in Entrance.TABLES_X:
		for z in Entrance.TABLES_Z:
			_by._put(DecoParts.napkins, x - 0.06, z, _dice.randf_range(-6, 6), TABLE_TOP)
			for i in _dice.randi_range(1, 2):
				_cup_ring(Vector3(x + _dice.randf_range(-0.5, 0.5), TABLE_TOP + 0.0008 + i * 0.0002, z + _dice.randf_range(-0.32, 0.32)))
	var tables_x := Entrance.TABLES_X
	var tables_z := Entrance.TABLES_Z
	_by._put(DecoParts.newspaper, tables_x[2] - 0.2, tables_z[1] - 0.2, 14.0, TABLE_TOP)
	_by._put(DecoParts.card_game, tables_x[2] + 0.36, tables_z[1] - 0.02, 4.0, TABLE_TOP)
	_by._put(DecoParts.lunchbox.bind(Color(0.1, 0.38, 0.5)), tables_x[2] - 0.42, tables_z[1] + 0.24, 12.0, TABLE_TOP)
	_by._put(DecoParts.thermos.bind(Color(0.12, 0.3, 0.18)), tables_x[1] + 0.22, tables_z[0], 0.0, TABLE_TOP)
	for at: Vector3 in [Vector3(tables_x[2] - 0.42, 0, tables_z[0] + 0.24), Vector3(tables_x[2] + 0.22, 0, tables_z[0] - 0.25), Vector3(tables_x[2] + 0.46, 0, tables_z[0] + 0.22)]:
		_by._put(DecoParts.used_plate, at.x, at.z, _dice.randf_range(0, 360), TABLE_TOP)
	# Kaffeekasse mit Strichliste neben der Maschine, der ewige Stand am Kicker
	_hang("strichliste", 0.3, 35.0, Entrance.COUNTER + 0.065, 0.0, 1.62, -1.0)
	_hang("kicker", 0.2, 40.5, south, 180.0, 1.6, 1.5)
	# Geburtstag: Girlande über dem Fensterplatz, der Kuchen steht in der Küche
	_by._put(DecoParts.garland.bind(3.0, 0.28), 40.2, south, 180.0, 2.62)
	# Der Lack der Wand leidet unter den Lehnen, vor Kaffee und Ausgabe ist der Boden dunkel
	_smudge(west, 0.95, 52.6, 90.0, Vector2(1.8, 0.35), 0.24)
	_smudge(east, 0.8, 50.0, -90.0, Vector2(1.2, 0.3), 0.22)
	for part: Array in [[34.0, 47.95, 1.6, 0.8, 0.42], [32.1, 48.2, 2.0, 0.8, 0.36], [39.8, 48.25, 3.6, 0.9, 0.4]]:
		_by._geo.sheet(Rooms.stain(Color(0.08, 0.07, 0.06), part[4]), Vector2(part[2], part[3]), Vector3(part[0], FLOOR_LIFT, part[1]), Vector3(-90, 0, 0))
	for i in 7:
		var wide := _dice.randf_range(0.02, 0.05)
		_by._geo.sheet(Rooms.stain(Color(0.16, 0.07, 0.03), 0.85), Vector2(wide, wide), Vector3(34.2 + _dice.randf_range(-0.5, 0.5), FLOOR_LIFT + 0.0003, 47.7 + _dice.randf_range(0, 0.7)), Vector3(-90, 0, 0))
	for x: float in [33.0, 38.0]:
		_by._put(DecoParts.smoke_alarm, x, 50.3, 0.0, Entrance.CEILING)


func _kitchen() -> void:
	var room := _by._inside(Entrance.KITCHEN)
	var south := room.end.y - 0.005
	# Der Geburtstagskuchen auf dem Tisch an der Durchreiche, daneben die ersten Teller
	_by._put(DecoParts.cake.bind(5), 35.55, south - 0.38, 20.0, KitchenParts.WORKTOP + 0.001)
	_by._put(DecoParts.birthday_card, 35.66, south - 0.13, 172.0, KitchenParts.WORKTOP + 0.001)
	# Zwiebeln und Knoblauch hängen zwischen Ofen und Spüle griffbereit.
	var north := room.position.y
	# Beim Wenden zu viel Schwung: Der Pfannkuchen klebt vor dem Herd an der Decke.
	_by._put(DecoParts.stuck_pancake, 34.35, north + 1.0, 30.0, Entrance.CEILING - Entrance.FLOOR)
	_by._put(DecoParts.aprons, 36.3, south, 180.0, 1.75)
	_by._put(DecoParts.spices.bind(1.0), 41.2, north, 0.0, 1.62)
	_by._put(DecoParts.braid.bind(13, Color(0.5, 0.29, 0.14), 0.042), 36.65, north, 0.0, 1.86)
	_by._put(DecoParts.braid.bind(11, Color(0.86, 0.82, 0.74), 0.03), 36.9, north, 0.0, 1.86)


func _porch() -> void:
	# An der Südwand wartet öfter ein Hund, neben dem Weg von Tür zu Tür.
	var south := Entrance.PORCH.end.y - 0.105
	_by._put(DecoParts.dog_blanket, 21.78, south - 0.26, 183.0)
	_by._put(DecoParts.dog_bowl, 21.24, south - 0.2, 0.0)
	_puddle(21.27, south - 0.33, Vector2(0.2, 0.15))
	_by._put(DecoParts.dog_lead, 21.5, south, 180.0, 1.35)
	_paws(Vector2(23.5, 53.35), Vector2(22.15, south - 0.52), 10)
	_by._put(DecoParts.newspaper, 21.65, Entrance.PORCH.position.y + 0.37, 14.0, 0.47)


## Pfotenabdrücke, versetzt links und rechts: ein Ballen, drei Zehen.
func _paws(from: Vector2, to: Vector2, steps: int) -> void:
	var way := (to - from).normalized()
	for i in steps:
		var at := from.lerp(to, float(i) / (steps - 1)) + way.orthogonal() * (0.05 if i % 2 else -0.05)
		for toe in 4:
			var off := Vector2.ZERO if toe == 0 else way.rotated((toe - 2) * 0.6) * 0.036
			_by._geo.sheet(Rooms.stain(Color(0.09, 0.07, 0.05), 0.6), Vector2.ONE * (0.05 if toe == 0 else 0.026),
					Vector3(at.x + off.x, _by._floor + FLOOR_LIFT + 0.0002, at.y + off.y), Vector3(-90, 0, 0))


func _larder() -> void:
	var room := _by._inside(Entrance.LARDER)
	var west := room.position.x
	var south := room.end.y
	_by._put(DecoParts.preserves.bind(2.4), west + 5.9, south, 180.0, 1.5)
	_by._put(DecoParts.mouse_hole, west + 4.34, south, 180.0)


func _store() -> void:
	# Die Plastiktanne wartet hinter den Paletten auf ihren nächsten Einsatz.
	var west := Entrance.STORE.position.x + 0.15
	var north := Entrance.STORE.position.y + 0.15
	var place := _by._put(DecoParts.fir_tree, west + 0.5, north + 4.45, 20.0)
	_by._solid(RoomParts.at(west + 0.5, 0, north + 4.15), Vector3(0.6, 1.6, 0.6))
	_by._shade(place, 0.9, 0.9, 0.001)
	_by._put(DecoParts.bauble_box, west + 0.3, north + 5.15, 78.0)


func _office() -> void:
	var west := Office.WEST + 0.085
	var north := Office.NORTH + 0.085
	var east := Office.EAST - 0.085
	# Der Sims liegt an Mitte Wand und ist 30 cm tief, seine Oberkante:
	var sill := Office.SILL - Office.FLOOR + 0.013
	# Die lange fensterlose Wand in Petrol, Whiteboard und Regale heben sich davon ab. Warmes Licht in der Sitzecke.
	_paint(false, Office.NORTH + 0.08, Office.SOUTH - 0.08, Office.EAST - 0.08, Color(0.33, 0.43, 0.44), Color(0.25, 0.34, 0.36), [], Office.FLOOR, Office.CEILING)
	_by._shade(_by._put(DecoParts.floor_lamp, east - 0.27, north + 0.3, -50.0), 0.5, 0.5, 0.001)
	# Sitzecke: Teppich, Modelle auf dem Sims
	_by._put(DecoParts.rug.bind(Vector2(3.0, 2.5), Color(0.3, 0.07, 0.06)), east - 2.0, north + 2.05, 1.5)
	# Dem Sofa gegenüber zwei Sessel, dazwischen der Couchtisch
	var low := _by._put(DecoParts.coffee_table, east - 2.0, north + 1.68, 0.0)
	_by._solid(low, Vector3(1.1, 0.42, 0.55))
	_by._shade(low, 1.4, 0.85, 0.001)
	for part: Array in [[-2.52, 171.0], [-1.45, 190.0]]:
		var seat := _by._put(DecoParts.lounge_chair.bind(Color(0.2, 0.09, 0.05)), east + part[0], north + 2.82, part[1])
		_by._solid(seat, Vector3(0.82, 0.75, 0.78))
		_by._shade(seat, 1.05, 1.05, 0.001)
	for part: Array in [[20.6, Color(0.08, 0.2, 0.6), 4.0], [21.0, Color(0.75, 0.08, 0.05), -3.0], [21.42, Color(0.95, 0.6, 0.05), 9.0]]:
		_by._put(DecoParts.toy_truck.bind(part[1]), part[0], Office.NORTH + 0.11, part[2], sill)
	# Vom Schreibtisch aus hat der Chef die Halle im Blick.
	_by._put(DecoParts.binoculars, Office.WEST + 0.105, Office.DESK.z + 1.62, 24.0, sill)
	_by._put(DecoParts.fish_bowl, Office.WEST + 0.13, Office.DESK.z - 2.3, 0.0, sill)
	# Papierflieger: einer steckt in der Deckenplatte, einer liegt am Boden.
	_by._put(DecoParts.paper_plane, 19.7, 42.4, 145.0, Office.CEILING - Office.FLOOR - 0.13, Vector3(-62, 0, 0))
	_by._put(DecoParts.paper_plane, 20.6, 44.3, 40.0, 0.0, Vector3(4, 0, 0))
	_by._put(DecoParts.cactus, Office.WEST + 0.1, Office.DESK.z - 1.75, 0.0, sill)
	# Puttmatte in der freien Mitte, der Schläger lehnt an der Wand
	_by._put(DecoParts.putting_mat, 19.95, 40.9, 183.0)
	_by._put(DecoParts.putter, east, 43.3, -90.0)
	_hang("kind_haus", 0.22, east, 42.85, -90.0, 1.5, 2.0)
	_hang("mannschaft", 0.34, east, 38.3, -90.0, 1.65, -0.6, true)
	var place := _by._put(DecoParts.archive_boxes, east, 44.6, -90.0)
	_by._solid(place, Vector3(0.8, 0.5, 0.36))
	_by._shade(place, 1.0, 0.6, 0.2)
	# Laufspuren im Teppichboden: Tür, Schreibtisch, Besprechung
	for part: Array in [[Vector3(18.7, 0, 43.4), Vector2(1.1, 3.4), 12.0], [Vector3(20.6, 0, 46.2), Vector2(4.4, 1.0), 14.0], [Vector3(18.55, 0, 41.2), Vector2(1.2, 1.3), 0.0]]:
		_by._geo.sheet(Rooms.stain(Color(0.06, 0.06, 0.06), 0.34), part[1], part[0] + Vector3.UP * (Office.FLOOR + 0.0034), Vector3(-90, part[2], 0))
	_door_wear(west, Office.DOOR, 90.0, 1.0, 0.18)
	# Wer nicht puttet, wirft: Der Papierkorb am Schreibtisch wird oft verfehlt.
	for part: Array in [[0.32, 0.1], [0.45, -0.22], [0.27, 0.38], [0.7, 0.16], [0.52, 0.42], [0.98, -0.05]]:
		_by._put(DecoParts.paper_ball, Office.DESK.x - 0.95 + part[0], Office.DESK.z - 1.55 + part[1], part[0] * 700.0, 0.003)
	_by._put(DecoParts.smoke_alarm, Office.MIDDLE.x, Office.MIDDLE.z - 2.6, 0.0, Office.CEILING - Office.FLOOR)


## Gummimatte unter einer Bank, Maße wie in RoomDetails.
func _mat(x: float, z: float, yaw: float, size: Vector2) -> void:
	_by._put(DecoParts.rubber_mat.bind(size), x, z, yaw)


## Aussparung für ein hohes Fenster in Umkleide oder WC samt Rahmen, für _paint.
func _high_window(from: float, to: float) -> Array:
	return [from - 0.06, to + 0.06, Entrance.FLOOR + 1.54, Entrance.FLOOR + 2.26]


func _men() -> void:
	var room := _by._inside(Entrance.MEN)
	var west := room.position.x
	var north := room.position.y
	var middle := west + 8.75
	# Außenwände in Taubenblau, damit nicht jeder Raum die Farben des Flurs trägt
	const MIST := Color(0.72, 0.78, 0.82)
	const NAVY := Color(0.2, 0.27, 0.4)
	_paint(true, Entrance.HALLWAY_EAST + 0.07, Entrance.EAST - 0.1, Entrance.NORTH + 0.1, MIST, NAVY)
	_paint(false, Entrance.NORTH + 0.1, 21.5, Entrance.EAST - 0.1, MIST, NAVY, _high_window(18.4, 20.6))
	_paint(false, 21.5, Entrance.MEN_SOUTH - 0.06, Entrance.EAST - 0.1, MIST, NAVY, _high_window(22.4, 24.6))
	_mat(middle - 1.4, north + 7.75, 0.0, Vector2(4.0, 1.5))
	_mat(middle + 2.3, north + 7.75, 0.0, Vector2(2.7, 1.5))
	_mat(middle + 0.1, north + 3.0, 0.0, Vector2(4.0, 1.5))
	_mat(west + 3.6, north + 4.3, 90.0, Vector2(3.4, 1.5))
	# Handtücher landen auch mal daneben.
	_by._put(DecoParts.hoop, west + 2.68, north, 0.0, 1.95)
	_by._put(RoomParts.folded_towels.bind(1), west + 2.75, north + 0.95, 33.0)
	_by._put(DecoParts.scales, west + 1.1, north + 0.62, 6.0)
	_by._put(DecoParts.sock.bind(Color(0.12, 0.13, 0.16)), middle + 3.1, north + 6.75, 40.0)
	# Nasse Schuhe trocknen auf Zeitung neben dem Heizkörper.
	var damp := Vector2(room.end.x - 0.3, north + 6.72)
	_by._put(DecoParts.newspaper, damp.x, damp.y, 84.0, 0.004)
	_by._put(RoomParts.shoes.bind(1), damp.x, damp.y, 78.0, 0.012)
	# Vom Flur kommt der Dreck mit bis zu den Bänken.
	_tracks(Vector2(west + 0.5, Entrance.MEN_DOOR), Vector2(west + 5.6, Entrance.MEN_DOOR + 0.05), 15, 0.4)
	_tracks(Vector2(west + 0.9, Entrance.MEN_DOOR - 0.3), Vector2(west + 2.4, north + 5.2), 7, 0.3)
	_puddle(west + 1.0, north + 4.4, Vector2(1.1, 0.7))
	_puddle(west + 0.9, north + 2.6, Vector2(0.6, 0.5))
	_door_wear(west, Entrance.MEN_DOOR, 90.0, 1.0, 0.26)


func _women() -> void:
	var room := _by._inside(Entrance.WOMEN)
	var west := room.position.x
	var north := room.position.y
	var east := room.end.x
	var south := room.end.y
	const SAND := Color(0.88, 0.8, 0.62)
	const MOSS := Color(0.36, 0.4, 0.24)
	_paint(true, Entrance.HALLWAY_EAST + 0.07, Entrance.EAST - 0.1, Entrance.MEN_SOUTH + 0.06, SAND, MOSS)
	_paint(false, Entrance.MEN_SOUTH + 0.06, Entrance.WOMEN_SOUTH - 0.06, Entrance.EAST - 0.1, SAND, MOSS, _high_window(29.4, 31.6))
	_mat(west + 6.6, north + 3.4, 0.0, Vector2(3.4, 1.5))
	_mat(west + 10.2, north + 3.4, 0.0, Vector2(2.8, 1.5))
	_by._put(DecoParts.scales, east - 0.5, south - 0.55, 174.0)
	_plant(west + 0.32, south - 1.15, 1, 0.9)
	_by._put(DecoParts.light_chain.bind(5.0, 5), west + 4.6, north, 0.0, 2.72)
	_hang("kind_banane", 0.26, west, north + 2.4, 90.0, 1.55, -1.5)
	_tracks(Vector2(west + 0.5, Entrance.WOMEN_DOOR), Vector2(west + 4.7, Entrance.WOMEN_DOOR + 0.05), 12, 0.32)
	_puddle(east - 3.2, south - 0.85, Vector2(1.0, 0.7))
	_door_wear(west, Entrance.WOMEN_DOOR, 90.0, 1.0, 0.2)


func _plant(x: float, z: float, kind: int, high: float) -> void:
	var place := _by._put(OfficeParts.plant.bind(kind, high), x, z, 40.0)
	_by._shade(place, 0.7, 0.7, 0.001)
	_by._home._solid(Vector3(0.3, 0.6, 0.3), place.origin + Vector3.UP * 0.3)


func _toilet() -> void:
	var room := _by._inside(Entrance.TOILET)
	var west := room.position.x
	var north := room.position.y
	var east := room.end.x
	# Über den Fliesen ein warmer Ton gegen das viele Weiß und Blaugrün
	const CORAL := Color(0.86, 0.71, 0.62)
	for wall: float in [Entrance.WOMEN_SOUTH + 0.06, Entrance.TOILET_SOUTH - 0.06]:
		_paint(true, Entrance.HALLWAY_EAST + 0.07, Entrance.EAST - 0.1, wall, CORAL, CORAL, [], Entrance.FLOOR, Entrance.CEILING, [], 1.605)
	# Je Kabine wie in RoomDetails._toilet: 0,94 m breit, von der Ostwand aus gezählt
	for i in 8:
		var x := east - (8 - i) * 0.94
		_by._put(DecoParts.brush, x + 0.83, north + 0.12, i * 50.0)
		if i % 3 != 1:
			_by._put(DecoParts.spare_rolls, x + 0.12, north + 0.12)
	# Eine Rolle ist entkommen, und oben auf der Trennwand wohnt eine Ente.
	_by._put(DecoParts.paper_trail, east - 3 * 0.94 + 0.5, north + 1.3, 6.0, 0.004)
	_by._put(DecoParts.duck, east - 6 * 0.94, north + 1.46, 20.0, 2.034)
	_tracks(Vector2(west + 0.5, Entrance.TOILET_DOOR), Vector2(west + 4.4, Entrance.TOILET_DOOR + 0.3), 11, 0.32)
	_puddle(east - 7.9, room.end.y - 0.95, Vector2(1.3, 0.7))
	_door_wear(west, Entrance.TOILET_DOOR, 90.0, 1.0, 0.3)


# --- Draußen ------------------------------------------------------------------------------------


## Podest, Fuß der Treppe und Gehweg vor den Buchten. Eigenes Netz am Eingang, wirft Schatten.
func outside() -> void:
	_dice.seed = &"Outside".hash()
	_by._geo = Geo.new()
	var wall := Entrance.PORCH.position.x - 0.12
	_by._put(DecoParts.letterbox, wall, 54.5, -90.0, 1.25)
	_by._floor = Entrance.PARKING_Y + 0.03
	# Streugut neben dem Treppenfuß
	var place := _by._put(DecoParts.grit_box, 9.0, Entrance.PIT.position.y + 0.12, 0.0)
	_by._solid(place, Vector3(0.9, 0.55, 0.64))
	_by._shade(place, 1.2, 0.9, 0.35)
	# Fahrräder zwischen Podest und eigenem Wagen, einer hat keinen Bügel mehr bekommen
	_by._put(DecoParts.bike_rack.bind(3), 17.7, 56.25)
	for part: Array in [[17.08, Color(0.08, 0.3, 0.22), true, 3.0], [18.58, Color(0.55, 0.08, 0.07), false, -3.0]]:
		place = _by._put(DecoParts.bicycle.bind(part[1], part[2]), part[0], 56.3, 0.0, 0.0, Vector3(0, 0, part[3]))
		_by._shade(place, 0.5, 1.7, 0.001)
	_by._home._solid(Vector3(2.0, 1.0, 1.5), Vector3(17.75, _by._floor + 0.5, 56.3))
	_parking()
	_by._floor = Entrance.FLOOR
	var node := _by._finish(&"Outside", _by._home)
	node.layers = 1
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	node.visibility_range_end = 45.0


## Parkplatz unten in der Senke: Zeichen auf dem Asphalt, Grünstreifen an der Westmauer, Unterstand am Südende.
func _parking() -> void:
	var low := Entrance.PARKING_Y
	var line := Geo.material(Color(0.8, 0.8, 0.77), 0.8)
	for i in Entrance.BAYS:
		_by._geo.box(line, Vector3(0.75, 0.004, 0.55), Vector3(14.95, low + 0.0015, Entrance.BAYS_NORTH + (i + 0.5) * Entrance.BAY))
		RoomPrint.number(_by._geo, "%d" % (i + 1), 0.5, Transform3D(Basis.from_euler(Vector3(-PI / 2, -PI / 2, 0)), Vector3(14.95, low + 0.0045, Entrance.BAYS_NORTH + (i + 0.5) * Entrance.BAY)))
	# Pfeile in der Fahrgasse, Sperrfläche hinter der letzten Bucht
	for part: Array in [[Vector2(11.0, 66.5), 1.0], [Vector2(12.8, 74.0), -1.0]]:
		var at: Vector2 = part[0]
		_by._geo.box(line, Vector3(0.16, 0.004, 1.9), Vector3(at.x, low + 0.002, at.y))
		for side: float in [-1.0, 1.0]:
			_by._geo.box(line, Vector3(0.16, 0.004, 0.85), Vector3(at.x + side * 0.26, low + 0.002, at.y - part[1] * 0.72), Vector3(0, side * part[1] * 42.0, 0))
	var last := Entrance.BAYS_NORTH + Entrance.BAYS * Entrance.BAY
	for i in 6:
		_by._geo.box(line, Vector3(0.95, 0.004, 0.1), Vector3(14.75 + i * 0.75, low + 0.002, last + 0.42), Vector3(0, 40, 0))
	# Grünstreifen mit Bordstein, Hecke und drei Bäumen
	var bed := Rect2(Entrance.PIT.position.x + 0.02, 57.2, 1.25, 11.2)
	var middle := bed.get_center()
	var kerb := Geo.textured("concrete", Color(0.66, 0.66, 0.64), 0.4, 1.0, 0.0, true)
	_by._geo.box(kerb, Vector3(0.14, 0.16, bed.size.y), Vector3(bed.end.x, low + 0.08, middle.y), Vector3.ZERO, 0.02)
	for z: float in [bed.position.y + 0.07, bed.end.y - 0.07]:
		_by._geo.box(kerb, Vector3(bed.size.x, 0.16, 0.14), Vector3(middle.x, low + 0.08, z), Vector3.ZERO, 0.02)
	_by._geo.box(Geo.textured("concrete", Color(0.2, 0.15, 0.1), 1.2, 1.0, 0.0, true), Vector3(bed.size.x, 0.12, bed.size.y - 0.1), Vector3(middle.x, low + 0.06, middle.y))
	_by._home._solid(Vector3(bed.size.x + 0.1, 1.2, bed.size.y), Vector3(middle.x, low + 0.6, middle.y))
	var hedge := RoadKit.hedge(10.0, 0.8)
	hedge.position = Vector3(middle.x, low + 0.1, middle.y)
	_by._home.add_child(hedge)
	var trees := MultiMeshInstance3D.new()
	trees.layers = Layers.TREES
	trees.multimesh = MultiMesh.new()
	trees.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	trees.multimesh.use_colors = true
	trees.multimesh.mesh = Grounds._tree(2)
	trees.multimesh.instance_count = 3
	for i in 3:
		var size: float = [0.72, 0.62, 0.78][i]
		trees.multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.UP, i * 2.1).scaled(Vector3(size * 0.8, size, size * 0.8)), Vector3(middle.x, low, 58.8 + i * 4.0)))
		trees.multimesh.set_instance_color(i, [Color(1.0, 1.0, 1.0), Color(1.15, 1.0, 0.75), Color(0.95, 1.0, 0.9)][i])
	_by._home.add_child(trees)
	# Raucherunterstand hinter den Buchten, offen zur Fahrgasse
	_by._floor = low
	var place := _by._put(DecoParts.shelter, 18.7, 82.9, -90.0)
	_by._put(OfficeParts.slat_bench.bind(1.8), 18.55, 82.6, -90.0)
	_by._shade(place, 3.6, 2.2, 0.9)
	_by._home._solid(Vector3(0.7, 2.3, 3.2), Vector3(18.4, low + 1.15, 82.9))
	var light := OmniLight3D.new()
	light.position = Vector3(17.9, low + 2.1, 82.9)
	light.omni_range = 6.0
	light.light_energy = 0.9
	light.light_color = Color(1.0, 0.82, 0.58)
	light.distance_fade_enabled = true
	light.distance_fade_begin = 30.0
	light.distance_fade_length = 10.0
	_by._home.add_child(light)
