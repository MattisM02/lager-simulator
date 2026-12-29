class_name RoomDetails
extends Node3D
## Stellt Lagerraum, Vorrat, Umkleiden und WC mit den Teilen aus RoomParts voll. Je Raum ein Netz, das nur
## gezeichnet wird, wenn man im Raum steht, seine Tür offen ist oder man von oben hineinsieht.

## Weiter oben erkennt man die Kleinteile nicht mehr.
const SEEN_FROM_ABOVE := 45.0
## Durch eine offene Tür sieht man höchstens so weit.
const SEEN_FROM := 16.0
const SHELF := 2.35

var _home: Entrance
var _dice := RandomNumberGenerator.new()
var _geo: Geo
var _made := {}
## Je Raum: [Knoten, Fläche, Tür]
var _rooms: Array[Array] = []
## Was man benutzen kann, bis sein Raum steht: [Ding, Platz]
var _things: Array[Array] = []
## Eine Spiegelung für alle Räume: Sie zieht mit in den Raum, in dem man steht, und wird dort einmal aufgenommen.
var _probe := ReflectionProbe.new()
var _reflected := -1


func _init(home: Entrance) -> void:
	name = "RoomDetails"
	_home = home
	_dice.seed = 77


func _ready() -> void:
	HallSounds.fans.clear()
	_room(&"Store", Entrance.STORE, Vector2(Entrance.HALLWAY_WEST, Entrance.STORE_DOOR), _store)
	_room(&"Men", Entrance.MEN, Vector2(Entrance.HALLWAY_WEST, Entrance.MEN_DOOR), _men)
	_room(&"Women", Entrance.WOMEN, Vector2(Entrance.HALLWAY_EAST, Entrance.WOMEN_DOOR), _women)
	_room(&"Toilet", Entrance.TOILET, Vector2(Entrance.HALLWAY_EAST, Entrance.TOILET_DOOR), _toilet)
	_room(&"Larder", Entrance.LARDER, Vector2(Entrance.HALLWAY_EAST, Entrance.LARDER_DOOR), _larder)
	_made.clear()
	_build_probe()


func _room(title: StringName, area: Rect2, door_at: Vector2, fill: Callable) -> void:
	_geo = Geo.new()
	fill.call()
	_switch(area, door_at)
	# Auf hellen Fliesen überstrahlt das Licht zarte Flecken.
	_soil(area, door_at, 9, 0.38 if title in [&"Store", &"Larder"] else 0.6)
	var node := _geo.instance(self, title, true)
	node.layers = Layers.INDOOR
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in _things.size():
		var thing: Usable = _things[i][0]
		thing.id = StringName("%s%d" % [title, i])
		thing.name = thing.id
		thing.transform = _things[i][1]
		node.add_child(thing)
		if thing is RoomThings.Switch:
			thing.used.connect(_reflect)
	_things.clear()
	var nearest: SwingDoor
	for door in _home.doors():
		if Vector2(door.position.x, door.position.z).distance_to(door_at) < 0.3:
			nearest = door
	_rooms.append([node, area.grow(0.15), nearest])


func _process(_delta: float) -> void:
	var game := _home.game()
	var eye := get_viewport().get_camera_3d().global_position
	var above := game.hall.openness() > 0.0 and eye.y < SEEN_FROM_ABOVE
	var here := Vector2(eye.x, eye.z)
	var inside := -1
	for i in _rooms.size():
		var room := _rooms[i]
		var area: Rect2 = room[1]
		if eye.y < Entrance.ROOF and area.has_point(here):
			inside = i
		var door: SwingDoor = room[2]
		(room[0] as Node3D).visible = above or game.warm_up or eye.y < Entrance.ROOF and (area.has_point(here)
				or door.openness() > 0.0 and here.distance_to(Vector2(door.position.x, door.position.z)) < SEEN_FROM)


	if inside != _reflected and not game.warm_up:
		_reflected = inside
		_reflect()


func _build_probe() -> void:
	_probe.interior = true
	_probe.box_projection = true
	_probe.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
	_probe.blend_distance = 0.05
	_probe.max_distance = 12.0
	_probe.visible = false
	add_child(_probe)


## Nimmt die Spiegelung neu auf. Der Himmel von draußen spiegelt so lange nicht, seine Aufnahme liegt sonst über den Räumen.
func _reflect() -> void:
	for sky: ReflectionProbe in get_tree().get_nodes_in_group("sky_probes"):
		sky.visible = _reflected < 0
	_probe.visible = _reflected >= 0
	if _reflected < 0:
		return
	var area: Rect2 = _rooms[_reflected][1]
	_probe.size = Vector3(area.size.x, Entrance.CEILING + 0.1, area.size.y)
	# Ein Hauch daneben genügt, damit sie neu aufgenommen wird.
	var lift := 0.002 if _probe.position.y < Entrance.FLOOR + Entrance.CEILING / 2 + 0.001 else 0.0
	_probe.position = Vector3(area.get_center().x, Entrance.FLOOR + Entrance.CEILING / 2 + lift, area.get_center().y)


