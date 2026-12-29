class_name DriveScene
extends Node3D
## Die Welt der Heimfahrt aus dem Auto gesehen: Gewerbegebiet, Landstraße, Dorf, eigene Einfahrt.
## Alles steht dort, wo Drive es rechnet. Autos (CarModel), der Wagen von innen (Cockpit) und die Straße (RoadKit) kommen aus
## scripts/road; Trecker, Zug, Schranke und Bagger sind noch Platzhalter. Lebt in einem eigenen SubViewport und nur für die Fahrt.

const LANE := Drive.LANE
const HALF := 3.4
## Lichtstärke der eigenen Scheinwerfer bei voller Dunkelheit.
const HEADLIGHT := 52.0

var camera := Camera3D.new()

var _drive: Drive
var _game: Game
var _dice := RandomNumberGenerator.new()
var _car := Cockpit.new()
var _others := {}
## Je Ampel die drei Lampen, je Schranke Baum und Licht.
var _lamps := {}
var _barriers: Array[Node3D] = []
## Schranke: 0 zu, 1 offen.
var _open := 1.0
var _train: Node3D
var _dusk := 0.0
var _rain: MeshInstance3D
var _sway := Vector2.ZERO
var _headlight: SpotLight3D
var _steer := 0.0
var _aside := 0.0
var _yaw := 0.0
var _guest: Node3D
var _thanks := 0.0
var _gifts: MeshInstance3D
## Wer am Stand steht, siehe DriveStands.
var seller: Avatar
var _gifts_shown := -1
## Was noch zu bauen ist, der Reihe nach. RidePrep baut je Bild eins, sonst entsteht alles auf einmal.
var _left: Array[Callable] = []
var _rain_then := 0.0


func _init(game: Game, drive: Drive) -> void:
	name = "DriveScene"
	_game = game
	_drive = drive
	_dice.seed = hash(["fahrt", game.day.number])
	# 0 am Nachmittag, 1 wenn man erst spät losfährt.
	_dusk = _dusk_now()
	_rain_then = game.weather.rain
	_left = [_build_light, _build_ground, _build_road, _build_town, _build_village, _build_land, _build_trees, _build_stops, _build_home,
			DriveStands.build.bind(self, _drive), _build_car, _build_rain]
	for other in _drive.others:
		_left.append(func() -> void: _others[other] = _build_other(other))
	_left.append(show_drive.bind(0.0))


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func build_next() -> void:
	if _left:
		_left.pop_front().call()


func finish() -> void:
	while _left:
		build_next()


func shows(drive: Drive) -> bool:
	return drive == _drive


## Licht und Wetter sind eingebaut: Hat sich beides seitdem merklich geändert, gilt die Szene nicht mehr.
func is_dated() -> bool:
	return absf(_dusk_now() - _dusk) > 0.03 or absf(_game.weather.rain - _rain_then) > 0.1


func _dusk_now() -> float:
	return clampf((_game.day.minutes - Balance.DAY_END) / (Balance.DAY_LATEST - Balance.DAY_END), 0.0, 1.0)


# --- Bild für Bild ------------------------------------------------------------------------------


