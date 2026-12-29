class_name Cockpit
extends Node3D
## Der eigene Wagen von innen: Motorhaube, Armaturenbrett, Lenkrad mit den eigenen Armen, Spiegel, Wischer.
##   var cockpit := Cockpit.new()          Ursprung wie bei CarModel am Boden in der Wagenmitte, Front nach −Z
##   camera.position = Cockpit.EYE
##   cockpit.steer = 0.6; cockpit.speed = 13.9; cockpit.blinker = 1; cockpit.lights = true; cockpit.wiping = true
## Lebt auch in einem SubViewport und braucht nichts vom Spiel.

const EYE := Vector3(-0.36, 1.215, 0.2)
const WHEEL_AT := Vector3(-0.36, 0.81, -0.27)
const WHEEL_TILT := -24.0
const WHEEL := 0.185
## Hände auf zehn vor zwei, Winkel über der Waagerechten.
const HOLD := 0.72
## So weit gehen die Hände mit dem Lenkrad mit.
const REACH := 0.75
## Vollausschlag der Tempoanzeige in m/s.
const TOP_SPEED := 180.0 / 3.6
## Sekunden je Wischbewegung hin und zurück.
const WIPE := 1.5

var color := CarModel.COLORS[4]
## Kleidung des Fahrers wie bei Avatar.outfit; leer = zufällig.
var outfit := {}

## Lenkradwinkel, links positiv.
var steer := 0.0:
	set(value):
		steer = value
		_wheel.rotation.z = value
		# Weiter greift man um, statt die Arme zu kreuzen.
		_hold.rotation.z = clampf(value, -REACH, REACH)
## m/s
var speed := 0.0:
	set(value):
		if _gauges.is_inside_tree():
			# Fünf Gänge: Die Drehzahl fällt bei jedem Schalten.
			var gear := clampf(value / 8.0, 0.0, 4.99)
			_gauges.set_instance_shader_parameter("pace", clampf(value / TOP_SPEED, 0.0, 1.0))
			_gauges.set_instance_shader_parameter("revs", 0.13 + 0.3 * fposmod(gear, 1.0) + 0.05 * floorf(gear) * signf(value))
		_hood.roll(0.0)
		speed = value
var blinker := 0:
	set(value):
		blinker = value
		_hood.blinker = value
var lights := false:
	set(value):
		lights = value
		_hood.lights = value
		_hood.beam = value
var wiping := false

var _hood: CarModel
var _wheel := Node3D.new()
var _hold := Node3D.new()
var _gauges := MeshInstance3D.new()
var _wipers: Array[Node3D] = []
var _arms: Avatar
## Nur die Angaben, wo Hände, Füße und Hüfte sitzen; steht nie in der Welt.
var _seat := Vehicle.new()
var _wipe := 0.0


func _init() -> void:
	name = "Cockpit"
	_hood = CarModel.make(&"limousine", color, 0.3)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and is_instance_valid(_seat):
		_seat.free()


func _ready() -> void:
	_hood.set_instance_shader_parameter("coat", color)
	_hood.set_instance_shader_parameter("open", true)
	add_child(_hood)
	_build_trim()
	_build_gauges()
	_build_wheel()
	_build_wipers()
	Geo.join_shadows(self)
	_build_arms()


func _process(delta: float) -> void:
	var on := 1.0 if _hood.is_blinking() else 0.0
	_gauges.set_instance_shader_parameter("tell", Vector4(on if blinker in [-1, 2] else 0.0, on if blinker in [1, 2] else 0.0, 1.0 if lights else 0.0, 0.6))
	# Der letzte Zug geht bis zur Ruhelage zu Ende.
	if wiping or _wipe > 0.0:
		_wipe += delta / WIPE
		if _wipe >= 1.0:
			_wipe = fmod(_wipe, 1.0) if wiping else 0.0
	for wiper in _wipers:
		wiper.rotation.z = 1.35 * (0.5 - 0.5 * cos(_wipe * TAU))
	if _arms:
		_arms.update(_seat, 0.0, false, 0.0, true)