# --- Aufstellen ---------------------------------------------------------------------------------


## Gleiche Teile werden nur einmal gebaut.
func _part(make: Callable) -> Geo:
	var key := [make.get_method(), make.get_bound_arguments()]
	if not _made.has(key):
		_made[key] = make.call()
	return _made[key]


## Stellt ein Teil auf: x, z in der Welt, y ab Fußboden. yaw 0 schaut nach +Z, 90 nach +X.
func _put(make: Callable, x: float, z: float, yaw := 0.0, y := 0.0, tilt := Vector3.ZERO) -> Transform3D:
	var place := RoomParts.at(x, Entrance.FLOOR + y, z, Vector3(0, yaw, 0))
	RoomParts.pour(_geo, _part(make), place * RoomParts.at(0, 0, 0, tilt))
	return place


## Deckenlüfter, man hört ihn leise aus der Nähe.
func _fan(x: float, z: float) -> void:
	HallSounds.fans.append(_put(RoomParts.fan, x, z, 0.0, Entrance.CEILING).origin)


## Etwas zum Benutzen, Platz wie beim Teil daneben.
func _use(thing: Usable, place: Transform3D) -> void:
	_things.append([thing, place])


## Lichtschalter neben der Tür, auf der Raumseite.
func _switch(area: Rect2, door: Vector2) -> void:
	var lamps: Array[OmniLight3D] = []
	for lamp in _home._lamps:
		if area.has_point(Vector2(lamp.position.x, lamp.position.z)) and lamp.position.y < Entrance.CEILING:
			lamps.append(lamp)
	var east := area.get_center().x > door.x
	# Im Vorrat ist nördlich der Tür kein Platz, dort steht das Regal.
	var side := 0.72 if area == Entrance.LARDER else -0.72
	_use(RoomThings.Switch.new(lamps), RoomParts.at(area.position.x + 0.084 if east else area.end.x - 0.084, Entrance.FLOOR, door.y + side, Vector3(0, 90.0 if east else -90.0, 0)))


## Milchglas: In Umkleiden schaut niemand hinein.
func _frost(size: Vector3, at: Vector3) -> void:
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.86, 0.9, 0.9, 0.94)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.9
	_geo.box(glass, size, at)


## Hindernis in den Achsen von place: Breite, Höhe, Tiefe und Mitte davor.
func _solid(place: Transform3D, size: Vector3, z := 0.0) -> void:
	var turned := absf(place.basis.x.x) < 0.5
	_home._solid(Vector3(size.z, size.y, size.x) if turned else size, place * Vector3(0, size.y / 2, z if z != 0.0 else size.z / 2))


## Kontaktschatten unter Dingen, die auf dem Boden stehen.
func _shade(place: Transform3D, wide: float, deep: float, z := 0.0) -> void:
	_geo.sheet(Geo.shade(), Vector2(wide, deep), place * Vector3(0, 0.003, z if z != 0.0 else deep / 2), Vector3(-90, rad_to_deg(place.basis.get_euler().y), 0))


func _print(item: String, height: float, place: Transform3D) -> void:
	RoomPrint.put(_geo, item, height, place)


## Schmutz im Raum: Laufspur von der Tür, Flecken am Boden, dunkle Ecken und Streifen über der Fußleiste.
func _soil(area: Rect2, door: Vector2, spots: int, strength: float) -> void:
	var inside := area.grow(-0.16)
	var way := signf(inside.get_center().x - door.x)
	_geo.sheet(Rooms.stain(Color(0.1, 0.09, 0.08), strength), Vector2(2.6, 1.2), Vector3(door.x + way * 1.3, 0.0031, door.y), Vector3(-90, 0, 0))
	for i in spots:
		var size := _dice.randf_range(0.25, 0.9)
		_geo.sheet(Rooms.stain(_pick([Color(0.12, 0.1, 0.08), Color(0.07, 0.07, 0.08), Color(0.2, 0.15, 0.09)]), strength), Vector2(size, size * _dice.randf_range(0.5, 1.0)),
				Vector3(_dice.randf_range(inside.position.x, inside.end.x), 0.0032 + i * 0.0001, _dice.randf_range(inside.position.y, inside.end.y)), Vector3(-90, _dice.randf_range(0, 180), 0))
	var edge := Rooms.stain(Color(0.1, 0.09, 0.07), strength * 1.15)
	for z: float in [inside.position.y, inside.end.y]:
		var turn := 0.0 if z < inside.get_center().y else 180.0
		_geo.sheet(edge, Vector2(inside.size.x * 1.1, 0.5), Vector3(inside.get_center().x, 0.0034, z), Vector3(-90, 0, 0))
		for i in 3:
			# Hochgespritzter Dreck und Abrieb an der Wand
			_geo.sheet(edge, Vector2(_dice.randf_range(0.6, 1.6), _dice.randf_range(0.25, 0.5)), Vector3(_dice.randf_range(inside.position.x + 0.5, inside.end.x - 0.5), 0.12, z - signf(z - inside.get_center().y) * 0.004), Vector3(0, turn, 0))
	for x: float in [inside.position.x, inside.end.x]:
		_geo.sheet(edge, Vector2(0.5, inside.size.y * 1.1), Vector3(x, 0.0035, inside.get_center().y), Vector3(-90, 0, 0))


