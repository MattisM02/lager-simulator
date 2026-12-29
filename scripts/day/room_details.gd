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
var _rooms: Array[Room] = []
## Was man benutzen kann, bis sein Raum steht: [Ding, Platz]
var _things: Array[Array] = []
## Höhe des Fußbodens, auf dem gerade aufgestellt wird. Das Chefbüro liegt oben.
var _floor := Entrance.FLOOR
## Eine Spiegelung für alle Räume: Sie zieht mit in den Raum, in dem man steht, und wird dort einmal aufgenommen.
var _probe := ReflectionProbe.new()
var _reflected: Room


## Ein eingerichteter Raum und von wo man hineinsieht.
class Room:
	var node: Node3D
	var area: Rect2
	var low: float
	var high: float
	## Türen, durch die man hineinsieht, wenn sie offen sind
	var doors: Array[SwingDoor] = []
	## Öffnungen ohne Tür: [Mitte, von diesen Flächen aus]
	var gaps: Array[Array] = []

	func holds(at: Vector3) -> bool:
		return at.y > low - 0.3 and at.y < high and area.has_point(Vector2(at.x, at.z))

	func is_seen(eye: Vector3) -> bool:
		if holds(eye):
			return true
		if eye.y < low - 0.3 or eye.y > high:
			return false
		var here := Vector2(eye.x, eye.z)
		for door in doors:
			if door.openness() > 0.0 and here.distance_to(Vector2(door.position.x, door.position.z)) < SEEN_FROM:
				return true
		for gap in gaps:
			if here.distance_to(gap[0]) < SEEN_FROM and (gap[1] as Rect2).has_point(here):
				return true
		return false


func _init(home: Entrance) -> void:
	name = "RoomDetails"
	_home = home
	_dice.seed = 77


func _ready() -> void:
	HallSounds.fans.clear()
	_room(&"Store", Entrance.STORE, Vector2(Entrance.STORE.end.x, Entrance.STORE_DOOR), _store)
	_room(&"Men", Entrance.MEN, Vector2(Entrance.HALLWAY_EAST, Entrance.MEN_DOOR), _men)
	_room(&"Women", Entrance.WOMEN, Vector2(Entrance.HALLWAY_EAST, Entrance.WOMEN_DOOR), _women)
	_room(&"Toilet", Entrance.TOILET, Vector2(Entrance.HALLWAY_EAST, Entrance.TOILET_DOOR), _toilet)
	_room(&"Larder", Entrance.LARDER, Vector2(Entrance.HALLWAY_EAST, Entrance.LARDER_DOOR), _larder)
	StaffRooms.new(self).furnish()
	_made.clear()
	_build_probe()


## Richtet einen Raum ein. door_at: Mitte seiner Tür; steht dort keine, sieht man ihn nur von innen oder durch gaps.
func _room(title: StringName, area: Rect2, door_at: Vector2, fill: Callable, parent: Node3D = self) -> Room:
	var room := Room.new()
	room.area = area.grow(0.15)
	room.low = _floor
	room.high = _floor + Entrance.ROOF
	_geo = Geo.new()
	fill.call()
	# Auf hellen Fliesen überstrahlt das Licht zarte Flecken.
	_soil(area, door_at, 9, 0.6 if title in [&"Men", &"Women", &"Toilet", &"Kitchen"] else 0.38)
	room.node = _finish(title, parent)
	for door in _home.doors():
		if Vector2(door.position.x, door.position.z).distance_to(door_at) < 0.6 and absf(door.position.y - _floor) < 1.0:
			room.doors.append(door)
	_rooms.append(room)
	return room


## Macht aus allem, was seit dem letzten Mal aufgestellt wurde, einen Knoten.
func _finish(title: StringName, parent: Node3D) -> MeshInstance3D:
	var node := _geo.instance(parent, title, true)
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
	return node


func _process(_delta: float) -> void:
	var game := _home.game()
	var eye := get_viewport().get_camera_3d().global_position
	var above := game.hall.openness() > 0.0 and eye.y < SEEN_FROM_ABOVE
	var inside: Room
	for room in _rooms:
		if room.holds(eye):
			inside = room
		room.node.visible = above or game.warm_up or room.is_seen(eye)
	if inside != _reflected and not game.warm_up:
		_reflected = inside
		_reflect()


