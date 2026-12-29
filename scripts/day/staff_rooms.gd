class_name StaffRooms
extends RefCounted
## Richtet Flur, Vorraum, Kantine, Küche und Chefbüro ein, dazu Ladeplatz und Leergut unter dem Büro. Hilft sich mit RoomDetails.
## Tafel, Funkgerät, Pokale, Pinnwand, Stempeluhr und die Tische der Pausenplätze stehen in Office und Rooms.

const D := preload("res://scripts/day/room_details.gd")
## Die Leuchten im Chefbüro sind schmal und liegen quer.
const OFFICE_TILE := Vector2(1.3, 0.36)

var _by: RoomDetails


func _init(details: RoomDetails) -> void:
	_by = details


func furnish() -> void:
	var corridor := _by._room(&"Corridor", Entrance.CORRIDOR, Vector2(Entrance.HALLWAY, Entrance.SOUTH), _corridor)
	# Vom Lager durch die Öffnung, aus der Kantine und aus dem Vorraum
	corridor.gaps = [[Vector2(Entrance.WEST, Entrance.HALL_DOOR), Rect2(Hall.EAST - 14.0, Entrance.HALL_DOOR - 12.0, 14.5, 24.0)],
			[Vector2(Entrance.HALLWAY_EAST, Entrance.CANTEEN_DOOR), Entrance.CANTEEN], [Vector2(Entrance.WEST, Entrance.FRONT_DOOR), Entrance.PORCH],
			[Vector2(Entrance.HALLWAY, Entrance.NORTH), Rect2(Entrance.WEST, Entrance.NORTH - 9.0, Entrance.HALLWAY_WIDTH, 9.0)]]
	for door in _by._home.doors():
		if absf(door.position.x - Entrance.HALLWAY_EAST) < 0.2 or absf(door.position.x - Entrance.WEST) < 0.5 and door.position.y < 1.0:
			corridor.doors.append(door)
	var porch := _by._room(&"Porch", Entrance.PORCH, Vector2(Entrance.PORCH.position.x, Entrance.FRONT_DOOR), _porch)
	# Die Haustür ist aus Glas.
	porch.gaps = [[Vector2(Entrance.WEST, Entrance.FRONT_DOOR), Entrance.CORRIDOR.merge(Entrance.CANTEEN)], [Vector2(Entrance.PORCH.position.x, Entrance.FRONT_DOOR), Entrance.LANDING.grow(3.0)]]
	var canteen := _by._room(&"Canteen", Entrance.CANTEEN, Vector2(Entrance.SERVING_DOOR, Entrance.COUNTER), _canteen)
	var garden := Rect2(Entrance.EAST, Entrance.LARDER_SOUTH - 4.0, 10.0, 18.0)
	canteen.gaps = [[Vector2(Entrance.HALLWAY_EAST, Entrance.CANTEEN_DOOR), Entrance.CORRIDOR.merge(Entrance.PORCH)], [Vector2(Entrance.SERVING.x, Entrance.COUNTER), Entrance.KITCHEN],
			[Vector2(Entrance.EAST, Entrance.CANTEEN_DOOR), garden]]
	var kitchen := _by._room(&"Kitchen", Entrance.KITCHEN, Vector2(Entrance.HALLWAY_EAST, Entrance.KITCHEN_DOOR), _kitchen)
	kitchen.gaps = [[Vector2(Entrance.SERVING.x, Entrance.COUNTER), Entrance.CANTEEN], [Vector2(Entrance.EAST, Entrance.KITCHEN_DOOR), garden]]
	kitchen.doors.append_array(canteen.doors)
	_build_office()
	_build_below()


# --- Flur und Vorraum ---------------------------------------------------------------------------


func _hang(piece: Callable, x: float, z: float, yaw: float, y: float) -> void:
	_by._put(piece, x, z, yaw, y)


func _picture(item: String, high: float, x: float, z: float, yaw: float, y: float, frame := false) -> void:
	_by._put(OfficeParts.picture.bind(item, high, frame), x, z, yaw, y)


func _plant(x: float, z: float, kind: int, high: float) -> void:
	var place := _by._put(OfficeParts.plant.bind(kind, high), x, z, x * 90.0)
	_by._shade(place, 0.7, 0.7, 0.001)
	_by._home._solid(Vector3(0.34, 0.6, 0.34), place.origin + Vector3.UP * 0.3)