func _pick(from: Array) -> Variant:
	return from[_dice.randi() % from.size()]


## Reihe Spinde. from: Mitte der Rückwand des ersten, step: zum nächsten, skip: hier steht der eigene Spind.
func _lockers(from: Vector2, step: Vector2, count: int, yaw: float, first: int, skip := -1) -> void:
	for i in count:
		if i == skip:
			continue
		var spot := from + step * i
		# Etwa ein Drittel ist mitgenommen: Delle oder offener Spalt.
		var kind: int = _pick([1, 4, 1, 4, 5]) if _dice.randf() < 1.0 / 3.0 else _pick([0, 2, 3])
		var place := _put(RoomParts.locker.bind(kind), spot.x, spot.y, yaw)
		if kind != 5:
			RoomPrint.number(_geo, "%d" % (first + i), 0.03, place * RoomParts.at(RoomParts.LOCKER_NUMBER.x, RoomParts.LOCKER_NUMBER.y, RoomParts.LOCKER_NUMBER.z))
			if _dice.randf() < 0.3:
				_print(_pick(RoomPrint.STICKERS), _dice.randf_range(0.07, 0.1),
						place * RoomParts.at(_dice.randf_range(-0.1, 0.06), _dice.randf_range(1.12, 1.36), 0.4777, Vector3(0, 0, _dice.randf_range(-20, 20))))
		var on_top := place * RoomParts.at(0, RoomParts.LOCKER.y, 0.24)
		var dice := _dice.randf()
		if dice < 0.1:
			RoomParts.pour(_geo, _part(RoomParts.carton.bind(Vector3(0.32, 0.2, 0.28), i % 3, "")), on_top)
		elif dice < 0.18:
			RoomParts.pour(_geo, _part(RoomParts.helmet.bind(_pick([Color(1.0, 0.75, 0.05), Color(0.9, 0.9, 0.88)]))), on_top)
		elif dice < 0.26:
			RoomParts.pour(_geo, _part(RoomParts.sports_bag.bind(_pick(RoomParts.CLOTHS))), on_top * RoomParts.at(0.0, 0, 0, Vector3(0, 82, 0)))
	var middle := from + step * (count - 1) / 2.0
	var whole := RoomParts.at(middle.x, Entrance.FLOOR, middle.y, Vector3(0, yaw, 0))
	var wide := step.length() * (count - 1) + RoomParts.LOCKER.x
	_solid(whole, Vector3(wide, RoomParts.LOCKER.y, RoomParts.LOCKER.z))
	_shade(whole, wide + 0.2, 1.0, 0.42)


func _bench(x: float, z: float, yaw: float, length: float, hooks: bool, things: Array) -> void:
	var place := _put(RoomParts.bench.bind(length, hooks), x, z, yaw)
	_solid(place, Vector3(length, 0.48, 0.42), 0.001)
	_shade(place, length + 0.2, 0.7, 0.001)
	# things: [Teil, Stelle längs, Höhe, quer, Drehung]
	for thing: Array in things:
		RoomParts.pour(_geo, _part(thing[0]), place * RoomParts.at(thing[1], thing[2], thing[3], Vector3(0, thing[4], 0)))


## Jacken an Haken: place ist die Hakenleiste, spots die Stellen längs.
func _jackets(place: Transform3D, spots: Array, y: float, z: float) -> void:
	for spot: float in spots:
		var color: Color = _pick(RoomParts.CLOTHS)
		var vest := _dice.randf() < 0.3
		RoomParts.pour(_geo, _part(RoomParts.jacket.bind(RoomParts.VEST if vest else color, vest)),
				place * RoomParts.at(spot, y, z, Vector3(0, 0.0 if z > 0.0 else 180.0, _dice.randf_range(-2.5, 2.5))))


func _sinks(from: Vector2, count: int, yaw: float) -> void:
	for i in count:
		var place := RoomParts.at(from.x, Entrance.FLOOR, from.y, Vector3(0, yaw, 0)) * RoomParts.at(i * 0.95, 0, 0)
		RoomParts.pour(_geo, _part(RoomParts.sink), place)
		_use(RoomThings.Tap.new(), place)
		if i % 2 == 0:
			var beside := place * RoomParts.at(0.475, 0, 0)
			RoomParts.pour(_geo, _part(RoomParts.soap_dispenser), beside)
			_use(RoomThings.Soap.new(), beside)
	var whole := RoomParts.at(from.x, Entrance.FLOOR, from.y, Vector3(0, yaw, 0)) * RoomParts.at((count - 1) * 0.475, 0, 0)
	_solid(whole, Vector3((count - 1) * 0.95 + 0.56, 0.9, 0.42))
	# Spritzer vor den Becken
	_geo.sheet(Rooms.stain(Color(0.05, 0.06, 0.07), 0.35), Vector2(count * 0.8, 0.8), whole * Vector3(0.1, 0.0035, 0.75), Vector3(-90, yaw, 0))


