class_name DriveScene
extends Node3D
## Die Welt der Heimfahrt aus dem Auto gesehen: Gewerbegebiet, Landstraße, Dorf, eigene Einfahrt.
## Alles steht dort, wo Drive es rechnet. Die Modelle sind Platzhalter und einzeln zu tauschen, ohne die Fahrt anzufassen:
## _build_car() füllt _car (Blick nach −Z, Auge bei EYE) samt _wheel, _needle, _arrows und _wipers;
## _build_other() gibt ein Fahrzeug mit Kind "Brakes"; _build_road() legt Streifen über _strip(). Lebt in einem eigenen SubViewport und nur für die Fahrt.

const LANE := Drive.LANE
const HALF := 3.4
const EYE := Vector3(-0.36, 1.2, 0.28)
const PAINTS: Array[Color] = [Color(0.1, 0.16, 0.3), Color(0.55, 0.57, 0.58), Color(0.75, 0.75, 0.72), Color(0.05, 0.055, 0.06), Color(0.12, 0.25, 0.17), Color(0.6, 0.35, 0.08)]
const OWN := Color(0.5, 0.09, 0.07)

var camera := Camera3D.new()

var _drive: Drive
var _game: Game
var _dice := RandomNumberGenerator.new()
var _car := Node3D.new()
var _wheel := Node3D.new()
var _needle := Node3D.new()
var _wipers: Array[Node3D] = []
var _arrows: Array[MeshInstance3D] = []
var _others := {}
## Je Ampel die drei Lampen, je Schranke Baum und Licht.
var _lamps := {}
var _booms: Array[Node3D] = []
var _train: Node3D
var _dusk := 0.0
var _rain: MeshInstance3D
var _sway := Vector2.ZERO
var _steer := 0.0
var _aside := 0.0
var _yaw := 0.0
var _guest: Node3D
var _thanks := 0.0
## Blick zurück für die drei Spiegel: ein kleines Bild, das nur jedes dritte Mal neu gezeichnet wird.
var _back: SubViewport
var _back_eye := Camera3D.new()
var _gifts: MeshInstance3D
var _gifts_shown := -1


func _init(game: Game, drive: Drive) -> void:
	name = "DriveScene"
	_game = game
	_drive = drive
	_dice.seed = hash(["fahrt", game.day.number])
	# 0 am Nachmittag, 1 wenn man erst spät losfährt.
	_dusk = clampf((game.day.minutes - Balance.DAY_END) / (Balance.DAY_LATEST - Balance.DAY_END), 0.0, 1.0)


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_build_light()
	_build_ground()
	_build_road()
	_build_town()
	_build_village()
	_build_land()
	_build_stops()
	_build_home()
	DriveStands.build(self, _drive)
	_build_car()
	_build_mirrors()
	_build_rain()
	show_drive(0.0)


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
	_wheel.rotation.z = _steer
	_needle.rotation.z = deg_to_rad(120.0 - _drive.speed * 3.6 * 2.0)
	# Der Kopf nickt beim Bremsen und legt sich in die Kurve.
	var push := clampf(_drive.push, -7.0, 4.0)
	_sway = _sway.lerp(Vector2(-push * 0.012, _steer * _drive.speed * 0.002), 1.0 - exp(-6.0 * delta))
	camera.position = EYE + Vector3(_sway.y * 0.6, sin(_drive.at * 1.9) * (0.009 if _drive.aside > 5.0 else 0.0016) * minf(_drive.speed / 10.0, 1.0), push * 0.006)
	camera.rotation = Vector3(-0.045 - _sway.x * 0.5, _steer * 0.12, -_sway.y * 0.5)
	var time := Time.get_ticks_msec() / 1000.0
	for i in 2:
		_wipers[i].rotation.z = -1.32 * (0.5 - 0.5 * cos(fmod(time, 1.5) / 1.5 * TAU)) if _game.weather.rain > 0.15 else 0.0
	_arrows[0].visible = (_drive.blinks() or _drive.aside > 0.3 and _drive.aside < 3.5) and fmod(time, 0.8) < 0.4
	_show_others()
	_show_guest()
	_show_gifts()
	_look_back()
	for stop in _drive.stops:
		_show_stop(stop, delta)


func _show_others() -> void:
	for other in _drive.others:
		if not _others.has(other):
			_others[other] = _build_other(other)
		var node: Node3D = _others[other]
		if other.way > 0:
			node.transform = _drive.spot(other.at, LANE + _drive.shift(other.at))
		else:
			# Nicht aus der eigenen Einfahrt, sondern von der Straße dahinter.
			node.visible = other.at < _drive.length + 65.0
			var place := _after(other.at, -LANE + minf(_drive.shift(other.at), 0.0) * 0.12)
			node.transform = Transform3D(place.basis.rotated(Vector3.UP, PI), place.origin)
		(node.get_node("Brakes") as Node3D).visible = other.braking and other.way > 0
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
	(_guest.get_node("Brakes") as Node3D).visible = chance.left == Balance.DRIVE_LET
	if chance.done:
		for other: Drive.Other in _others:
			if other.leaves > _drive.length and other.leaves < INF:
				_thanks += get_process_delta_time()
				(_others[other].get_node("Brakes") as Node3D).visible = other.braking or _thanks < 3.0 and fmod(_thanks, 0.7) < 0.35