func show_drive(delta: float) -> void:
	var side := LANE + _drive.shift(_drive.at) + _drive.aside
	# Auf der Einfahrt steht der Wagen mittig.
	side *= 1.0 - smoothstep(_drive.length - 12.0, _drive.length - 6.0, _drive.at)
	var here := _drive.spot(_drive.at, side)
	var ahead := _drive.spot(_drive.at + 4.0, side)
	_car.transform = here
	var turn := wrapf(ahead.basis.get_euler().y - here.basis.get_euler().y, -PI, PI) * 4.0 - (_drive.shift(_drive.at + 3.0) - _drive.shift(_drive.at)) * 0.7 - clampf((_drive.aside - _aside) / maxf(delta, 0.001) * 0.16, -0.55, 0.55)
	# Beim Ausweichen dreht sich auch der Wagen ein wenig.
	_yaw = lerpf(_yaw, -(_drive.aside - _aside) / maxf(delta * maxf(_drive.speed, 3.0), 0.01), 1.0 - exp(-6.0 * delta))
	_aside = _drive.aside
	_car.transform.basis = here.basis.rotated(Vector3.UP, _yaw)
	_steer = lerpf(_steer, clampf(turn, -2.4, 2.4), 1.0 - exp(-7.0 * delta))
	_car.steer = _steer
	_car.speed = _drive.speed
	# Der Kopf nickt beim Bremsen und legt sich in die Kurve.
	var push := clampf(_drive.push, -7.0, 4.0)
	_sway = _sway.lerp(Vector2(-push * 0.012, _steer * _drive.speed * 0.002), 1.0 - exp(-6.0 * delta))
	camera.position = Cockpit.EYE + Vector3(_sway.y * 0.6, sin(_drive.at * 1.9) * (0.009 if _drive.aside > 5.0 else 0.0016) * minf(_drive.speed / 10.0, 1.0), push * 0.006)
	camera.rotation = Vector3(-0.14 - _sway.x * 0.5, _steer * 0.12, -_sway.y * 0.5)
	_car.blinker = 1 if _drive.blinks() or _drive.aside > 0.3 and _drive.aside < 3.5 else -1 if _drive.aside < -0.3 and _drive.aside > -2.5 else 0
	_show_others(delta)
	_show_guest()
	if _headlight:
		# Vor der eigenen Garage abgeblendet, sonst steht man vor einer weißen Wand.
		_headlight.light_energy = HEADLIGHT * maxf(_dusk, 0.35) * clampf((_drive.length - _drive.at) / 25.0, 0.08, 1.0)
	if seller:
		seller.update(null, 0.0, false, 0.0, false)
	_show_gifts()
	for stop in _drive.stops:
		_show_stop(stop, delta)


func _show_others(delta := 0.0) -> void:
	for other in _drive.others:
		if not _others.has(other):
			_others[other] = _build_other(other)
		var node: Node3D = _others[other]
		if other.way > 0:
			# Wer nach uns weiterfährt, bleibt auf der Straße und biegt nicht in unsere Einfahrt.
			var side := LANE + _drive.shift(other.at)
			node.transform = _after(other.at, side) if other.leaves > _drive.length else _drive.spot(other.at, side)
		else:
			# Nicht aus der eigenen Einfahrt, sondern von der Straße dahinter.
			node.visible = other.at < _drive.length + 65.0
			var place := _after(other.at, -LANE + minf(_drive.shift(other.at), 0.0) * 0.12)
			node.transform = Transform3D(place.basis.rotated(Vector3.UP, PI), place.origin)
		(node as CarModel).braking = other.braking and other.way > 0
		(node as CarModel).roll(other.speed * delta)
	for other: Drive.Other in _others.keys():
		if other not in _drive.others:
			(_others[other] as Node3D).queue_free()
			_others.erase(other)


## Wer im Dorf aus der Seitenstraße will: wartet quer, fährt heraus und bedankt sich mit dem Warnblinker.
func _show_guest() -> void:
	var chance := _drive.waiting()
	if chance == null:
		return
	if _guest == null:
		var look := Drive.Other.new()
		look.look = 1
		_guest = _build_other(look)
	_guest.visible = not chance.done
	_guest.transform = DriveStands.guest_at(_drive, chance, 1.0 - chance.left / Balance.DRIVE_LET)
	(_guest as CarModel).blinker = 1
	(_guest as CarModel).braking = chance.left == Balance.DRIVE_LET
	if chance.done:
		for other: Drive.Other in _others:
			if other.leaves > _drive.length and other.leaves < INF:
				_thanks += get_process_delta_time()
				(_others[other] as CarModel).blinker = 2 if _thanks < 3.0 else 0


func _show_stop(stop: Drive.Stop, delta: float) -> void:
	if stop.kind == &"bahn":
		var shut := stop.state != Drive.Light.GREEN
		_open = move_toward(_open, 0.0 if shut else 1.0, delta * 0.55)
		for barrier in _barriers:
			RoadKit.move_barrier(barrier, _open, shut, (Time.get_ticks_msec() / 500) % 2)
		var gone := stop.wait - stop.left if stop.state == Drive.Light.RED else -10.0
		_train.visible = gone > -9.0
		_train.position.x = 150.0 - gone * 34.0
		return
	RoadKit.show_light(_lamps[stop], [Drive.Light.RED, Drive.Light.YELLOW, Drive.Light.GREEN].find(stop.state))