func _bin(x: float, z: float, color: Color, lid := false) -> void:
	var place := _put(RoomParts.bin.bind(color, lid), x, z, _dice.randf_range(-8, 8))
	_shade(place, 0.6, 0.6, 0.001)


# --- Räume --------------------------------------------------------------------------------------


func _men() -> void:
	var room := Entrance.MEN
	var south := room.end.y - 0.1
	var north := room.position.y + 0.06
	var west := room.position.x + 0.14
	var east := room.end.x - 0.07
	_lockers(Vector2(25.2, south), Vector2(0.4, 0), 14, 180.0, 1, 11)
	_lockers(Vector2(west, 5.6), Vector2(0, 0.4), 17, 90.0, 15)
	var bags := RoomParts.sports_bag.bind(RoomParts.CLOTHS[0])
	_bench(27.0, 11.7, 0.0, 2.6, false, [[RoomParts.folded_towels.bind(2), -0.9, 0.465, 0.0, 14.0], [bags, 0.6, 0.465, 0.0, -8.0], [RoomParts.shoes.bind(0), -0.2, 0.157, 0.0, 6.0], [RoomParts.shoes.bind(2), 0.9, 0.157, 0.02, -4.0],
			[RoomParts.shoes.bind(1), 0.2, 0.0, 0.42, 24.0]])
	_bench(28.2, 8.0, 90.0, 3.8, true, [[RoomParts.shoes.bind(0), -1.3, 0.157, 0.0, 3.0], [RoomParts.shoes.bind(1), -0.6, 0.157, 0.0, -5.0], [RoomParts.shoes.bind(0), 0.5, 0.157, 0.0, 175.0], [RoomParts.shoes.bind(2), 1.2, 0.157, 0.0, 8.0],
			[RoomParts.backpack.bind(RoomParts.CLOTHS[2]), 1.4, 0.465, 0.06, 5.0], [RoomParts.helmet.bind(Color(0.9, 0.9, 0.88)), -0.3, 0.465, -0.05, 40.0], [RoomParts.sports_bag.bind(RoomParts.CLOTHS[1]), -1.35, 0.465, 0.0, 4.0]])
	var rack := RoomParts.at(28.2, Entrance.FLOOR, 8.0, Vector3(0, 90, 0))
	_jackets(rack, [-1.35, -0.45, 1.05], 1.655, 0.082)
	_jackets(rack, [-1.05, 0.15, 1.35], 1.655, -0.082)
	RoomParts.pour(_geo, _part(RoomParts.towel.bind(RoomParts.TOWELS[0])), rack * RoomParts.at(0.6, 1.712, 0))
	# Waschzeile
	_use(RoomThings.Towel.new(), _put(RoomParts.towel_dispenser, 26.55, north))
	_bin(26.55, north + 0.25, Color(0.3, 0.32, 0.34))
	_sinks(Vector2(27.3, north), 3, 0.0)
	_print("haende", 0.24, RoomParts.at(27.775, 1.62, north + 0.004))
	for i in 2:
		_use(RoomThings.Dryer.new(true), _put(RoomParts.hair_dryer, 29.85 + i * 0.5, north))
	_put(RoomParts.tall_mirror, 30.95, north)
	_solid(_put(RoomParts.laundry, 25.6, north + 0.32, 0.0), Vector3(0.52, 0.84, 0.42), 0.001)
	_shade(RoomParts.at(25.6, 0, north + 0.32), 0.8, 0.7, 0.001)
	_put(RoomParts.floor_drain, 28.4, north + 1.25)
	# Ostwand: Haken mit Jacken, darunter Schuhe, Heizkörper, Zettel
	var rail := _put(RoomParts.hook_rail.bind(2.2), east, 9.7, -90.0)
	_jackets(rail, [-0.78, -0.34, 0.32, 0.76], 1.695, 0.085)
	_put(RoomParts.shoes.bind(0), east - 0.2, 9.2, -84.0)
	_put(RoomParts.shoes.bind(1), east - 0.2, 10.1, -95.0)
	_solid(_put(RoomParts.radiator.bind(1.4), east, 7.2, -90.0), Vector3(1.5, 0.7, 0.13))
	_print("ordnung", 0.18, RoomParts.at(east - 0.004, 1.5, 8.1, Vector3(0, -90, -2)))
	_bin(east - 0.25, 6.0, Color(0.2, 0.22, 0.24), true)
	for z: float in [6.4, 10.6]:
		_fan(26.6, z)