func _show_stop(stop: Drive.Stop, delta: float) -> void:
	if stop.kind == &"bahn":
		var shut := stop.state != Drive.Light.GREEN
		for boom in _booms:
			boom.rotation.z = move_toward(boom.rotation.z, 0.0 if shut else 1.35, delta * 0.75)
		for i in 2:
			(_lamps[stop][i] as Node3D).visible = shut and (Time.get_ticks_msec() / 500) % 2 == i
		var gone := stop.wait - stop.left if stop.state == Drive.Light.RED else -10.0
		_train.visible = gone > -9.0
		_train.position.x = 150.0 - gone * 34.0
		return
	for i in 3:
		(_lamps[stop][i] as Node3D).visible = [Drive.Light.RED, Drive.Light.YELLOW, Drive.Light.GREEN][i] == stop.state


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
	# Tief stehend, von schräg vorn: lange Schatten über der Straße.
	sun.rotation_degrees = Vector3(lerpf(-19.0, -3.0, _dusk), 138.0 + _dice.randf_range(-20, 20), 0)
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
	# Die Farbe ist mit Glasperlen gemischt: Sie leuchtet auch im Dämmern noch etwas zurück.
	var line := Geo.material(Color(0.92, 0.92, 0.88), 0.75, 0.0, lerpf(0.0, 0.22, _dusk))
	var land: Array = _drive.parts[1]
	_strip(Geo.asphalt(), 0.0, end, -HALF, HALF, 0.0)
	# Hinter der eigenen Einfahrt geht die Straße geradeaus weiter.
	var last := _drive.spot(end)
	var geo := Geo.new()
	var turn := Vector3(0, rad_to_deg(last.basis.get_euler().y), 0)
	geo.box(Geo.asphalt(), Vector3(HALF * 2, 0.02, 90.0), last * Vector3(0, -0.011, -45.0), turn)
	geo.box(Geo.asphalt(), Vector3(HALF * 2, 0.02, 60.0), _drive.spot(0.0) * Vector3(0, -0.011, 30.0), Vector3(0, 0, 0))
	_instance(geo, &"RoadEnds", false)
	_strip(Geo.textured("concrete", Color(0.55, 0.54, 0.52), 0.6), end, _drive.length, -1.5, 1.5, 0.015, 1.0)
	for side: float in [-1.0, 1.0]:
		var edge := side * (HALF - 0.14)
		_strip(line, land[0], land[1], edge - 0.09, edge + 0.09, 0.012)
		# Bordstein und Gehweg, wo Häuser stehen
		for town: Array in [_drive.parts[0], [_drive.parts[2][0], end + 60.0]]:
			var paving := Geo.textured("concrete", Color(0.5, 0.49, 0.47), 0.8)
			var stop := minf(town[1], end if side > 0.0 else end)
			_strip(paving, town[0], stop, side * (HALF + 1.0) - 1.0, side * (HALF + 1.0) + 1.0, 0.1)
			_strip(Geo.material(Color(0.6, 0.6, 0.58), 0.9), town[0], stop, side * (HALF + 0.04) - 0.09, side * (HALF + 0.04) + 0.09, 0.11)
	var place := 2.0
	while place < end:
		_strip(line, place, place + 3.0, -0.085, 0.085, 0.012, 1.5)
		place += 7.0
	for stop in _drive.stops:
		_strip(line, stop.at, stop.at + 0.45, 0.15, HALF - 0.2, 0.013, 0.5)


func _is_free(at: Vector3, room: float) -> bool:
	for i in range(0, _drive.points.size(), 5):
		if Vector2(at.x - _drive.points[i].x, at.z - _drive.points[i].z).length() < room:
			return false
	return true


## Fensterreihen; ein paar brennen, je später, desto mehr.
func _windows(geo: Geo, where: Transform3D, size: Vector3, rows: int, columns: int) -> void:
	var dark := Geo.material(Color(0.05, 0.065, 0.08), 0.12, 0.2)
	var lit := Geo.material(Color(1.0, 0.72, 0.38), 0.6, 0.0, lerpf(0.9, 2.2, _dusk))
	var frame := Geo.material(Color(0.8, 0.8, 0.77), 0.7)
	var yaw := rad_to_deg(where.basis.get_euler().y)
	for face: float in [-1.0, 1.0]:
		for row in rows:
			for column in columns:
				var x := (column + 0.5) / columns * size.x - size.x / 2
				var y := (row + 0.55) / rows * size.y
				geo.box(frame, Vector3(1.24, 1.34, 0.04), where * Vector3(x, y, face * size.z / 2), Vector3(0, yaw, 0))
				geo.box(lit if _dice.randf() < 0.25 + 0.4 * _dusk else dark, Vector3(1.08, 1.18, 0.06), where * Vector3(x, y, face * size.z / 2), Vector3(0, yaw, 0))