func _build_probe() -> void:
	_probe.interior = true
	_probe.box_projection = true
	_probe.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
	_probe.blend_distance = 0.05
	_probe.max_distance = 12.0
	_probe.intensity = 1.3
	_probe.visible = false
	add_child(_probe)
	# Das Chefbüro sieht man auch, wenn die Räume am Eingang ausgeblendet sind.
	_probe.top_level = true


## Nimmt die Spiegelung neu auf. Der Himmel von draußen spiegelt so lange nicht, seine Aufnahme liegt sonst über den Räumen.
func _reflect() -> void:
	for sky: ReflectionProbe in get_tree().get_nodes_in_group("sky_probes"):
		sky.visible = _reflected == null
	_probe.visible = _reflected != null
	if _reflected == null:
		return
	var area := _reflected.area
	_probe.origin_offset = Vector3(-3.4, 0.1, 0.6) if area.has_point(Entrance.TOILET.get_center()) else Vector3(0, 0.2, 0)
	_probe.size = Vector3(area.size.x, Entrance.CEILING + 0.1, area.size.y)
	# Ein Hauch daneben genügt, damit sie neu aufgenommen wird.
	var middle := _reflected.low + Entrance.CEILING / 2
	var lift := 0.002 if absf(_probe.position.y - middle) < 0.001 else 0.0
	_probe.position = Vector3(area.get_center().x, middle + lift, area.get_center().y)


# --- Aufstellen ---------------------------------------------------------------------------------


## Gleiche Teile werden nur einmal gebaut.
func _part(make: Callable) -> Geo:
	var key := [make.get_method(), make.get_bound_arguments()]
	if not _made.has(key):
		_made[key] = make.call()
	return _made[key]


## Stellt ein Teil auf: x, z in der Welt, y ab Fußboden. yaw 0 schaut nach +Z, 90 nach +X.
func _put(make: Callable, x: float, z: float, yaw := 0.0, y := 0.0, tilt := Vector3.ZERO) -> Transform3D:
	var place := RoomParts.at(x, _floor + y, z, Vector3(0, yaw, 0))
	RoomParts.pour(_geo, _part(make), place * RoomParts.at(0, 0, 0, tilt))
	return place


## Deckenlüfter, man hört ihn leise aus der Nähe.
func _fan(x: float, z: float) -> void:
	HallSounds.fans.append(_put(RoomParts.fan, x, z, 0.0, Entrance.CEILING).origin)


## Etwas zum Benutzen, Platz wie beim Teil daneben.
func _use(thing: Usable, place: Transform3D) -> void:
	_things.append([thing, place])


## Lichtschalter neben der Tür, auf der Raumseite.
func _switch(area: Rect2, door: Vector2, inset := 0.072, beside := 0.72) -> void:
	var east := area.get_center().x > door.x
	_use(RoomThings.Switch.new(_home, area, _floor), RoomParts.at(area.position.x + inset if east else area.end.x - inset, _floor, door.y - beside, Vector3(0, 90.0 if east else -90.0, 0)))


