class_name Entrance
extends Node3D
## Eingang östlich der Halle, nach der Skizze des Auftraggebers: Parkbuchten, Außentreppe, Flur mit
## Kantine, Umkleiden und Lager links und rechts, offener Durchgang ins Lager. Dahinter der Bürotrakt, alles unter einem Dach.
## Räume und Halle liegen auf einer Höhe, der Parkplatz in einer Senke darunter: Die Außentreppe führt hinauf.

const PLASTER := preload("res://assets/shaders/plaster.gdshader")
const VINYL := preload("res://assets/shaders/vinyl.gdshader")
const STAINS := preload("res://assets/textures/floor_stains.jpg")

const FLOOR := 0.0
## Der Parkplatz liegt noch unter dem Hof, siehe Hall.YARD_Y.
const PARKING_Y := -3.0
const CEILING := 3.1
const ROOF := 3.4
## Bis hier bleiben die Wände im Blick von oben stehen, wie in der Halle.
const CUT := Hall.CUT
## Wandachsen von West nach Ost. Der Flur liegt direkt an der Hallenwand, rechts davon liegen die Räume.
const WEST := 24.42
const HALLWAY_WIDTH := 5.0
const HALLWAY_WEST := WEST
const HALLWAY_EAST := HALLWAY_WEST + HALLWAY_WIDTH
const EAST := 42.0
const NORTH := 16.9
const SOUTH := 54.9
## Mitte des Flurs, dort läuft man.
const HALLWAY := (HALLWAY_WEST + HALLWAY_EAST) / 2
## Räume von Nord nach Süd: Umkleide Herren, Umkleide Damen, Toilette, Vorrat, Küche mit Ausgabe, Kantine.
const MEN_SOUTH := 27.2
const WOMEN_SOUTH := 34.8
const TOILET_SOUTH := 38.2
const LARDER_SOUTH := 42.7
const COUNTER := 46.8
## Die Räume von oben, zum Einrichten.
const MEN := Rect2(HALLWAY_EAST, NORTH, EAST - HALLWAY_EAST, MEN_SOUTH - NORTH)
const WOMEN := Rect2(HALLWAY_EAST, MEN_SOUTH, EAST - HALLWAY_EAST, WOMEN_SOUTH - MEN_SOUTH)
const TOILET := Rect2(HALLWAY_EAST, WOMEN_SOUTH, EAST - HALLWAY_EAST, TOILET_SOUTH - WOMEN_SOUTH)
const LARDER := Rect2(HALLWAY_EAST, TOILET_SOUTH, EAST - HALLWAY_EAST, LARDER_SOUTH - TOILET_SOUTH)
const KITCHEN := Rect2(HALLWAY_EAST, LARDER_SOUTH, EAST - HALLWAY_EAST, COUNTER - LARDER_SOUTH)
const CANTEEN := Rect2(HALLWAY_EAST, COUNTER, EAST - HALLWAY_EAST, SOUTH - COUNTER)
const CORRIDOR := Rect2(HALLWAY_WEST, NORTH, HALLWAY_WIDTH, SOUTH - NORTH)
## Der Lagerraum steht als Einbau in der Halle, neben dem Chefbüro. Hinein geht es vom Flur.
const STORE := Hall.STORE_ROOM
## Vorraum hinter der Haustür: geradeaus geht es in den Flur.
const PORCH := Rect2(19.3, Hall.MAX_SOUTH + 0.35, WEST - 19.3, SOUTH - Hall.MAX_SOUTH - 0.35)
## Tür zum Ausgabebereich und die Öffnung der Ausgabe daneben, von/bis in x.
const SERVING_DOOR := 37.3
const SERVING := Vector2(38.05, 41.5)
## Türen: Mitte entlang der Wand. Ins Lager führt eine offene Wandöffnung, siehe Hall.EAST_OPENING.
const HALL_DOOR := Hall.EAST_DOOR
const STORE_DOOR := Hall.STORE_DOOR
const MEN_DOOR := 24.6
const WOMEN_DOOR := 30.5
const TOILET_DOOR := 36.5
const LARDER_DOOR := 40.5
const KITCHEN_DOOR := 44.6
const CANTEEN_DOOR := 50.6
const FRONT_DOOR := 53.6
const DOOR_WIDTH := 1.0
const DOOR_HEIGHT := 2.05
## Podest und Außentreppe längs an der Südwand der Halle, sie führt nach Westen zum Parkplatz hinunter.
const LANDING := Rect2(16.3, PORCH.position.y + 0.05, 3.0, 3.1)
const STEPS_END := 11.3
## Die Stufen sind schmaler als das Podest und führen gerade auf die Haustür zu. Daneben ist Platz für Kenis Bank.
const FLIGHT := Rect2(STEPS_END, LANDING.position.y, LANDING.position.x - STEPS_END, 2.4)
const KENI := Vector3(LANDING.end.x - 1.35, FLOOR, LANDING.end.y - 0.42)
## Vordach über Tür und Bank, von oben.
const COVER := Rect2(PORCH.position.x - 1.86, LANDING.position.y + 0.05, 1.76, LANDING.size.y - 0.1)
const STEPS := 17
## Buchten vor dem Bürotrakt, davor die Fahrgasse.
const BAYS := 8
const BAY := 2.7
const BAYS_NORTH := 57.6
const BAYS_EAST := 19.1
## Senke mit den Buchten, und das Gefälle vom Ladehof dorthin (fällt nach Osten). Beides fehlt im Gelände, siehe Grounds.
const PIT := Rect2(8.0, Hall.MAX_SOUTH + 0.3, 11.3, 33.7)
const RAMP := Rect2(-12.0, 69.0, 20.0, 17.0)
## Zweiflüglige Glastür am Südende des Flurs in den Bürotrakt.
const OFFICE_DOOR := HALLWAY
## Wand des Lagerraums zur Halle, von/bis in z.
const STORE_SIDE := Vector2(STORE.position.y, STORE.end.y)
## Die begehbaren Räume von oben, für Schritte und Klang.
const AREAS: Array[Rect2] = [Rect2(WEST, NORTH, EAST - WEST, SOUTH - NORTH), PORCH, STORE]
## Bürotrakt, gleiche Flucht und Höhe wie der Rest.
const HOUSE := Rect2(PORCH.position.x, SOUTH, EAST - PORCH.position.x, 26.6)
## So weit sieht man durch die Glastür in den Bürotrakt hinein.
const WING := Rect2(HOUSE.position.x, SOUTH, HOUSE.size.x, 7.6)
## Alles Gebaute und Gepflasterte: Hier wächst kein Gras.
const PLOT := Rect2(Hall.EAST + 0.3, NORTH - 0.4, EAST + 1.4 - Hall.EAST, HOUSE.end.y + 1.2 - NORTH)

## Eigener Wagen und die Stelle neben der Fahrertür, mit Blick zur Treppe.
const CAR := Vector3(BAYS_EAST - 2.45, PARKING_Y, BAYS_NORTH + BAY / 2)
const CAR_SPOT := Vector3(CAR.x - 1.85, PARKING_Y, BAYS_NORTH + 0.1)
const CAR_YAW := 0.3
const MEN_LOCKER := Vector3(33.0, FLOOR, MEN_SOUTH - 1.2)
const WOMEN_LOCKER := Vector3(33.0, FLOOR, MEN_SOUTH + 1.2)
## Die Stempeluhr hängt in der Halle neben der Öffnung: 1 = links, wenn man aus dem Flur hereinkommt, -1 = rechts.
const CLOCK_SIDE := 1.0
const CLOCK := Vector3(23.1, 0, HALL_DOOR + CLOCK_SIDE * (Hall.EAST_OPENING.x / 2 + 1.2))
const CLOCK_YAW := -PI / 2
## Davor steht man an der Pinnwand im Flur.
const PINBOARD := Vector3(HALLWAY_EAST - 0.8, FLOOR, 47.2)
## Gleich hinter der Öffnung im Lager.
const HALL_SPOT := Vector3(22.6, 0, HALL_DOOR)

## Tische der Kantine in Spalten und Reihen; an den ersten stehen die Leute (siehe Rooms._canteen).
const TABLES_X: Array[float] = [32.9, 36.0, 39.1]
const TABLES_Z: Array[float] = [49.1, 52.1]
const CANTEEN_TABLES: Array[Vector3] = [Vector3(TABLES_X[0], FLOOR, TABLES_Z[0]), Vector3(TABLES_X[1], FLOOR, TABLES_Z[0]), Vector3(TABLES_X[0], FLOOR, TABLES_Z[1]),
		Vector3(TABLES_X[1], FLOOR, TABLES_Z[1])]
## Stuhl: Mitte neben der Tischmitte, Höhe der Sitzfläche. Daneben steht man, bevor man sich setzt.
const CHAIR := Vector3(0.3, 0.4625, 0.62)
const BESIDE_CHAIR := Vector2(0.95, 0.68)

## Im Flur vor der Kantine. Bis hierher geht man geradeaus durch die Tür, erst dann biegt man ab: Wer schon in der Tür
## abbiegt, bleibt im Gedränge innen an der Wand hängen.
const OUTSIDE_CANTEEN := Vector3(HALLWAY_EAST - 0.9, FLOOR, CANTEEN_DOOR)