## Gewerbegebiet: niedrige Hallen, Zäune, die eigene liegt schon hinter einem.
func _build_town() -> void:
	var geo := Geo.new()
	for side: float in [-1.0, 1.0]:
		var place := 18.0
		while place < _drive.parts[0][1] - 26.0:
			var wide := _dice.randf_range(24.0, 38.0)
			var size := Vector3(wide, _dice.randf_range(5.5, 8.5), 18.0)
			var where := _drive.spot(place + wide / 2, side * (24.0 + _dice.randf_range(0.0, 5.0)))
			where = Transform3D(where.basis.rotated(Vector3.UP, PI / 2), where.origin)
			var yaw := rad_to_deg(where.basis.get_euler().y)
			var tone: Color = [Color(0.78, 0.8, 0.8), Color(0.62, 0.66, 0.68), Color(0.72, 0.68, 0.6)][_dice.randi() % 3]
			geo.box(Geo.textured("panel", tone, 0.4), size, where * Vector3(0, size.y / 2, 0), Vector3(0, yaw, 0))
			var band: Color = [Color(0.12, 0.3, 0.5), Color(0.55, 0.14, 0.09), Color(0.15, 0.36, 0.2)][_dice.randi() % 3]
			geo.box(Geo.material(band, 0.6), Vector3(size.x + 0.1, 0.7, size.z + 0.1), where * Vector3(0, size.y - 0.6, 0), Vector3(0, yaw, 0))
			_windows(geo, where, Vector3(size.x, 3.0, size.z), 1, int(wide / 5.0))
			place += wide + _dice.randf_range(6.0, 12.0)
	_street_lamps(geo, 6.0, _drive.parts[0][1])
	_instance(geo, &"Town")


func _street_lamps(geo: Geo, from: float, to: float) -> void:
	var steel := Geo.material(Color(0.4, 0.42, 0.43), 0.5, 0.6)
	var glow := Geo.material(Color(1.0, 0.85, 0.6), 0.4, 0.0, 3.0 if _dusk > 0.25 or _game.weather.rain > 0.4 else 0.0)
	var place := from
	while place < to:
		var foot := _drive.spot(place, -HALF - 2.1)
		geo.rod(steel, 0.06, foot.origin, foot * Vector3(0, 6.4, 0), 8)
		geo.rod(steel, 0.045, foot * Vector3(0, 6.4, 0), foot * Vector3(1.7, 6.7, 0), 8)
		geo.box(glow, Vector3(0.7, 0.07, 0.24), foot * Vector3(1.8, 6.66, 0), Vector3(0, rad_to_deg(foot.basis.get_euler().y), 0), 0.02)
		place += 32.0


## Haus mit Satteldach, Schornstein und Fenstern. where schaut mit −Z oder +Z zur Straße.
func _house(geo: Geo, where: Transform3D, size: Vector3, tone: Color, roof: Color) -> void:
	var yaw := rad_to_deg(where.basis.get_euler().y)
	var wall := Geo.textured("concrete", tone, 0.4)
	var tiles := Geo.textured("wood", roof, 0.9)
	geo.box(wall, size, where * Vector3(0, size.y / 2, 0), Vector3(0, yaw, 0))
	var pitch := 42.0
	var reach := size.z / 2 / cos(deg_to_rad(pitch)) + 0.55
	var ridge := size.y + tan(deg_to_rad(pitch)) * size.z / 2
	for side: float in [-1.0, 1.0]:
		var middle := Vector3(0, ridge, 0) + Vector3(0, -sin(deg_to_rad(pitch)), side * cos(deg_to_rad(pitch))) * (reach / 2 - 0.02)
		var turned := where.basis * Basis(Vector3.RIGHT, deg_to_rad(side * pitch))
		geo.box(tiles, Vector3(size.x + 0.7, 0.16, reach), where * middle, turned.get_euler() * 180.0 / PI)
	# Giebel: schmaler werdende Lagen, die unter dem Dach verschwinden
	for i in 8:
		var part := (i + 0.5) / 8.0
		geo.box(wall, Vector3(size.x - 0.02, (ridge - size.y) / 8.0 + 0.01, size.z * (1.0 - part) - 0.12), where * Vector3(0, lerpf(size.y, ridge, part) - 0.06, 0), Vector3(0, yaw, 0))
	geo.box(Geo.material(Color(0.36, 0.17, 0.12), 0.95), Vector3(0.6, 1.5, 0.6), where * Vector3(size.x * 0.24, ridge - 0.1, 0.7), Vector3(0, yaw, 0))
	_windows(geo, where, size, 2 if size.y > 4.0 else 1, 3)
	geo.box(Geo.material(Color(0.2, 0.12, 0.08), 0.6), Vector3(1.0, 2.1, 0.09), where * Vector3(size.x * 0.0 - 0.0, 1.05, size.z / 2), Vector3(0, yaw, 0))