## Milchglas für die Fenster der Umkleiden: Dort schaut niemand hinein.
static func frosted() -> StandardMaterial3D:
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.86, 0.9, 0.9, 0.94)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.9
	return glass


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
	_geo.sheet(Rooms.stain(Color(0.1, 0.09, 0.08), strength), Vector2(2.6, 1.2), Vector3(door.x + way * 1.3, _floor + 0.0031, door.y), Vector3(-90, 0, 0))
	for i in spots:
		var size := _dice.randf_range(0.25, 0.9)
		_geo.sheet(Rooms.stain(_pick([Color(0.12, 0.1, 0.08), Color(0.07, 0.07, 0.08), Color(0.2, 0.15, 0.09)]), strength), Vector2(size, size * _dice.randf_range(0.5, 1.0)),
				Vector3(_dice.randf_range(inside.position.x, inside.end.x), _floor + 0.0032 + i * 0.0001, _dice.randf_range(inside.position.y, inside.end.y)), Vector3(-90, _dice.randf_range(0, 180), 0))
	var edge := Rooms.stain(Color(0.1, 0.09, 0.07), strength * 1.15)
	for z: float in [inside.position.y, inside.end.y]:
		var turn := 0.0 if z < inside.get_center().y else 180.0
		_geo.sheet(edge, Vector2(inside.size.x * 1.1, 0.5), Vector3(inside.get_center().x, _floor + 0.0034, z), Vector3(-90, 0, 0))
		for i in 3:
			# Hochgespritzter Dreck und Abrieb an der Wand
			_geo.sheet(edge, Vector2(_dice.randf_range(0.6, 1.6), _dice.randf_range(0.25, 0.5)), Vector3(_dice.randf_range(inside.position.x + 0.5, inside.end.x - 0.5), _floor + 0.12, z - signf(z - inside.get_center().y) * 0.004), Vector3(0, turn, 0))
	for x: float in [inside.position.x, inside.end.x]:
		_geo.sheet(edge, Vector2(0.5, inside.size.y * 1.1), Vector3(x, _floor + 0.0035, inside.get_center().y), Vector3(-90, 0, 0))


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
	var whole := RoomParts.at(middle.x, _floor, middle.y, Vector3(0, yaw, 0))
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
		var place := RoomParts.at(from.x, _floor, from.y, Vector3(0, yaw, 0)) * RoomParts.at(i * 0.95, 0, 0)
		RoomParts.pour(_geo, _part(RoomParts.sink), place)
		_use(RoomThings.Tap.new(), place)
		if i % 2 == 0:
			var beside := place * RoomParts.at(0.475, 0, 0)
			RoomParts.pour(_geo, _part(RoomParts.soap_dispenser), beside)
			_use(RoomThings.Soap.new(), beside)
	var whole := RoomParts.at(from.x, _floor, from.y, Vector3(0, yaw, 0)) * RoomParts.at((count - 1) * 0.475, 0, 0)
	_solid(whole, Vector3((count - 1) * 0.95 + 0.56, 0.9, 0.42))
	# Spritzer vor den Becken
	_geo.sheet(Rooms.stain(Color(0.05, 0.06, 0.07), 0.35), Vector2(count * 0.8, 0.8), whole * Vector3(0.1, 0.0035, 0.75), Vector3(-90, yaw, 0))


func _bin(x: float, z: float, color: Color, lid := false) -> void:
	var place := _put(RoomParts.bin.bind(color, lid), x, z, _dice.randf_range(-8, 8))
	_shade(place, 0.6, 0.6, 0.001)


# --- Räume --------------------------------------------------------------------------------------


## Innenkanten eines Raums an der Ostseite des Flurs: Außenwand im Osten, sonst dünne Zwischenwände.
func _inside(room: Rect2) -> Rect2:
	return Rect2(room.position + Vector2(0.07, 0.06), room.size - Vector2(0.17, 0.12))