## Weg des Personals von dort ins Lager.
const CREW_WAY: Array[Vector3] = [Vector3(34.45, FLOOR, 50.6), Vector3(30.4, FLOOR, 50.6), Vector3(HALLWAY + 0.4, FLOOR, 50.2), Vector3(HALLWAY, FLOOR, HALL_DOOR + 0.8),
		Vector3(WEST + 0.8, FLOOR, HALL_DOOR), HALL_SPOT]

## Wo das Team am Morgen losläuft: verteilt im Flur, der Letzte steht noch an der Pinnwand.
const CREW_START: Array[Vector3] = [Vector3(26.6, FLOOR, 28.5), Vector3(27.4, FLOOR, 33.5), Vector3(26.9, FLOOR, 39.5), Vector3(28.2, FLOOR, 45.8)]

static var _glass: StandardMaterial3D

static var _plaster := {}

var front: SwingDoor
var _hour: Node3D
var _minute: Node3D
var _doors: Array[SwingDoor] = []
## Alles vom Büro im Obergeschoss.
var upper := Node3D.new()
var _inside := Node3D.new()
var _fading: Array[GeometryInstance3D] = []
var _lamps: Array[OmniLight3D] = []
var _game: Game
var _car: MeshInstance3D
var _canteen: SoundMix.Loop
var _canteen_level := Balance.CANTEEN_LEVEL.x
var _lockers: Array[Array] = []
var _hand: Node3D


func _init(game: Game) -> void:
	name = "Entrance"
	_game = game


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_inside.name = "Inside"
	add_child(_inside)
	_build_ground()
	Noises.lay(&"eingang", &"step_tile", [MEN, WOMEN, TOILET, KITCHEN])
	Noises.lay(&"eingang", &"step_concrete", [FLIGHT, LANDING])
	_build_shell()
	_build_stairs()
	var keni := Keni.new()
	keni.position = KENI
	keni.rotation.y = PI
	add_child(keni)
	_build_doors()
	_build_house()
	_build_cars()
	_build_shield()
	Rooms.new(self).furnish()
	_build_lamps()
	upper.name = "Upper"
	add_child(upper)
	Office.new(self).build()
	_canteen = _hum(&"canteen", Vector3(35.7, FLOOR + 1.5, 51.0), Balance.CANTEEN_LEVEL.x)
	_hum(&"office", Office.MIDDLE + Vector3.UP * 1.5)


## Gleichmäßiges Geräusch eines Raums.
func _hum(id: StringName, at: Vector3, level := 1.0) -> SoundMix.Loop:
	var player := Noises.loop(self, id)
	player.position = at
	Noises.set_level(player, level)
	return player


## Mittags ist die Kantine voll, sonst klappert höchstens mal jemand.
func show_lunch(on: bool) -> void:
	var want := Balance.CANTEEN_LEVEL.y if on else Balance.CANTEEN_LEVEL.x
	if not is_equal_approx(_canteen_level, want):
		_canteen_level = move_toward(_canteen_level, want, get_process_delta_time() * 0.2)
		Noises.set_level(_canteen, _canteen_level)


## Ist man hier unter dem Dach des Anbaus, im Lagerraum oder im Chefbüro? Der Bürotrakt zählt nicht, dort kommt man nicht hinein.
static func covers(at: Vector3) -> bool:
	if Office.covers(at):
		return true
	var spot := Vector2(at.x, at.z)
	return at.y < ROOF and at.y > FLOOR - 0.5 and AREAS.any(func(area: Rect2) -> bool: return area.grow(0.1).has_point(spot))


## Stuhl 0 bis 3 an einem Tisch: Ort am Boden und Drehung, −Z zeigt zum Tisch. Jeder steht ein wenig anders.
static func chair(table: Vector3, corner: int) -> Transform3D:
	var side := Vector2(1.0 if corner % 2 else -1.0, 1.0 if corner < 2 else -1.0)
	var chance := absf(sin(table.x * 12.9 + table.z * 78.2 + corner * 37.7))
	var turn := (0.0 if side.y > 0.0 else PI) + deg_to_rad(lerpf(-9.0, 9.0, chance))
	return Transform3D(Basis(Vector3.UP, turn), table + Vector3(side.x * CHAIR.x, 0, side.y * (CHAIR.z + 0.05 * chance)))


## Platz fürs Tablett vor diesem Stuhl, −Z zeigt zur Tischmitte. Dazwischen bleibt ein Streifen für Servietten und Salz.
static func tray(table: Vector3, corner: int) -> Transform3D:
	var side := Vector2(1.0 if corner % 2 else -1.0, 1.0 if corner < 2 else -1.0)
	var turn := (0.0 if side.y > 0.0 else PI) + deg_to_rad(3.0 * sin(table.x * 7.0 + corner * 2.6))
	return Transform3D(Basis(Vector3.UP, turn), table + Vector3(side.x * 0.3, 0.7505, side.y * 0.255))


## Isst an diesem Tisch das Personal? Dann bleibt dort nichts liegen, wo die Tabletts hinkommen.
static func is_crew_table(at: Vector2) -> bool:
	return CANTEEN_TABLES.any(func(table: Vector3) -> bool: return Vector2(table.x, table.z).distance_to(at) < 0.1)


## Freier Platz neben diesem Stuhl.
static func beside_chair(table: Vector3, corner: int) -> Vector3:
	return table + Vector3(BESIDE_CHAIR.x if corner % 2 else -BESIDE_CHAIR.x, 0, BESIDE_CHAIR.y if corner < 2 else -BESIDE_CHAIR.y)


## Vom Personal genommener Weg aus dem Eingang bis ins Lager.
static func way_out(from: Vector3) -> PackedVector3Array:
	var nearest := 0
	for i in CREW_WAY.size():
		if from.distance_to(CREW_WAY[i]) < from.distance_to(CREW_WAY[nearest]):
			nearest = i
	# Wer schon auf der Strecke zum nächsten Punkt ist, geht nicht zurück.
	if nearest + 1 < CREW_WAY.size() and from.distance_to(CREW_WAY[nearest + 1]) <= CREW_WAY[nearest].distance_to(CREW_WAY[nearest + 1]) + 0.05:
		nearest += 1
	var result := PackedVector3Array([from])
	result.append_array(PackedVector3Array(CREW_WAY.slice(nearest)))
	return result


## Zur Öffnung im Lager, um den Reinigungsplatz herum: Dort steht die Scheuersaugmaschine im Weg.
static func _past_cleaning(from: Vector3) -> Vector3:
	var area := Hall.CLEANING_AREA
	if from.z <= area.position.y:
		return HALL_SPOT
	var crossing := lerpf(from.x, HALL_SPOT.x, (area.position.y - from.z) / (HALL_SPOT.z - from.z))
	if crossing < area.position.x - 0.4 and from.x < area.position.x:
		return HALL_SPOT
	return Vector3(area.position.x - 0.6, 0, from.z if from.x > area.position.x and from.z < area.end.y + 0.8 else area.position.y - 0.6)


## Der nächste Punkt auf dem Fußweg durch die Türen: kurz hinter der nächsten Tür oder das Ziel selbst.
static func route(from: Vector3, to: Vector3) -> Vector3:
	var here := _zone(from)
	var there := _zone(to)
	if here == &"draussen":
		return _way_in(from, to, there)
	if here == &"buero":
		var inside := Vector3(Office.WEST + 0.7, Office.FLOOR, Office.DOOR)
		if Office.on_stairs(from):
			if there != &"buero":
				return Office.FOOT
			if Office.on_stairs(to):
				return to
			return inside if from.z > Office.STAIR_TOP else Office.LANDING
		if here == there and not Office.on_stairs(to):
			return to
		return Office.LANDING if absf(from.z - Office.DOOR) < 0.35 else inside
	if here == &"lager":
		if there == &"lager":
			return to
		if there == &"buero":
			# Bis an die unterste Stufe gilt schon der Weg hinauf, sonst zeigte er dort kurz zurück.
			var ahead := from.z - Office.FOOT.z
			return Office.LANDING if absf(from.x - Office.FOOT.x) < 0.5 and ahead > -0.4 and ahead < 1.0 else Office.FOOT
		# Wer schräg davor steht, geht erst gerade vor die Öffnung, sonst endet er am Rand.
		return Vector3(WEST + 0.9, 0, HALL_DOOR) if absf(from.z - HALL_DOOR) < Hall.EAST_OPENING.x / 2 - 0.4 and from.x > HALL_SPOT.x - 1.5 else _past_cleaning(from)
	if here != &"flur":
		if here == there:
			return to
		var before := _threshold(here, 0.7)
		return before if absf(from.z - before.z) > 0.3 else _threshold(here, -0.7)
	# Der Vorraum gehört zum Flur, liegt aber um die Ecke.
	var corner := Vector3(HALLWAY_WEST + 1.2, FLOOR, FRONT_DOOR)
	# Auch die Schwelle zum Lager liegt noch westlich von WEST, dort geht es normal weiter.
	if from.x < WEST and from.z > PORCH.position.y - 0.2:
		if there == &"draussen":
			return Vector3(LANDING.get_center().x, FLOOR, FRONT_DOOR)
		return to if there == here and to.x < WEST else corner
	if there == here:
		return corner if to.x < WEST and absf(from.z - FRONT_DOOR) > 0.7 else to
	var door := Vector3(PORCH.position.x + 0.7, FLOOR, FRONT_DOOR)
	if there in [&"lager", &"buero"]:
		door = Vector3(HALLWAY_WEST - 0.9, FLOOR, HALL_DOOR)
	elif there != &"draussen":
		door = _threshold(there, 0.7)
	# Erst im Flur bis vor die Tür, sonst zeigt der Pfeil schräg durch die Wand.
	if absf(from.z - door.z) > 0.7:
		return Vector3(clampf(door.x, HALLWAY_WEST + 0.8, HALLWAY_EAST - 0.8), FLOOR, door.z)
	return door