func _cooler(x: float, z: float, yaw: float) -> void:
	var place := _by._put(KitchenParts.cooler, x, z, yaw)
	_by._use(StaffThings.Cooler.new(), place)
	_by._solid(place, Vector3(0.44, 1.4, 0.34))
	_by._shade(place, 0.6, 0.6)
	# Tropfen davor
	_by._geo.sheet(Rooms.stain(Color(0.05, 0.06, 0.07), 0.35), Vector2(0.5, 0.4), place * Vector3(0, 0.0036, 0.55), Vector3(-90, yaw, 0))


func _bench(x: float, z: float, yaw: float, length: float) -> void:
	var place := _by._put(OfficeParts.slat_bench.bind(length), x, z, yaw)
	_by._solid(place, Vector3(length, 0.48, 0.48))
	_by._shade(place, length + 0.2, 0.7)


func _corridor() -> void:
	var area := Entrance.CORRIDOR
	var west := area.position.x + 0.075
	var east := area.end.x - 0.075
	var north := area.position.y + 0.11
	_by._switch(area, Vector2(area.position.x, Entrance.HALL_DOOR + 1.4), 0.075, -1.0)
	_bench(Entrance.HALLWAY, north, 0.0, 1.9)
	_plant(east - 0.45, north + 0.5, 0, 1.9)
	_plant(west + 0.4, north + 0.45, 1, 1.15)
	_by._radiator(west, 19.4, 90.0, 1.4)
	_picture("berge", 0.7, west, 19.4, 90.0, 1.65, true)
	_bench(east, 33.3, -90.0, 1.7)
	_picture("see", 0.62, east, 33.3, -90.0, 1.7, true)
	var stand := _by._put(OfficeParts.umbrella_stand, east - 0.2, 34.42, -90.0)
	_by._shade(stand, 0.45, 0.45, 0.001)
	_cooler(east, 35.35, -90.0)
	_plant(east - 0.3, 42.0, 1, 1.2)
	_by._put(OfficeParts.extinguisher, west, 35.0, 90.0)
	_picture("unfallfrei", 0.62, west, 27.6, 90.0, 1.7)
	_picture("see", 0.62, west, 30.6, 90.0, 1.7, true)
	_picture("berge", 0.62, west, 31.8, 90.0, 1.7, true)
	_picture("speiseplan", 0.62, west, 38.4, 90.0, 1.7)
	_picture("hallenplan", 0.7, west, 40.0, 90.0, 1.7, true)
	_picture("urkunde", 0.46, west, 41.3, 90.0, 1.72, true)
	_picture("urkunde", 0.46, west, 41.85, 90.0, 1.7, true)
	_by._put(RoomParts.wet_sign, west + 0.35, 36.6, 70.0)
	_picture("fluchtplan", 0.5, west, 45.2, 90.0, 1.65)
	_picture("hausordnung", 0.66, west, 46.15, 90.0, 1.6)
	_by._put(OfficeParts.first_aid, west, 47.1, 90.0, 1.5)
	_picture("jahresplan", 0.6, west, 51.6, 90.0, 1.65)


func _porch() -> void:
	var area := Entrance.PORCH
	var north := area.position.y + 0.11
	var middle := area.get_center().x + 0.2
	_bench(middle, north, 0.0, 1.7)
	_plant(area.position.x + 0.45, north + 0.4, 0, 1.7)
	var stand := _by._put(OfficeParts.umbrella_stand, middle + 1.15, north + 0.2, 20.0)
	_by._shade(stand, 0.45, 0.45, 0.001)
	_by._put(OfficeParts.door_grate.bind(1.7, 1.5), area.position.x + 1.15, Entrance.FRONT_DOOR, 0.0)
	_picture("besucher", 0.36, 22.6, area.end.y - 0.105, 180.0, 1.6)


# --- Kantine und Küche --------------------------------------------------------------------------