func _build_village() -> void:
	var geo := Geo.new()
	var from: float = _drive.parts[2][0]
	var end := _drive.length - 17.0
	var tones: Array[Color] = [Color(0.88, 0.83, 0.72), Color(0.82, 0.8, 0.76), Color(0.8, 0.62, 0.45), Color(0.72, 0.76, 0.74), Color(0.86, 0.76, 0.55)]
	var roofs: Array[Color] = [Color(0.5, 0.2, 0.13), Color(0.36, 0.17, 0.12), Color(0.22, 0.22, 0.24)]
	var hedge := Geo.material(Color(0.08, 0.16, 0.055), 1.0)
	for side: float in [-1.0, 1.0]:
		var place := from + 14.0
		while place < end + 70.0:
			var ahead := place > end - 20.0
			# Rechts am Ende steht das eigene Haus.
			if not (side > 0.0 and (ahead or DriveStands.needs(_drive, place))):
				var where := _after(place, side * _dice.randf_range(12.5, 16.0))
				where = Transform3D(where.basis.rotated(Vector3.UP, side * PI / 2 + PI), where.origin)
				_house(geo, where, Vector3(_dice.randf_range(8.0, 11.0), _dice.randf_range(3.0, 5.4), _dice.randf_range(7.0, 8.5)), tones[_dice.randi() % tones.size()], roofs[_dice.randi() % 3])
				var fence := _after(place, side * (HALF + 2.7))
				geo.box(hedge, Vector3(0.6, _dice.randf_range(0.8, 1.3), 9.0), fence * Vector3(0, 0.5, 0), Vector3(0, rad_to_deg(fence.basis.get_euler().y), 0), 0.12)
			place += _dice.randf_range(17.0, 22.0)
	_street_lamps(geo, from + 10.0, end)
	# Ortsschild
	var sign := _drive.spot(from, HALF + 1.6)
	var steel := Geo.material(Color(0.5, 0.52, 0.53), 0.5, 0.6)
	var yaw := rad_to_deg(sign.basis.get_euler().y)
	for x: float in [-0.5, 0.5]:
		geo.rod(steel, 0.03, sign * Vector3(x, 0, 0), sign * Vector3(x, 2.5, 0), 8)
	geo.box(Geo.material(Color(0.95, 0.72, 0.05), 0.6), Vector3(1.7, 0.9, 0.03), sign * Vector3(0, 2.2, 0.04), Vector3(0, yaw, 0), 0.01)
	Geo.sign_text(self, "Kistenbach", sign * Vector3(0, 2.2, 0.06), Lettering.GATE, Color(0.04, 0.04, 0.04), yaw)
	_instance(geo, &"Village")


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
	# Leitpfosten
	var white := Geo.material(Color(0.88, 0.88, 0.85), 0.6)
	var black := Geo.material(Color(0.04, 0.04, 0.04), 0.7)
	var mirror := Geo.material(Color(1.0, 0.75, 0.35), 0.3, 0.0, 0.7)
	var place := from + 10.0
	while place < to:
		for side: float in [-1.0, 1.0]:
			if side > 0.0 and DriveStands.needs(_drive, place):
				continue
			var post := _drive.spot(place, side * (HALF + 0.9))
			var yaw := rad_to_deg(post.basis.get_euler().y)
			geo.box(white, Vector3(0.12, 0.95, 0.09), post * Vector3(0, 0.47, 0), Vector3(0, yaw, 0), 0.02)
			geo.box(black, Vector3(0.124, 0.2, 0.094), post * Vector3(0, 0.76, 0), Vector3(0, yaw, 0), 0.02)
			geo.box(mirror, Vector3(0.05, 0.13, 0.1), post * Vector3(0, 0.76, 0), Vector3(0, yaw, 0))
		place += 25.0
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
		_build_balloon(_drive.spot(to, 95.0).origin + Vector3.UP * 62.0)


## Wie Gras, aber ohne Glanz: Die tiefe Sonne machte sonst ein Schneefeld daraus.
func _field(tone: Color) -> Material:
	var result := Geo.textured("grass", tone, 0.5).duplicate() as StandardMaterial3D
	result.metallic_specular = 0.0
	result.normal_enabled = false
	return result


## An ruhigen Tagen fährt ein Ballon mit.
func _build_balloon(at: Vector3) -> void:
	var geo := Geo.new()
	geo.sphere(Geo.material(Color(0.75, 0.14, 0.07), 0.7), 9.0, at, Vector3(1, 1.15, 1), 28)
	geo.sphere(Geo.material(Color(0.95, 0.7, 0.15), 0.7), 9.05, at, Vector3(1.0, 0.32, 1.0), 28)
	geo.box(Geo.textured("wood", Color(0.5, 0.32, 0.17), 0.9), Vector3(1.8, 1.4, 1.8), at - Vector3.UP * 15.5)
	for x: float in [-0.8, 0.8]:
		for z: float in [-0.8, 0.8]:
			geo.rod(Geo.material(Color(0.2, 0.16, 0.1), 1.0), 0.05, at + Vector3(x, -14.9, z), at + Vector3(x * 4.0, -9.0, z * 4.0), 5)
	_instance(geo, &"Balloon", false)


func _lamp(color: Color, radius: float, at: Vector3) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = radius
	ball.height = radius * 2.0
	ball.material = Geo.material(color, 0.4, 0.0, 5.0)
	node.mesh = ball
	node.position = at
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node


func _build_stops() -> void:
	var geo := Geo.new()
	var steel := Geo.material(Color(0.35, 0.37, 0.38), 0.5, 0.6)
	var black := Geo.material(Color(0.03, 0.033, 0.035), 0.6)
	var tones := [Color(1.0, 0.06, 0.03), Color(1.0, 0.6, 0.04), Color(0.05, 1.0, 0.4)]
	for stop in _drive.stops:
		if stop.kind == &"bahn":
			_build_crossing(geo, stop)
			continue
		var foot := _drive.spot(stop.at + 1.2, HALF + 0.7)
		var yaw := rad_to_deg(foot.basis.get_euler().y)
		geo.rod(steel, 0.06, foot.origin, foot * Vector3(0, 3.4, 0), 8)
		geo.box(black, Vector3(0.36, 1.0, 0.2), foot * Vector3(0, 2.9, 0), Vector3(0, yaw, 0), 0.05)
		var lamps := []
		for i in 3:
			var at := foot * Vector3(0, 3.2 - i * 0.3, 0.1)
			geo.sphere(Geo.material((tones[i] as Color) * 0.14, 0.3), 0.1, at, Vector3(1, 1, 0.35), 14)
			lamps.append(_lamp(tones[i], 0.105, at))
		_lamps[stop] = lamps
	if _drive.works.y > 0.0:
		var red := Geo.material(Color(0.75, 0.1, 0.04), 0.7)
		var white := Geo.material(Color(0.88, 0.88, 0.85), 0.7)
		var place := _drive.works.x - 6.0
		while place < _drive.works.y + 6.0:
			var in_way := smoothstep(_drive.works.x - 8.0, _drive.works.x, place) * (1.0 - smoothstep(_drive.works.y, _drive.works.y + 8.0, place))
			var post := _drive.spot(place, lerpf(HALF, 0.75, in_way))
			var yaw := rad_to_deg(post.basis.get_euler().y)
			for i in 5:
				geo.box(red if i % 2 == 0 else white, Vector3(0.26, 0.2, 0.05), post * Vector3(0, 0.25 + i * 0.2, 0), Vector3(0, yaw, 0))
			geo.box(black, Vector3(0.4, 0.12, 0.7), post * Vector3(0, 0.06, 0), Vector3(0, yaw, 0), 0.03)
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