## Von draußen herein: das Gefälle hinunter zu den Buchten, die Treppe hinauf, durch die Haustür.
static func _way_in(from: Vector3, to: Vector3, there: StringName) -> Vector3:
	var spot := Vector2(from.x, from.z)
	var foot := Vector3(STEPS_END - 1.2, PARKING_Y, FLIGHT.get_center().y)
	if not PIT.grow(0.3).has_point(spot):
		var middle := RAMP.get_center().y
		return Vector3(PIT.position.x + 1.5, PARKING_Y, middle) if RAMP.has_point(spot) else Vector3(RAMP.position.x + 0.5, Hall.YARD_Y, middle)
	var raised := from.x > STEPS_END - 0.3 and from.z < FLIGHT.end.y + 0.1
	if there == &"draussen":
		# Von der Bank erst vor die Stufen, sonst geht es durchs Geländer.
		if LANDING.has_point(spot) and from.y > FLOOR - 0.5 and from.z > FLIGHT.end.y - 0.4:
			return Vector3(LANDING.position.x + 0.5, FLOOR, FRONT_DOOR)
		# Unten erst am Geländer vorbei, dann zum Auto.
		if raised:
			return foot
		return Vector3(foot.x, PARKING_Y, LANDING.end.y + 0.9) if from.z < LANDING.end.y + 0.5 and to.z > LANDING.end.y else to
	if LANDING.has_point(spot) and from.y > FLOOR - 0.5:
		return Vector3(PORCH.position.x + 0.7, FLOOR, FRONT_DOOR)
	if raised or Vector2(from.x - foot.x, from.z - foot.z).length() < 1.0:
		return Vector3(LANDING.get_center().x, FLOOR, FRONT_DOOR)
	return foot


## Ein Punkt an der Tür eines Raums, inward Meter weit im Raum.
static func _threshold(room: StringName, inward: float) -> Vector3:
	if room == &"lagerraum":
		return Vector3(HALLWAY_WEST - inward - (0.2 if inward > 0.0 else 0.0), FLOOR, STORE_DOOR)
	var doors := {&"herren": MEN_DOOR, &"damen": WOMEN_DOOR, &"wc": TOILET_DOOR, &"vorrat": LARDER_DOOR, &"kueche": KITCHEN_DOOR, &"kantine": CANTEEN_DOOR}
	return Vector3(HALLWAY_EAST + inward, FLOOR, doors[room])


static func _zone(at: Vector3) -> StringName:
	if Office.covers(at):
		return &"buero"
	# Mitten in der Öffnung zum Lagerraum steht man in der Wandstärke, die zu keinem Raum zählt.
	if at.x > Hall.EAST and at.x < WEST + 0.05 and absf(at.z - STORE_DOOR) < DOOR_WIDTH / 2:
		return &"lagerraum"
	if not covers(at):
		return &"lager" if at.x < WEST and at.x > Hall.WEST and at.z > Hall.NORTH and at.z < Hall.MAX_SOUTH + 0.2 and at.y > FLOOR - 0.5 else &"draussen"
	if at.x < Hall.EAST + 0.1 and at.z < Hall.MAX_SOUTH + 0.2:
		return &"lagerraum"
	if at.x < HALLWAY_EAST:
		return &"flur"
	for room: Array in [[MEN_SOUTH, &"herren"], [WOMEN_SOUTH, &"damen"], [TOILET_SOUTH, &"wc"], [LARDER_SOUTH, &"vorrat"], [COUNTER, &"kueche"]]:
		if at.z < room[0]:
			return room[1]
	return &"kantine"


## Flächen, auf die es nicht regnet: x/z von, x/z bis.
static func roofs() -> Array[Vector4]:
	return [Vector4(WEST, NORTH - 0.3, EAST + 0.3, SOUTH), Vector4(PORCH.position.x, PORCH.position.y, WEST, SOUTH), Vector4(HOUSE.position.x, SOUTH, EAST + 0.3, HOUSE.end.y),
			Vector4(COVER.position.x, COVER.position.y, COVER.end.x, COVER.end.y)]


## So weit sieht man aus der Halle die Einrichtung hinter der Öffnung.
const THINGS_RANGE := 20.0


static func clear_glass() -> StandardMaterial3D:
	if not _glass:
		_glass = StandardMaterial3D.new()
		_glass.albedo_color = Color(0.72, 0.85, 0.88, 0.16)
		_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_glass.roughness = 0.04
		_glass.metallic_specular = 0.9
		_glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _glass


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	var at := camera.global_position
	var open := _game.hall.openness()
	for node in _fading:
		node.transparency = open
		node.visible = open < 0.99
	# Drinnen nur zeichnen, was man sehen kann: aus der Nähe, von oben oder durch die offene Wand.
	var near := AREAS[0].merge(WING).grow(26.0).has_point(Vector2(at.x, at.z))
	# Der Lagerraum steht in der Halle, gehört aber zu den Räumen.
	if open == 0.0 and _game.hall.room_rect().has_point(Vector2(at.x, at.z)) and not STORE.has_point(Vector2(at.x, at.z)):
		near = _sees_passage(camera)
	_inside.visible = near and not _game.hall.is_shut_below(at) or open > 0.0 and at.y < 70.0 or _game.warm_up
	# Von weit hinten in der Halle erkennt man durch die Öffnung nur noch Boden, Wände und Licht. Das Büro liegt an derselben
	# Wand wie die Öffnung, von dort sieht man gar nicht hinein.
	var things := _inside.get_node_or_null("Things") as Node3D
	if things:
		things.visible = open > 0.0 or _game.warm_up or not _game.hall.room_rect().has_point(Vector2(at.x, at.z)) \
				or at.distance_to(Vector3(WEST, 1.2, HALL_DOOR)) < THINGS_RANGE and not Office.covers(at)
	var lit := _inside.visible and (at.y < CEILING + 4.0 or open > 0.0)
	# Das Büro sieht man auch aus der Halle durch seine Scheiben.
	upper.visible = open < 0.99
	var office := upper.visible and Vector2(at.x - Office.MIDDLE.x, at.z - Office.MIDDLE.z).length() < 40.0
	for lamp in _lamps:
		lamp.visible = office if lamp.has_meta(&"office") else lit


## Blickt jemand aus der Halle auf die Öffnung?
static func _sees_passage(camera: Camera3D) -> bool:
	var opening := Vector3(WEST, 1.2, HALL_DOOR)
	if camera.global_position.distance_to(opening) < 5.0:
		return true
	for side: float in [-1.0, 0.0, 1.0]:
		if camera.is_position_in_frustum(opening + Vector3(0, 0, side * Hall.EAST_OPENING.x / 2)):
			return true
	return false


# --- Gelände ------------------------------------------------------------------------------------