func _women() -> void:
	var room := Entrance.WOMEN
	var south := room.end.y - 0.06
	var north := room.position.y + 0.1
	var west := room.position.x + 0.07
	var east := room.end.x - 0.1
	_lockers(Vector2(35.6, north), Vector2(0.4, 0), 14, 0.0, 41, 5)
	_bench(38.4, -2.8, 0.0, 3.2, true, [[RoomParts.shoes.bind(1), -1.0, 0.157, 0.0, 4.0], [RoomParts.shoes.bind(0), 0.3, 0.157, 0.0, -3.0], [RoomParts.shoes.bind(2), 1.0, 0.157, 0.0, 180.0],
			[RoomParts.backpack.bind(RoomParts.CLOTHS[3]), -1.1, 0.465, 0.06, -6.0], [RoomParts.folded_towels.bind(3), 0.9, 0.465, 0.0, 8.0]])
	var rack := RoomParts.at(38.4, Entrance.FLOOR, -2.8)
	_jackets(rack, [-0.75, 0.15, 1.05], 1.655, 0.082)
	_jackets(rack, [-0.45, 0.45], 1.655, -0.082)
	RoomParts.pour(_geo, _part(RoomParts.towel.bind(RoomParts.TOWELS[3])), rack * RoomParts.at(-1.15, 1.712, 0))
	# Waschzeile
	_solid(_put(RoomParts.laundry, 36.95, south - 0.32, 180.0), Vector3(0.52, 0.84, 0.42), 0.001)
	_shade(RoomParts.at(36.95, 0, south - 0.32), 0.8, 0.7, 0.001)
	_use(RoomThings.Towel.new(), _put(RoomParts.towel_dispenser, 37.75, south, 180.0))
	_bin(37.75, south - 0.25, Color(0.75, 0.76, 0.76))
	_sinks(Vector2(39.5, south), 2, 180.0)
	_print("haende", 0.24, RoomParts.at(39.025, 1.62, south - 0.004, Vector3(0, 180, 0)))
	for i in 2:
		_use(RoomThings.Dryer.new(true), _put(RoomParts.hair_dryer, 40.25 + i * 0.45, south, 180.0))
	_put(RoomParts.tall_mirror, 41.35, south, 180.0)
	_put(RoomParts.floor_drain, 39.0, south - 1.25)
	_frost(Vector3(3.2, 0.54, 0.008), Vector3(38.5, 2.14, room.position.y + 0.04))
	_frost(Vector3(0.008, 0.64, 2.2), Vector3(room.end.x - 0.04, 1.9, -3.1))
	# Unter dem Fenster Heizkörper
	_solid(_put(RoomParts.radiator.bind(1.8), east, -3.1, -90.0), Vector3(1.9, 0.7, 0.13))
	var rail := _put(RoomParts.hook_rail.bind(1.5), west, -3.6, 90.0)
	_jackets(rail, [-0.43, 0.01, 0.45], 1.695, 0.085)
	_put(RoomParts.shoes.bind(1), west + 0.2, -3.9, 86.0)
	_print("ordnung", 0.18, RoomParts.at(west + 0.004, 1.5, -2.45, Vector3(0, 90, 2)))
	_fan(40.6, -1.4)