# --- Welt ---------------------------------------------------------------------------------------


func _build_light() -> void:
	var world := WorldEnvironment.new()
	var air: Environment = (_game.get_node("WorldEnvironment") as WorldEnvironment).environment.duplicate()
	var cloudy := _game.weather.rain
	var sky := Sky.new()
	var look := (air.sky.sky_material as ShaderMaterial).duplicate() as ShaderMaterial
	var gold := Vector3(1.0, 0.8, 0.62).lerp(Vector3(0.24, 0.2, 0.32), _dusk)
	look.set_shader_parameter("tint", gold.lerp(Vector3(0.5, 0.52, 0.56), cloudy * 0.7))
	look.set_shader_parameter("warmth", lerpf(1.0, 0.0, cloudy))
	look.set_shader_parameter("stars", smoothstep(0.7, 1.0, _dusk))
	sky.sky_material = look
	air.sky = sky
	air.ambient_light_energy = lerpf(0.72, 0.62, _dusk)
	air.ambient_light_color = Color(0.86, 0.8, 0.78).lerp(Color(0.5, 0.55, 0.8), _dusk)
	air.fog_light_color = Color(0.86, 0.66, 0.47).lerp(Color(0.2, 0.2, 0.3), _dusk).lerp(Color(0.5, 0.52, 0.55), cloudy * 0.8)
	air.fog_depth_begin = 60.0
	air.fog_depth_end = lerpf(620.0, 300.0, cloudy)
	air.ssil_enabled = false
	air.ssr_enabled = false
	world.environment = air
	add_child(world)
	var sun := DirectionalLight3D.new()
	# Tief stehend und da, wo sie am Himmel zu sehen ist: lange Schatten über der Straße.
	sun.rotation_degrees = Vector3(lerpf(-19.0, -3.0, _dusk), _game.sun().rotation_degrees.y + _dice.randf_range(-3, 3), 0)
	sun.light_color = Color(1.0, 0.8, 0.57).lerp(Color(1.0, 0.5, 0.32), _dusk)
	sun.light_energy = lerpf(2.1, 0.25, _dusk) * (1.0 - cloudy * 0.8)
	sun.shadow_enabled = true
	sun.shadow_blur = 1.6
	sun.directional_shadow_max_distance = 110.0
	add_child(sun)


func _instance(geo: Geo, title: StringName, shade := true) -> MeshInstance3D:
	var node := geo.instance(self, title)
	if not shade:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


func _build_ground() -> void:
	var middle := _drive.points[_drive.points.size() / 2]
	var geo := Geo.new()
	geo.box(_field(Color(0.42, 0.62, 0.3)), Vector3(1500, 0.1, 1500), Vector3(middle.x, -0.12, middle.z))
	_instance(geo, &"Ground", false)


## Streifen längs der Straße, von/bis rechts der Mitte.
func _strip(mat: Material, from: float, to: float, left: float, right: float, high: float, step := 2.0) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_material(mat)
	var count := maxi(ceili((to - from) / step), 1)
	for i in count + 1:
		var place := lerpf(from, to, float(i) / count)
		for side: float in [left, right]:
			tool.set_normal(Vector3.UP)
			tool.set_uv(Vector2(side, place) * 0.2)
			tool.add_vertex(_drive.spot(place, side).origin + Vector3.UP * high)
	for i in count:
		for corner: int in [0, 2, 1, 1, 2, 3]:
			tool.add_index(i * 2 + corner)
	var node := MeshInstance3D.new()
	node.mesh = tool.commit()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


func _build_road() -> void:
	var end := _drive.length - 17.0
	# Die Straße reicht vor dem Start und hinter der eigenen Einfahrt weiter.
	var marks: Array[Vector2] = []
	for stop in _drive.stops:
		marks.append(Vector2(stop.at, 1))
	add_child(RoadKit.surface(_along_road, -60.0, end + 90.0, HALF, Vector2(4, 8), marks))
	_strip(Geo.textured("concrete", Color(0.55, 0.54, 0.52), 0.6), end, _drive.length, -1.5, 1.5, 0.05, 1.0)
	var gap := _drive.waiting()
	for side: float in [-1.0, 1.0]:
		for town: Array in [_drive.parts[0], [_drive.parts[2][0], end + (60.0 if side < 0.0 else 0.0)]]:
			var from: float = town[0]
			# Wo eine Seitenstraße mündet, ist der Gehweg unterbrochen.
			if gap and side > 0.0 and gap.at > from and gap.at < town[1]:
				add_child(RoadKit.pavement(_along_road, from, gap.at, side))
				from = gap.at + 6.0
			add_child(RoadKit.pavement(_along_road, from, town[1], side))