func _build_ground() -> void:
	var asphalt := Geo.asphalt()
	var concrete := Geo.textured("concrete", Color(0.7, 0.7, 0.68), 0.3, 1.0, 0.0, true)
	var paving := Geo.textured("concrete", Color(0.58, 0.57, 0.54), 0.9, 1.0, 0.0, true)
	var retaining := Geo.textured("concrete", Color(0.52, 0.53, 0.53), 0.35, 1.0, 0.0, true)
	var line := Geo.material(Color(0.8, 0.8, 0.77), 0.8)
	var steel := Geo.material(Color(0.55, 0.57, 0.6), 0.35, 0.8)
	var geo := Geo.new()
	var pit := PIT.get_center()
	var low := PARKING_Y
	# Unten in der Senke älter und heller als die Straße, sonst verschluckt der Boden alles.
	var worn: ShaderMaterial = asphalt.duplicate()
	worn.set_shader_parameter("tint", Color(0.98, 0.97, 0.95))
	geo.box(worn, Vector3(PIT.size.x, 0.1, PIT.size.y), Vector3(pit.x, low - 0.05, pit.y))
	_solid(Vector3(PIT.size.x, 0.4, PIT.size.y), Vector3(pit.x, low - 0.2, pit.y))
	for i in BAYS + 1:
		geo.box(line, Vector3(4.6, 0.004, 0.1), Vector3(BAYS_EAST - 2.45, low + 0.002, BAYS_NORTH + i * BAY))
	# Gehweg von den Buchten zur Treppe
	var kerb := BAYS_NORTH - 0.6
	geo.box(paving, Vector3(PIT.size.x, 0.06, kerb - PIT.position.y), Vector3(pit.x, low, (kerb + PIT.position.y) / 2))
	geo.box(paving, Vector3(1.4, 0.05, HOUSE.end.y - NORTH + 1.4), Vector3(HOUSE.end.x + 0.6, Hall.YARD_Y - 0.006, (HOUSE.end.y + NORTH) / 2 + 0.3))
	# Entwässerung am Fuß des Gefälles
	var gutter := Vector3(PIT.position.x + 0.25, low, RAMP.get_center().y)
	geo.box(Geo.material(Color(0.1, 0.1, 0.105), 0.7, 0.4), Vector3(0.22, 0.012, RAMP.size.y - 0.2), gutter + Vector3.UP * 0.002)
	for i in int((RAMP.size.y - 0.3) / 0.2):
		geo.box(steel, Vector3(0.2, 0.006, 0.03), Vector3(gutter.x, low + 0.008, RAMP.position.y + 0.2 + i * 0.2))
	# Anfahrschutz am Kopf der Buchten
	for i in BAYS:
		geo.box(concrete, Vector3(0.16, 0.11, 1.7), Vector3(BAYS_EAST - 0.25, low + 0.06, BAYS_NORTH + (i + 0.5) * BAY), Vector3.ZERO, 0.03)
	# Stützmauern: x/z von, Größe, Oberkante. Zum Haus hin tragen sie die Räume, sonst halten sie das Gelände.
	var rim := Hall.YARD_Y + 0.12
	for wall: Array in [
		[Rect2(PIT.position.x - 0.5, PIT.position.y, 0.5, RAMP.position.y - PIT.position.y), Hall.YARD_Y - 0.05],
		[Rect2(PIT.position.x - 0.5, PIT.position.y - 0.3, PIT.size.x + 0.5, 0.32), Hall.YARD_Y],
		[Rect2(PIT.end.x, PIT.position.y - 0.4, 0.4, HOUSE.end.y - PIT.position.y + 0.4), FLOOR - 0.2],
		[Rect2(PIT.end.x, HOUSE.end.y, 0.3, PIT.end.y - HOUSE.end.y + 0.3), rim], [Rect2(PIT.position.x, PIT.end.y, PIT.size.x, 0.3), rim],
	]:
		var area: Rect2 = wall[0]
		var tall: float = wall[1] - low + 0.1
		var at := Vector3(area.get_center().x, wall[1] - tall / 2, area.get_center().y)
		if wall[1] < FLOOR - 0.5:
			geo.box(retaining, Vector3(area.size.x, tall, area.size.y), at)
		_solid(Vector3(area.size.x, tall, area.size.y), at)
	# Geländer, wo man sonst vom Hof hinunterfiele
	var corner := Vector3(PIT.end.x + 0.15, rim, PIT.end.y + 0.15)
	_fence(geo, steel, Vector3(corner.x, rim, HOUSE.end.y + 0.2), corner)
	_fence(geo, steel, corner, Vector3(PIT.position.x + 0.1, rim, corner.z))
	var edge := Vector3(PIT.position.x - 0.25, Hall.YARD_Y - 0.05, PIT.position.y + 0.3)
	_fence(geo, steel, edge, Vector3(edge.x, edge.y, RAMP.position.y - 0.1))
	var node := geo.instance(self, "Ground")
	node.layers = Layers.OUTDOOR
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Geländer auf einer Mauerkrone, von/bis.
func _fence(geo: Geo, steel: Material, from: Vector3, to: Vector3) -> void:
	for y: float in [0.5, 1.0]:
		geo.rod(steel, 0.022, from + Vector3.UP * y, to + Vector3.UP * y, 8)
	var count := maxi(roundi(from.distance_to(to) / 1.8), 1)
	for i in count + 1:
		var at := from.lerp(to, float(i) / count)
		geo.rod(steel, 0.022, at, at + Vector3.UP, 8)
	var way := (to - from).abs()
	_solid(Vector3(maxf(way.x, 0.06), 1.1, maxf(way.z, 0.06)), (from + to) / 2 + Vector3.UP * 0.55)


# --- Hülle --------------------------------------------------------------------------------------


## Wand auf einer Achse. along: von/bis, across: Lage der Wand, turned: Sie läuft in x-Richtung.
## holes: [von, bis, Unterkante, Oberkante]. bands: [Oberkante, Stoff] von unten nach oben.
class Wall:
	var low := Geo.new()
	var high := Geo.new()

	func add(bands: Array, turned: bool, along: Vector2, across: float, thick: float, bottom: float, holes: Array = []) -> void:
		var cuts: Array[float] = [along.x, along.y]
		for hole: Array in holes:
			cuts.append_array([hole[0], hole[1]])
		cuts.sort()
		for i in cuts.size() - 1:
			var from := cuts[i]
			var to := cuts[i + 1]
			if to - from < 0.001:
				continue
			var middle := (from + to) / 2
			var gaps := holes.filter(func(hole: Array) -> bool: return middle > hole[0] and middle < hole[1])
			var start := bottom
			for gap: Array in gaps:
				_stack(bands, turned, from, to, across, thick, start, gap[2])
				start = gap[3]
			_stack(bands, turned, from, to, across, thick, start, INF)

	func _stack(bands: Array, turned: bool, from: float, to: float, across: float, thick: float, bottom: float, top: float) -> void:
		var below := -INF
		for band: Array in bands:
			for half in 2:
				var low_end := maxf(maxf(bottom, below), CUT if half else -INF)
				var high_end := minf(minf(top, band[0]), INF if half else CUT)
				if high_end - low_end > 0.001:
					var size := Vector3(thick, high_end - low_end, to - from)
					var at := Vector3(across, (high_end + low_end) / 2, (from + to) / 2)
					if turned:
						size = Vector3(size.z, size.y, size.x)
						at = Vector3(at.z, at.y, at.x)
					(high if half else low).box(band[1], size, at)
			below = band[0]


func _solid(size: Vector3, at: Vector3, turn_z := 0.0, turn_x := 0.0) -> void:
	var body := get_node_or_null("Solid") as StaticBody3D
	if not body:
		body = StaticBody3D.new()
		body.name = "Solid"
		body.collision_layer = Layers.WORLD
		body.collision_mask = 0
		add_child(body)
	Geo.collider(body, size, at).rotation = Vector3(turn_x, 0, turn_z)


## Kollision einer Wand mit Öffnungen, wie Wall.add.
func _block(turned: bool, along: Vector2, across: float, holes: Array = []) -> void:
	var cuts: Array[float] = [along.x, along.y]
	for hole: Array in holes:
		cuts.append_array([hole[0], hole[1]])
	cuts.sort()
	for i in cuts.size() - 1:
		var middle := (cuts[i] + cuts[i + 1]) / 2
		var pieces := [Vector2(0, ROOF)]
		for hole: Array in holes:
			if middle > hole[0] and middle < hole[1]:
				pieces = [Vector2(0, hole[2]), Vector2(hole[3], ROOF)]
		for piece: Vector2 in pieces:
			if piece.y - piece.x > 0.05 and cuts[i + 1] - cuts[i] > 0.001:
				var size := Vector3(0.16, piece.y - piece.x, cuts[i + 1] - cuts[i])
				var at := Vector3(across, (piece.x + piece.y) / 2, middle)
				_solid(Vector3(size.z, size.y, size.x) if turned else size, Vector3(at.z, at.y, at.x) if turned else at)


static func _door_hole(middle: float, wide := DOOR_WIDTH, bottom := FLOOR) -> Array:
	return [middle - wide / 2, middle + wide / 2, bottom, bottom + DOOR_HEIGHT]


## Außenhaut des ganzen Flachbaus: Sockel, blaues Band, Blech.
static func _skin() -> Array:
	var panel := Geo.textured("panel", Color(0.84, 0.86, 0.87), 0.4, 0.9, 0.0, true)
	var plinth := Geo.textured("concrete", Color(0.45, 0.47, 0.49), 0.35, 1.0, 0.0, true)
	return [[FLOOR - 0.15, plinth], [FLOOR + 0.05, Geo.paint(Site.color("wall"))], [ROOF + 0.25, panel]]


## Gestrichener Putz. dado: mit abwaschbarem Sockelanstrich, wie er in jedem Betriebsflur klebt.
static func plaster(dado: bool) -> ShaderMaterial:
	if not _plaster.has(dado):
		var look := ShaderMaterial.new()
		look.shader = PLASTER
		look.set_shader_parameter("stains", STAINS)
		look.set_shader_parameter("ground", FLOOR)
		look.set_shader_parameter("top", CEILING)
		look.set_shader_parameter("painted", 1.15 if dado else 0.0)
		_plaster[dado] = look
	return _plaster[dado]


## Bodenbelag. tile: Kantenlänge der Platten, 0 = Bahnen.
static func _covering(tint: Color, tile: float) -> ShaderMaterial:
	var look := ShaderMaterial.new()
	look.shader = VINYL
	look.set_shader_parameter("stains", STAINS)
	look.set_shader_parameter("tint", tint)
	look.set_shader_parameter("tile", tile)
	return look


