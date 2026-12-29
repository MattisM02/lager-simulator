class_name Entrance
extends Node3D
## Eingang östlich der Halle, nach der Skizze des Auftraggebers: Parkbuchten, Außentreppe, Flur mit
## Kantine, Umkleiden und Lager links und rechts, Stempeluhr und Abgang ins Lager. Dahinter der Bürotrakt, alles unter einem Dach.
## Die Räume liegen auf FLOOR, weil man außen eine Treppe hinaufgeht; ins Lager geht es wieder hinunter.

const PLASTER := preload("res://assets/shaders/plaster.gdshader")
const VINYL := preload("res://assets/shaders/vinyl.gdshader")
const STAINS := preload("res://assets/textures/floor_stains.jpg")

const FLOOR := 1.0
const CEILING := 3.6
const ROOF := 3.85
## Bis hier bleiben die Wände im Blick von oben stehen, wie in der Halle.
const CUT := Hall.CUT
## Wandachsen von West nach Ost: Hallenwand, Flur links, Flur rechts, Außenwand.
const WEST := 24.42
const HALLWAY_WEST := 31.5
const HALLWAY_EAST := 33.9
const EAST := 40.0
const NORTH := -5.0
const SOUTH := 16.3
## Untere Reihe: Büroaufgang (noch zu), Lagerraum, Umkleide Herren.
const PASSAGE_SOUTH := -2.6
const STORE_NORTH := -1.2
const MEN_NORTH := 3.7
const BLOCK_SOUTH := 12.1
## Obere Reihe von Nord nach Süd: Umkleide Damen, Toilette, Lagerraum, Küche mit Ausgabe, Kantine.
const WOMEN_SOUTH := 0.0
const TOILET_SOUTH := 2.4
const LARDER_SOUTH := 5.8
const COUNTER := 9.2
## Tür zum Ausgabebereich und die Öffnung der Ausgabe daneben, von/bis in x.
const SERVING_DOOR := 36.3
const SERVING := Vector2(37.05, 39.5)
## Türen: Mitte entlang der Wand.
const HALL_DOOR := Hall.EAST_DOOR
const MEN_DOOR := 10.7
const STORE_DOOR := 2.6
const WOMEN_DOOR := -1.0
const TOILET_DOOR := 1.2
const LARDER_DOOR := 3.4
const KITCHEN_DOOR := 6.8
const CANTEEN_DOOR := 12.6
const FRONT_DOOR := 13.4
const DOOR_WIDTH := 1.0
const DOOR_HEIGHT := 2.05
## Innentreppe zum Lager: Oberkante und Fuß.
const STAIR_TOP := 30.1
const STAIR_FOOT := 27.7
## Podest und Außentreppe, sie führt zu den Buchten hinunter.
const LANDING := Rect2(29.5, BLOCK_SOUTH + 0.1, 1.9, 2.5)
const STEPS_END := 17.1
## Fahrgasse vom Süden her und Buchten vor dem Bürotrakt.
const LANE := Vector2(25.4, 29.3)
const BAYS := 6
const BAY := 2.7
const BAYS_NORTH := 20.6
const BAYS_EAST := 34.2
## Die begehbaren Räume von oben, für Schritte und Klang: Flur mit Umkleiden und Kantine, Büroseite, Foyer.
const AREAS: Array[Rect2] = [Rect2(HALLWAY_WEST, NORTH, EAST - HALLWAY_WEST, SOUTH - NORTH), Rect2(WEST, NORTH, HALLWAY_WEST - WEST, BLOCK_SOUTH - NORTH),
		Rect2(HALLWAY_WEST, SOUTH, 4.9, 3.4)]
## Bürotrakt, gleiche Flucht und Höhe wie der Rest.
const HOUSE := Rect2(34.4, SOUTH, EAST - 34.4, 26.2)
## Foyer oben an der Treppe: links geht es in den Flur, rechts durch die Glastür in den Bürotrakt.
const FOYER := Rect2(HALLWAY_WEST, SOUTH, 4.9, 3.4)
const OFFICE_DOOR := 35.45
## So weit sieht man durch die Glastür in den Bürotrakt hinein.
const WING := Rect2(34.4, SOUTH + 3.4, EAST - 34.4, 7.6)
## Alles Gebaute und Gepflasterte: Hier wächst kein Gras.
const PLOT := Rect2(24.9, -5.4, 20.6, 65.0)

## Eigener Wagen und die Stelle neben der Fahrertür.
const CAR := Vector3(31.75, 0, BAYS_NORTH + BAY / 2)
const CAR_SPOT := Vector3(31.4, 0, BAYS_NORTH - 0.05)
const CAR_YAW := 0.32
const MEN_LOCKER := Vector3(29.6, FLOOR, 11.35)
const WOMEN_LOCKER := Vector3(36.6, FLOOR, -4.25)
const CLOCK := Vector3(32.7, FLOOR, -4.2)
## Davor steht man an der Pinnwand im Flur.
const PINBOARD := Vector3(HALLWAY_EAST - 0.8, FLOOR, 9.4)
## Gleich hinter der Tür im Lager.
const HALL_SPOT := Vector3(22.6, 0, HALL_DOOR)

## Stehplätze der Kantine sind an diesen Tischen (siehe Rooms._canteen).
const CANTEEN_TABLES: Array[Vector3] = [Vector3(35.9, FLOOR, 13.4), Vector3(38.4, FLOOR, 13.4), Vector3(35.9, FLOOR, 15.2), Vector3(38.4, FLOOR, 11.6)]
## Weg des Personals von dort ins Lager.
const CREW_WAY: Array[Vector3] = [Vector3(37.0, FLOOR, 12.0), Vector3(34.6, FLOOR, 12.2), Vector3(32.7, FLOOR, 12.4), Vector3(32.5, FLOOR, -3.7),
		Vector3(STAIR_TOP + 0.1, FLOOR, -3.9), Vector3(STAIR_FOOT - 0.1, 0, -3.95), Vector3(24.6, 0, HALL_DOOR), HALL_SPOT]

## Wo die Ersten am Morgen loslaufen: kurz vor der Treppe, an der Stempeluhr, im Flur.
const CREW_START: Array[Vector3] = [Vector3(31.0, FLOOR, -3.7), Vector3(32.4, FLOOR, -1.0), Vector3(32.9, FLOOR, 4.5)]