func _canteen() -> void:
	var room := _by._inside(Entrance.CANTEEN)
	var west := room.position.x + 0.005
	var north := room.position.y + 0.005
	var south := room.end.y - 0.045
	var east := room.end.x
	_by._switch(Entrance.CANTEEN, Vector2(Entrance.HALLWAY_EAST, Entrance.CANTEEN_DOOR), 0.075, 1.25)
	# Nordwand: Mülltrennung, Automaten, Kaffee, Wasser, Tablettwagen; dann die Tür zur Küche
	var place := _by._put(KitchenParts.sorting_bins, 30.3, north, 0.0)
	_by._solid(place, Vector3(1.26, 0.75, 0.42))
	_by._shade(place, 1.5, 0.7)
	for i in 2:
		place = _by._put(KitchenParts.vending.bind(i == 1), 31.62 + i * 0.93, north + 0.02, 0.0)
		_by._use(StaffThings.Vending.new(i == 1), place)
		_by._solid(place, KitchenParts.MACHINE)
		_by._shade(place, 1.2, 1.3)
	_coffee(34.0, north, 0.0, 1.5, true)
	_cooler(35.08, north, 0.0)
	place = _by._put(KitchenParts.tray_cart.bind(5), 35.72, north + 0.02, 0.0)
	_by._solid(place, Vector3(0.6, 1.6, 0.64))
	_by._shade(place, 0.8, 0.9)
	# Ausgabe in der Wandöffnung
	var wide := Entrance.SERVING.y - Entrance.SERVING.x
	var middle := (Entrance.SERVING.x + Entrance.SERVING.y) / 2
	place = _by._put(KitchenParts.counter.bind(wide - 0.02), middle, Entrance.COUNTER, 0.0)
	_by._solid(place, Vector3(wide, 1.05, 1.08), 0.13)
	_by._shade(place, wide + 0.3, 1.3, 0.3)
	for i in 4:
		_by._put(KitchenParts.heat_lamp.bind(0.1), Entrance.SERVING.x + 0.93 + i * 0.44, Entrance.COUNTER - 0.02, 0.0, 2.1)
	_picture("speiseplan", 0.8, west, 48.35, 90.0, 1.6)
	_picture("berge", 0.8, 34.4, south, 180.0, 1.75, true)
	_picture("see", 0.8, 37.6, south, 180.0, 1.75, true)
	_by._radiator(31.6, south, 180.0, 1.4)
	for z: float in [49.2, 52.8]:
		_by._radiator(east, z, -90.0, 1.6)
		_by._put(OfficeParts.blind.bind(2.4, 0.3 if z < 50.0 else 0.62), east, z, -90.0, 2.3)
	_plant(east - 0.45, south - 0.45, 0, 1.8)
	_plant(west + 0.4, south - 0.4, 1, 1.2)
	_by._put(OfficeParts.extinguisher, 36.35, north, 0.0)


## Kaffeeecke: Schrank, Maschine und, wenn Platz ist, die Mikrowelle.
func _coffee(x: float, z: float, yaw: float, length: float, warm: bool) -> void:
	var place := _by._put(KitchenParts.coffee_counter.bind(length), x, z, yaw)
	_by._solid(place, Vector3(length, 0.9, 0.56))
	_by._shade(place, length + 0.2, 0.8)
	var on_top := place * RoomParts.at(-length / 2 + (0.8 if warm else 0.26), 0.905, 0.03)
	RoomParts.pour(_by._geo, _by._part(KitchenParts.coffee_machine), on_top)
	_by._use(StaffThings.Coffee.new(), on_top)
	if warm:
		on_top = place * RoomParts.at(-length / 2 + 0.3, 0.905, 0.06)
		RoomParts.pour(_by._geo, _by._part(KitchenParts.microwave), on_top)
		_by._use(StaffThings.Microwave.new(), on_top)