func _build_shell() -> void:
	var tiles := Rooms.tiles(Color(0.88, 0.9, 0.9))
	var painted := [[CEILING, plaster(true)]]
	var plain := [[CEILING, plaster(false)]]
	var tiled := [[FLOOR + 1.6, tiles], [CEILING, plaster(false)]]
	var inner := Wall.new()
	var sill := FLOOR + 0.9
	var lintel := FLOOR + 2.2
	# In den Umkleiden und im WC sitzen die Fenster hoch, damit von außen keiner hineinsieht.
	var high := FLOOR + 1.6
	var windows_east := [[18.4, 20.6, high, lintel], [22.4, 24.6, high, lintel], [29.4, 31.6, high, lintel], [35.9, 37.1, high, lintel],
			[43.7, 45.7, sill, lintel], [48.0, 50.4, sill, lintel], [51.6, 54.0, sill, lintel]]
	# Das Nordende des Flurs hat ein Fenster, davor steht eine Bank.
	var windows_north := [[HALLWAY - 1.3, HALLWAY + 1.3, sill, lintel + 0.2]]
	var opening := [HALL_DOOR - Hall.EAST_OPENING.x / 2, HALL_DOOR + Hall.EAST_OPENING.x / 2, 0.0, Hall.EAST_OPENING.y]
	var hallway_west := [opening, _door_hole(STORE_DOOR), [PORCH.position.y + 0.3, SOUTH - 0.1, FLOOR, FLOOR + 2.5]]
	var hallway_east := [_door_hole(MEN_DOOR), _door_hole(WOMEN_DOOR), _door_hole(TOILET_DOOR), _door_hole(LARDER_DOOR), _door_hole(KITCHEN_DOOR),
			[CANTEEN_DOOR - 1.0, CANTEEN_DOOR + 1.0, FLOOR, FLOOR + 2.3]]
	var front_hole := [_door_hole(FRONT_DOOR, 1.1)]
	var glass_door := [_door_hole(OFFICE_DOOR, 1.5)]
	inner.add(painted, false, Vector2(NORTH, SOUTH), WEST, 0.14, 0.0, hallway_west)
	inner.add(painted, false, Vector2(NORTH, SOUTH), HALLWAY_EAST, 0.14, FLOOR, hallway_east)
	for z: float in [MEN_SOUTH, WOMEN_SOUTH, TOILET_SOUTH, LARDER_SOUTH]:
		inner.add(tiled if z in [TOILET_SOUTH, WOMEN_SOUTH] else painted, true, Vector2(HALLWAY_EAST, EAST), z, 0.12, FLOOR)
	# Zwischen Küche und Kantine: links Platz für die Automaten, eine Tür, rechts die Ausgabe über der Theke
	inner.add(painted, true, Vector2(HALLWAY_EAST, EAST), COUNTER, 0.12, FLOOR, [_door_hole(SERVING_DOOR, 0.9), [SERVING.x, SERVING.y, FLOOR + 1.0, FLOOR + 2.1]])
	# Innenschale der Außenwände, dazu Vorraum und Lagerraum
	inner.add(painted, true, Vector2(WEST, EAST), NORTH + 0.05, 0.1, 0.0, windows_north)
	inner.add(painted, false, Vector2(NORTH, SOUTH), EAST - 0.05, 0.1, FLOOR, windows_east)
	inner.add(painted, true, Vector2(PORCH.position.x, EAST), SOUTH - 0.05, 0.1, FLOOR, glass_door)
	inner.add(painted, false, Vector2(PORCH.position.y, SOUTH), PORCH.position.x + 0.05, 0.1, FLOOR, front_hole)
	inner.add(painted, true, Vector2(PORCH.position.x, WEST), PORCH.position.y + 0.05, 0.1, FLOOR)
	inner.add(plain, false, Vector2(STORE.position.y, STORE.end.y), STORE.position.x + 0.11, 0.06, 0.0)
	inner.add(plain, true, Vector2(STORE.position.x, STORE.end.x), STORE.position.y + 0.11, 0.06, 0.0)
	inner.add(plain, false, Vector2(STORE.position.y, STORE.end.y), STORE.end.x - 0.05, 0.1, 0.0, [_door_hole(STORE_DOOR)])
	inner.add(plain, true, Vector2(STORE.position.x, STORE.end.x), STORE.end.y - 0.05, 0.1, 0.0)
	var low := inner.low.instance(_inside, "WallsLow")
	low.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	low.layers = Layers.INDOOR
	_fade(inner.high.instance(_inside, "WallsHigh"), Layers.INDOOR)

	var skin := _skin()
	var outer := Wall.new()
	outer.add(skin, true, Vector2(WEST - 0.1, EAST + 0.1), NORTH - 0.05, 0.1, Hall.YARD_Y, windows_north)
	outer.add(skin, false, Vector2(NORTH - 0.1, SOUTH), EAST + 0.05, 0.1, Hall.YARD_Y, windows_east)
	outer.add(skin, false, Vector2(PORCH.position.y - 0.1, SOUTH), PORCH.position.x - 0.05, 0.1, PARKING_Y, front_hole)
	var frame := Geo.material(Color(0.16, 0.17, 0.18), 0.4, 0.6)
	var bright := Geo.material(Color(0.86, 0.87, 0.86), 0.5)
	for part: Array in [[windows_east, false, EAST, 1.0], [windows_north, true, NORTH, -1.0]]:
		for hole: Array in part[0]:
			_window(outer, frame, bright, hole, part[1], part[2], part[3])
	var outside := outer.low.instance(self, "SkinLow")
	outside.layers = Layers.OUTDOOR
	_fade(outer.high.instance(self, "SkinHigh"), Layers.OUTDOOR)

	# Rückwand der Werkstatt unter dem Chefbüro, dahinter der Lagerraum mit Deckel
	var shed := Wall.new()
	var panel := [[0.12, Geo.textured("concrete", Color(0.45, 0.47, 0.49), 0.35, 1.0, 0.0, true)], [Office.FLOOR - 0.25, Geo.textured("panel", Color(0.8, 0.82, 0.83), 0.4, 0.9, 0.0, true)]]
	shed.add(panel, true, Vector2(STORE.position.x, STORE.end.x), STORE.position.y + 0.04, 0.08, 0.0)
	shed.high.box(Geo.material(Color(0.62, 0.64, 0.66), 0.5, 0.4), Vector3(STORE.size.x, 0.06, STORE.size.y), Vector3(STORE.get_center().x, ROOF, STORE.get_center().y))
	shed.low.instance(self, "StoreLow", true)
	_fade(shed.high.instance(self, "StoreHigh"), 1)
	# Am Boden der Südwand fiele sonst ein Streifen Sonne in den Lagerraum.
	var shade := Geo.new()
	shade.box(Geo.material(Color.BLACK), Vector3(STORE.size.x + 0.4, ROOF + 1.4, 0.06), Vector3(STORE.get_center().x, (ROOF + 0.6) / 2.0, Hall.MAX_SOUTH + 0.12))
	shade.instance(self, "StoreShade", true).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY

	# Durch die Öffnung zur Halle kommt man nur zu Fuß.
	var barrier := StaticBody3D.new()
	barrier.collision_layer = Layers.WALKERS_ONLY
	barrier.collision_mask = 0
	add_child(barrier)
	Geo.collider(barrier, Vector3(0.3, Hall.EAST_OPENING.y, Hall.EAST_OPENING.x), Vector3(Hall.EAST + 0.15, Hall.EAST_OPENING.y / 2, HALL_DOOR))

	_build_floors()
	_block(false, Vector2(NORTH, SOUTH), WEST, hallway_west)
	_block(false, Vector2(NORTH, SOUTH), HALLWAY_EAST, hallway_east)
	for z: float in [MEN_SOUTH, WOMEN_SOUTH, TOILET_SOUTH, LARDER_SOUTH]:
		_block(true, Vector2(HALLWAY_EAST, EAST), z)
	_block(true, Vector2(HALLWAY_EAST, EAST), COUNTER, [_door_hole(SERVING_DOOR, 0.9)])
	_block(true, Vector2(WEST, EAST), NORTH)
	_block(false, Vector2(NORTH, SOUTH), EAST)
	_block(true, Vector2(PORCH.position.x, EAST), SOUTH, glass_door)
	_block(false, Vector2(PORCH.position.y, SOUTH), PORCH.position.x, front_hole)
	_block(true, Vector2(PORCH.position.x, WEST), PORCH.position.y)
	_block(false, STORE_SIDE, STORE.position.x + 0.07)
	_block(true, Vector2(STORE.position.x, STORE.end.x), STORE.position.y + 0.07)
	for area in AREAS:
		_solid(Vector3(area.size.x, ROOF - CEILING, area.size.y), Vector3(area.get_center().x, (ROOF + CEILING) / 2, area.get_center().y))


func _window(outer: Wall, frame: Material, bright: Material, hole: Array, turned: bool, across: float, out := 0.0) -> void:
	var middle: float = (hole[0] + hole[1]) / 2
	var wide: float = hole[1] - hole[0]
	var tall: float = hole[3] - hole[2]
	var y: float = (hole[2] + hole[3]) / 2
	var put := func(along: float, up: float, out := 0.0) -> Vector3:
		return Vector3(along, up, across + out) if turned else Vector3(across + out, up, along)
	var size := func(along: float, up: float, thick: float) -> Vector3:
		return Vector3(along, up, thick) if turned else Vector3(thick, up, along)
	if out == 0.0:
		out = -1.0 if across < 0.0 else 1.0
	# In Umkleiden und WC (hohe Unterkante) schaut niemand hinein.
	outer.high.box(RoomDetails.frosted() if hole[2] > FLOOR + 1.5 else clear_glass(), size.call(wide, tall, 0.012), put.call(middle, y))
	for edge: float in [hole[0] + 0.03, middle, hole[1] - 0.03]:
		outer.high.box(frame, size.call(0.06, tall, 0.07), put.call(edge, y))
	for edge: float in [hole[2] + 0.03, hole[3] - 0.03]:
		outer.high.box(frame, size.call(wide, 0.06, 0.07), put.call(middle, edge))
	# Fensterbänke
	outer.low.box(bright, size.call(wide + 0.1, 0.03, 0.2), put.call(middle, hole[2], -out * 0.12))
	outer.low.box(frame, size.call(wide + 0.1, 0.03, 0.16), put.call(middle, hole[2] - 0.01, out * 0.12))