func _toilet() -> void:
	var room := Entrance.TOILET
	var south := room.end.y - 0.06
	var north := room.position.y + 0.06
	var west := room.position.x + 0.07
	var east := room.end.x - 0.1
	const FRONT := 1.46
	const WIDE := 0.94
	const DOOR := 0.72
	var board := Color(0.5, 0.63, 0.64)
	# Gefliest bis zur Höhe der Längswände, auch die Vorwand hinter den Becken
	var tiles := Rooms.tiles(Color(0.88, 0.9, 0.9))
	_geo.box(tiles, Vector3(0.012, 1.6, south - north), Vector3(east - 0.006, 0.8, (north + south) / 2))
	for part: Array in [[north, Entrance.TOILET_DOOR - 0.56], [Entrance.TOILET_DOOR + 0.56, south]]:
		_geo.box(tiles, Vector3(0.012, 1.6, part[1] - part[0]), Vector3(west + 0.006, 0.8, (part[0] + part[1]) / 2))
	var left := east - 4 * WIDE
	# zu, besetzt?
	var states := [[false, false], [true, true], [true, false], [false, false]]
	for i in 5:
		var x := left + i * WIDE
		if i < 4:
			var place := _put(RoomParts.toilet.bind(i != 1), x + WIDE / 2 - 0.04, north)
			_solid(place, Vector3(0.36, 0.45, 0.55))
			_use(RoomThings.Flush.new(false), place)
			RoomParts.pour(_geo, _part(RoomParts.paper_holder), RoomParts.at(x + 0.018, 0, north + 0.72, Vector3(0, 90, 0)))
			# Front: Pfosten, Tür, Pfosten
			var post := (WIDE - DOOR) / 2
			for end: float in [post / 2, WIDE - post / 2]:
				_put(RoomParts.panel.bind(post, board), x + end, north + FRONT)
				_home._solid(Vector3(post, 2.0, 0.05), Vector3(x + end, 1.0, north + FRONT))
			_use(RoomThings.Stall.new(DOOR - 0.01, states[i][0], states[i][1]), RoomParts.at(x + post + 0.005, 0, north + FRONT))
		if i in [0, 1, 2, 3]:
			_put(RoomParts.panel.bind(FRONT, board), x, north + FRONT / 2, 90.0)
			_home._solid(Vector3(0.05, 2.0, FRONT), Vector3(x, 1.0, north + FRONT / 2))
			for z: float in [0.12, FRONT - 0.05]:
				_geo.cylinder(RoomParts.steel(), 0.016, 0.15, Vector3(x, 0.075, north + z), Vector3.ZERO, -1.0, 12)
				_geo.cylinder(RoomParts.steel(), 0.032, 0.008, Vector3(x, 0.004, north + z), Vector3.ZERO, -1.0, 14)
	_geo.box(RoomParts.steel(), Vector3(4 * WIDE, 0.035, 0.035), Vector3(left + 2 * WIDE, 2.015, north + FRONT), Vector3.ZERO, 0.006)
	# Abrieb an den Trennwänden, Ränder am Boden
	var rub := Rooms.stain(Color(0.08, 0.1, 0.1), 0.22)
	for i in 4:
		_geo.sheet(Rooms.stain(Color(0.35, 0.28, 0.12), 0.7), Vector2(0.55, 0.6), Vector3(left + (i + 0.45) * WIDE, 0.0045, north + 0.35), Vector3(-90, 0, 0))
	_geo.sheet(rub, Vector2(0.9, 0.35), Vector3(left - 0.0152, 0.4, north + 0.8), Vector3(0, -90, 0))
	# Schuhe in der besetzten Kabine
	_put(RoomParts.shoes.bind(1), left + 1.5 * WIDE - 0.04, north + 0.78)
	# Südwand: Becken, dann Urinale mit Blenden
	_use(RoomThings.Towel.new(), _put(RoomParts.towel_dispenser, 35.45, south, 180.0))
	_bin(35.45, south - 0.24, Color(0.75, 0.76, 0.76))
	_sinks(Vector2(38.0, south), 3, 180.0)
	_print("haende", 0.24, RoomParts.at(36.575, 1.62, south - 0.004, Vector3(0, 180, 0)))
	for i in 4:
		var x := 38.75 + i * 0.76
		_put(RoomParts.panel.bind(0.42, board, 0.45, 1.35), x, south - 0.21, 90.0)
		if i < 3:
			_use(RoomThings.Flush.new(true), _put(RoomParts.urinal, x + 0.38, south, 180.0))
			_geo.sheet(Rooms.stain(Color(0.35, 0.3, 0.1), 0.6), Vector2(0.5, 0.45), Vector3(x + 0.38, 0.0032, south - 0.38), Vector3(-90, 0, 0))
	_home._solid(Vector3(2.35, 1.35, 0.42), Vector3(39.89, 0.675, south - 0.21))
	# Nordwand vor den Kabinen
	_use(RoomThings.Dryer.new(false), _put(RoomParts.hand_dryer, 35.8, north))
	_print("putzplan", 0.42, RoomParts.at(36.5, 1.55, north + 0.004, Vector3(0, 0, 1)))
	_print("ordnung", 0.16, RoomParts.at(37.1, 1.5, north + 0.004, Vector3(0, 0, -2)))
	_solid(_put(RoomParts.radiator.bind(1.0), 37.2, north), Vector3(1.1, 0.7, 0.13))
	_put(RoomParts.floor_drain, 38.0, north + 1.95)
	for x: float in [36.6, 40.6]:
		_fan(x, (north + south) / 2 + (0.75 if x > 38 else -0.6))


## Regal mit Waren: load(Regal, Boden) gibt je Boden die Teile von links nach rechts als [Teil, Breite].
func _shelf(x: float, z: float, yaw: float, length: float, load: Callable, salt: int) -> void:
	var place := _put(RoomParts.shelf.bind(length), x, z, yaw)
	_solid(place, Vector3(length, 2.0, RoomParts.SHELF_DEEP))
	_shade(place, length + 0.3, 0.9, 0.3)
	for level in RoomParts.BOARDS.size():
		var along := -length / 2 + 0.06
		var i := 0
		while true:
			var item: Array = load.call(salt * 7 + level * 5 + i, level)
			if along + item[1] > length / 2 - 0.05:
				break
			if _dice.randf() < 0.88:
				RoomParts.pour(_geo, _part(item[0]), place * RoomParts.at(along + item[1] / 2, RoomParts.BOARDS[level], RoomParts.SHELF_DEEP / 2 + _dice.randf_range(-0.01, 0.03), Vector3(0, _dice.randf_range(-3, 3), 0)))
			along += item[1] + _dice.randf_range(0.015, 0.05)
			i += 1