func _men() -> void:
	_switch(Entrance.MEN, Vector2(Entrance.HALLWAY_EAST, Entrance.MEN_DOOR))
	var room := _inside(Entrance.MEN)
	var west := room.position.x
	var north := room.position.y
	var east := room.end.x
	var south := room.end.y
	var middle := west + 8.75
	# Spinde: Südwand mit dem eigenen, in der Mitte zwei Reihen Rücken an Rücken
	_lockers(Vector2(Entrance.MEN_LOCKER.x - 2.4, south - 0.04), Vector2(0.4, 0), 28, 180.0, 1, 6)
	_lockers(Vector2(middle - 2.8, north + 5.55), Vector2(0.4, 0), 15, 180.0, 29)
	_lockers(Vector2(middle - 2.8, north + 5.55), Vector2(0.4, 0), 15, 0.0, 44)
	# Bänke zwischen den Reihen
	var blue := RoomParts.sports_bag.bind(RoomParts.CLOTHS[0])
	var red := RoomParts.sports_bag.bind(RoomParts.CLOTHS[1])
	_hook_bench(middle - 1.4, north + 7.75, 0.0, 3.8, [-1.35, -0.45, 1.05], [-1.05, 0.15, 1.35], 0.6, RoomParts.TOWELS[0],
			[[RoomParts.shoes.bind(0), -1.3, 0.157, 0.0, 3.0], [RoomParts.shoes.bind(1), -0.6, 0.157, 0.0, -5.0], [RoomParts.shoes.bind(0), 0.5, 0.157, 0.0, 175.0], [RoomParts.shoes.bind(2), 1.2, 0.157, 0.0, 8.0],
			[RoomParts.backpack.bind(RoomParts.CLOTHS[2]), 1.4, 0.465, 0.06, 5.0], [RoomParts.helmet.bind(Color(0.9, 0.9, 0.88)), -0.3, 0.465, -0.05, 40.0], [red, -1.35, 0.465, 0.0, 4.0]])
	_bench(middle + 2.3, north + 7.75, 0.0, 2.6, false, [[RoomParts.folded_towels.bind(2), -0.9, 0.465, 0.0, 14.0], [blue, 0.6, 0.465, 0.0, -8.0], [RoomParts.shoes.bind(0), -0.2, 0.157, 0.0, 6.0],
			[RoomParts.shoes.bind(2), 0.9, 0.157, 0.02, -4.0], [RoomParts.shoes.bind(1), 0.2, 0.0, 0.42, 24.0]])
	_hook_bench(middle + 0.1, north + 3.0, 0.0, 3.8, [-1.05, 0.15, 0.75], [-1.35, 1.05], -0.45, RoomParts.TOWELS[2],
			[[RoomParts.shoes.bind(2), -1.4, 0.157, 0.0, -6.0], [RoomParts.shoes.bind(0), 0.1, 0.157, 0.0, 4.0], [RoomParts.shoes.bind(1), 1.3, 0.157, 0.0, 178.0],
			[RoomParts.folded_towels.bind(3), -1.2, 0.465, 0.0, -9.0], [RoomParts.backpack.bind(RoomParts.CLOTHS[3]), 1.1, 0.465, 0.05, -7.0]])
	# Bank vor der Waschzeile
	_hook_bench(west + 3.6, north + 4.3, 90.0, 3.2, [-1.05, 0.45], [-0.45, 1.05], 0.15, RoomParts.TOWELS[1],
			[[RoomParts.shoes.bind(1), -1.0, 0.157, 0.0, 8.0], [RoomParts.shoes.bind(2), 0.7, 0.157, 0.0, -11.0],
			[RoomParts.folded_towels.bind(2), 0.9, 0.465, 0.0, 6.0], [blue, -0.5, 0.465, 0.0, 12.0]])
	# Waschzeile an der Flurwand, vom Eingang nach hinten
	_wash(Vector2(west, north + 6.25), 90.0, 5)
	for i in 2:
		_use(RoomThings.Dryer.new(true), _put(RoomParts.hair_dryer, west, north + 0.95 - i * 0.45, 90.0))
	_put(RoomParts.tall_mirror, west + 0.75, north)
	_put(RoomParts.tall_mirror, west + 1.45, north)
	_laundry(west + 2.35, north + 0.32, 0.0)
	_laundry(west + 3.0, north + 0.32, 4.0)
	_put(RoomParts.floor_drain, west + 1.4, north + 3.6)
	# Fensterwände: Heizkörper, darüber bleibt frei; in den Ecken Haken und Eimer
	_radiator(middle - 1.0, north, 0.0, 1.8)
	_radiator(middle + 1.4, north, 0.0, 1.8)
	_radiator(east, north + 2.6, -90.0, 1.8)
	_radiator(east, north + 7.7, -90.0, 1.4)
	_bin(east - 0.25, north + 0.3, Color(0.2, 0.22, 0.24), true)
	_bin(east - 0.25, south - 0.8, Color(0.2, 0.22, 0.24), true)
	# Neben der Tür
	var rail := _put(RoomParts.hook_rail.bind(1.5), west, south - 1.05, 90.0)
	_jackets(rail, [-0.43, 0.01, 0.45], 1.695, 0.085)
	_put(RoomParts.shoes.bind(0), west + 0.2, south - 1.3, 84.0)
	_print("ordnung", 0.18, RoomParts.at(west + 0.004, 1.5, north + 6.85, Vector3(0, 90, -2)))
	for x: float in [west + 3.0, middle + 1.0]:
		_fan(x, north + 2.0)
		_fan(x, south - 1.9)