## Für RoadKit: die Strecke samt dem, was davor und dahinter liegt.
func _along_road(place: float, side := 0.0) -> Transform3D:
	if place < 0.0:
		var first := _drive.spot(0.0)
		return Transform3D(first.basis, first * Vector3(side, 0, -place))
	return _after(place, side)


func _put(node: Node3D, at: Transform3D) -> Node3D:
	add_child(node)
	node.transform = at
	return node


func _is_free(at: Vector3, room: float) -> bool:
	for i in range(0, _drive.points.size(), 5):
		if Vector2(at.x - _drive.points[i].x, at.z - _drive.points[i].z).length() < room:
			return false
	return true


func _build_town() -> void:
	for side: float in [-1.0, 1.0]:
		var place := 14.0
		var number := _dice.randi() % 50
		while place < _drive.parts[0][1] - 26.0:
			var hall := RoadKit.hall_block(number, _dusk)
			var size := RoadKit.size_of(hall)
			var where := _drive.spot(place + size.x / 2, side * (HALF + 8.0 + size.z / 2))
			_put(hall, Transform3D(where.basis.rotated(Vector3.UP, -side * PI / 2), where.origin))
			place += size.x + _dice.randf_range(6.0, 12.0)
			number += 1
	_street_lamps(6.0, _drive.parts[0][1])


func _street_lamps(from: float, to: float) -> void:
	var lit := _dusk > 0.25 or _game.weather.rain > 0.4
	var place := from
	while place < to:
		var foot := _drive.spot(place, -HALF - 0.6)
		_put(RoadKit.lamp(lit), Transform3D(foot.basis.rotated(Vector3.UP, PI), foot.origin))
		place += 32.0


func _build_village() -> void:
	var from: float = _drive.parts[2][0]
	var end := _drive.length - 17.0
	var number := _dice.randi() % 50
	for side: float in [-1.0, 1.0]:
		var place := from + 14.0
		while place < end + 70.0:
			var ahead := place > end - 20.0
			number += 1
			# Rechts am Ende steht das eigene Haus.
			if not (side > 0.0 and (ahead or DriveStands.needs(_drive, place))):
				var where := _after(place, side * _dice.randf_range(12.5, 15.0))
				_put(RoadKit.house(number, _dusk), Transform3D(where.basis.rotated(Vector3.UP, -side * PI / 2), where.origin))
				_put(RoadKit.hedge(9.0, _dice.randf_range(0.8, 1.3)), _after(place, side * (HALF + 2.9)))
			place += _dice.randf_range(17.0, 22.0)
	_street_lamps(from + 10.0, end)
	_put(RoadKit.sign(&"ort", "Kistenbach"), _drive.spot(from, HALF + 1.4))


## Wie Drive.spot, aber über die eigene Einfahrt hinaus geradeaus weiter.
func _after(place: float, side: float) -> Transform3D:
	var end := _drive.length - 17.0
	if place <= end:
		return _drive.spot(place, side)
	var last := _drive.spot(end)
	return Transform3D(last.basis, last * Vector3(side, 0, end - place))