## Immer dieselben paar Größen, damit sich gleiche Kartons wiederholen.
func _box_of(goods: Array[String], i: int, level: int) -> Array:
	const SIZES: Array[Vector3] = [Vector3(0.38, 0.28, 0.32), Vector3(0.3, 0.22, 0.32), Vector3(0.44, 0.32, 0.34), Vector3(0.24, 0.3, 0.3)]
	var size := SIZES[(i * 3 + level) % SIZES.size()]
	return [RoomParts.carton.bind(size, (i + level) % 3, goods[(i * 5 + level) % goods.size()], level < 4 and i % 7 == 3), size.x + (0.1 if level < 4 and i % 7 == 3 else 0.0)]


func _store_load(i: int, level: int) -> Array:
	if level == 0 and i % 3 != 0:
		return [RoomParts.canister.bind([Color(0.15, 0.35, 0.65), Color(0.85, 0.85, 0.82)][i % 2], ["reiniger", "seife"][i % 2]), 0.2]
	if level < 4:
		match i % 9:
			0: return [RoomParts.film_rolls.bind(4), 0.54]
			2: return [RoomParts.tape_rolls.bind(4), 0.3]
			4: return [RoomParts.label_rolls, 0.32]
			5: return [RoomParts.gloves.bind(5), 0.17]
			7: return [RoomParts.folded_vests.bind(5), 0.3]
			8: return [RoomParts.tape_rolls.bind(3, Color(0.85, 0.12, 0.08)), 0.3]
	return _box_of(RoomPrint.STORE_GOODS, i, level)


func _larder_load(i: int, level: int) -> Array:
	if level == 0 and i % 2 == 0:
		return [RoomParts.flour.bind(3), 0.48]
	if level < 4:
		match i % 7:
			0: return [RoomParts.cans.bind(9, Color(0.7, 0.1, 0.06)), 0.34]
			2: return [RoomParts.paper_rolls.bind(3), 0.4]
			4: return [RoomParts.cans.bind(9, Color(0.12, 0.4, 0.18)), 0.34]
			5: return [RoomParts.canister.bind(Color(0.85, 0.65, 0.12), "seife"), 0.2]
	return _box_of(RoomPrint.LARDER_GOODS, i, level)


func _store() -> void:
	var room := Entrance.STORE
	var south := room.end.y - 0.06
	var north := room.position.y + 0.06
	var west := room.position.x + 0.14
	var east := room.end.x - 0.07
	_shelf(west, 0.75, 90.0, SHELF, _store_load, 1)
	_shelf(west, 3.12, 90.0, SHELF, _store_load, 2)
	_shelf(26.45, north, 0.0, SHELF, _store_load, 3)
	_shelf(28.82, north, 0.0, SHELF, _store_load, 5)
	var stack := _put(RoomParts.pallets.bind(6), east - 0.02, north + 0.7, -90.0)
	_solid(stack, Vector3(1.25, 0.9, 0.85))
	_shade(stack, 1.5, 1.1, 0.42)
	# Westen und Helme neben der Tür
	var rail := _put(RoomParts.hook_rail.bind(1.1), east, 1.45, -90.0)
	for part: Array in [[-0.45, RoomParts.VEST], [-0.23, RoomParts.VEST_YELLOW], [0.21, RoomParts.VEST]]:
		RoomParts.pour(_geo, _part(RoomParts.jacket.bind(part[1], true)), rail * RoomParts.at(part[0], 1.695, 0.085, Vector3(0, 0, _dice.randf_range(-3, 3))))
	# Südwand
	_put(RoomParts.fuse_box, 29.7, south, 180.0)
	var steps := _put(RoomParts.ladder, 28.6, south, 180.0)
	_solid(steps, Vector3(0.55, 2.0, 0.45))
	_shade(steps, 0.8, 0.6, 0.3)
	for i in 3:
		_put(RoomParts.broom.bind(i), 27.9 - i * 0.42, south, 180.0)
	var cart := _put(RoomParts.mop_cart, 26.1, south - 0.4, 184.0)
	_solid(cart, Vector3(0.95, 0.95, 0.48), 0.001)
	_shade(cart, 1.2, 0.8, 0.001)
	_put(RoomParts.wet_sign, 27.35, south - 0.62, 160.0)
	_put(RoomParts.bucket.bind(Color(0.1, 0.28, 0.62)), 26.95, south - 0.2, 40.0)
	_put(RoomParts.bucket.bind(Color(0.1, 0.28, 0.62)), 26.95, south - 0.2, 65.0, 0.06)
	# In der Mitte: angebrochene Palette und ein beladener Rollwagen
	var base := _put(RoomParts.pallets.bind(1), 28.6, 0.6, 12.0)
	_solid(base, Vector3(1.3, 0.9, 1.0), 0.42)
	_shade(base, 1.5, 1.1, 0.42)
	for i in 11:
		var layer := i / 6
		RoomParts.pour(_geo, _part(RoomParts.carton.bind(Vector3(0.38, 0.28, 0.38), (i + layer) % 3, RoomPrint.STORE_GOODS[2 if i == 8 else 7], i == 10)),
				base * RoomParts.at(-0.4 + (i % 6 % 3) * 0.4, 0.146 + layer * 0.282, 0.62 - (i % 6 / 3) * 0.4, Vector3(0, _dice.randf_range(-2, 2), 0)))
	var trolley := _put(RoomParts.trolley.bind(Color(0.1, 0.25, 0.5)), 27.2, 2.45, 24.0)
	_solid(trolley, Vector3(1.0, 0.95, 0.75), 0.001)
	_shade(trolley, 1.2, 0.8, 0.001)
	for part: Array in [[RoomParts.carton.bind(Vector3(0.44, 0.32, 0.34), 0, "KLEBEBAND"), -0.15, 0.0, 4.0], [RoomParts.film_rolls.bind(2), 0.27, 0.0, 86.0], [RoomParts.gloves.bind(4), -0.15, 0.322, -12.0]]:
		RoomParts.pour(_geo, _part(part[0]), trolley * RoomParts.at(part[1], 0.212 + part[2], 0, Vector3(0, part[3], 0)))
	# Halb ausgepackter Karton und Folie am Boden
	_put(RoomParts.carton.bind(Vector3(0.44, 0.32, 0.34), 1, "HANDSCHUHE", true), 25.75, 1.9, 74.0)
	_shade(RoomParts.at(25.75, 0, 1.9), 0.7, 0.6, 0.001)
	_put(RoomParts.gloves.bind(3), 26.15, 2.2, 30.0)