func _kitchen() -> void:
	var room := _by._inside(Entrance.KITCHEN)
	var west := room.position.x + 0.005
	var north := room.position.y + 0.005
	var south := room.end.y - 0.005
	_by._switch(Entrance.KITCHEN, Vector2(Entrance.HALLWAY_EAST, Entrance.KITCHEN_DOOR), 0.075)
	# Nordwand von links: Kühlschränke, Vorbereitung, Herd, Ofen, Ablage, Spüle, Spülmaschine
	for i in 2:
		_stand(RoomParts.fridge, 30.95 + i * 0.72, north, 0.0, Vector3(0.7, 1.95, 0.7))
	var place := _stand(KitchenParts.worktop.bind(1.7, 2), 33.2, north, 0.0, Vector3(1.7, 0.9, 0.7))
	RoomParts.pour(_by._geo, _by._part(KitchenParts.boards), place * RoomParts.at(-0.25, 0.9, 0))
	KitchenParts.pot(_by._geo, place * Vector3(0.55, 0.253, 0.35), 0.17, 0.2, true)
	KitchenParts.pot(_by._geo, place * Vector3(0.12, 0.253, 0.35), 0.14, 0.16, true)
	_hang(KitchenParts.tool_rail.bind(1.5), 33.2, north, 0.0, 1.62)
	_stand(KitchenParts.stove, 34.7, north, 0.0, Vector3(1.2, 0.95, 0.75))
	_hang(KitchenParts.hood.bind(1.4), 34.7, north, 0.0, 1.98)
	_stand(KitchenParts.oven, 35.8, north, 0.0, Vector3(0.86, 1.65, 0.76))
	place = _stand(KitchenParts.worktop.bind(1.4), 36.98, north, 0.0, Vector3(1.4, 0.9, 0.7))
	for i in 3:
		KitchenParts.pan(_by._geo, place * Vector3(-0.42 + i * 0.42, 1.0, 0.36), Vector2(0.36, 0.5), [Color(0.22, 0.38, 0.1), Color(0.8, 0.35, 0.08), Color(0, 0, 0, 0)][i], i * 3.0 - 3.0)
	RoomParts.pour(_by._geo, _by._part(RoomParts.sack_of_empties), place * RoomParts.at(0.3, 0.253, 0.34))
	_stand(KitchenParts.wash_table.bind(1.95), 38.7, north, 0.0, Vector3(1.95, 0.92, 0.72))
	_stand(KitchenParts.dishwasher, 40.05, north, 0.0, Vector3(0.68, 1.85, 0.8))
	place = _stand(KitchenParts.worktop.bind(1.35), 41.12, north, 0.0, Vector3(1.35, 0.9, 0.7))
	for i in 3:
		KitchenParts.rack(_by._geo, place * Vector3(-0.33 + (i % 2) * 0.62, 0.902 + (i / 2) * 0.13, 0.37), i == 1)
	# Südwand: Handwaschbecken, Regal, Tisch mit Tellern
	place = _by._put(RoomParts.sink.bind(false), 30.05, south, 180.0)
	_by._use(RoomThings.Tap.new(), place)
	_by._solid(place, Vector3(0.56, 0.9, 0.42))
	place = _by._put(RoomParts.soap_dispenser, 30.5, south, 180.0)
	_by._use(RoomThings.Soap.new(), place)
	_by._print("haende", 0.34, RoomParts.at(30.05, 1.55, south - 0.006, Vector3(0, 180, 0)))
	_by._shelf(32.2, south, 180.0, D.SHELF, _by._larder_load, 23)
	place = _stand(KitchenParts.worktop.bind(2.3, 3), 34.75, south, 180.0, Vector3(2.3, 0.9, 0.7))
	for stack in 4:
		for i in 7 - stack:
			RoomParts.loft(_by._geo, KitchenParts.plate_white(), [[0.0, 0.07, 0.07], [0.006, 0.12, 0.12], [0.012, 0.13, 0.13], [0.009, 0.115, 0.115], [0.004, 0.001, 0.001]],
					place * RoomParts.at(-0.4 + stack * 0.3, 0.902 + i * 0.012, 0.22 + (stack % 2) * 0.2), 22)
	_hang(KitchenParts.tool_rail.bind(1.9), 34.75, south, 180.0, 1.62)
	_by._put(OfficeParts.extinguisher, west, 46.0, 90.0)
	_by._bin(36.2, south - 0.3, Color(0.25, 0.26, 0.27), true)
	_by._put(RoomParts.floor_drain, 38.7, 44.7, 0.0)
	# Rutschfeste Matten vor Herd und Spüle, nasse Stelle daneben
	for x: float in [34.9, 38.7]:
		_by._geo.box(Geo.material(Color(0.07, 0.07, 0.075), 1.0), Vector3(1.5, 0.01, 0.7), Vector3(x, 0.006, north + 1.2), Vector3(0, 1.5, 0), 0.003)
	_by._geo.sheet(Rooms.stain(Color(0.05, 0.06, 0.07), 0.4), Vector2(1.2, 0.9), Vector3(39.9, 0.0037, 44.3), Vector3(-90, 20, 0))
	_by._fan(35.4, 44.7)


## Stellt ein Möbel mit Hindernis und Schatten auf.
func _stand(piece: Callable, x: float, z: float, yaw: float, size: Vector3, middle := 0.0) -> Transform3D:
	var place := _by._put(piece, x, z, yaw)
	_by._solid(place, size, middle)
	_by._shade(place, size.x + 0.25, size.z + 0.3, middle)
	return place


# --- Chefbüro -----------------------------------------------------------------------------------