func _build_crossing(geo: Geo, stop: Drive.Stop) -> void:
	var steel := Geo.material(Color(0.42, 0.4, 0.38), 0.35, 0.8)
	var red := Geo.material(Color(0.78, 0.08, 0.04), 0.6)
	var white := Geo.material(Color(0.9, 0.9, 0.87), 0.6)
	var rails := _drive.spot(stop.at + 7.0)
	var yaw := rad_to_deg(rails.basis.get_euler().y)
	geo.box(Geo.textured("concrete", Color(0.36, 0.33, 0.3), 0.9), Vector3(320.0, 0.03, 3.0), rails * Vector3(0, -0.02, 0), Vector3(0, yaw, 0))
	for z: float in [-0.72, 0.72]:
		geo.box(steel, Vector3(320.0, 0.05, 0.08), rails * Vector3(0, 0.02, z), Vector3(0, yaw, 0))
	var lamps := []
	for side: float in [1.0, -1.0]:
		var foot := _drive.spot(stop.at + (1.5 if side > 0.0 else 12.5), side * (HALF + 0.8))
		foot = Transform3D(foot.basis.rotated(Vector3.UP, 0.0 if side > 0.0 else PI), foot.origin)
		geo.box(white, Vector3(0.4, 1.1, 0.5), foot * Vector3(0.1, 0.55, 0), Vector3(0, rad_to_deg(foot.basis.get_euler().y), 0), 0.04)
		var pivot := Node3D.new()
		add_child(pivot)
		pivot.transform = foot * Transform3D(Basis.IDENTITY, Vector3(-0.1, 1.05, 0))
		var boom := Node3D.new()
		pivot.add_child(boom)
		var bar := Geo.new()
		for i in 7:
			bar.box(red if i % 2 == 0 else white, Vector3(0.95, 0.12, 0.06), Vector3(-0.5 - i * 0.95, 0, 0))
		bar.instance(boom)
		# Der Baum hebt sich um die Drehachse; links zeigt zur Straßenmitte.
		boom.scale.x = 1.0
		boom.rotation.z = 1.35
		_booms.append(boom)
		if side > 0.0:
			geo.rod(steel, 0.05, foot * Vector3(0.6, 0, 0), foot * Vector3(0.6, 3.0, 0), 8)
			for turn: float in [-32.0, 32.0]:
				geo.box(white, Vector3(1.2, 0.16, 0.03), foot * Vector3(0.6, 2.9, 0.06), Vector3(0, rad_to_deg(foot.basis.get_euler().y), turn))
			for i in 2:
				lamps.append(_lamp(Color(1.0, 0.06, 0.03), 0.11, foot * Vector3(0.42 + i * 0.36, 2.35, 0.1)))
	_lamps[stop] = lamps
	_train = Node3D.new()
	var track := Node3D.new()
	add_child(track)
	track.transform = rails
	track.add_child(_train)
	var cars := Geo.new()
	var glow := Geo.material(Color(1.0, 0.82, 0.55), 0.5, 0.0, 1.4)
	var dark := Geo.material(Color(0.05, 0.055, 0.06), 0.5)
	for i in 4:
		var x := i * 19.0
		cars.box(Geo.material(Color(0.68, 0.1, 0.06), 0.4), Vector3(18.4, 2.7, 2.8), Vector3(x, 2.35, 0), Vector3.ZERO, 0.25)
		cars.box(Geo.material(Color(0.8, 0.8, 0.78), 0.5), Vector3(18.42, 0.3, 2.84), Vector3(x, 1.45, 0))
		cars.box(dark, Vector3(17.0, 0.7, 2.2), Vector3(x, 0.75, 0))
		for k in 8:
			cars.box(glow, Vector3(1.5, 0.95, 2.83), Vector3(x - 7.6 + k * 2.17, 2.75, 0))
	cars.instance(_train)