func _larder() -> void:
	var room := Entrance.LARDER
	var south := room.end.y - 0.06
	var north := room.position.y + 0.06
	var west := room.position.x + 0.07
	var east := room.end.x - 0.1
	_shelf(37.95, north, 0.0, SHELF, _larder_load, 1)
	_shelf(40.3, north, 0.0, SHELF, _larder_load, 2)
	_shelf(east, 5.3, -90.0, SHELF, _larder_load, 4)
	var tones: Array[Color] = [Color(0.08, 0.26, 0.5), Color(0.55, 0.07, 0.05), Color(0.08, 0.32, 0.16)]
	# Volle Kisten, daneben Leergut
	for stack: Array in [[0, 5, false], [1, 4, false], [2, 3, true], [3, 5, true]]:
		var x: float = west + 0.35 + stack[0] * 0.44
		for i: int in stack[1]:
			_put(RoomParts.crate.bind(tones[(stack[0] + i / 3) % 3], stack[2]), x, south - 0.18 + _dice.randf_range(-0.006, 0.006), 180.0 + _dice.randf_range(-2, 2), i * 0.262)
	var whole := RoomParts.at(west + 1.01, 0, south, Vector3(0, 180, 0))
	_solid(whole, Vector3(1.8, 1.3, 0.35))
	_shade(whole, 2.0, 0.7, 0.25)
	_put(RoomParts.sack_of_empties, west + 2.15, south - 0.27, 20.0)
	_shade(RoomParts.at(west + 2.15, 0, south - 0.27), 0.8, 0.7, 0.001)
	var chest := _put(RoomParts.freezer, 38.7, south, 180.0)
	_solid(chest, Vector3(1.32, 0.92, 0.66))
	_shade(chest, 1.6, 0.9, 0.4)
	RoomParts.pour(_geo, _part(RoomParts.carton.bind(Vector3(0.38, 0.28, 0.32), 0, "BECHER")), chest * RoomParts.at(-0.35, 0.903, 0.3, Vector3(0, 9, 0)))
	var cooler := _put(RoomParts.fridge, 39.9, south, 180.0)
	_solid(cooler, Vector3(0.7, 1.95, 0.66))
	_shade(cooler, 1.0, 0.9, 0.4)
	_print("ordnung", 0.18, RoomParts.at(west + 0.004, 1.5, 5.5, Vector3(0, 90, 2)))
	_put(RoomParts.broom.bind(0), west, 5.85, 90.0)
	# Rollwagen, mitten beim Einräumen
	var trolley := _put(RoomParts.trolley.bind(Color(0.5, 0.1, 0.07)), 37.75, 5.3, 6.0)
	_solid(trolley, Vector3(1.0, 0.95, 0.6), 0.001)
	_shade(trolley, 1.2, 0.8, 0.001)
	for part: Array in [[RoomParts.carton.bind(Vector3(0.38, 0.28, 0.32), 1, "KAFFEE"), -0.2, 0.0, -5.0], [RoomParts.carton.bind(Vector3(0.3, 0.22, 0.32), 0, "ZUCKER"), -0.21, 0.283, 7.0],
			[RoomParts.cans.bind(9, Color(0.7, 0.1, 0.06)), 0.22, 0.0, 3.0]]:
		RoomParts.pour(_geo, _part(part[0]), trolley * RoomParts.at(part[1], 0.212 + part[2], 0, Vector3(0, part[3], 0)))