func _women() -> void:
	_switch(Entrance.WOMEN, Vector2(Entrance.HALLWAY_EAST, Entrance.WOMEN_DOOR))
	var room := _inside(Entrance.WOMEN)
	var west := room.position.x
	var north := room.position.y
	var east := room.end.x
	var south := room.end.y
	_lockers(Vector2(Entrance.WOMEN_LOCKER.x - 2.4, north + 0.04), Vector2(0.4, 0), 28, 0.0, 61, 6)
	_lockers(Vector2(west + 0.75, south - 0.04), Vector2(0.4, 0), 9, 180.0, 89)
	var row := north + 3.4
	_hook_bench(west + 6.6, row, 0.0, 3.2, [-0.75, 0.15, 1.05], [-0.45, 0.45], -1.15, RoomParts.TOWELS[3],
			[[RoomParts.shoes.bind(1), -1.0, 0.157, 0.0, 4.0], [RoomParts.shoes.bind(0), 0.3, 0.157, 0.0, -3.0], [RoomParts.shoes.bind(2), 1.0, 0.157, 0.0, 180.0],
			[RoomParts.backpack.bind(RoomParts.CLOTHS[3]), -1.1, 0.465, 0.06, -6.0], [RoomParts.folded_towels.bind(3), 0.9, 0.465, 0.0, 8.0]])
	_hook_bench(west + 10.2, row, 0.0, 2.6, [-0.75, 0.45], [-0.15, 0.75], 0.15, RoomParts.TOWELS[1],
			[[RoomParts.shoes.bind(2), -0.7, 0.157, 0.0, -4.0], [RoomParts.shoes.bind(1), 0.6, 0.157, 0.0, 6.0], [RoomParts.sports_bag.bind(RoomParts.CLOTHS[1]), 0.5, 0.465, 0.0, 6.0]])
	_wash(Vector2(east - 2.4, south), 180.0, 4)
	for i in 2:
		_use(RoomThings.Dryer.new(true), _put(RoomParts.hair_dryer, east - 1.45 + i * 0.45, south, 180.0))
	_put(RoomParts.tall_mirror, east - 0.45, south, 180.0)
	_laundry(west + 4.75, south - 0.32, 180.0)
	_put(RoomParts.floor_drain, east - 3.6, south - 1.3)
	_radiator(east, north + 2.2, -90.0, 1.8)
	_radiator(east, north + 5.2, -90.0, 1.4)
	var rail := _put(RoomParts.hook_rail.bind(1.5), west, south - 1.9, 90.0)
	_jackets(rail, [-0.43, 0.01, 0.45], 1.695, 0.085)
	_put(RoomParts.shoes.bind(1), west + 0.2, south - 2.2, 86.0)
	_print("ordnung", 0.18, RoomParts.at(west + 0.004, 1.5, north + 1.9, Vector3(0, 90, 2)))
	_fan(west + 3.5, south - 2.0)
	_fan(east - 3.0, south - 1.6)


## Bank mit Haken in der Mitte: vorn und hinten hängen Jacken, towel an der Stelle spare.
func _hook_bench(x: float, z: float, yaw: float, length: float, front: Array, back: Array, spare: float, towel: Color, things: Array) -> void:
	_bench(x, z, yaw, length, true, things)
	var rack := RoomParts.at(x, _floor, z, Vector3(0, yaw, 0))
	_jackets(rack, front, 1.655, 0.082)
	_jackets(rack, back, 1.655, -0.082)
	RoomParts.pour(_geo, _part(RoomParts.towel.bind(towel)), rack * RoomParts.at(spare, 1.712, 0))


## Becken ab from, daneben Papiertücher mit Eimer.
func _wash(from: Vector2, yaw: float, count: int) -> void:
	_sinks(from, count, yaw)
	var start := RoomParts.at(from.x, _floor, from.y, Vector3(0, yaw, 0))
	var paper := start * Vector3(count * 0.95 - 0.1, 0, 0)
	_use(RoomThings.Towel.new(), _put(RoomParts.towel_dispenser, paper.x, paper.z, yaw))
	var under := start * Vector3(count * 0.95 - 0.1, 0, 0.25)
	_bin(under.x, under.z, Color(0.75, 0.76, 0.76))
	_print("haende", 0.24, start * RoomParts.at(0.475 + 0.95, 1.62, 0.004))


func _radiator(x: float, z: float, yaw: float, length: float) -> void:
	_solid(_put(RoomParts.radiator.bind(length), x, z, yaw), Vector3(length + 0.1, 0.7, 0.13))


func _laundry(x: float, z: float, yaw: float) -> void:
	var place := _put(RoomParts.laundry, x, z, yaw)
	_solid(place, Vector3(0.52, 0.84, 0.42), 0.001)
	_shade(place, 0.8, 0.7, 0.001)