static var _glass: StandardMaterial3D

static var _plaster := {}

var front: SwingDoor
var hall_door: SwingDoor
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
var _lockers: Array[Node3D] = []
var _hand: Node3D


func _init(game: Game) -> void:
	name = "Entrance"
	_game = game


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_inside.name = "Inside"
	add_child(_inside)
	_build_ground()
	_build_shell()
	_build_stairs()
	_build_doors()
	_build_house()
	_build_cars()
	_build_shield()
	Rooms.new(self).furnish()
	_build_lamps()
	upper.name = "Upper"
	add_child(upper)
	Office.new(self).build()
	_canteen = _hum(&"canteen", Vector3(37.0, FLOOR + 1.5, 13.0), Balance.CANTEEN_LEVEL.x)
	_hum(&"office", Vector3(28.0, Office.FLOOR + 1.5, 5.0))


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


## Ist man hier unter Dach? Der Bürotrakt zählt nicht, dort kommt man nicht hinein.
static func covers(at: Vector3) -> bool:
	return Office.covers(at) or at.y < ROOF and at.x > WEST - 0.1 and at.x < EAST + 0.1 and at.z > NORTH - 0.1 and at.z < SOUTH + 0.1 \
			and not (at.x < HALLWAY_WEST and at.z > BLOCK_SOUTH) \
			or at.y < ROOF and FOYER.grow(0.1).has_point(Vector2(at.x, at.z))


## Vom Personal genommener Weg aus dem Eingang bis hinter die Tür im Lager.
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


## Zur Tür im Lager, um den Reinigungsplatz herum: Dort steht die Scheuersaugmaschine im Weg.
static func _past_cleaning(from: Vector3) -> Vector3:
	var area := Hall.CLEANING_AREA
	var north := area.position.y
	if from.z <= north:
		return HALL_SPOT
	var crossing := lerpf(from.x, HALL_SPOT.x, (from.z - north) / (from.z - HALL_SPOT.z))
	if crossing < area.position.x - 0.4:
		return HALL_SPOT
	var beside := area.position.x - 0.6
	return Vector3(beside, 0, from.z if from.x > area.position.x and from.z < area.end.y + 0.8 else north - 0.6)


## Der nächste Punkt auf dem Fußweg durch die Türen: kurz hinter der nächsten Tür oder das Ziel selbst.
static func route(from: Vector3, to: Vector3) -> Vector3:
	var here := _zone(from)
	var there := _zone(to)
	if here == &"draussen":
		# Über die Treppe: von oben erst zum Fuß, von unten erst zum Fuß und dann aufs Podest.
		var foot := Vector3(LANDING.get_center().x, 0, STEPS_END + 0.5)
		if here == there:
			return foot if from.y > 0.3 else to
		if LANDING.has_point(Vector2(from.x, from.z)):
			return Vector3(HALLWAY_WEST + 0.7 if absf(from.z - FRONT_DOOR) < 0.35 else LANDING.get_center().x, FLOOR, FRONT_DOOR)
		if from.y > 0.05 or Vector2(from.x - foot.x, from.z - foot.z).length() < 1.0:
			return Vector3(foot.x, FLOOR, FRONT_DOOR)
		return foot
	if here == &"buero":
		var on_stairs := from.z < STORE_NORTH + 0.1 and from.x > Office.STAIR_TOP - 0.6
		if here == there:
			return Office.LANDING if on_stairs else to
		if on_stairs:
			return Vector3(HALLWAY_WEST + 0.7, FLOOR, Office.DOOR)
		return Vector3(Office.STAIR_TOP - 0.2, Office.FLOOR, Office.DOOR) if from.z < STORE_NORTH + 0.4 and from.x < Office.STAIR_TOP else Office.LANDING
	if here == there:
		return to
	# Alles hängt am Flur, nur das Lager liegt hinter dem Abgang.
	if here == &"lager":
		# Wer schräg davor steht, geht erst gerade vor die Tür, sonst endet er am Rahmen.
		return Vector3(WEST + 0.9, 0, HALL_DOOR) if absf(from.z - HALL_DOOR) < 0.35 else _past_cleaning(from)
	if here == &"abgang":
		if there == &"lager":
			return Vector3(WEST - 1.2 if absf(from.z - HALL_DOOR) < 0.35 or from.x > STAIR_FOOT else WEST + 1.4, 0, HALL_DOOR)
		return Vector3(HALLWAY_WEST + 0.6, FLOOR, HALL_DOOR)
	if here != &"flur":
		var before := _threshold(here, 0.7)
		return before if absf(from.z - before.z) > 0.3 else _threshold(here, -0.7)
	var door := Vector3(HALLWAY_WEST - 0.8, FLOOR, FRONT_DOOR)
	if there in [&"lager", &"abgang"]:
		door = Vector3(STAIR_TOP + 0.4, FLOOR, HALL_DOOR)
	elif there != &"draussen":
		door = _threshold(there, 0.7)
	# Erst im Flur bis vor die Tür, sonst zeigt der Pfeil schräg durch die Wand.
	if absf(from.z - door.z) > 0.7:
		return Vector3(clampf(door.x, HALLWAY_WEST + 0.8, HALLWAY_EAST - 0.8), FLOOR, door.z)
	return door


## Ein Punkt an der Tür eines Raums, inward Meter weit im Raum.
static func _threshold(room: StringName, inward: float) -> Vector3:
	var lower := {&"buero": Office.DOOR, &"herren": MEN_DOOR, &"lagerraum": STORE_DOOR}
	if room in lower:
		return Vector3(HALLWAY_WEST - inward, FLOOR, lower[room])
	var upper := {&"damen": WOMEN_DOOR, &"wc": TOILET_DOOR, &"vorrat": LARDER_DOOR, &"kueche": KITCHEN_DOOR, &"kantine": CANTEEN_DOOR}
	return Vector3(HALLWAY_EAST + inward, FLOOR, upper[room])