func _build_floors() -> void:
	var geo := Geo.new()
	var vinyl := _covering(Color(0.3, 0.34, 0.335), 0.0)
	var gray := Geo.textured("floor", Color(0.5, 0.5, 0.5), 0.35, 1.0, 0.0, true)
	var warm := Geo.textured("floor", Color(0.74, 0.68, 0.56), 0.35, 0.9, 0.0, true)
	var tiles := Rooms.tiles(Color(0.62, 0.65, 0.66), 5.0)
	# Stoff, x von/bis, z von/bis
	for room: Array in [
		[vinyl, Hall.EAST + 0.3, HALLWAY_EAST, NORTH, SOUTH], [tiles, HALLWAY_EAST, EAST, NORTH, TOILET_SOUTH], [gray, HALLWAY_EAST, EAST, TOILET_SOUTH, LARDER_SOUTH],
		[tiles, HALLWAY_EAST, EAST, LARDER_SOUTH, COUNTER], [warm, HALLWAY_EAST, EAST, COUNTER, SOUTH],
		[_covering(Color(0.46, 0.44, 0.4), 0.5), PORCH.position.x, Hall.EAST + 0.3, PORCH.position.y, PORCH.end.y],
		[Geo.textured("floor", Color(0.3, 0.34, 0.38), 0.8, 1.0, 0.0, true), WING.position.x, WING.end.x, WING.position.y, WING.end.y],
	]:
		var size := Vector3(room[2] - room[1], 0.2, room[4] - room[3])
		var at := Vector3((room[1] + room[2]) / 2, FLOOR - 0.1, (room[3] + room[4]) / 2)
		geo.box(room[0], size, at)
		_solid(size, at)
	# Laufspur: In der Mitte ist der Belag stumpf und dunkel getreten.
	var worn := Rooms.stain(Color(0.1, 0.09, 0.08), 0.5)
	for spot: Array in [[HALLWAY, 51.0, 2.0, 6.5], [HALLWAY, 43.0, 1.9, 11.0], [HALLWAY, 33.0, 1.9, 11.0], [HALLWAY - 0.6, 25.5, 2.2, 6.0], [25.4, HALL_DOOR, 2.2, 2.6],
			[HALLWAY_EAST, CANTEEN_DOOR, 4.0, 1.7], [HALLWAY_EAST, MEN_DOOR, 3.4, 1.3], [23.4, FRONT_DOOR, 5.0, 1.5]]:
		geo.sheet(worn, Vector2(spot[2], spot[3]), Vector3(spot[0], FLOOR + 0.004, spot[1]), Vector3(-90, 0, 0))
	geo.box(Geo.material(Color(0.6, 0.62, 0.64), 0.35, 0.8), Vector3(0.16, 0.008, 2.0), Vector3(HALLWAY_EAST, FLOOR + 0.002, CANTEEN_DOOR))
	var floors := geo.instance(_inside, "Floors")
	floors.layers = Layers.INDOOR
	floors.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Rasterdecke, von oben das Kiesdach
	var ceiling := Geo.new()
	var board := Rooms.tiles(Color(0.86, 0.86, 0.83), 1.6)
	var roof := Geo.new()
	var gravel := Geo.textured("concrete", Color(0.5, 0.49, 0.46), 1.4, 1.0, 0.0, true)
	var metal := Geo.material(Color(0.62, 0.64, 0.66), 0.4, 0.6)
	for area: Rect2 in AREAS + [HOUSE]:
		var size := Vector3(area.size.x, 0.08, area.size.y)
		var at := Vector3(area.get_center().x, 0, area.get_center().y)
		ceiling.box(board, size, at + Vector3.UP * (CEILING + 0.04))
		if area != STORE:
			roof.box(gravel, size, at + Vector3.UP * (ROOF - 0.04))
	for x in 2:
		var at := Vector3(33.0 + x * 4.6, ROOF, 24.0 + x * 19.6)
		roof.box(metal, Vector3(1.4, 0.7, 1.0), at + Vector3.UP * 0.4, Vector3.ZERO, 0.04)
		roof.cylinder(metal, 0.16, 0.5, at + Vector3(0, 0.25, 1.6))
	_fade(ceiling.instance(_inside, "Ceiling"), Layers.INDOOR)
	_fade(roof.instance(self, "Roof"), Layers.OUTDOOR)


func _fade(node: GeometryInstance3D, layer: int) -> void:
	node.layers = layer
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fading.append(node)


# --- Treppen ------------------------------------------------------------------------------------


func _build_stairs() -> void:
	var stone := OuterStairs.concrete(0.5)
	var yellow := Geo.paint(Color(1.0, 0.72, 0.03))
	var steel := OuterStairs.steel()
	var outside := Geo.new()
	var grate := OuterStairs.concrete(0.46)
	var tall := FLOOR - PARKING_Y
	var middle := LANDING.get_center()
	var size := Vector3(LANDING.size.x, tall, LANDING.size.y)
	var at := Vector3(middle.x, FLOOR - tall / 2, middle.y)
	outside.box(grate, size, at + Vector3.DOWN * 0.001)
	_solid(size, at)
	var run := FLIGHT.size.x / STEPS
	var lane := FLIGHT.get_center().y
	for i in STEPS - 1:
		var high := tall * (STEPS - i - 1) / STEPS
		var x := LANDING.position.x - (i + 0.5) * run
		outside.box(stone, Vector3(run, high, FLIGHT.size.y), Vector3(x, PARKING_Y + high / 2, lane))
		outside.box(yellow, Vector3(0.05, 0.004, FLIGHT.size.y), Vector3(x - run / 2 + 0.03, PARKING_Y + high + 0.001, lane))
	_ramp(Vector3(LANDING.position.x, FLOOR, lane), Vector3(STEPS_END, PARKING_Y, lane), FLIGHT.size.y)
	# An der Hallenwand gerade hinunter, gegenüber um die Ecke des Podests.
	var near := LANDING.position.y + 0.05
	var far := FLIGHT.end.y - 0.05
	var edge := LANDING.end.y - 0.05
	_rail(outside, steel, Vector3(LANDING.end.x - 0.1, FLOOR, near), Vector3(LANDING.position.x, FLOOR, near), Vector3(STEPS_END + 0.1, PARKING_Y, near))
	_rail(outside, steel, Vector3(LANDING.position.x, FLOOR, edge), Vector3(LANDING.position.x, FLOOR, far), Vector3(STEPS_END + 0.1, PARKING_Y, far))
	OuterStairs.stretch(outside, steel, Vector3(LANDING.end.x - 0.1, FLOOR, edge), Vector3(LANDING.position.x, FLOOR, edge))
	_solid(Vector3(LANDING.size.x, 1.0, 0.05), Vector3(middle.x, FLOOR + 0.5, edge))
	# Abstreifgitter, Vordach mit Lampe, Schild
	var wall := PORCH.position.x - 0.1
	outside.box(Geo.material(Color(0.08, 0.08, 0.085), 0.8), Vector3(0.8, 0.012, 1.0), Vector3(wall - 0.55, FLOOR + 0.004, FRONT_DOOR))
	outside.instance(self, "OuterStairs").layers = Layers.OUTDOOR
	OuterStairs.dress(self)
	var cover := Geo.new()
	var dark := Geo.material(Color(0.16, 0.17, 0.18), 0.4, 0.6)
	var glow := Geo.material(Color(1.0, 0.9, 0.7), 0.4, 0.0, 2.5)
	var above := COVER.get_center()
	cover.box(dark, Vector3(COVER.size.x, 0.08, COVER.size.y), Vector3(above.x, FLOOR + 2.65, above.y), Vector3.ZERO, 0.015)
	cover.box(glow, Vector3(0.12, 0.02, 0.9), Vector3(wall - 0.4, FLOOR + 2.6, FRONT_DOOR))
	for z: float in [COVER.position.y + 0.15, COVER.end.y - 0.15]:
		cover.rod(dark, 0.018, Vector3(wall - 1.6, FLOOR + 2.65, z), Vector3(wall, FLOOR + 3.1, z), 6)
	cover.box(Geo.paint(Site.color("sign")), Vector3(0.03, 0.42, 1.7), Vector3(wall - 0.015, FLOOR + 2.36, FRONT_DOOR))
	_fade(cover.instance(self, "Cover"), Layers.OUTDOOR)
	var label := Geo.sign_text(self, "EINGANG", Vector3(wall - 0.035, FLOOR + 2.36, FRONT_DOOR), Lettering.GATE, Color.WHITE, -90.0)
	_fade(label, Layers.OUTDOOR)


## Schräge unter den Stufen: So läuft man ohne Ruckeln.
func _ramp(top: Vector3, foot: Vector3, wide: float) -> void:
	var way := foot - top
	var normal := Vector3(0, 1, 0)
	var middle := (top + foot) / 2
	if absf(way.x) > 0.1:
		var angle := atan2(way.y, way.x)
		normal = Vector3(-sin(angle), cos(angle), 0) * signf(cos(angle))
		_solid(Vector3(way.length(), 0.3, wide), middle - normal * 0.15, atan2(-way.y, -way.x) if way.x < 0.0 else angle)
	else:
		if way.z < 0.0:
			way = -way
		var angle := atan2(-way.y, way.z)
		normal = Vector3(0, cos(angle), sin(angle))
		_solid(Vector3(wide, 0.3, way.length()), middle - normal * 0.15, 0.0, angle)