func _build_trim() -> void:
	var geo := Geo.new()
	var soft := Geo.material(Color(0.055, 0.057, 0.062), 0.78)
	var pale := Wear.plastic(Color(0.13, 0.13, 0.135))
	var roof := Geo.material(Color(0.62, 0.61, 0.58), 0.95)
	var chrome := Geo.material(Color(0.5, 0.52, 0.54), 0.3, 0.8)
	var hole := Geo.material(Color(0.006, 0.006, 0.007), 0.9)
	# Armaturenbrett: Profil von der Scheibe bis zu den Knien
	geo.hull(soft, [Vector2(-1.2, 0.84), Vector2(-1.02, 0.9), Vector2(-0.66, 0.93), Vector2(-0.56, 0.905), Vector2(-0.53, 0.85), Vector2(-0.57, 0.62), Vector2(-0.72, 0.5), Vector2(-1.2, 0.5)],
			1.62, Vector3.ZERO, 0.045, 0.02)
	geo.box(hole, Vector3(1.6, 0.03, 0.26), Vector3(0, 0.9, -1.12), Vector3(5, 0, 0), 0.01)
	# Zierleiste und Handschuhfach
	geo.box(chrome, Vector3(0.74, 0.008, 0.006), Vector3(0.38, 0.825, -0.54), Vector3(8, 0, 0))
	geo.box(pale, Vector3(0.52, 0.17, 0.02), Vector3(0.48, 0.715, -0.555), Vector3(9, 0, 0), 0.012)
	geo.box(hole, Vector3(0.1, 0.016, 0.012), Vector3(0.48, 0.775, -0.541), Vector3(9, 0, 0), 0.004)
	# Hutze über den Instrumenten
	geo.hull(soft, [Vector2(-0.74, 0.93), Vector2(-0.66, 1.0), Vector2(-0.5, 1.012), Vector2(-0.485, 0.998), Vector2(-0.6, 0.978), Vector2(-0.62, 0.93)], 0.42, Vector3(-0.36, 0, 0), 0.012, 0.03)
	for side: float in [-1.0, 1.0]:
		geo.box(soft, Vector3(0.025, 0.16, 0.14), Vector3(-0.36 + side * 0.2, 0.92, -0.565), Vector3(0, side * 8, 0), 0.01)
	# Mittelkonsole: Radio, Drehregler, Schaltung, Ablage
	geo.hull(soft, [Vector2(-0.62, 0.9), Vector2(-0.5, 0.88), Vector2(-0.44, 0.62), Vector2(-0.3, 0.5), Vector2(0.35, 0.47), Vector2(0.35, 0.3), Vector2(-0.62, 0.3)], 0.25, Vector3.ZERO, 0.03, 0.02)
	var face := Basis.from_euler(Vector3(deg_to_rad(-12.0), 0, 0))
	var middle := Vector3(0, 0.75, -0.462)
	geo.box(hole, Vector3(0.18, 0.05, 0.006), middle + face * Vector3(0, 0.065, 0), Vector3(-12, 0, 0), 0.004)
	geo.box(Geo.material(Color(0.1, 0.3, 0.35), 0.4, 0.0, 0.7), Vector3(0.1, 0.022, 0.002), middle + face * Vector3(0, 0.068, 0.004), Vector3(-12, 0, 0))
	for i in 6:
		geo.box(pale, Vector3(0.022, 0.009, 0.008), middle + face * Vector3(-0.07 + i * 0.028, 0.025, 0.004), Vector3(-12, 0, 0), 0.002)
	for i in 3:
		geo.cylinder(pale, 0.02, 0.022, middle + face * Vector3(-0.062 + i * 0.062, -0.03, 0.012), Vector3(78, 0, 0), 0.018, 18)
		geo.box(Geo.material(Color(0.8, 0.8, 0.8), 0.6), Vector3(0.002, 0.012, 0.001), middle + face * Vector3(-0.062 + i * 0.062, -0.022, 0.024), Vector3(-12, 0, 0))
	# Lüfterdüsen
	for x: float in [-0.72, -0.075, 0.075, 0.72]:
		var at := Vector3(x, 0.885, -0.545) if absf(x) > 0.5 else Vector3(x, 0.915, -0.545)
		geo.box(hole, Vector3(0.12, 0.05, 0.02), at, Vector3(4, 0, 0), 0.012)
		for i in 4:
			geo.box(pale, Vector3(0.106, 0.003, 0.014), at + Vector3(0, -0.017 + i * 0.0115, 0.008), Vector3(20, 0, 0))
	# Boden und Fußraum
	geo.box(hole, Vector3(1.66, 0.04, 2.4), Vector3(0, 0.27, -0.1))
	geo.box(hole, Vector3(1.66, 0.6, 0.04), Vector3(0, 0.55, -1.0))
	# Schalthebel mit Manschette
	geo.cylinder(soft, 0.055, 0.08, Vector3(0, 0.52, -0.16), Vector3.ZERO, 0.018, 16)
	geo.rod(chrome, 0.007, Vector3(0, 0.53, -0.16), Vector3(0, 0.63, -0.15), 8)
	geo.sphere(soft, 0.024, Vector3(0, 0.645, -0.149), Vector3(1, 1.2, 1), 14)
	# Türen mit Armlehne, Holme, Dachhimmel
	for side: float in [-1.0, 1.0]:
		geo.box(soft, Vector3(0.08, 0.09, 1.9), Vector3(side * 0.83, 0.905, 0.1), Vector3(0, 0, side * 10), 0.03)
		geo.box(pale, Vector3(0.05, 0.64, 2.2), Vector3(side * 0.84, 0.56, 0.0), Vector3.ZERO, 0.02)
		geo.box(soft, Vector3(0.09, 0.05, 0.5), Vector3(side * 0.78, 0.71, 0.0), Vector3.ZERO, 0.02)
		geo.hose(roof, 0.03, [Vector3(side * 0.82, 0.93, -1.06), Vector3(side * 0.69, 1.23, -0.62), Vector3(side * 0.61, 1.36, -0.32), Vector3(side * 0.6, 1.39, 0.5)] as Array[Vector3], 14)
		geo.box(roof, Vector3(0.07, 0.5, 0.09), Vector3(side * 0.71, 1.15, 0.33), Vector3(0, 0, side * 24), 0.03)
		# Sonnenblenden
		geo.box(roof, Vector3(0.36, 0.014, 0.15), Vector3(side * 0.33, 1.372, -0.24), Vector3(6, 0, 0), 0.006)
	geo.box(roof, Vector3(1.24, 0.03, 1.5), Vector3(0, 1.41, 0.42), Vector3.ZERO, 0.012)
	geo.box(roof, Vector3(1.22, 0.035, 0.07), Vector3(0, 1.385, -0.33), Vector3(20, 0, 0), 0.015)
	# Innenspiegel
	geo.rod(soft, 0.008, Vector3(0, 1.375, -0.35), Vector3(0, 1.325, -0.31), 8)
	geo.box(soft, Vector3(0.24, 0.07, 0.03), Vector3(0, 1.3, -0.3), Vector3(0, -14, 0), 0.014)
	geo.box(Geo.material(Color(0.3, 0.34, 0.38), 0.02, 1.0), Vector3(0.222, 0.054, 0.002), Vector3(-0.0035, 1.3, -0.2843), Vector3(0, -14, 0), 0.001)
	# Lenksäule mit Blinker- und Wischerhebel
	var tilt := Basis.from_euler(Vector3(deg_to_rad(WHEEL_TILT), 0, 0))
	geo.rod(soft, 0.045, WHEEL_AT + tilt * Vector3(0, 0, -0.06), WHEEL_AT + tilt * Vector3(0, 0, -0.32), 16)
	for side: float in [-1.0, 1.0]:
		geo.rod(soft, 0.008, WHEEL_AT + tilt * Vector3(side * 0.03, 0.01, -0.09), WHEEL_AT + tilt * Vector3(side * 0.16, 0.035, -0.075), 8)
	geo.instance(self, "Trim")