func _build_land() -> void:
	var from: float = _drive.parts[1][0]
	var to: float = _drive.parts[1][1]
	var geo := Geo.new()
	var place := from + 10.0
	while place < to:
		for side: float in [-1.0, 1.0]:
			if not (side > 0.0 and DriveStands.needs(_drive, place)):
				_put(RoadKit.post(), _drive.spot(place, side * (HALF + 0.9)))
		place += 25.0
	if _drive.event == &"baustelle":
		_put(RoadKit.sign(&"baustelle"), _drive.spot(_drive.works.x - 95.0, HALF + 1.2))
	elif _drive.event == &"bahn":
		_put(RoadKit.sign(&"bahn"), _drive.spot(_drive.stops[-1].at - 95.0, HALF + 1.2))
	# Felder in Streifen neben der Straße
	var crops: Array[Color] = [Color(0.5, 0.42, 0.2), Color(0.28, 0.2, 0.12), Color(0.2, 0.32, 0.1), Color(0.62, 0.5, 0.2)]
	for side: float in [-1.0, 1.0]:
		var start := from + 15.0
		while start < to - 30.0:
			var stretch := minf(_dice.randf_range(60.0, 100.0), to - 10.0 - start)
			var left := (10.8 if DriveStands.needs(_drive, start + stretch / 2) or DriveStands.needs(_drive, start) or DriveStands.needs(_drive, start + stretch) else 9.0) if side > 0.0 else -75.0
			_strip(_field(crops[_dice.randi() % 4]), start, start + stretch, left, left + 66.0, -0.03, 6.0)
			start += stretch + 6.0
	# Heuballen
	for i in 7:
		var bale := _drive.spot(_dice.randf_range(from + 30.0, to - 20.0), (1.0 if i % 2 else -1.0) * _dice.randf_range(16.0, 42.0))
		geo.cylinder(Geo.textured("grass", Color(0.85, 0.68, 0.32), 0.8), 0.75, 1.3, bale * Vector3(0, 0.75, 0), Vector3(90, _dice.randf_range(0, 180), 0), -1.0, 18)
	_instance(geo, &"Land")


func _build_trees() -> void:
	var from: float = _drive.parts[1][0]
	var to: float = _drive.parts[1][1]
	var spots: Array[Array] = [[], [], []]
	for i in 190:
		# An der Straße stehen sie in Reihe, dahinter in Gruppen.
		var row := i < 34
		var along := lerpf(from + 14.0, to - 10.0, i / 34.0) if row else _dice.randf_range(-40.0, _drive.length + 60.0)
		var off := (1.0 if _dice.randf() < 0.5 else -1.0) * (_dice.randf_range(6.6, 7.6) if row else _dice.randf_range(34.0, 130.0))
		if row and off > 0.0 and DriveStands.needs(_drive, along):
			off += 6.5
		var origin := _after(along, off).origin if along > 0.0 else _drive.spot(0.0) * Vector3(off, 0, -along)
		if _is_free(origin, 6.0 if row else 24.0):
			spots[_dice.randi() % 3].append(Transform3D(Basis(Vector3.UP, _dice.randf() * TAU).scaled(Vector3.ONE * _dice.randf_range(0.85, 1.35)), origin))
	for variant in 3:
		var node := MultiMeshInstance3D.new()
		node.multimesh = MultiMesh.new()
		node.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		node.multimesh.mesh = Grounds._tree(variant)
		node.multimesh.instance_count = spots[variant].size()
		for i in spots[variant].size():
			node.multimesh.set_instance_transform(i, spots[variant][i])
		add_child(node)
	if _drive.event == &"frei":
		_build_balloon(_drive.spot(to, 95.0).origin + Vector3.UP * 46.0)


## Wie Gras, aber ohne Glanz: Die tiefe Sonne machte sonst ein Schneefeld daraus.
func _field(tone: Color) -> Material:
	var result := Geo.textured("grass", tone, 0.5).duplicate() as StandardMaterial3D
	result.metallic_specular = 0.0
	result.normal_enabled = false
	return result


## An ruhigen Tagen fährt ein Ballon mit.
func _build_balloon(at: Vector3) -> void:
	_put(RoadKit.balloon(_dusk > 0.1), Transform3D(Basis.IDENTITY, at))