static func _zone(at: Vector3) -> StringName:
	if not covers(at):
		return &"lager" if at.x < WEST and at.x > Hall.WEST and at.z > Hall.NORTH and at.z < 60.0 else &"draussen"
	if at.z > SOUTH:
		return &"flur"
	if at.x > HALLWAY_EAST:
		if at.z < WOMEN_SOUTH:
			return &"damen"
		if at.z < TOILET_SOUTH:
			return &"wc"
		if at.z < LARDER_SOUTH:
			return &"vorrat"
		return &"kueche" if at.z < COUNTER else &"kantine"
	if at.x > HALLWAY_WEST:
		return &"flur"
	# Zum Büro gehört auch seine Treppe.
	if at.y > CEILING or at.z > PASSAGE_SOUTH and at.z < STORE_NORTH:
		return &"buero"
	if at.z < PASSAGE_SOUTH:
		return &"abgang"
	return &"lagerraum" if at.z < MEN_NORTH else &"herren"


## Flächen, auf die es nicht regnet: x/z von, x/z bis.
static func roofs() -> Array[Vector4]:
	return [Vector4(WEST, NORTH - 0.3, EAST + 0.3, SOUTH), Vector4(FOYER.position.x, SOUTH, EAST + 0.3, FOYER.end.y), Vector4(HOUSE.position.x, FOYER.end.y, EAST + 0.3, HOUSE.end.y)]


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
	var at := get_viewport().get_camera_3d().global_position
	var open := _game.hall.openness()
	for node in _fading:
		node.transparency = open
		node.visible = open < 0.99
	# Drinnen nur zeichnen, was man sehen kann: aus der Nähe, von oben oder durch die offene Tür.
	var near := Rect2(WEST, NORTH, EAST - WEST, WING.end.y - NORTH).grow(26.0).has_point(Vector2(at.x, at.z))
	if open == 0.0 and _game.hall.floor_rect().has_point(Vector2(at.x, at.z)):
		near = hall_door.openness() > 0.0
	_inside.visible = near or open > 0.0 and at.y < 70.0 or _game.warm_up
	var lit := _inside.visible and (at.y < CEILING + 4.0 or open > 0.0)
	# Das Büro sieht man auch aus der Halle durch seine Scheiben.
	upper.visible = open < 0.99
	var office := upper.visible and Vector2(at.x - 28.0, at.z - 5.0).length() < 40.0
	for lamp in _lamps:
		lamp.visible = office if lamp.position.y > ROOF else lit


# --- Gelände ------------------------------------------------------------------------------------