func _build_gauges() -> void:
	var plate := QuadMesh.new()
	plate.size = Vector2(0.36, 0.16)
	var look := ShaderMaterial.new()
	look.shader = load("res://assets/shaders/gauges.gdshader")
	plate.material = look
	_gauges.name = "Gauges"
	_gauges.mesh = plate
	_gauges.position = Vector3(-0.36, 0.908, -0.565)
	_gauges.rotation_degrees.x = -14.0
	_gauges.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_gauges)


func _build_wheel() -> void:
	var tilted := Node3D.new()
	tilted.position = WHEEL_AT
	tilted.rotation_degrees.x = WHEEL_TILT
	add_child(tilted)
	_wheel.name = "Wheel"
	tilted.add_child(_hold)
	tilted.add_child(_wheel)
	var geo := Geo.new()
	var leather := Geo.material(Color(0.03, 0.031, 0.034), 0.55)
	var chrome := Geo.material(Color(0.45, 0.46, 0.48), 0.35, 0.8)
	geo.ring(leather, WHEEL - 0.014, 0.014, Vector3.ZERO, Vector3(90, 0, 0))
	geo.hull(leather, [Vector2(-0.045, -0.05), Vector2(-0.01, -0.062), Vector2(0.0, -0.045), Vector2(0.004, 0.0), Vector2(0.0, 0.035), Vector2(-0.012, 0.048), Vector2(-0.045, 0.042)], 0.15, Vector3.ZERO, 0.012, 0.045)
	for angle: float in [180.0, 0.0, 270.0]:
		var way := Vector3(cos(deg_to_rad(angle)), sin(deg_to_rad(angle)), 0)
		geo.box(leather, Vector3(WHEEL - 0.05, 0.032, 0.014), way * (WHEEL + 0.05) * 0.5 + Vector3(0, 0, -0.018), Vector3(0, 0, angle), 0.006)
		geo.box(chrome, Vector3(WHEEL - 0.1, 0.012, 0.004), way * (WHEEL + 0.05) * 0.5 + Vector3(0, 0, -0.01), Vector3(0, 0, angle), 0.001)
	geo.cylinder(chrome, 0.018, 0.004, Vector3(0, -0.002, 0.004), Vector3(90, 0, 0), -1.0, 20)
	geo.instance(_wheel)