func _rail(geo: Geo, steel: Material, start: Vector3, top: Vector3, foot: Vector3) -> void:
	OuterStairs.rail(geo, steel, start, top, foot)
	for part: Array in [[start, top], [top, top.lerp(foot, 0.5)], [top.lerp(foot, 0.5), foot]]:
		var way: Vector3 = part[1] - part[0]
		var middle: Vector3 = (part[0] + part[1]) / 2
		_solid(Vector3(maxf(absf(way.x), 0.05), 1.0 + absf(way.y), maxf(absf(way.z), 0.05)), middle + Vector3.UP * 0.5)


# --- Türen --------------------------------------------------------------------------------------


func _build_doors() -> void:
	# +Z der Tür zeigt zu dem, der hineinwill. Die Reihenfolge ist fest, danach folgt die Bürotür (Office).
	front = _door(Vector3(PORCH.position.x, FLOOR, FRONT_DOOR), -90.0, 1.1, SwingDoor.Kind.GLASS)
	_door(Vector3(WEST, FLOOR, STORE_DOOR), 90.0)
	for z: float in [MEN_DOOR, WOMEN_DOOR, TOILET_DOOR, LARDER_DOOR, KITCHEN_DOOR]:
		_door(Vector3(HALLWAY_EAST, FLOOR, z), -90.0)
	_door(Vector3(SERVING_DOOR, FLOOR, COUNTER), 0.0, 0.9)
	# Zum Bürotrakt: zwei Glasflügel, die zu bleiben
	for side: float in [-1.0, 1.0]:
		var leaf := _door(Vector3(OFFICE_DOOR + side * 0.375, FLOOR, SOUTH), 180.0 if side > 0.0 else 0.0, 0.75, SwingDoor.Kind.GLASS)
		leaf.locked = true
	var frames := Geo.new()
	var dark := Geo.material(Color(0.3, 0.32, 0.34), 0.45, 0.5)
	for door in _doors:
		var basis := door.basis
		for side: float in [-1.0, 1.0]:
			if door.locked:
				continue
			frames.box(dark, Vector3(0.05, DOOR_HEIGHT, 0.17), door.position + basis * Vector3(side * (door.width / 2 + 0.02), DOOR_HEIGHT / 2, 0),
					Vector3(0, door.rotation_degrees.y, 0))
		if not door.locked:
			frames.box(dark, Vector3(door.width + 0.09, 0.05, 0.17), door.position + Vector3.UP * (DOOR_HEIGHT + 0.02), Vector3(0, door.rotation_degrees.y, 0))
	# Laibung der Tür zum Lagerraum durch die dicke Hallenwand
	for side: float in [-1.0, 1.0]:
		frames.box(dark, Vector3(WEST - Hall.EAST + 0.1, DOOR_HEIGHT, 0.04), Vector3((WEST + Hall.EAST) / 2 - 0.05, FLOOR + DOOR_HEIGHT / 2, STORE_DOOR + side * (DOOR_WIDTH / 2 + 0.02)))
	frames.box(dark, Vector3(WEST - Hall.EAST + 0.1, 0.04, DOOR_WIDTH + 0.08), Vector3((WEST + Hall.EAST) / 2 - 0.05, FLOOR + DOOR_HEIGHT + 0.02, STORE_DOOR))
	var node := frames.instance(self, "DoorFrames")
	node.layers = Layers.INDOOR | Layers.OUTDOOR
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _door(at: Vector3, yaw: float, wide := DOOR_WIDTH, kind := SwingDoor.Kind.WOOD) -> SwingDoor:
	var door := SwingDoor.new(wide, kind)
	door.position = at
	door.rotation_degrees.y = yaw
	add_child(door)
	_doors.append(door)
	return door


func doors() -> Array[SwingDoor]:
	return _doors


# --- Bürotrakt ----------------------------------------------------------------------------------


func _build_house() -> void:
	var dark := Geo.material(Color(0.16, 0.17, 0.18), 0.4, 0.6)
	var bright := Geo.material(Color(0.86, 0.87, 0.86), 0.5)
	var steel := Geo.material(Color(0.6, 0.62, 0.64), 0.4, 0.7)
	var sill := FLOOR + 0.9
	var lintel := FLOOR + 2.2
	# Gleiche Haut wie der Umkleidetrakt: ein Gebäude, ein Dach.
	var outer := Wall.new()
	# Fensterreihe zum Parkplatz: vorn sieht man in den Empfang, dahinter in Büros
	var row := []
	for i in 7:
		var from := WING.position.y + 1.0 + i * 3.1
		row.append([from, from + 2.2, sill, lintel])
	var east := []
	for i in 6:
		var from := HOUSE.position.y + 4.6 + i * 3.6
		east.append([from, from + 2.2, sill, lintel])
	outer.add(_skin(), false, Vector2(SOUTH, HOUSE.end.y + 0.1), HOUSE.position.x - 0.05, 0.1, PARKING_Y, row)
	outer.add(_skin(), true, Vector2(HOUSE.position.x - 0.1, EAST + 0.1), HOUSE.end.y + 0.05, 0.1, Hall.YARD_Y)
	outer.add(_skin(), false, Vector2(SOUTH, HOUSE.end.y), EAST + 0.05, 0.1, Hall.YARD_Y, east)
	var lit := Site.lit_pane(lintel + 0.3, FLOOR, 5.0, false)
	# Zum Parkplatz brennt auch am Tag Licht, nur im letzten Büro ist niemand.
	var busy := Site.lit_pane(lintel + 0.3, FLOOR, 5.0, false, 0.75)
	for hole: Array in row + east:
		var west: bool = hole in row
		_window(outer, dark, bright, hole, false, HOUSE.position.x if west else EAST, -1.0 if west else 1.0)
		if hole[0] > WING.end.y or not west:
			outer.high.box(busy if west and hole != row[-1] else lit, Vector3(0.02, lintel - sill, 2.2), Vector3(HOUSE.position.x + 0.1 if west else EAST - 0.1, (sill + lintel) / 2, hole[0] + 1.1))
	outer.high.box(Geo.paint(Site.color("sign")), Vector3(0.1, 0.62, 4.6), Vector3(HOUSE.position.x - 0.16, ROOF - 0.12, HOUSE.position.y + 12.0), Vector3.ZERO, 0.02)
	outer.high.box(steel, Vector3(0.9, 0.6, 0.9), Vector3(34.0, ROOF + 0.35, HOUSE.position.y + 11.0), Vector3.ZERO, 0.03)
	# Von oben gesehen bleibt über dem, was man nicht betritt, ein Deckel.
	var lid := Geo.textured("concrete", Color(0.5, 0.49, 0.46), 1.4, 1.0, 0.0, true)
	var area := Rect2(HOUSE.position.x, WING.end.y, HOUSE.size.x, HOUSE.end.y - WING.end.y)
	outer.low.box(lid, Vector3(area.size.x, 0.04, area.size.y), Vector3(area.get_center().x, CUT - 0.03, area.get_center().y))
	var low := outer.low.instance(self, "HouseLow")
	low.layers = Layers.OUTDOOR
	_fade(outer.high.instance(self, "HouseHigh"), Layers.OUTDOOR)
	_fade(Geo.sign_text(self, "NORDHUB", Vector3(HOUSE.position.x - 0.215, ROOF - 0.12, HOUSE.position.y + 12.0), Lettering.HALL, Color.WHITE, -90.0), Layers.OUTDOOR)

	# Innen: der Empfang des Bürotrakts hinter der Glastür
	var plain := [[CEILING, plaster(false)]]
	var inner := Wall.new()
	var glass_door := [_door_hole(OFFICE_DOOR, 1.5)]
	inner.add(plain, true, Vector2(WING.position.x, WING.end.x), WING.position.y + 0.05, 0.1, FLOOR, glass_door)
	inner.add(plain, true, Vector2(WING.position.x, WING.end.x), WING.end.y, 0.1, FLOOR)
	inner.add(plain, false, Vector2(WING.position.y, WING.end.y), WING.position.x + 0.05, 0.1, FLOOR, row.filter(func(hole: Array) -> bool: return hole[1] < WING.end.y))
	inner.add(plain, false, Vector2(WING.position.y, WING.end.y), WING.end.x - 0.05, 0.1, FLOOR, east.filter(func(hole: Array) -> bool: return hole[0] > WING.position.y and hole[1] < WING.end.y))
	var walls := inner.low.instance(_inside, "WingLow")
	walls.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	walls.layers = Layers.INDOOR
	_fade(inner.high.instance(_inside, "WingHigh"), Layers.INDOOR)
	# Der Rest ist nicht begehbar.
	_solid(Vector3(HOUSE.size.x, ROOF, HOUSE.end.y - WING.position.y - 0.5), Vector3(HOUSE.get_center().x, ROOF / 2, (HOUSE.end.y + WING.position.y + 0.5) / 2))