## Das eigene Haus: Licht im Fenster, Briefkasten, Fahrrad am Zaun.
func _build_home() -> void:
	var geo := Geo.new()
	var end := _drive.spot(_drive.length)
	# Die Einfahrt endet vor der Garage, das Haus steht links daneben.
	var where := Transform3D(end.basis.rotated(Vector3.UP, 0.0), end * Vector3(-8.0, 0, -5.0))
	_house(geo, where, Vector3(10.0, 3.2, 8.0), Color(0.87, 0.79, 0.62), Color(0.45, 0.18, 0.12))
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
	var node := Node3D.new()
	add_child(node)
	var body := MeshInstance3D.new()
	node.add_child(body)
	var back := 2.15
	if other.kind == &"trecker":
		body.mesh = _tractor()
		back = 3.62
	else:
		body.mesh = Grounds.car(PAINTS[other.look], true, other.look % 3)
	var brakes := Geo.new()
	var red := Geo.material(Color(1.0, 0.05, 0.02), 0.4, 0.0, 3.0)
	for x: float in [-0.66, 0.66]:
		brakes.box(red, Vector3(0.24, 0.1, 0.06), Vector3(x, 0.82, back + 0.02))
	brakes.instance(node, "Brakes")
	if other.way < 0 and (_dusk > 0.1 or _game.weather.rain > 0.2):
		for x: float in [-0.62, 0.62]:
			var lamp := MeshInstance3D.new()
			var ball := SphereMesh.new()
			ball.radius = 0.09
			ball.height = 0.18
			ball.material = Geo.material(Color(1.0, 0.94, 0.8), 0.3, 0.0, 6.0)
			lamp.mesh = ball
			lamp.position = Vector3(x, 0.68, -back)
			node.add_child(lamp)
	return node


## Alter Trecker mit Heuwagen, fährt nach −Z.
func _tractor() -> ArrayMesh:
	var geo := Geo.new()
	var green := Geo.material(Color(0.1, 0.28, 0.1), 0.45)
	var dark := Geo.material(Color(0.035, 0.035, 0.04), 0.9)
	var yellow := Geo.material(Color(0.85, 0.62, 0.05), 0.5)
	geo.box(green, Vector3(0.85, 0.8, 1.9), Vector3(0, 1.15, -2.2), Vector3.ZERO, 0.12)
	geo.box(green, Vector3(1.5, 0.5, 1.2), Vector3(0, 1.1, -0.9), Vector3.ZERO, 0.1)
	geo.box(green, Vector3(1.45, 0.08, 1.4), Vector3(0, 2.55, -0.9), Vector3.ZERO, 0.03)
	for x: float in [-0.66, 0.66]:
		for z: float in [-1.5, -0.3]:
			geo.rod(dark, 0.035, Vector3(x, 1.3, z), Vector3(x, 2.55, z), 6)
	geo.rod(dark, 0.05, Vector3(0.3, 1.5, -2.6), Vector3(0.3, 2.4, -2.6), 8)
	for x: float in [-0.85, 0.85]:
		geo.cylinder(dark, 0.78, 0.4, Vector3(x, 0.78, -0.7), Vector3(0, 0, 90), -1.0, 24)
		geo.cylinder(yellow, 0.4, 0.42, Vector3(x, 0.78, -0.7), Vector3(0, 0, 90), -1.0, 16)
		geo.cylinder(dark, 0.42, 0.28, Vector3(x * 0.8, 0.42, -2.7), Vector3(0, 0, 90), -1.0, 20)
		geo.cylinder(dark, 0.4, 0.24, Vector3(x * 1.05, 0.4, 2.4), Vector3(0, 0, 90), -1.0, 20)
	geo.box(Geo.textured("wood", Color(0.5, 0.36, 0.22), 0.9), Vector3(2.1, 0.55, 3.4), Vector3(0, 1.0, 1.9), Vector3.ZERO, 0.03)
	geo.sphere(Geo.textured("grass", Color(0.8, 0.64, 0.3), 1.0), 1.0, Vector3(0, 1.4, 1.9), Vector3(1.0, 0.95, 1.6), 18)
	geo.rod(dark, 0.05, Vector3(0, 0.6, -0.2), Vector3(0, 0.75, 0.4), 6)
	return geo.mesh()


# --- Eigenes Auto -------------------------------------------------------------------------------