func _build_wipers() -> void:
	var geo := Geo.new()
	var dark := Geo.material(Color(0.02, 0.02, 0.022), 0.5)
	geo.rod(dark, 0.006, Vector3.ZERO, Vector3(0.24, 0.02, 0), 6)
	geo.box(dark, Vector3(0.5, 0.014, 0.008), Vector3(0.3, 0.014, -0.004), Vector3.ZERO, 0.002)
	for x: float in [-0.62, -0.02]:
		var foot := Node3D.new()
		foot.position = Vector3(x, 0.965, -1.12)
		foot.rotation_degrees.x = -61.0
		add_child(foot)
		var arm := Node3D.new()
		foot.add_child(arm)
		geo.instance(arm)
		_wipers.append(arm)


func _build_arms() -> void:
	_arms = Avatar.new()
	if not outfit.is_empty():
		_arms.outfit = outfit
	_seat.seat = Vector3(-0.36, 0.2, 0.34)
	_seat.hip = Vector3(-0.36, 0.5, 0.4)
	for side: float in [-1.0, 1.0]:
		_seat.hands.append(_grip(_hold, Vector3(side * cos(HOLD), sin(HOLD), 0.0) * (WHEEL - 0.014) + Vector3(0, 0, 0.02)))
		_seat.feet.append(_grip(self, Vector3(-0.36 + side * 0.1, 0.3, -0.42)))
	_arms.position = _seat.seat
	add_child(_arms)
	if outfit.is_empty():
		_arms.bare_hands()


func _grip(parent: Node3D, at: Vector3) -> Node3D:
	var grip := Node3D.new()
	grip.position = at
	parent.add_child(grip)
	return grip