func _build_ground() -> void:
	var asphalt := Geo.asphalt()
	var concrete := Geo.textured("concrete", Color(0.7, 0.7, 0.68), 0.3, 1.0, 0.0, true)
	var paving := Geo.textured("concrete", Color(0.58, 0.57, 0.54), 0.9, 1.0, 0.0, true)
	var line := Geo.material(Color(0.8, 0.8, 0.77), 0.8)
	var geo := Geo.new()
	var end := Grounds.RING_SOUTH - Grounds.ROAD_WIDTH / 2
	var south := BAYS_NORTH + BAYS * BAY
	geo.box(asphalt, Vector3(LANE.y - LANE.x, 0.02, end - 18.0 + 0.1), Vector3((LANE.x + LANE.y) / 2, -0.012, (end + 18.0) / 2))
	geo.box(asphalt, Vector3(BAYS_EAST - LANE.y, 0.02, south - BAYS_NORTH + 0.2), Vector3((BAYS_EAST + LANE.y) / 2, -0.012, (south + BAYS_NORTH) / 2))
	for i in BAYS + 1:
		geo.box(line, Vector3(4.6, 0.004, 0.1), Vector3(BAYS_EAST - 2.45, 0.001, BAYS_NORTH + i * BAY))
	# Gehweg von den Buchten zur Treppe und um das Haus
	geo.box(paving, Vector3(FOYER.position.x - LANE.x, 0.05, BAYS_NORTH - BLOCK_SOUTH), Vector3((FOYER.position.x + LANE.x) / 2, -0.005, (BAYS_NORTH + BLOCK_SOUTH) / 2))
	geo.box(paving, Vector3(HOUSE.position.x - FOYER.position.x, 0.05, BAYS_NORTH - FOYER.end.y), Vector3((HOUSE.position.x + FOYER.position.x) / 2, -0.005, (BAYS_NORTH + FOYER.end.y) / 2))
	geo.box(paving, Vector3(1.4, 0.05, HOUSE.end.y - NORTH + 1.4), Vector3(HOUSE.end.x + 0.6, -0.006, (HOUSE.end.y + NORTH) / 2 + 0.3))
	for z: float in [south + 0.15]:
		geo.box(concrete, Vector3(BAYS_EAST - LANE.y, 0.14, 0.2), Vector3((BAYS_EAST + LANE.y) / 2, 0.04, z))
	geo.box(concrete, Vector3(0.2, 0.14, end - south), Vector3(LANE.y + 0.1, 0.04, (end + south) / 2))
	geo.box(concrete, Vector3(0.2, 0.14, end - 53.5), Vector3(LANE.x - 0.1, 0.04, (end + 53.5) / 2))
	# Anfahrschutz am Kopf der Buchten
	for i in BAYS:
		var at := Vector3(BAYS_EAST - 0.25, 0.06, BAYS_NORTH + (i + 0.5) * BAY)
		geo.box(concrete, Vector3(0.16, 0.11, 1.7), at, Vector3.ZERO, 0.03)
	var node := geo.instance(self, "Ground")
	node.layers = Layers.OUTDOOR
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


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
	return [[0.85, plinth], [1.05, Geo.paint(Site.color("wall"))], [ROOF + 0.25, panel]]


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
	var tiled := [[FLOOR + 1.6, tiles], [CEILING, plaster(false)]]
	var inner := Wall.new()
	var sill := FLOOR + 0.9
	var lintel := FLOOR + 2.2
	var hallway_west := [_door_hole(Office.DOOR), _door_hole(STORE_DOOR), _door_hole(MEN_DOOR), _door_hole(FRONT_DOOR, 1.1), [NORTH, PASSAGE_SOUTH, 0.0, CEILING]]
	var hallway_east := [_door_hole(WOMEN_DOOR), _door_hole(TOILET_DOOR), _door_hole(LARDER_DOOR), _door_hole(KITCHEN_DOOR),
			[CANTEEN_DOOR - 1.0, CANTEEN_DOOR + 1.0, FLOOR, FLOOR + 2.3]]
	var windows_east := [[-3.6, -1.4, FLOOR + 1.6, lintel], [6.2, 8.4, sill, lintel], [9.9, 12.4, sill, lintel], [13.2, 15.7, sill, lintel]]
	var windows_north := [[35.4, 38.6, FLOOR + 1.88, FLOOR + 2.4]]
	# Innenwände: Achse, von/bis, Öffnungen
	inner.add(painted, false, Vector2(NORTH, SOUTH), HALLWAY_WEST, 0.14, 0.0, hallway_west)
	inner.add(painted, false, Vector2(NORTH, SOUTH), HALLWAY_EAST, 0.14, FLOOR, hallway_east)
	for z: float in [PASSAGE_SOUTH, STORE_NORTH, MEN_NORTH]:
		inner.add(painted, true, Vector2(WEST, HALLWAY_WEST), z, 0.12, 0.0)
	for z: float in [WOMEN_SOUTH, TOILET_SOUTH, LARDER_SOUTH]:
		inner.add(tiled if z in [TOILET_SOUTH, WOMEN_SOUTH] else painted, true, Vector2(HALLWAY_EAST, EAST), z, 0.12, FLOOR)
	# Zwischen Küche und Kantine: links Platz für die Automaten, eine Tür, rechts die Ausgabe über der Theke
	inner.add(painted, true, Vector2(HALLWAY_EAST, EAST), COUNTER, 0.12, FLOOR, [_door_hole(SERVING_DOOR, 0.9), [SERVING.x, SERVING.y, FLOOR + 1.0, FLOOR + 2.1]])
	# Innenschale der Außenwände
	inner.add(painted, false, Vector2(NORTH, BLOCK_SOUTH), WEST + 0.07, 0.14, 0.0, [_door_hole(HALL_DOOR, DOOR_WIDTH + 0.1, 0.0)])
	inner.add(painted, true, Vector2(WEST, EAST), NORTH + 0.05, 0.1, 0.0, windows_north)
	inner.add(painted, true, Vector2(WEST, HALLWAY_WEST), BLOCK_SOUTH - 0.05, 0.1, 0.0)
	inner.add(painted, false, Vector2(NORTH, SOUTH), EAST - 0.05, 0.1, FLOOR, windows_east)
	inner.add(painted, true, Vector2(HALLWAY_EAST, EAST), SOUTH - 0.05, 0.1, FLOOR)
	var low := inner.low.instance(_inside, "WallsLow")
	low.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	low.layers = Layers.INDOOR
	_fade(inner.high.instance(_inside, "WallsHigh"), Layers.INDOOR)

	var skin := _skin()
	var outer := Wall.new()
	outer.add(skin, true, Vector2(WEST, EAST + 0.1), NORTH - 0.05, 0.1, 0.0, windows_north)
	outer.add(skin, false, Vector2(NORTH - 0.1, SOUTH), EAST + 0.05, 0.1, 0.0, windows_east)
	outer.add(skin, true, Vector2(WEST, HALLWAY_WEST), BLOCK_SOUTH + 0.05, 0.1, 0.0)
	outer.add(skin, false, Vector2(BLOCK_SOUTH + 0.1, SOUTH), HALLWAY_WEST - 0.1, 0.06, 0.0, [_door_hole(FRONT_DOOR, 1.1)])
	var frame := Geo.material(Color(0.16, 0.17, 0.18), 0.4, 0.6)
	var bright := Geo.material(Color(0.86, 0.87, 0.86), 0.5)
	for part: Array in [[windows_east, false, EAST], [windows_north, true, NORTH]]:
		for hole: Array in part[0]:
			_window(outer, frame, bright, hole, part[1], part[2])
	var outside := outer.low.instance(self, "SkinLow")
	outside.layers = Layers.OUTDOOR
	_fade(outer.high.instance(self, "SkinHigh"), Layers.OUTDOOR)

	_build_floors()
	_block(false, Vector2(NORTH, SOUTH), HALLWAY_WEST, hallway_west)
	_block(false, Vector2(NORTH, SOUTH), HALLWAY_EAST, hallway_east)
	for z: float in [PASSAGE_SOUTH, STORE_NORTH, MEN_NORTH, BLOCK_SOUTH]:
		_block(true, Vector2(WEST, HALLWAY_WEST), z)
	for z: float in [WOMEN_SOUTH, TOILET_SOUTH, LARDER_SOUTH, SOUTH]:
		_block(true, Vector2(HALLWAY_EAST, EAST), z)
	_block(true, Vector2(HALLWAY_EAST, EAST), COUNTER, [_door_hole(SERVING_DOOR, 0.9)])
	_block(true, Vector2(WEST, EAST), NORTH)
	_block(false, Vector2(NORTH, SOUTH), EAST)
	for area in _slabs():
		_solid(Vector3(area.size.x, ROOF - CEILING, area.size.y), Vector3(area.get_center().x, (ROOF + CEILING) / 2, area.get_center().y))
	_solid(Vector3(EAST - HALLWAY_WEST, ROOF - CEILING, FOYER.end.y - BLOCK_SOUTH), Vector3((EAST + HALLWAY_WEST) / 2, (ROOF + CEILING) / 2, (FOYER.end.y + BLOCK_SOUTH) / 2))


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
	outer.high.box(clear_glass(), size.call(wide, tall, 0.012), put.call(middle, y))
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
		[vinyl, HALLWAY_WEST, HALLWAY_EAST, NORTH, SOUTH], [vinyl, STAIR_TOP, HALLWAY_WEST, NORTH, PASSAGE_SOUTH],
		[gray, WEST, HALLWAY_WEST, PASSAGE_SOUTH, MEN_NORTH], [tiles, WEST, HALLWAY_WEST, MEN_NORTH, BLOCK_SOUTH],
		[tiles, HALLWAY_EAST, EAST, NORTH, TOILET_SOUTH], [gray, HALLWAY_EAST, EAST, TOILET_SOUTH, LARDER_SOUTH],
		[tiles, HALLWAY_EAST, EAST, LARDER_SOUTH, COUNTER], [warm, HALLWAY_EAST, EAST, COUNTER, SOUTH],
		[_covering(Color(0.46, 0.44, 0.4), 0.5), FOYER.position.x, FOYER.end.x, FOYER.position.y, FOYER.end.y],
		[Geo.textured("floor", Color(0.3, 0.34, 0.38), 0.8, 1.0, 0.0, true), WING.position.x, WING.end.x, WING.position.y, WING.end.y],
	]:
		var size := Vector3(room[2] - room[1], FLOOR, room[4] - room[3])
		var at := Vector3((room[1] + room[2]) / 2, FLOOR / 2, (room[3] + room[4]) / 2)
		geo.box(room[0], size, at)
		_solid(size, at)
	geo.box(gray, Vector3(STAIR_TOP - WEST + 0.4, 0.06, PASSAGE_SOUTH - NORTH), Vector3((STAIR_TOP + WEST - 0.4) / 2, -0.022, (NORTH + PASSAGE_SOUTH) / 2))
	# Laufspur: In der Mitte ist der Belag stumpf und dunkel getreten.
	var worn := Rooms.stain(Color(0.1, 0.09, 0.08), 0.5)
	for spot: Array in [[32.7, 13.0, 1.3, 5.0], [32.7, 8.0, 1.2, 7.0], [32.7, 2.0, 1.2, 8.0], [32.6, -3.6, 1.6, 2.6], [31.0, -3.8, 1.8, 1.4], [35.4, 12.6, 3.2, 1.6], [30.2, 10.7, 2.4, 1.3]]:
		geo.sheet(worn, Vector2(spot[2], spot[3]), Vector3(spot[0], FLOOR + 0.004, spot[1]), Vector3(-90, 0, 0))
	for z: float in [CANTEEN_DOOR]:
		geo.box(Geo.material(Color(0.6, 0.62, 0.64), 0.35, 0.8), Vector3(0.16, 0.008, 2.0), Vector3(HALLWAY_EAST, FLOOR + 0.002, z))
	var floors := geo.instance(_inside, "Floors")
	floors.layers = Layers.INDOOR
	floors.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Rasterdecke, von oben das Kiesdach
	var ceiling := Geo.new()
	var board := Rooms.tiles(Color(0.86, 0.86, 0.83), 1.6)
	var roof := Geo.new()
	var gravel := Geo.textured("concrete", Color(0.5, 0.49, 0.46), 1.4, 1.0, 0.0, true)
	var metal := Geo.material(Color(0.62, 0.64, 0.66), 0.4, 0.6)
	for area: Rect2 in _slabs() + [Rect2(HALLWAY_WEST, BLOCK_SOUTH, EAST - HALLWAY_WEST, FOYER.end.y - BLOCK_SOUTH), Rect2(HOUSE.position.x, FOYER.end.y, HOUSE.size.x, HOUSE.end.y - FOYER.end.y)]:
		var size := Vector3(area.size.x, 0.08, area.size.y)
		var at := Vector3(area.get_center().x, 0, area.get_center().y)
		ceiling.box(board, size, at + Vector3.UP * (CEILING + 0.04))
		roof.box(gravel, size, at + Vector3.UP * (ROOF - 0.04))
	for x in 2:
		var at := Vector3(34.0 + x * 3.6, ROOF, 1.0 + x * 7.0)
		roof.box(metal, Vector3(1.4, 0.7, 1.0), at + Vector3.UP * 0.4, Vector3.ZERO, 0.04)
		roof.cylinder(metal, 0.16, 0.5, at + Vector3(0, 0.25, 1.6))
	_fade(ceiling.instance(_inside, "Ceiling"), Layers.INDOOR)
	_fade(roof.instance(self, "Roof"), Layers.OUTDOOR)