func _build_office() -> void:
	var area := Rect2(Office.WEST, Office.NORTH, Office.EAST - Office.WEST, Office.SOUTH - Office.NORTH)
	_by._floor = Office.FLOOR
	var room := _by._room(&"Office", area, Vector2(Office.EAST, Office.DOOR), _office, _by._home.upper)
	# Durch die Fensterbänder sieht man aus der ganzen Halle hinein, von unten nur Hohes.
	room.gaps = [[area.get_center(), Rect2(area.get_center() - Vector2.ONE * 40.0, Vector2.ONE * 80.0)]]
	room.low = -1.0
	room.high = Office.ROOF
	room.node.visibility_range_end = 34.0
	_by._floor = Entrance.FLOOR


func _office() -> void:
	var west := Office.WEST + 0.085
	var north := Office.NORTH + 0.085
	var east := Office.EAST - 0.085
	var south := Office.SOUTH - 0.085
	var area := Rect2(Office.WEST, Office.NORTH, Office.EAST - Office.WEST, Office.SOUTH - Office.NORTH)
	_by._use(RoomThings.Switch.new(_by._home, area, Office.FLOOR, Office.CEILING - Office.FLOOR, OFFICE_TILE), RoomParts.at(east, Office.FLOOR, Office.DOOR - 0.72, Vector3(0, -90, 0)))
	# Schreibtisch vor dem Fenster, Sessel beiseitegeschoben
	var desk := _stand(OfficeParts.desk, Office.DESK.x - 0.95, Office.DESK.z, 90.0, Vector3(2.6, 1.1, 0.95), 0.001)
	_by._use(StaffThings.DeskLamp.new(), desk)
	var chair := _by._put(OfficeParts.armchair.bind(Color(0.07, 0.065, 0.06)), Office.DESK.x + 0.35, Office.DESK.z + 1.15, -112.0)
	_by._shade(chair, 0.8, 0.8, 0.001)
	_by._put(RoomParts.bin.bind(Color(0.2, 0.21, 0.22), false), Office.DESK.x - 0.95, Office.DESK.z - 1.55, 0.0)
	# Sitzecke unter dem Nordfenster
	_stand(OfficeParts.sofa.bind(Color(0.2, 0.09, 0.05)), east - 2.0, north + 0.22, 0.0, Vector3(1.7, 0.8, 0.85))
	_stand(OfficeParts.side_table, east - 0.72, north + 0.72, 20.0, Vector3(0.5, 0.45, 0.5), 0.001)
	_plant(west + 0.5, north + 0.5, 0, 1.8)
	# Ostwand: Schlüssel, Tür, Garderobe, Akten, Drucker
	_by._put(OfficeParts.key_box, east, Office.DOOR - 1.25, -90.0, 1.5)
	var stand := _by._put(OfficeParts.coat_stand, east - 0.4, Office.DOOR + 1.05, -40.0)
	_by._shade(stand, 0.6, 0.6, 0.001)
	_by._home._solid(Vector3(0.3, 1.7, 0.3), stand.origin + Vector3.UP * 0.85)
	_stand(OfficeParts.binder_shelf.bind(1.9), east, Office.DOOR + 2.55, -90.0, Vector3(1.9, 2.05, 0.38))
	for i in 3:
		_stand(OfficeParts.filing_cabinet.bind([0, 1, 2][i]), east, Office.DOOR + 3.85 + i * 0.48, -90.0, Vector3(0.48, 1.32, 0.62))
	_picture("jahresplan", 0.62, east, Office.DOOR + 4.1, -90.0, 1.75)
	_stand(OfficeParts.printer, east, Office.DOOR + 5.55, -90.0, Vector3(0.62, 1.05, 0.6))
	# Südwand neben dem Sideboard: Tresor, Hallenplan, Wasser, Kaffee
	_stand(OfficeParts.safe, west + 0.42, south, 180.0, Vector3(0.6, 0.75, 0.55))
	_picture("urkunde", 0.42, west + 0.42, south, 180.0, 1.6, true)
	_picture("hallenplan", 0.85, Office.TROPHIES.x + 2.15, south, 180.0, 1.7, true)
	_cooler(east - 1.75, south, 180.0)
	_coffee(east - 0.72, south, 180.0, 1.25, false)
	# Besprechung
	var at := Vector2(Office.WEST + 3.1, Office.NORTH + 10.5)
	_by._geo.box(RoomParts.cloth(Color(0.16, 0.2, 0.26)), Vector3(3.0, 0.012, 4.0), Vector3(at.x, Office.FLOOR + 0.005, at.y), Vector3.ZERO, 0.004)
	var table := _stand(OfficeParts.meeting_table.bind(2.8), at.x, at.y, 90.0, Vector3(2.8, 0.76, 1.1), 0.001)
	for side: float in [-1.0, 1.0]:
		for i in 3:
			var off := _by._dice.randf_range(-6.0, 6.0)
			var seat := table * RoomParts.at((i - 1) * 0.86, 0, side * (0.82 + 0.05 * i), Vector3(0, 180.0 if side > 0.0 else 0.0, 0)) * RoomParts.at(0, 0, 0, Vector3(0, off, 0))
			RoomParts.pour(_by._geo, _by._part(OfficeParts.cantilever.bind(Color(0.12, 0.2, 0.32))), seat)
			_by._geo.sheet(Geo.shade(), Vector2(0.6, 0.6), seat * Vector3(0, 0.013, 0), Vector3(-90, 90, 0))
	_plant(west + 0.45, south - 1.3, 1, 1.3)
	# Heizkörper und Rollos an den Fenstern, jedes hängt anders
	var long := Office.SOUTH - Office.NORTH - 0.8
	for i in 6:
		_by._put(OfficeParts.blind.bind(long / 6 - 0.06, [0.3, 0.22, 0.22, 0.3, 0.75, 0.4][i]), west + 0.09, Office.NORTH + 0.4 + (i + 0.5) * long / 6, 90.0, Office.LINTEL - Office.FLOOR + 0.1)
	var broad := Office.EAST - Office.WEST - 0.8
	for i in 3:
		_by._put(OfficeParts.blind.bind(broad / 3 - 0.06, [0.22, 0.22, 0.5][i]), Office.WEST + 0.4 + (i + 0.5) * broad / 3, north + 0.09, 0.0, Office.LINTEL - Office.FLOOR + 0.1)
	for z: float in [7.3, 9.6, 12.0]:
		_by._radiator(west, Office.NORTH + z, 90.0, 1.6)