func _build_car() -> void:
	add_child(_car)
	_car.add_child(camera)
	camera.fov = 64.0
	camera.near = 0.04
	camera.far = 700.0
	camera.current = true
	var geo := Geo.new()
	var dash := Geo.textured("concrete", Color(0.42, 0.42, 0.43), 2.5, 0.95).duplicate() as StandardMaterial3D
	var dark := Geo.material(Color(0.03, 0.03, 0.033), 0.85)
	var cloth := Geo.material(Color(0.28, 0.27, 0.26), 1.0)
	var paint := Geo.material(OWN, 0.8, 0.0).duplicate() as StandardMaterial3D
	# Gegen die tiefe Sonne blendeten Haube und Armaturen sonst weiß.
	paint.metallic_specular = 0.25
	dash.metallic_specular = 0.05
	var hood := Geo.new()
	hood.box(paint, Vector3(1.55, 0.1, 1.35), Vector3(0, 0.88, -1.28), Vector3(5, 0, 0), 0.05)
	hood.box(paint, Vector3(1.0, 0.05, 1.2), Vector3(0, 0.935, -1.2), Vector3(5, 0, 0), 0.025)
	hood.instance(_car, "Hood")
	# Armaturenbrett, Hutze über den Instrumenten, Säulen, Dachkante, Türen
	geo.box(dash, Vector3(1.5, 0.2, 0.5), Vector3(0, 0.86, -0.5), Vector3(-4, 0, 0), 0.05)
	geo.box(dash, Vector3(1.5, 0.3, 0.2), Vector3(0, 0.7, -0.36), Vector3.ZERO, 0.04)
	geo.box(dash, Vector3(0.46, 0.05, 0.26), Vector3(-0.36, 1.035, -0.41), Vector3(6, 0, 0), 0.025)
	geo.box(dark, Vector3(0.42, 0.15, 0.02), Vector3(-0.36, 0.955, -0.262), Vector3(-18, 0, 0), 0.01)
	for x: float in [-1.0, 1.0]:
		geo.rod(cloth, 0.03, Vector3(x * 0.74, 0.92, -0.78), Vector3(x * 0.6, 1.47, -0.06), 10)
		geo.box(dash, Vector3(0.1, 0.42, 1.3), Vector3(x * 0.8, 0.72, 0.1), Vector3.ZERO, 0.03)
		geo.rod(cloth, 0.035, Vector3(x * 0.6, 1.47, -0.06), Vector3(x * 0.6, 1.5, 0.9), 8)
		# Außenspiegel
		geo.box(paint, Vector3(0.22, 0.15, 0.1), Vector3(x * 0.98, 0.99, -0.42), Vector3(0, x * -8, 0), 0.04)
	geo.box(cloth, Vector3(1.3, 0.05, 0.4), Vector3(0, 1.5, 0.1), Vector3(-3, 0, 0), 0.02)
	geo.box(cloth, Vector3(0.5, 0.025, 0.17), Vector3(-0.32, 1.462, -0.02), Vector3(20, 0, 0), 0.01)
	# Mittelkonsole mit Radio und Lüftung
	geo.box(dark, Vector3(0.24, 0.12, 0.02), Vector3(0.06, 0.93, -0.262), Vector3(-6, 0, 0), 0.006)
	geo.box(Geo.material(Color(0.75, 0.38, 0.1), 0.5, 0.0, 0.35), Vector3(0.1, 0.028, 0.004), Vector3(0.06, 0.935, -0.25), Vector3(-6, 0, 0))
	for x: float in [-0.7, 0.35, 0.62]:
		geo.box(dark, Vector3(0.14, 0.08, 0.02), Vector3(x, 0.93, -0.258), Vector3(-6, 0, 0), 0.01)
	# Innenspiegel mit Duftbaum, Zettel an der Scheibe
	geo.box(dark, Vector3(0.24, 0.075, 0.03), Vector3(0.02, 1.4, -0.2), Vector3(-6, 14, 0), 0.02)
	geo.rod(dark, 0.0012, Vector3(0.02, 1.37, -0.2), Vector3(0.02, 1.33, -0.2), 4)
	geo.box(Geo.material(Color(0.13, 0.24, 0.12), 0.9), Vector3(0.05, 0.075, 0.003), Vector3(0.02, 1.295, -0.2), Vector3(0, 20, 0), 0.001)
	geo.box(Geo.material(Color(0.93, 0.88, 0.72), 0.9), Vector3(0.09, 0.002, 0.07), Vector3(0.36, 0.975, -0.4), Vector3(-4, 24, 0))
	var inside := geo.instance(_car, "Inside")
	inside.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Lenkrad
	var column := Node3D.new()
	_car.add_child(column)
	column.position = Vector3(-0.36, 0.93, -0.14)
	column.rotation_degrees.x = -22.0
	column.add_child(_wheel)
	var rim := Geo.new()
	rim.ring(dark, 0.185, 0.016, Vector3.ZERO, Vector3(90, 0, 0))
	rim.sphere(dark, 0.055, Vector3(0, 0, -0.02), Vector3(1.2, 1, 0.5), 16)
	for angle: float in [0.0, 180.0, 270.0]:
		var way := Vector3(cos(deg_to_rad(angle)), sin(deg_to_rad(angle)), 0)
		rim.rod(dark, 0.013, way * 0.04, way * 0.18, 8)
	rim.instance(_wheel, "Rim")
	_build_hands()
	# Tacho
	var dial := Node3D.new()
	_car.add_child(dial)
	dial.position = Vector3(-0.36, 0.957, -0.246)
	dial.rotation_degrees.x = -18.0
	dial.scale = Vector3.ONE * 1.2
	var face := Geo.new()
	face.cylinder(Geo.material(Color(0.05, 0.053, 0.06), 0.7), 0.058, 0.004, Vector3.ZERO, Vector3(90, 0, 0), -1.0, 28)
	for i in 11:
		var angle := deg_to_rad(210.0 - i * 24.0)
		var way := Vector3(cos(angle), sin(angle), 0)
		face.box(Geo.material(Color(0.9, 0.9, 0.85), 0.5, 0.0, 1.6), Vector3(0.013 if i % 2 == 0 else 0.007, 0.0028, 0.001), way * 0.05 + Vector3(0, 0, 0.003), Vector3(0, 0, 210.0 - i * 24.0))
	face.instance(dial)
	dial.add_child(_needle)
	var hand := Geo.new()
	hand.box(Geo.material(Color(1.0, 0.3, 0.08), 0.5, 0.0, 1.5), Vector3(0.0034, 0.046, 0.0012), Vector3(0, 0.02, 0.005))
	hand.instance(_needle)
	var arrow := Geo.new()
	arrow.box(Geo.material(Color(0.1, 1.0, 0.3), 0.5, 0.0, 2.5), Vector3(0.012, 0.008, 0.002), Vector3(0.09, 0.03, 0.004))
	arrow.box(Geo.material(Color(0.1, 1.0, 0.3), 0.5, 0.0, 2.5), Vector3(0.009, 0.009, 0.002), Vector3(0.097, 0.03, 0.004), Vector3(0, 0, 45))
	_arrows.append(arrow.instance(dial))
	# Wischer
	for x: float in [-0.12, 0.5]:
		var pivot := Node3D.new()
		_car.add_child(pivot)
		pivot.position = Vector3(x, 0.955, -0.78)
		pivot.rotation_degrees.x = -52.0
		var swing := Node3D.new()
		pivot.add_child(swing)
		var blade := Geo.new()
		blade.rod(dark, 0.006, Vector3.ZERO, Vector3(-0.5, 0.035, 0.0), 6)
		blade.box(dark, Vector3(0.44, 0.012, 0.012), Vector3(-0.32, 0.03, 0.0))
		blade.instance(swing)
		_wipers.append(swing)
	# Ein wenig Licht im Wagen, damit Hände und Tacho nie im Schwarzen verschwinden.
	var inner := OmniLight3D.new()
	inner.position = Vector3(-0.2, 1.38, 0.1)
	inner.light_color = Color(1.0, 0.86, 0.7)
	inner.light_energy = lerpf(1.1, 0.75, _dusk)
	inner.light_specular = 0.0
	inner.omni_range = 1.7
	_car.add_child(inner)
	if _dusk > 0.1 or _game.weather.rain > 0.2:
		for x: float in [-0.6, 0.6]:
			var beam := SpotLight3D.new()
			beam.position = Vector3(x, 0.7, -2.2)
			beam.rotation_degrees.x = -5.0
			beam.light_color = Color(1.0, 0.93, 0.8)
			beam.light_energy = 40.0 * maxf(_dusk, 0.35)
			beam.spot_range = 60.0
			beam.spot_attenuation = 0.7
			beam.spot_angle = 36.0
			_car.add_child(beam)