## Decke zwischen unten und oben, mit der Öffnung für die Bürotreppe.
func _slabs() -> Array[Rect2]:
	return [Rect2(WEST, NORTH, EAST - WEST, PASSAGE_SOUTH - NORTH), Rect2(WEST, STORE_NORTH, EAST - WEST, BLOCK_SOUTH - STORE_NORTH),
			Rect2(Office.HEADROOM, PASSAGE_SOUTH, EAST - Office.HEADROOM, STORE_NORTH - PASSAGE_SOUTH)]


func _fade(node: GeometryInstance3D, layer: int) -> void:
	node.layers = layer
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fading.append(node)


# --- Treppen ------------------------------------------------------------------------------------


func _build_stairs() -> void:
	var stone := Geo.textured("concrete", Color(0.72, 0.72, 0.7), 0.5, 1.0, 0.0, true)
	var yellow := Geo.paint(Color(1.0, 0.72, 0.03))
	var steel := Geo.material(Color(0.55, 0.57, 0.6), 0.35, 0.8)
	const STEPS := 6
	var inside := Geo.new()
	var run := (STAIR_TOP - STAIR_FOOT) / STEPS
	var wide := PASSAGE_SOUTH - NORTH - 0.16
	var middle := (PASSAGE_SOUTH + NORTH) / 2
	for i in STEPS:
		var tall := FLOOR * (i + 1) / STEPS - 0.002
		var x := STAIR_FOOT + (i + 0.5) * run
		inside.box(stone, Vector3(run, tall, wide), Vector3(x, tall / 2, middle))
		inside.box(yellow, Vector3(0.05, 0.004, wide), Vector3(x - run / 2 + 0.03, tall + 0.001, middle))
	_ramp(Vector3(STAIR_TOP, FLOOR, middle), Vector3(STAIR_FOOT, 0, middle), wide)
	_rail(inside, steel, Vector3(STAIR_TOP + 0.6, FLOOR, PASSAGE_SOUTH - 0.12), Vector3(STAIR_TOP, FLOOR, PASSAGE_SOUTH - 0.12), Vector3(STAIR_FOOT, 0, PASSAGE_SOUTH - 0.12))
	inside.instance(_inside, "InnerStairs").layers = Layers.INDOOR

	var outside := Geo.new()
	var grate := Geo.textured("concrete", Color(0.66, 0.66, 0.64), 0.7, 1.0, 0.0, true)
	outside.box(grate, Vector3(LANDING.size.x + 0.1, FLOOR, LANDING.size.y), Vector3(LANDING.get_center().x + 0.05, FLOOR / 2 - 0.001, LANDING.get_center().y))
	_solid(Vector3(LANDING.size.x + 0.1, FLOOR, LANDING.size.y), Vector3(LANDING.get_center().x + 0.05, FLOOR / 2, LANDING.get_center().y))
	run = (STEPS_END - LANDING.end.y) / STEPS
	for i in STEPS:
		var tall := FLOOR * (STEPS - i - 1) / STEPS + 0.002
		var z := LANDING.end.y + (i + 0.5) * run
		if tall > 0.01:
			outside.box(stone, Vector3(LANDING.size.x, tall, run), Vector3(LANDING.get_center().x, tall / 2, z))
			outside.box(yellow, Vector3(LANDING.size.x, 0.004, 0.05), Vector3(LANDING.get_center().x, tall + 0.001, z + run / 2 - 0.03))
	_ramp(Vector3(LANDING.get_center().x, FLOOR, LANDING.end.y), Vector3(LANDING.get_center().x, 0, STEPS_END), LANDING.size.x)
	for x: float in [LANDING.position.x + 0.05, LANDING.end.x - 0.05]:
		_rail(outside, steel, Vector3(x, FLOOR, LANDING.position.y + 0.05 if x < 30.0 else FRONT_DOOR + 0.9), Vector3(x, FLOOR, LANDING.end.y), Vector3(x, 0, STEPS_END - 0.2))
	# Abstreifgitter, Vordach mit Lampe, Hausnummer
	outside.box(Geo.material(Color(0.08, 0.08, 0.085), 0.8), Vector3(0.8, 0.012, 1.0), Vector3(30.85, FLOOR + 0.004, FRONT_DOOR))
	outside.instance(self, "OuterStairs").layers = Layers.OUTDOOR
	var cover := Geo.new()
	var dark := Geo.material(Color(0.16, 0.17, 0.18), 0.4, 0.6)
	var glow := Geo.material(Color(1.0, 0.9, 0.7), 0.4, 0.0, 2.5)
	cover.box(dark, Vector3(1.75, 0.08, 2.3), Vector3(30.5, FLOOR + 2.55, FRONT_DOOR), Vector3.ZERO, 0.015)
	cover.box(glow, Vector3(0.12, 0.02, 0.9), Vector3(31.0, FLOOR + 2.5, FRONT_DOOR))
	for z: float in [-1.0, 1.0]:
		cover.rod(dark, 0.018, Vector3(29.8, FLOOR + 2.55, FRONT_DOOR + z), Vector3(31.4, FLOOR + 3.0, FRONT_DOOR + z), 6)
	cover.box(Geo.paint(Site.color("sign")), Vector3(0.03, 0.42, 1.7), Vector3(31.35, FLOOR + 2.36, FRONT_DOOR - 0.02))
	_fade(cover.instance(self, "Cover"), Layers.OUTDOOR)
	var label := Geo.sign_text(self, "EINGANG", Vector3(31.33, FLOOR + 2.36, FRONT_DOOR - 0.02), Lettering.GATE, Color.WHITE, -90.0)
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
		var angle := atan2(-way.y, way.z)
		normal = Vector3(0, cos(angle), sin(angle))
		_solid(Vector3(wide, 0.3, way.length()), middle - normal * 0.15, 0.0, angle)