func _build_stops() -> void:
	var geo := Geo.new()
	var black := Geo.material(Color(0.03, 0.033, 0.035), 0.6)
	for stop in _drive.stops:
		if stop.kind == &"bahn":
			_build_crossing(stop)
			continue
		_lamps[stop] = _put(RoadKit.traffic_light(), _drive.spot(stop.at + 1.2, HALF + 0.7))
	if _drive.works.y > 0.0:
		var place := _drive.works.x - 6.0
		while place < _drive.works.y + 6.0:
			var in_way := smoothstep(_drive.works.x - 8.0, _drive.works.x, place) * (1.0 - smoothstep(_drive.works.y, _drive.works.y + 8.0, place))
			_put(RoadKit.beacon(_dusk > 0.1), _drive.spot(place, lerpf(HALF, 0.75, in_way)))
			place += 4.0
		var pit := _drive.spot((_drive.works.x + _drive.works.y) / 2, 2.6)
		var turn := rad_to_deg(pit.basis.get_euler().y)
		var yellow := Geo.material(Color(0.95, 0.6, 0.03), 0.45)
		geo.box(yellow, Vector3(1.7, 1.1, 3.0), pit * Vector3(0.3, 1.0, 0), Vector3(0, turn, 0), 0.12)
		geo.box(Geo.material(Color(0.03, 0.04, 0.05), 0.1), Vector3(1.4, 1.1, 1.4), pit * Vector3(0.3, 2.0, 0.6), Vector3(0, turn, 0), 0.08)
		geo.rod(yellow, 0.14, pit * Vector3(0.3, 1.4, -1.4), pit * Vector3(0.3, 3.3, -3.2), 8)
		geo.rod(yellow, 0.11, pit * Vector3(0.3, 3.3, -3.2), pit * Vector3(0.3, 1.0, -4.6), 8)
		geo.box(black, Vector3(0.8, 0.6, 0.7), pit * Vector3(0.3, 0.7, -4.6), Vector3(20, turn, 0), 0.1)
		for x: float in [-0.65, 0.65]:
			geo.box(black, Vector3(0.42, 0.6, 3.2), pit * Vector3(0.3 + x, 0.3, 0), Vector3(0, turn, 0), 0.2)
		geo.sphere(Geo.textured("concrete", Color(0.4, 0.3, 0.2), 0.7), 1.6, pit * Vector3(1.0, -0.2, 8.0), Vector3(1, 0.6, 1.5), 16)
	_instance(geo, &"Stops")


func _build_crossing(stop: Drive.Stop) -> void:
	var rails := _drive.spot(stop.at + 7.0)
	_put(RoadKit.rails(320.0, HALF), rails)
	for side: float in [1.0, -1.0]:
		var foot := _drive.spot(stop.at + (1.5 if side > 0.0 else 12.5), side * (HALF + 0.8))
		var barrier := RoadKit.barrier()
		_put(barrier, Transform3D(foot.basis.rotated(Vector3.UP, 0.0 if side > 0.0 else PI), foot.origin))
		_barriers.append(barrier)
	_train = Node3D.new()
	var track := Node3D.new()
	add_child(track)
	track.transform = rails
	track.add_child(_train)
	# Fährt nach −X über die Straße.
	var cars := RoadKit.train(4, true)
	cars.rotation.y = PI / 2
	_train.add_child(cars)


## Das eigene Haus: Licht im Fenster, Briefkasten, Fahrrad am Zaun.
func _build_home() -> void:
	var geo := Geo.new()
	var end := _drive.spot(_drive.length)
	# Die Einfahrt endet vor der Garage, das Haus steht links daneben.
	var where := Transform3D(end.basis.rotated(Vector3.UP, 0.0), end * Vector3(-8.0, 0, -5.0))
	_put(RoadKit.house(7, _dusk), where)
	var yaw := rad_to_deg(end.basis.get_euler().y)
	var garage := end * Transform3D(Basis.IDENTITY, Vector3(0.6, 0, -7.4))
	geo.box(Geo.textured("concrete", Color(0.8, 0.74, 0.62), 0.4), Vector3(4.4, 2.8, 6.0), garage * Vector3(0, 1.4, 0), Vector3(0, yaw, 0))
	geo.box(Geo.material(Color(0.25, 0.33, 0.3), 0.6), Vector3(3.0, 2.2, 0.08), garage * Vector3(-0.2, 1.1, 3.0), Vector3(0, yaw, 0))
	for i in 5:
		geo.box(Geo.material(Color(0.17, 0.23, 0.21), 0.6), Vector3(3.0, 0.02, 0.09), garage * Vector3(-0.2, 0.4 + i * 0.4, 3.0), Vector3(0, yaw, 0))
	var glow := Geo.material(Color(1.0, 0.78, 0.45), 0.5, 0.0, 3.5)
	geo.box(glow, Vector3(0.16, 0.26, 0.14), garage * Vector3(-1.9, 2.2, 3.08), Vector3(0, yaw, 0), 0.03)
	var box := _drive.spot(_drive.length - 5.0, 2.2)
	geo.rod(Geo.material(Color(0.3, 0.2, 0.12), 0.9), 0.04, box.origin, box * Vector3(0, 1.0, 0), 8)
	geo.box(Geo.material(Color(0.75, 0.55, 0.06), 0.5), Vector3(0.36, 0.3, 0.24), box * Vector3(0, 1.1, 0), Vector3(0, yaw, 0), 0.04)
	_instance(geo, &"Home")
	var light := OmniLight3D.new()
	light.position = garage * Vector3(-1.9, 2.3, 3.8)
	light.light_color = Color(1.0, 0.75, 0.45)
	light.light_energy = lerpf(1.2, 3.0, _dusk)
	light.omni_range = 11.0
	add_child(light)


