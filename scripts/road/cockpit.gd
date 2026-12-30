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
## Blick nach hinten für alle drei Spiegel: Bildgröße und jedes wievielte Bild er neu gezeichnet wird. 0 = stehendes Bild.
const REAR_SIZE := Vector2i(480, 144)
const REAR_EVERY := 3
## Eigene Ebene, damit der Blick nach hinten den Innenraum nicht zeigt.
const INSIDE := 1 << 18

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
var _rear := SubViewport.new()
var _rear_camera := Camera3D.new()
var _frame := 0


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
	_build_frame()
	_build_mirrors()
	_build_gauges()
	_build_wheel()
	_build_wipers()
	Geo.join_shadows(self)
	_build_arms()
	# Erst danach: Die Figur hängt ihren Fußschatten selbst verzögert an.
	_hide_from_mirrors.call_deferred()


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
	_rear_camera.global_transform = global_transform * Transform3D(Basis(Vector3.UP, PI), Vector3(0, 1.25, 0.6))
	_frame += 1
	if REAR_EVERY > 0 and _frame % REAR_EVERY == 0:
		_rear.render_target_update_mode = SubViewport.UPDATE_ONCE
	if _arms:
		_arms.update(_seat, 0.0, false, 0.0, true)


func _build_trim() -> void:
	var geo := Geo.new()
	var soft := Geo.material(Color(0.055, 0.057, 0.062), 0.78)
	var pale := Wear.plastic(Color(0.13, 0.13, 0.135))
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
	# Türen mit Armlehne
	for side: float in [-1.0, 1.0]:
		geo.box(soft, Vector3(0.08, 0.09, 1.9), Vector3(side * 0.83, 0.905, 0.1), Vector3(0, 0, side * 10), 0.03)
		geo.box(pale, Vector3(0.05, 0.64, 2.2), Vector3(side * 0.84, 0.56, 0.0), Vector3.ZERO, 0.02)
		geo.box(soft, Vector3(0.09, 0.05, 0.5), Vector3(side * 0.78, 0.71, 0.0), Vector3.ZERO, 0.02)
	# Innenspiegel
	geo.rod(soft, 0.008, Vector3(0, 1.375, -0.35), Vector3(0, 1.325, -0.31), 8)
	geo.box(soft, Vector3(0.24, 0.07, 0.03), Vector3(0, 1.3, -0.3), Vector3(0, -14, 0), 0.014)
	# Lenksäule mit Blinker- und Wischerhebel
	var tilt := Basis.from_euler(Vector3(deg_to_rad(WHEEL_TILT), 0, 0))
	geo.rod(soft, 0.045, WHEEL_AT + tilt * Vector3(0, 0, -0.06), WHEEL_AT + tilt * Vector3(0, 0, -0.32), 16)
	for side: float in [-1.0, 1.0]:
		geo.rod(soft, 0.008, WHEEL_AT + tilt * Vector3(side * 0.03, 0.01, -0.09), WHEEL_AT + tilt * Vector3(side * 0.16, 0.035, -0.075), 8)
	geo.instance(self, "Trim")


## Holme und Dach: flache, dunkle Verkleidung mit Dichtung zur Scheibe hin.
func _build_frame() -> void:
	var geo := Geo.new()
	var cloth := Geo.material(Color(0.27, 0.265, 0.255), 0.95)
	var seal := Geo.material(Color(0.012, 0.012, 0.013), 0.8)
	for side: float in [-1.0, 1.0]:
		var pillar: Array[Vector3] = [Vector3(side * 0.82, 0.9, -1.1), Vector3(side * 0.72, 1.18, -0.7), Vector3(side * 0.63, 1.355, -0.38), Vector3(side * 0.6, 1.395, -0.15), Vector3(side * 0.6, 1.4, 0.8)]
		_sweep(geo, cloth, pillar, Vector3(-side * 0.55, -0.35, 0.75), 0.085)
		_sweep(geo, seal, pillar.map(func(at: Vector3) -> Vector3: return at + Vector3(side * 0.03, 0.012, -0.03)), Vector3(-side * 0.55, -0.35, 0.75), 0.075)
		geo.box(cloth, Vector3(0.05, 0.5, 0.12), Vector3(side * 0.71, 1.15, 0.36), Vector3(0, 0, side * 24), 0.02)
		# Sonnenblenden, hochgeklappt
		geo.box(cloth, Vector3(0.4, 0.012, 0.14), Vector3(side * 0.32, 1.375, -0.2), Vector3(5, 0, 0), 0.005)
	geo.box(cloth, Vector3(1.24, 0.02, 1.3), Vector3(0, 1.415, 0.4))
	geo.box(cloth, Vector3(1.26, 0.04, 0.22), Vector3(0, 1.39, -0.3), Vector3(-17, 0, 0), 0.012)
	geo.box(seal, Vector3(1.24, 0.02, 0.02), Vector3(0, 1.35, -0.408))
	# Kein eigener Schatten: Auf so flachem Blech zeichnet er Streifen. Das Dach verdunkelt ein unsichtbarer Deckel.
	geo.instance(self, "Frame").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var lid := Geo.new()
	lid.box(cloth, Vector3(1.24, 0.02, 1.4), Vector3(0, 1.47, 0.42))
	lid.instance(self, "Lid").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY


## Flaches Band entlang einer Kurve, das nach face schaut.
static func _sweep(geo: Geo, mat: Material, points: Array, face: Vector3, wide: float) -> void:
	const STEPS := 7
	var way := PackedVector3Array()
	for i in points.size() - 1:
		for step in STEPS:
			way.append((points[i] as Vector3).cubic_interpolate(points[i + 1], points[maxi(i - 1, 0)], points[mini(i + 2, points.size() - 1)], float(step) / STEPS))
	way.append(points[-1])
	var spots := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	for i in way.size():
		var along := (way[mini(i + 1, way.size() - 1)] - way[maxi(i - 1, 0)]).normalized()
		var across := along.cross(face).normalized()
		var out := across.cross(along).normalized()
		# Fünf Punkte quer: in der Mitte flach, an den Kanten weggebogen
		for k in 5:
			var at := (k - 2) / 2.0
			spots.append(way[i] + across * at * wide / 2.0 - out * 0.022 * pow(absf(at), 4.0))
			normals.append((out + across * at * absf(at) * 0.7).normalized())
			uvs.append(Vector2(at, i))
			if i > 0 and k > 0:
				var a := i * 5 + k
				indices.append_array([a - 6, a - 5, a - 1, a - 1, a - 5, a])
	var normal := (spots[1] - spots[0]).cross(spots[5] - spots[0])
	if normal.dot(face) > 0.0:
		indices.reverse()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = spots
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	geo.append(mat, arrays, Transform3D.IDENTITY, Basis.IDENTITY)


## Ein kleines Bild nach hinten für alle drei Spiegel zusammen, ohne die teuren Bildeffekte.
func _build_mirrors() -> void:
	_rear.name = "Rear"
	_rear.size = REAR_SIZE
	_rear.render_target_update_mode = SubViewport.UPDATE_ONCE
	_rear.positional_shadow_atlas_size = 0
	_rear.mesh_lod_threshold = 6.0
	add_child(_rear)
	_rear_camera.fov = 32.0
	_rear_camera.far = 160.0
	_rear_camera.cull_mask = 0xFFFFF & ~INSIDE
	var air := get_world_3d().environment
	if air:
		air = air.duplicate()
		air.ssao_enabled = false
		air.ssil_enabled = false
		air.ssr_enabled = false
		air.sdfgi_enabled = false
		air.glow_enabled = false
		air.volumetric_fog_enabled = false
		_rear_camera.environment = air
	_rear.add_child(_rear_camera)
	var look := ShaderMaterial.new()
	look.shader = load("res://assets/shaders/rear_mirror.gdshader")
	look.set_shader_parameter("view", _rear.get_texture())
	# Innen die Mitte, außen je eine Seite des Bildes; ist es gespiegelt, liegt links im Bild rechts vom Wagen.
	for glass: Array in [[Vector3(-0.0035, 1.3, -0.282), Vector2(0.222, 0.054), -14.0, Vector4(0.2, 0.18, 0.6, 0.5)],
			[Vector3(-1.01, 1.015, -0.709), Vector2(0.17, 0.11), 8.0, Vector4(0.62, 0.1, 0.38, 0.82)],
			[Vector3(1.01, 1.015, -0.709), Vector2(0.17, 0.11), -8.0, Vector4(0.0, 0.1, 0.38, 0.82)]]:
		var quad := QuadMesh.new()
		quad.size = glass[1]
		quad.material = look
		var node := MeshInstance3D.new()
		node.name = "Mirror"
		node.mesh = quad
		node.position = glass[0]
		node.rotation_degrees.y = glass[2]
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.set_instance_shader_parameter("part", glass[3])
		add_child(node)


func _hide_from_mirrors() -> void:
	for part: VisualInstance3D in find_children("*", "VisualInstance3D", true, false):
		part.layers = INSIDE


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
		_arms.wear_private()


func _grip(parent: Node3D, at: Vector3) -> Node3D:
	var grip := Node3D.new()
	grip.position = at
	parent.add_child(grip)
	return grip