func _rail(geo: Geo, steel: Material, start: Vector3, top: Vector3, foot: Vector3) -> void:
	for y: float in [0.5, 0.95]:
		geo.rod(steel, 0.022, start + Vector3.UP * y, top + Vector3.UP * y, 10)
		geo.rod(steel, 0.022, top + Vector3.UP * y, foot + Vector3.UP * y, 10)
	for at: Vector3 in [start, top, (top + foot) / 2, foot]:
		geo.rod(steel, 0.022, at, at + Vector3.UP * 0.95, 10)
	for part: Array in [[start, top], [top, foot]]:
		var way: Vector3 = part[1] - part[0]
		var middle: Vector3 = (part[0] + part[1]) / 2
		_solid(Vector3(maxf(absf(way.x), 0.05), 1.0 + absf(way.y), maxf(absf(way.z), 0.05)), middle + Vector3.UP * 0.5)


# --- Türen --------------------------------------------------------------------------------------


func _build_doors() -> void:
	# +Z der Tür zeigt zu dem, der hineinwill.
	front = _door(Vector3(HALLWAY_WEST, FLOOR, FRONT_DOOR), -90.0, 1.1, SwingDoor.Kind.GLASS)
	front.by_hand = true
	hall_door = _door(Vector3(WEST - 0.1, 0, HALL_DOOR), 90.0, DOOR_WIDTH + 0.1, SwingDoor.Kind.STEEL)
	hall_door.for_crew = true
	_door(Vector3(HALLWAY_WEST, FLOOR, Office.DOOR), 90.0)
	_door(Vector3(HALLWAY_WEST, FLOOR, MEN_DOOR), 90.0)
	_door(Vector3(HALLWAY_WEST, FLOOR, STORE_DOOR), 90.0)
	for z: float in [WOMEN_DOOR, TOILET_DOOR, LARDER_DOOR, KITCHEN_DOOR]:
		_door(Vector3(HALLWAY_EAST, FLOOR, z), -90.0)
	_door(Vector3(SERVING_DOOR, FLOOR, COUNTER), 0.0, 0.9)
	# Zum Bürotrakt: zwei Glasflügel, die zu bleiben
	for side: float in [-1.0, 1.0]:
		var leaf := _door(Vector3(OFFICE_DOOR + side * 0.375, FLOOR, FOYER.end.y), 180.0 if side > 0.0 else 0.0, 0.75, SwingDoor.Kind.GLASS)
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
	var show := [[FOYER.position.y + 0.9, FOYER.end.y - 0.35, FLOOR + 0.35, lintel]]
	var show_south := [[FOYER.position.x + 0.35, HOUSE.position.x - 0.35, FLOOR + 0.35, lintel]]
	# Fensterreihe zum Parkplatz: vorn sieht man in den Empfang, dahinter in Büros
	var row := []
	for i in 7:
		var from := WING.position.y + 1.0 + i * 3.2
		row.append([from, from + 2.2, sill, lintel])
	var east := []
	for i in 6:
		var from := HOUSE.position.y + 4.6 + i * 3.6
		east.append([from, from + 2.2, sill, lintel])
	outer.add(_skin(), false, Vector2(SOUTH, FOYER.end.y + 0.1), FOYER.position.x - 0.1, 0.06, 0.0, show)
	outer.add(_skin(), true, Vector2(FOYER.position.x - 0.13, HOUSE.position.x), FOYER.end.y + 0.05, 0.1, 0.0, show_south)
	outer.add(_skin(), false, Vector2(FOYER.end.y, HOUSE.end.y + 0.1), HOUSE.position.x - 0.05, 0.1, 0.0, row)
	outer.add(_skin(), true, Vector2(HOUSE.position.x - 0.1, EAST + 0.1), HOUSE.end.y + 0.05, 0.1, 0.0)
	outer.add(_skin(), false, Vector2(SOUTH, HOUSE.end.y), EAST + 0.05, 0.1, 0.0, east)
	_window(outer, dark, bright, show[0], false, FOYER.position.x - 0.07, -1.0)
	_window(outer, dark, bright, show_south[0], true, FOYER.end.y, 1.0)
	var lit := Site.lit_pane(lintel + 0.3, FLOOR, 5.0, false)
	for hole: Array in row + east:
		var west: bool = hole in row
		_window(outer, dark, bright, hole, false, HOUSE.position.x if west else EAST, -1.0 if west else 1.0)
		if hole[0] > WING.end.y or not west:
			outer.high.box(lit, Vector3(0.02, lintel - sill, 2.2), Vector3(HOUSE.position.x + 0.1 if west else EAST - 0.1, (sill + lintel) / 2, hole[0] + 1.1))
	outer.high.box(Geo.paint(Site.color("sign")), Vector3(0.1, 0.62, 4.6), Vector3(HOUSE.position.x - 0.16, ROOF - 0.12, 34.0), Vector3.ZERO, 0.02)
	outer.high.box(steel, Vector3(0.9, 0.6, 0.9), Vector3(37.4, ROOF + 0.35, 31.0), Vector3.ZERO, 0.03)
	# Von oben gesehen bleibt über dem, was man nicht betritt, ein Deckel.
	var lid := Geo.textured("concrete", Color(0.5, 0.49, 0.46), 1.4, 1.0, 0.0, true)
	for area: Rect2 in [Rect2(HOUSE.position.x, WING.end.y, HOUSE.size.x, HOUSE.end.y - WING.end.y), Rect2(FOYER.end.x, SOUTH, EAST - FOYER.end.x, FOYER.size.y)]:
		outer.low.box(lid, Vector3(area.size.x, 0.04, area.size.y), Vector3(area.get_center().x, CUT - 0.03, area.get_center().y))
	var low := outer.low.instance(self, "HouseLow")
	low.layers = Layers.OUTDOOR
	_fade(outer.high.instance(self, "HouseHigh"), Layers.OUTDOOR)
	_fade(Geo.sign_text(self, "NORDHUB", Vector3(HOUSE.position.x - 0.215, ROOF - 0.12, 34.0), Lettering.HALL, Color.WHITE, -90.0), Layers.OUTDOOR)

	# Innen: Foyer, dahinter der Empfang des Bürotrakts
	var painted := [[CEILING, plaster(true)]]
	var plain := [[CEILING, plaster(false)]]
	var inner := Wall.new()
	var glass_door := [_door_hole(OFFICE_DOOR, 1.5)]
	inner.add(painted, false, Vector2(SOUTH, FOYER.end.y), FOYER.position.x, 0.14, 0.0, show)
	inner.add(painted, true, Vector2(FOYER.position.x, FOYER.end.x), FOYER.end.y - 0.05, 0.1, FLOOR, show_south + glass_door)
	inner.add(painted, false, Vector2(SOUTH, FOYER.end.y), FOYER.end.x, 0.12, FLOOR)
	inner.add(painted, true, Vector2(HALLWAY_EAST, FOYER.end.x), SOUTH + 0.06, 0.1, FLOOR)
	# Sturz über dem Durchgang zum Flur
	inner.add(plain, true, Vector2(HALLWAY_WEST, HALLWAY_EAST), SOUTH, 0.14, FLOOR + 2.45)
	inner.add(plain, true, Vector2(WING.position.x, WING.end.x), WING.position.y + 0.05, 0.1, FLOOR, glass_door)
	inner.add(plain, true, Vector2(WING.position.x, WING.end.x), WING.end.y, 0.1, FLOOR)
	inner.add(plain, false, Vector2(WING.position.y, WING.end.y), WING.position.x + 0.05, 0.1, FLOOR, row.filter(func(hole: Array) -> bool: return hole[1] < WING.end.y))
	inner.add(plain, false, Vector2(WING.position.y, WING.end.y), WING.end.x - 0.05, 0.1, FLOOR, east.filter(func(hole: Array) -> bool: return hole[0] > WING.position.y and hole[1] < WING.end.y))
	var walls := inner.low.instance(_inside, "FoyerLow")
	walls.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	walls.layers = Layers.INDOOR
	_fade(inner.high.instance(_inside, "FoyerHigh"), Layers.INDOOR)
	_block(false, Vector2(SOUTH, FOYER.end.y), FOYER.position.x)
	_block(true, Vector2(FOYER.position.x, FOYER.end.x), FOYER.end.y, glass_door)
	_block(false, Vector2(SOUTH, FOYER.end.y), FOYER.end.x)
	# Der Rest ist nicht begehbar.
	_solid(Vector3(HOUSE.size.x, ROOF, HOUSE.end.y - WING.position.y - 0.5), Vector3(HOUSE.get_center().x, ROOF / 2, (HOUSE.end.y + WING.position.y + 0.5) / 2))
	_solid(Vector3(EAST - FOYER.end.x, ROOF, FOYER.size.y), Vector3((EAST + FOYER.end.x) / 2, ROOF / 2, FOYER.get_center().y))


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
		parked.position = Vector3(CAR.x + 0.1 * (entry[0] - 3), 0, CAR.z + entry[0] * BAY + 0.08)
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
	for i in 4:
		var length := (SOUTH - NORTH) / 4
		var z := NORTH + (i + 0.5) * length
		geo.box(mat, Vector3(0.1, ROOF, length + 0.02), Vector3(EAST + 0.02, ROOF / 2, z))
		geo.box(mat, Vector3(EAST - HALLWAY_WEST, 0.1, length + 0.02), Vector3((EAST + HALLWAY_WEST) / 2, ROOF, z))
		if z < BLOCK_SOUTH:
			geo.box(mat, Vector3(HALLWAY_WEST - WEST, 0.1, length + 0.02), Vector3((WEST + HALLWAY_WEST) / 2, ROOF, z))
		else:
			geo.box(mat, Vector3(0.1, ROOF, length), Vector3(HALLWAY_WEST - 0.1, ROOF / 2, z))
	geo.box(mat, Vector3(HOUSE.size.x, ROOF, 0.1), Vector3(HOUSE.get_center().x, ROOF / 2, HOUSE.end.y + 0.02))
	geo.box(mat, Vector3(HOUSE.position.x - FOYER.position.x, ROOF, 0.1), Vector3((HOUSE.position.x + FOYER.position.x) / 2, ROOF / 2, FOYER.end.y + 0.02))
	geo.box(mat, Vector3(0.1, ROOF, FOYER.size.y), Vector3(FOYER.position.x, ROOF / 2, FOYER.get_center().y))
	geo.box(mat, Vector3(EAST - WEST, ROOF, 0.1), Vector3((EAST + WEST) / 2, ROOF / 2, NORTH - 0.02))
	geo.box(mat, Vector3(HALLWAY_WEST - WEST, ROOF, 0.1), Vector3((WEST + HALLWAY_WEST) / 2, ROOF / 2, BLOCK_SOUTH + 0.02))
	for i in 4:
		var length := (HOUSE.end.y - SOUTH) / 4
		var z := SOUTH + (i + 0.5) * length
		geo.box(mat, Vector3(0.1, ROOF, length + 0.02), Vector3(EAST + 0.02, ROOF / 2, z))
		geo.box(mat, Vector3(0.1, ROOF, length + 0.02), Vector3(HOUSE.position.x, ROOF / 2, z))
		geo.box(mat, Vector3(HOUSE.size.x, 0.1, length + 0.02), Vector3(HOUSE.get_center().x, ROOF, z))
	geo.box(mat, Vector3(HOUSE.position.x - FOYER.position.x, 0.1, FOYER.size.y), Vector3((HOUSE.position.x + FOYER.position.x) / 2, ROOF, FOYER.get_center().y))
	# Büro
	var up := Office.ROOF - ROOF
	var y := ROOF + up / 2
	geo.box(mat, Vector3(HALLWAY_WEST - WEST, 0.1, Office.SOUTH - PASSAGE_SOUTH), Vector3((WEST + HALLWAY_WEST) / 2, Office.ROOF, (Office.SOUTH + PASSAGE_SOUTH) / 2))
	geo.box(mat, Vector3(0.1, up, Office.SOUTH - PASSAGE_SOUTH), Vector3(HALLWAY_WEST + 0.02, y, (Office.SOUTH + PASSAGE_SOUTH) / 2))
	for z: float in [PASSAGE_SOUTH - 0.02, Office.SOUTH + 0.02]:
		geo.box(mat, Vector3(HALLWAY_WEST - WEST, up, 0.1), Vector3((WEST + HALLWAY_WEST) / 2, y, z))
	var shield := geo.instance(self, "SunShield")
	shield.layers = Layers.SUN_SHIELD
	shield.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY


## Deckenleuchten: Panele mit wenigen Lichtern ohne Schatten.
func _build_lamps() -> void:
	var geo := Geo.new()
	var glow := Geo.material(Color(1.0, 0.97, 0.9), 0.5, 0.0, 3.2)
	var case := Geo.material(Color(0.85, 0.86, 0.85), 0.5)
	# Mitte, Reichweite, Stärke
	for spot: Array in [
		[Vector2(32.7, 13.4), 7.0, 1.5], [Vector2(32.7, 6.5), 7.0, 1.4], [Vector2(32.7, 0.0), 7.0, 1.4], [Vector2(31.6, -3.8), 6.0, 1.3],
		[Vector2(26.6, -3.8), 5.5, 1.3], [Vector2(28.0, 8.0), 8.0, 1.9], [Vector2(28.0, 1.2), 6.5, 1.0], [Vector2(37.0, 12.8), 8.0, 2.0],
		[Vector2(37.0, 7.4), 5.5, 1.5], [Vector2(37.0, 4.0), 5.0, 0.9], [Vector2(37.0, 1.2), 5.0, 1.2], [Vector2(37.0, -2.6), 7.0, 1.6],
		[Vector2(33.6, 18.0), 6.5, 1.5], [Vector2(37.0, 22.4), 7.0, 1.7], [Vector2(37.0, 25.6), 6.0, 1.2],
	]:
		var at := Vector3(spot[0].x, CEILING, spot[0].y)
		geo.box(case, Vector3(0.64, 0.04, 1.24), at, Vector3.ZERO, 0.01)
		geo.box(glow, Vector3(0.58, 0.012, 1.18), at + Vector3.DOWN * 0.022)
		_lamp(at + Vector3.DOWN * 0.7, spot[1], spot[2])
	_fade(geo.instance(_inside, "Lamps"), Layers.INDOOR)


func _lamp(at: Vector3, reach: float, energy: float) -> void:
	var lamp := OmniLight3D.new()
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


## Offene Spindtüren, zum Zeigen beim Umziehen.
func add_locker(leaf: Node3D) -> void:
	_lockers.append(leaf)


func swing_locker(near: Vector3) -> void:
	for leaf in _lockers:
		if leaf.global_position.distance_to(near) < 3.0:
			Noises.play(self, &"locker_open", leaf.global_position)
			var tween := leaf.create_tween()
			tween.tween_property(leaf, "rotation:y", leaf.get_meta("open"), 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			tween.tween_interval(0.8)
			tween.tween_property(leaf, "rotation:y", 0.0, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
			tween.tween_callback(func() -> void: Noises.play(self, &"locker_close", leaf.global_position))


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