# --- Unter dem Büro -----------------------------------------------------------------------------


## Offen zur Halle und so ruhig wie sie, also ohne Schilder: zwei Ladeplätze an der Südwand, daneben die Presse und an der Ostseite das Leergut (Türme: Hall). Nichts davon steht im Weg zur Treppe.
func _build_below() -> void:
	_by._geo = Geo.new()
	var south := Hall.MAX_SOUTH - 0.22
	var first := Office.WEST + 1.3
	var yellow := Wear.lacquer(Color(0.95, 0.7, 0.05), 0.8)
	for i in 2:
		var x := first + i * 1.35
		var place := _by._put(KitchenParts.charger.bind(i == 1), x, south, 180.0)
		_by._solid(place, Vector3(0.6, 1.6, 0.27))
		# Stellflächen
		for side: float in [-1.0, 1.0]:
			if i == 0 or side < 0.0:
				_by._geo.box(yellow, Vector3(0.07, 0.003, 2.2), Vector3(x - side * 0.67, 0.0025, south - 1.5))
		_by._geo.sheet(Rooms.stain(Color(0.03, 0.03, 0.035), 0.7), Vector2(0.7, 1.1), Vector3(x + 0.1, 0.004, south - 1.4), Vector3(-90, i * 40, 0))
	var press := _by._put(KitchenParts.baler, Office.EAST - 1.35, south, 180.0)
	_by._use(StaffThings.Baler.new(), press)
	_by._solid(press, Vector3(1.75, 2.6, 1.05))
	_by._shade(press, 1.9, 1.5)
	var east := Office.EAST - 0.55
	for i in 2:
		_stand(KitchenParts.bale.bind(i), east, south - 2.1 - i * 1.25, 90.0 + i * 4.0, Vector3(1.1, 0.8, 0.8), 0.001)
	_by._put(KitchenParts.bale.bind(2), east + 0.03, south - 2.7, 87.0, 0.79)
	for i in 3:
		_stand(KitchenParts.roll_cage.bind(i != 1), east, south - 4.75 - i * 0.95, -90.0 + _by._dice.randf_range(-4, 4), Vector3(0.82, 1.65, 0.7), 0.001)
	var node := _by._finish(&"BelowOffice", _by._home)
	node.layers = 1
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	node.visibility_range_end = 60.0