func _build_cars() -> void:
	_car = CarModel.make(&"kombi", CarModel.COLORS[4])
	_car.position = CAR
	_car.rotation.y = -PI / 2
	add_child(_car)
	var shade := Geo.new()
	var others := [[2, 0, &"klein"], [3, 2, &"limousine"], [5, 1, &"kombi"]]
	shade.sheet(Geo.shade(), Vector2(6.0, 3.0), CAR + Vector3(0, 0.006, 0), Vector3(-90, 0, 0))
	_solid(Vector3(4.4, 1.4, 1.8), CAR + Vector3(0, 0.7, 0))
	for entry: Array in others:
		var parked := CarModel.make(entry[2], CarModel.COLORS[entry[1]])
		parked.position = Vector3(CAR.x + 0.1 * (entry[0] - 3), PARKING_Y, CAR.z + entry[0] * BAY + 0.08)
		parked.rotation.y = PI / 2 if entry[0] == 3 else -PI / 2
		parked.layers = Layers.OUTDOOR
		add_child(parked)
		shade.sheet(Geo.shade(), Vector2(6.0, 3.0), parked.position + Vector3(0, 0.006, 0), Vector3(-90, 0, 0))
		_solid(Vector3(4.4, 1.4, 1.8), parked.position + Vector3(0, 0.7, 0))
	_car.layers = Layers.OUTDOOR
	var node := shade.instance(self, "Shade")
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.layers = Layers.OUTDOOR


## Hält wie in der Halle die tiefe Sonne von allem fern, was drinnen steht.
func _build_shield() -> void:
	var geo := Geo.new()
	var mat := Geo.material(Color.BLACK)
	for part: Rect2 in [AREAS[0], HOUSE]:
		for i in 4:
			var length := part.size.y / 4
			var z := part.position.y + (i + 0.5) * length
			geo.box(mat, Vector3(0.1, ROOF, length + 0.02), Vector3(part.end.x + 0.02, ROOF / 2, z))
			geo.box(mat, Vector3(part.size.x, 0.1, length + 0.02), Vector3(part.get_center().x, ROOF, z))
			if part == HOUSE:
				geo.box(mat, Vector3(0.1, ROOF, length + 0.02), Vector3(part.position.x, ROOF / 2, z))
	geo.box(mat, Vector3(HOUSE.size.x, ROOF, 0.1), Vector3(HOUSE.get_center().x, ROOF / 2, HOUSE.end.y + 0.02))
	geo.box(mat, Vector3(EAST - WEST, ROOF, 0.1), Vector3((EAST + WEST) / 2, ROOF / 2, NORTH - 0.02))
	geo.box(mat, Vector3(PORCH.size.x, 0.1, PORCH.size.y), Vector3(PORCH.get_center().x, ROOF, PORCH.get_center().y))
	geo.box(mat, Vector3(0.1, ROOF, PORCH.size.y), Vector3(PORCH.position.x, ROOF / 2, PORCH.get_center().y))
	var shield := geo.instance(self, "SunShield")
	shield.layers = Layers.SUN_SHIELD
	shield.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY


## Deckenleuchten: Panele mit wenigen Lichtern ohne Schatten.
## Im Flur: warmes Licht über der Sitzecke, und eine Röhre, die unter der undichten Decke fast hinüber ist.
const WARM_LAMP := Color(1.0, 0.74, 0.44)
const DYING_LAMP := Color(1.0, 0.8, 0.6)
## In der Kantine gedimmt, dort sollen die Pendelleuchten wirken.
const CANTEEN_LAMP := Color(1.0, 0.83, 0.62)


func _build_lamps() -> void:
	var geo := Geo.new()
	var glow := Geo.material(Color(1.0, 0.97, 0.9), 0.5, 0.0, 3.2)
	var case := Geo.material(Color(0.85, 0.86, 0.85), 0.5)
	# Mitte, Reichweite, Stärke, auf Wunsch eigene Lichtfarbe und Helligkeit des Leuchtfelds
	for spot: Array in [
		[Vector2(HALLWAY, 19.8), 8.0, 1.6], [Vector2(HALLWAY, 26.0), 8.0, 1.7], [Vector2(HALLWAY, 32.2), 8.0, 1.6, WARM_LAMP], [Vector2(HALLWAY, 38.4), 7.0, 0.35, DYING_LAMP],
		[Vector2(HALLWAY, 44.6), 8.0, 1.6], [Vector2(HALLWAY, 50.8), 8.0, 1.7], [Vector2(21.9, FRONT_DOOR), 6.0, 1.5], [Vector2(32.9, 22.0), 8.5, 1.7],
		[Vector2(38.6, 22.0), 8.5, 1.7], [Vector2(32.9, 31.0), 7.5, 1.6], [Vector2(38.6, 31.0), 7.5, 1.6], [Vector2(35.7, 36.5), 8.0, 1.5], [Vector2(35.7, 40.4), 8.0, 1.2],
		[Vector2(35.7, 44.7), 8.5, 1.8], [Vector2(32.9, 50.9), 8.0, 1.25, CANTEEN_LAMP, 1.1], [Vector2(38.6, 50.9), 8.0, 1.25, CANTEEN_LAMP, 1.1], [Vector2(21.7, 40.8), 5.5, 1.2], [Vector2(21.7, 48.2), 5.5, 1.2],
		[Vector2(27.0, 58.6), 8.5, 1.6], [Vector2(37.0, 58.6), 8.5, 1.6],
	]:
		var at := Vector3(spot[0].x, CEILING, spot[0].y)
		geo.box(case, Vector3(0.64, 0.04, 1.24), at, Vector3.ZERO, 0.01)
		var tone: Color = spot[3] if spot.size() > 3 else Color(1.0, 0.95, 0.86)
		geo.box(glow if spot.size() < 4 else Geo.material(tone, 0.5, 0.0, spot[4] if spot.size() > 4 else 3.2 * minf(spot[2], 1.0)), Vector3(0.58, 0.012, 1.18), at + Vector3.DOWN * 0.022)
		_lamp(at + Vector3.DOWN * 0.6, spot[1], spot[2])
		_lamps.back().light_color = tone
	_fade(geo.instance(_inside, "Lamps"), Layers.INDOOR)


## office: gehört zum Chefbüro und ist auch aus der Halle zu sehen.
func _lamp(at: Vector3, reach: float, energy: float, office := false) -> void:
	var lamp := OmniLight3D.new()
	if office:
		lamp.set_meta(&"office", true)
	lamp.position = at
	lamp.omni_range = reach
	lamp.light_energy = energy
	lamp.light_color = Color(1.0, 0.95, 0.86)
	lamp.omni_attenuation = 1.2
	lamp.light_specular = 0.3
	lamp.light_cull_mask = 0xFFFFFFFF & ~Layers.OUTDOOR
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 34.0
	lamp.distance_fade_length = 8.0
	add_child(lamp)
	_lamps.append(lamp)


# --- Bewegliches --------------------------------------------------------------------------------


func game() -> Game:
	return _game


func inside() -> Node3D:
	return _inside


## Eigener Spind: die Tür und wo seine Sachen hängen.
func add_locker(leaf: Node3D, inside: Node3D) -> void:
	_lockers.append([leaf, inside])


## Umziehen am Spind bei near: Erst hängt dort, was man anziehen will. Während der Blick abgedunkelt ist,
## wechselt es gegen das, was man anhatte. seconds: bis zum Wechsel. Beides wie von Avatar.clothes().
func swing_locker(near: Vector3, hanging: Dictionary, left: Dictionary, seconds: float) -> void:
	# Herren- und Damenspind stehen Rücken an Rücken, gemeint ist der nähere.
	_lockers.sort_custom(func(a: Array, b: Array) -> bool:
		return (a[0] as Node3D).global_position.distance_to(near) < (b[0] as Node3D).global_position.distance_to(near))
	for entry: Array in _lockers.slice(0, 1):
		var leaf: Node3D = entry[0]
		var inside: Node3D = entry[1]
		_hang(inside, hanging)
		Noises.play(self, &"locker_open", leaf.global_position)
		var tween := leaf.create_tween()
		tween.tween_property(leaf, "rotation:y", leaf.get_meta("open"), 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tween.tween_interval(maxf(seconds - 0.3, 0.0))
		tween.tween_callback(_hang.bind(inside, left))
		tween.tween_interval(1.2)
		tween.tween_property(leaf, "rotation:y", 0.0, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		tween.tween_callback(func() -> void: Noises.play(self, &"locker_close", leaf.global_position))
	# Bügel heraus, anziehen, Bügel mit den anderen Sachen zurück
	var noises := create_tween()
	for step: Array in [[0.4, &"hanger"], [0.4, &"clothes"], [0.6, &"hanger"]]:
		noises.tween_interval(step[0])
		noises.tween_callback(Noises.play.bind(self, step[1], near + Vector3.UP * 1.2))


func _hang(inside: Node3D, look: Dictionary) -> void:
	for old in inside.get_children():
		old.free()
	inside.add_child(Clothes.new(look))


## Zeiger der großen Uhr über der Stempeluhr.
func set_wall_clock(hour: Node3D, minute: Node3D) -> void:
	_hour = hour
	_minute = minute


func show_time(minutes: float) -> void:
	_hour.rotation.z = -fmod(minutes, 720.0) / 720.0 * TAU
	_minute.rotation.z = -fmod(minutes, 60.0) / 60.0 * TAU


func set_clock_hand(hand: Node3D) -> void:
	_hand = hand


## Die Karte rutscht in die Stempeluhr und springt zurück, die Lampe blinkt grün.
func punch() -> void:
	Noises.play(self, &"punch_clock", CLOCK + Vector3.UP)
	if not _hand:
		return
	var tween := _hand.create_tween()
	tween.tween_property(_hand, "position:y", -0.12, 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(_hand, "position:y", 0.0, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(0.12)


func show_car(there: bool) -> void:
	_car.visible = there