func _toilet() -> void:
	_switch(Entrance.TOILET, Vector2(Entrance.HALLWAY_EAST, Entrance.TOILET_DOOR))
	var room := _inside(Entrance.TOILET)
	var west := room.position.x
	var north := room.position.y
	var east := room.end.x
	var south := room.end.y
	const FRONT := 1.46
	const WIDE := 0.94
	const DOOR := 0.72
	var board := Color(0.5, 0.63, 0.64)
	# Gefliest bis zur Höhe der Längswände, auch die Vorwand hinter den Becken
	var tiles := Rooms.tiles(Color(0.88, 0.9, 0.9))
	_geo.box(tiles, Vector3(0.012, 1.6, south - north), Vector3(east - 0.006, 0.8, (north + south) / 2))
	for part: Array in [[north, Entrance.TOILET_DOOR - 0.56], [Entrance.TOILET_DOOR + 0.56, south]]:
		_geo.box(tiles, Vector3(0.012, 1.6, part[1] - part[0]), Vector3(west + 0.006, 0.8, (part[0] + part[1]) / 2))
	# zu, besetzt?
	var states := [[false, false], [true, false], [true, true], [false, false], [true, false], [false, false], [true, false], [false, false]]
	var count := states.size()
	var left := east - count * WIDE
	var post := (WIDE - DOOR) / 2
	for i in count:
		var x := left + i * WIDE
		var place := _put(RoomParts.toilet.bind(not states[i][1]), x + WIDE / 2 - 0.04, north)
		_solid(place, Vector3(0.36, 0.45, 0.55))
		_use(RoomThings.Flush.new(false), place)
		RoomParts.pour(_geo, _part(RoomParts.paper_holder), RoomParts.at(x + 0.018, 0, north + 0.72, Vector3(0, 90, 0)))
		for end: float in [post / 2, WIDE - post / 2]:
			_put(RoomParts.panel.bind(post, board), x + end, north + FRONT)
			_home._solid(Vector3(post, 2.0, 0.05), Vector3(x + end, 1.0, north + FRONT))
		_use(RoomThings.Stall.new(DOOR - 0.01, states[i][0], states[i][1]), RoomParts.at(x + post + 0.005, 0, north + FRONT))
		_put(RoomParts.panel.bind(FRONT, board), x, north + FRONT / 2, 90.0)
		_home._solid(Vector3(0.05, 2.0, FRONT), Vector3(x, 1.0, north + FRONT / 2))
		for z: float in [0.12, FRONT - 0.05]:
			_geo.cylinder(RoomParts.steel(), 0.016, 0.15, Vector3(x, 0.075, north + z), Vector3.ZERO, -1.0, 12)
			_geo.cylinder(RoomParts.steel(), 0.032, 0.008, Vector3(x, 0.004, north + z), Vector3.ZERO, -1.0, 14)
		_geo.sheet(Rooms.stain(Color(0.35, 0.28, 0.12), 0.7), Vector2(0.55, 0.6), Vector3(x + 0.45 * WIDE, 0.0045, north + 0.35), Vector3(-90, 0, 0))
		if states[i][1]:
			_put(RoomParts.shoes.bind(1), x + 0.5 * WIDE - 0.04, north + 0.78)
	_geo.box(RoomParts.steel(), Vector3(count * WIDE, 0.035, 0.035), Vector3(left + count * WIDE / 2, 2.015, north + FRONT), Vector3.ZERO, 0.006)
	_geo.sheet(Rooms.stain(Color(0.08, 0.1, 0.1), 0.22), Vector2(0.9, 0.35), Vector3(left - 0.0152, 0.4, north + 0.8), Vector3(0, -90, 0))
	# Südwand: Becken, dann Urinale mit Blenden
	_wash(Vector2(left - 0.55, south), 180.0, 4)
	const STALLS := 6
	for i in STALLS + 1:
		var x := left + 0.35 + i * 0.76
		_put(RoomParts.panel.bind(0.42, board, 0.45, 1.35), x, south - 0.21, 90.0)
		if i < STALLS:
			_use(RoomThings.Flush.new(true), _put(RoomParts.urinal, x + 0.38, south, 180.0))
			_geo.sheet(Rooms.stain(Color(0.35, 0.3, 0.1), 0.6), Vector2(0.5, 0.45), Vector3(x + 0.38, 0.0032, south - 0.38), Vector3(-90, 0, 0))
	_home._solid(Vector3(STALLS * 0.76 + 0.07, 1.35, 0.42), Vector3(left + 0.35 + STALLS * 0.38, 0.675, south - 0.21))
	_radiator(east - 1.3, south, 180.0, 1.4)
	_bin(east - 0.3, south - 0.25, Color(0.2, 0.22, 0.24), true)
	# Nordwand vor den Kabinen
	for i in 2:
		_use(RoomThings.Dryer.new(false), _put(RoomParts.hand_dryer, west + 0.9 + i * 0.75, north))
	_print("putzplan", 0.42, RoomParts.at(west + 2.4, 1.55, north + 0.004, Vector3(0, 0, 1)))
	_print("ordnung", 0.16, RoomParts.at(west + 3.0, 1.5, north + 0.004, Vector3(0, 0, -2)))
	_radiator(west + 3.6, north, 0.0, 1.0)
	_put(RoomParts.floor_drain, left - 1.6, north + 1.95)
	_put(RoomParts.floor_drain, left + 3.4, north + 1.95)
	_fan(west + 2.4, (north + south) / 2)
	_fan(east - 3.0, south - 0.8)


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
	_switch(Entrance.STORE, Vector2(Entrance.STORE.end.x, Entrance.STORE_DOOR), 0.102)
	var room := Entrance.STORE
	var south := room.end.y - 0.1
	var north := room.position.y + 0.15
	var west := room.position.x + 0.15
	var east := room.end.x - 0.1
	# Regalgang: Westwand ganz, Ostwand bis zum Palettenstapel
	for i in 6:
		_shelf(west, north + 1.25 + i * 2.37, 90.0, SHELF, _store_load, i + 1)
	for i in 3:
		_shelf(east, north + 1.25 + i * 2.37, -90.0, SHELF, _store_load, i + 8)
	var stack := _put(RoomParts.pallets.bind(6), east - 0.02, north + 8.15, -90.0)
	_solid(stack, Vector3(1.25, 0.9, 0.85))
	_shade(stack, 1.5, 1.1, 0.42)
	stack = _put(RoomParts.pallets.bind(3), east - 0.02, north + 9.55, -90.0)
	_solid(stack, Vector3(1.25, 0.45, 0.85))
	_shade(stack, 1.5, 1.1, 0.42)
	# Westen neben der Tür
	var rail := _put(RoomParts.hook_rail.bind(1.1), east, Entrance.STORE_DOOR - 1.5, -90.0)
	for part: Array in [[-0.45, RoomParts.VEST], [-0.23, RoomParts.VEST_YELLOW], [0.21, RoomParts.VEST]]:
		RoomParts.pour(_geo, _part(RoomParts.jacket.bind(part[1], true)), rail * RoomParts.at(part[0], 1.695, 0.085, Vector3(0, 0, _dice.randf_range(-3, 3))))
	# Südwand und Ecke: Sicherungen, Leiter, Putzzeug
	_put(RoomParts.fuse_box, west + 1.5, south, 180.0)
	var steps := _put(RoomParts.ladder, west + 2.4, south, 180.0)
	_solid(steps, Vector3(0.55, 2.0, 0.45))
	_shade(steps, 0.8, 0.6, 0.3)
	for i in 3:
		_put(RoomParts.broom.bind(i), west + 3.05 + i * 0.35, south, 180.0)
	var cart := _put(RoomParts.mop_cart, east - 0.35, south - 0.75, 92.0)
	_solid(cart, Vector3(0.95, 0.95, 0.48), 0.001)
	_shade(cart, 1.2, 0.8, 0.001)
	_put(RoomParts.wet_sign, west + 3.1, south - 0.55, 160.0)
	_put(RoomParts.bucket.bind(Color(0.1, 0.28, 0.62)), west + 3.55, south - 0.3, 40.0)
	_put(RoomParts.bucket.bind(Color(0.1, 0.28, 0.62)), west + 3.55, south - 0.3, 65.0, 0.06)
	# Im Gang: angebrochene Palette und Rollwagen
	_opened_pallet(west + 2.35, north + 3.3, 82.0)
	_trolley(west + 1.95, north + 9.4, 78.0, Color(0.1, 0.25, 0.5), [[RoomParts.carton.bind(Vector3(0.44, 0.32, 0.34), 0, "KLEBEBAND"), -0.15, 0.0, 4.0],
			[RoomParts.film_rolls.bind(2), 0.27, 0.0, 86.0], [RoomParts.gloves.bind(4), -0.15, 0.322, -12.0]])
	# Halb ausgepackter Karton
	_put(RoomParts.carton.bind(Vector3(0.44, 0.32, 0.34), 1, "HANDSCHUHE", true), west + 0.95, north + 7.2, 74.0)
	_shade(RoomParts.at(west + 0.95, 0, north + 7.2), 0.7, 0.6, 0.001)
	_put(RoomParts.gloves.bind(3), west + 1.35, north + 7.5, 30.0)