## Ein Spiegelglas. part: welcher Ausschnitt des Blicks zurück darauf zu sehen ist, seitenverkehrt wie im echten Spiegel.
func _glass(size: Vector2, at: Vector3, turn: Vector3, part: Rect2) -> void:
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.albedo_texture = _back.get_texture()
	look.albedo_color = Color(0.86, 0.88, 0.9)
	look.uv1_scale = Vector3(-part.size.x, part.size.y, 1)
	look.uv1_offset = Vector3(part.end.x, part.position.y, 0)
	var pane := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = size
	quad.material = look
	pane.mesh = quad
	pane.position = at
	pane.rotation_degrees = turn
	pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_car.add_child(pane)


func _build_mirrors() -> void:
	_back = SubViewport.new()
	_back.size = Vector2i(512, 144)
	_back.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_back)
	_back.add_child(_back_eye)
	_back_eye.fov = 26.0
	_back_eye.far = 260.0
	_back_eye.current = true
	for x: float in [-1.0, 1.0]:
		_glass(Vector2(0.18, 0.115), Vector3(x * 0.98, 0.99, -0.362), Vector3(-4, x * -8, 0), Rect2(0.0 if x > 0.0 else 0.56, 0.0, 0.44, 1.0))
	_glass(Vector2(0.215, 0.058), Vector3(0.016, 1.4, -0.181), Vector3(-6, 14, 0), Rect2(0.0, 0.04, 1.0, 0.92))


func _look_back() -> void:
	_back_eye.global_transform = _car.global_transform * Transform3D(Basis(Vector3.UP, PI), Vector3(0, 1.25, 2.4))
	if Engine.get_process_frames() % 3 == 0:
		_back.render_target_update_mode = SubViewport.UPDATE_ONCE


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
		DriveStands.gift(geo, have[i], Transform3D(Basis(Vector3.UP, deg_to_rad([-20, 15, -30, -8, -25][i % 5])), Vector3(0.0 + (i % 5) * 0.145, 0.955, -0.36 - (i % 2) * 0.06)))
	_gifts = geo.instance(_car, "Gifts") if have else null
	if _gifts:
		_gifts.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Hände am Lenkrad, in Ärmeln der eigenen Jacke.
func _build_hands() -> void:
	var skin := Geo.material(Color(0.66, 0.45, 0.34), 0.8)
	var sleeve := Geo.material(Color(0.1, 0.13, 0.2), 1.0)
	for side: float in [-1.0, 1.0]:
		var geo := Geo.new()
		var angle := deg_to_rad(90.0 - side * 68.0)
		var grip := Vector3(cos(angle), sin(angle), 0) * 0.185
		geo.sphere(skin, 0.03, grip + Vector3(side * 0.006, -0.002, 0.018), Vector3(0.8, 1.45, 0.75), 14)
		for i in 4:
			geo.sphere(skin, 0.0105, grip + Vector3(side * -0.004, -0.031 + i * 0.02, -0.012), Vector3(2.2, 0.88, 1.5), 10)
		geo.sphere(skin, 0.0125, grip + Vector3(-side * 0.026, 0.022, 0.022), Vector3(1.0, 1.9, 1.0), 10)
		var wrist := grip + Vector3(side * 0.012, -0.05, 0.05)
		var elbow := grip + Vector3(side * 0.1, -0.24, 0.27)
		geo.rod(skin, 0.021, grip + Vector3(0, -0.01, 0.02), wrist, 10)
		geo.cylinder(sleeve, 0.042, wrist.distance_to(elbow), (wrist + elbow) / 2, _along(elbow - wrist), 0.03, 14)
		geo.instance(_wheel, "Hand")


## Drehung in Grad, die +Y auf way legt.
static func _along(way: Vector3) -> Vector3:
	return Basis(Quaternion(Vector3.UP, -way.normalized())).get_euler() * 180.0 / PI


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