func _build_other(other: Drive.Other) -> Node3D:
	var car := CarModel.make(&"trecker" if other.kind == &"trecker" else other.sort, CarModel.COLORS[other.look % CarModel.COLORS.size()], 0.2 + other.look * 0.1)
	add_child(car)
	car.lights = _dusk > 0.1 or _game.weather.rain > 0.2
	car.beam = car.lights and other.way < 0
	return car


# --- Eigenes Auto -------------------------------------------------------------------------------


func _build_car() -> void:
	add_child(_car)
	_car.add_child(camera)
	camera.fov = 64.0
	camera.near = 0.04
	camera.far = 700.0
	camera.current = true
	_car.lights = _dusk > 0.1 or _game.weather.rain > 0.2
	_car.wiping = _game.weather.rain > 0.15
	# Etwas Licht von hinten durchs Fenster, abends der Schein der Armaturen, damit Lenkrad und Armaturen nie im Schwarzen verschwinden.
	var fill := OmniLight3D.new()
	fill.position = Vector3(-0.1, 0.95, 0.2)
	fill.light_color = Color(1.0, 0.9, 0.78).lerp(Color(1.0, 0.8, 0.58), _dusk)
	fill.light_energy = lerpf(1.1, 2.6, _dusk)
	# Flacher Abfall: Das dunkle Armaturenbrett bekommt mehr, die Hände davor nicht.
	fill.omni_attenuation = lerpf(1.0, 0.35, _dusk)
	fill.light_specular = 0.2
	fill.omni_range = 1.7
	_car.add_child(fill)
	if _car.lights:
		var beam := SpotLight3D.new()
		_headlight = beam
		beam.position = Vector3(0, 0.8, -2.3)
		# Das helle Fleckchen vorn malt RoadKit.pool, das hier trägt nur in die Ferne.
		beam.light_specular = 0.15
		beam.rotation_degrees.x = -5.0
		beam.light_color = Color(1.0, 0.93, 0.8)
		beam.spot_range = 60.0
		beam.spot_attenuation = 0.35
		beam.spot_angle = 34.0
		beam.spot_angle_attenuation = 1.6
		_car.add_child(beam)


## Mitbringsel auf dem Armaturenbrett: was der Tag schon weiß, und was gerade dazukam.
func _show_gifts() -> void:
	var have: Array[StringName] = _game.day.gifts.duplicate()
	if _drive.found != &"" and _drive.found not in have:
		have.append(_drive.found)
	if have.size() == _gifts_shown:
		return
	_gifts_shown = have.size()
	if _gifts:
		_gifts.queue_free()
	var geo := Geo.new()
	for i in have.size():
		DriveStands.gift(geo, have[i], Transform3D(Basis(Vector3.UP, deg_to_rad([-20, 15, -30, -8, -25][i % 5])), Vector3(0.1 + (i % 5) * 0.14, 0.932, -0.7 - (i % 2) * 0.07)))
	_gifts = geo.instance(_car, "Gifts") if have else null
	if _gifts:
		_gifts.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _build_rain() -> void:
	_rain = MeshInstance3D.new()
	_rain.mesh = Weather._threads()
	var look := ShaderMaterial.new()
	look.shader = load("res://assets/shaders/rain.gdshader")
	look.set_shader_parameter("roof_count", 0)
	_rain.material_override = look
	_rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rain.custom_aabb = AABB(Vector3(-2000, -500, -2000), Vector3(4000, 1000, 4000))
	add_child(_rain)
	_rain.visible = _game.weather.rain > 0.05