## Angebrochene Palette Kartons, längs in x.
func _opened_pallet(x: float, z: float, yaw: float) -> void:
	var base := _put(RoomParts.pallets.bind(1), x, z, yaw)
	_solid(base, Vector3(1.3, 0.9, 1.0), 0.42)
	_shade(base, 1.5, 1.1, 0.42)
	for i in 11:
		var layer := i / 6
		RoomParts.pour(_geo, _part(RoomParts.carton.bind(Vector3(0.38, 0.28, 0.38), (i + layer) % 3, RoomPrint.STORE_GOODS[2 if i == 8 else 7], i == 10)),
				base * RoomParts.at(-0.4 + (i % 6 % 3) * 0.4, 0.146 + layer * 0.282, 0.62 - (i % 6 / 3) * 0.4, Vector3(0, _dice.randf_range(-2, 2), 0)))


## Rollwagen. load: [Teil, Stelle längs, Höhe über der Fläche, Drehung]
func _trolley(x: float, z: float, yaw: float, color: Color, load: Array) -> void:
	var place := _put(RoomParts.trolley.bind(color), x, z, yaw)
	_solid(place, Vector3(1.0, 0.95, 0.65), 0.001)
	_shade(place, 1.2, 0.8, 0.001)
	for part: Array in load:
		RoomParts.pour(_geo, _part(part[0]), place * RoomParts.at(part[1], 0.212 + part[2], 0, Vector3(0, part[3], 0)))


func _larder() -> void:
	_switch(Entrance.LARDER, Vector2(Entrance.HALLWAY_EAST, Entrance.LARDER_DOOR))
	var room := _inside(Entrance.LARDER)
	var west := room.position.x
	var north := room.position.y
	var east := room.end.x
	var south := room.end.y
	for i in 4:
		_shelf(west + 3.7 + i * 2.37, north, 0.0, SHELF, _larder_load, i + 1)
	_shelf(east, south - 1.6, -90.0, SHELF, _larder_load, 6)
	var tones: Array[Color] = [Color(0.08, 0.26, 0.5), Color(0.55, 0.07, 0.05), Color(0.08, 0.32, 0.16)]
	# Volle Kisten, daneben Leergut
	var stacks := [[5, false], [4, false], [5, false], [3, true], [5, true], [4, true]]
	for k in stacks.size():
		for i: int in stacks[k][0]:
			_put(RoomParts.crate.bind(tones[(k + i / 3) % 3], stacks[k][1]), west + 0.35 + k * 0.44, south - 0.18 + _dice.randf_range(-0.006, 0.006), 180.0 + _dice.randf_range(-2, 2), i * 0.262)
	var whole := RoomParts.at(west + 0.13 + stacks.size() * 0.22, 0, south, Vector3(0, 180, 0))
	_solid(whole, Vector3(stacks.size() * 0.44, 1.3, 0.35))
	_shade(whole, stacks.size() * 0.44 + 0.2, 0.7, 0.25)
	for i in 2:
		_put(RoomParts.sack_of_empties, west + 3.2 + i * 0.6, south - 0.27, 20.0 + i * 130.0)
		_shade(RoomParts.at(west + 3.2 + i * 0.6, 0, south - 0.27), 0.8, 0.7, 0.001)
	for i in 2:
		var chest := _put(RoomParts.freezer, west + 5.2 + i * 1.45, south, 180.0)
		_solid(chest, Vector3(1.32, 0.92, 0.66))
		_shade(chest, 1.6, 0.9, 0.4)
		if i == 0:
			RoomParts.pour(_geo, _part(RoomParts.carton.bind(Vector3(0.38, 0.28, 0.32), 0, "BECHER")), chest * RoomParts.at(-0.35, 0.903, 0.3, Vector3(0, 9, 0)))
	for i in 3:
		var cooler := _put(RoomParts.fridge, west + 7.95 + i * 0.75, south, 180.0)
		_solid(cooler, Vector3(0.7, 1.95, 0.66))
		_shade(cooler, 1.0, 0.9, 0.4)
	_print("ordnung", 0.18, RoomParts.at(west + 0.004, 1.5, Entrance.LARDER_DOOR + 1.1, Vector3(0, 90, 2)))
	_put(RoomParts.broom.bind(0), west, Entrance.LARDER_DOOR + 1.45, 90.0)
	# Rollwagen, mitten beim Einräumen
	_trolley(west + 4.6, north + 1.85, 6.0, Color(0.5, 0.1, 0.07), [[RoomParts.carton.bind(Vector3(0.38, 0.28, 0.32), 1, "KAFFEE"), -0.2, 0.0, -5.0],
			[RoomParts.carton.bind(Vector3(0.3, 0.22, 0.32), 0, "ZUCKER"), -0.21, 0.283, 7.0], [RoomParts.cans.bind(9, Color(0.7, 0.1, 0.06)), 0.22, 0.0, 3.0]])
