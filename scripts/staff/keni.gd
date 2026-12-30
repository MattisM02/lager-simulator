class_name Keni
extends Usable
## Keni sitzt immer auf der Bank vor dem Eingang und raucht. Frei erfunden, aus demselben Baukasten wie das Personal.
## Wer ihn grüßt (E), bekommt ein Nicken; mehr sagt er nicht. Hier stehen auch Bank und Aschenbecher.

## Heller Hautton: Gesicht und Hände kommen aus verschiedenen Bildern, damit passen sie zusammen.
const FACE := Vector3(1.21, 1.72, 2.8)
const HAND := Vector3(0.93, 1.01, 0.99)
const LOOK := {"vest": Color(0.5, 0.5, 0.5), "cloth": Color(0.05, 0.055, 0.07), "helmet": Color.WHITE, "skin": HAND, "tone": FACE, "own_skin": true,
		"body": "m107", "head": "m108", "hat": &"ohne", "hair": Color(0.21, 0.13, 0.075, 0.95), "hairline": 1.738, "trim": 1.0, "lip_hair": 1.0, "beard": 0.12, "flush": 0.3, "soil": 0.2,
		"girth": -0.012, "bulk": 0.004, "jersey": 7, "habit": &"rauchen", "mood": {"smile": 0.15, "squint": 0.25},
		"gear": [&"oberlippenbart", &"ohrstecker", &"zigarette"]}
## Die Figuren sind in der Ruhepose gut 1,80 m groß, er ist 1,78 m.
const SIZE := 0.985
## Bank: Breite, Tiefe, Sitzhöhe, Oberkante der Lehne. Davor sind die Füße, neben ihm der Aschenbecher.
const BENCH := Vector2(1.4, 0.4)
const SEAT := 0.44
const BACK := 0.84
## Keni sitzt nicht in der Mitte: So weit rückt die Bank zur Seite, damit der Aschenbecher frei daneben steht.
const BENCH_SHIFT := 0.18
const ASHTRAY := Vector3(-0.75, 0, 0.2)
## Halbmesser von Fuß und Schale (mit Rand), Höhe.
const ASHTRAY_SIZE := Vector2(0.14, 0.91)
## Hüfte und Füße im Raum der Figur (−z vorn).
const HIP := Vector3(0, SEAT + 0.105, 0.0)
const FEET: Array[Vector3] = [Vector3(-0.17, 0.01, -0.66), Vector3(0.15, 0.01, -0.5)]
## Der linke Ellbogen liegt auf der Oberkante der Lehne. Der Knochen steckt gut 4 cm tief im Arm.
const ELBOW := Vector3(-0.45, BACK + 0.062, 0.246)
## Alle so viele Sekunden ein Zug, so lange bleibt die Hand am Mund, so lange danach kommt der Rauch.
const DRAG_EVERY := Vector2(8.0, 14.0)
const DRAG_TIME := 1.7
const BLOW_AFTER := 0.9
## So lange schaut er einen nach dem Gruß an, und nach so vielen Sekunden nickt er.
const GREETING := 2.4
const NOD_AFTER := 0.5
## Von weiter weg oder aus dem Gebäude sieht man ihn nicht.
const SEEN := 40.0

var _avatar := Avatar.new()
var _smoke: CPUParticles3D
var _breath: CPUParticles3D
var _ember: StandardMaterial3D
var _next := 3.0
var _drag := 0.0
var _blow := 0.0
var _greeting := 0.0
var _nod := 0.0
var _friend: Node3D
## Wohin er gerade schaut: zur Seite, nach unten; und wie lange noch.
var _gaze := Vector2.ZERO
var _gaze_for := 0.0


func _init() -> void:
	super()
	name = "Keni"
	id = &"keni"
	label = &"Keni"
	spot = Vector3(0, 1.05, 0.2)
	radius = 0.55
	reach = 2.7


func _ready() -> void:
	_build()
	_avatar.outfit = LOOK
	_avatar.rotation.y = PI
	_avatar.scale = Vector3.ONE * SIZE
	add_child(_avatar)
	# Sonst hielte er im Sitzen die Haustür offen, siehe SwingDoor.
	_avatar.remove_from_group("avatars")
	var feet: Array[Node3D] = []
	for at in FEET:
		var foot := Node3D.new()
		foot.position = at
		_avatar.add_child(foot)
		feet.append(foot)
	_avatar.sit(HIP, feet, -0.16, ELBOW)
	for part: VisualInstance3D in _avatar.find_children("*", "VisualInstance3D", true, false):
		part.layers |= Layers.OUTDOOR
	var cigarette := _avatar.find_child("zigarette", true, false).get_child(0) as MeshInstance3D
	_ember = cigarette.mesh.surface_get_material(cigarette.mesh.get_surface_count() - 1)
	_smoke = _fumes(7, 2.0, 0.03, Vector3.UP, 0.14, 0.3)
	_smoke.position = Avatar.EMBER
	cigarette.add_child(_smoke)
	_breath = _fumes(12, 1.7, 0.09, Vector3(0, -0.12, 1), 0.5, 0.26)
	_breath.position = Vector3(0, 1.2, 0.14)
	_breath.one_shot = true
	_breath.explosiveness = 0.55
	_breath.emitting = false
	add_child(_breath)


## Bank, Aschenbecher und was davon im Weg steht. Keni selbst lässt sich nicht schieben.
func _build() -> void:
	var geo := Geo.new()
	var steel := OuterStairs.steel()
	var wood := Geo.textured("wood", Color(0.42, 0.27, 0.16), 2.0, 0.8)
	for side: float in [-1.0, 1.0]:
		var x := BENCH_SHIFT + side * (BENCH.x / 2 - 0.14)
		geo.rod(steel, 0.018, Vector3(x, 0, 0.17), Vector3(x, SEAT - 0.03, 0.17))
		geo.rod(steel, 0.018, Vector3(x, 0, -0.2), Vector3(x, SEAT - 0.03, -0.17))
		geo.rod(steel, 0.018, Vector3(x, SEAT - 0.03, 0.19), Vector3(x, SEAT - 0.03, -0.18))
		geo.rod(steel, 0.018, Vector3(x, SEAT - 0.03, -0.18), Vector3(x, BACK, -0.27))
	for i in 4:
		geo.box(wood, Vector3(BENCH.x, 0.03, 0.085), Vector3(BENCH_SHIFT, SEAT - 0.005, 0.155 - i * 0.1), Vector3.ZERO, 0.006)
	for i in 3:
		geo.box(wood, Vector3(BENCH.x, 0.085, 0.024), Vector3(BENCH_SHIFT, SEAT + 0.15 + i * 0.105, -0.19 - i * 0.022), Vector3(-12, 0, 0), 0.006)
	geo.instance(self, "Bench").layers = Layers.OUTDOOR
	var stand := Geo.new()
	_ashtray(stand)
	stand.instance(self, "Ashtray").layers = Layers.OUTDOOR
	var body := StaticBody3D.new()
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	add_child(body)
	Geo.collider(body, Vector3(BENCH.x, BACK, 0.46), Vector3(BENCH_SHIFT, BACK / 2, -0.04))
	Geo.collider(body, Vector3(0.46, 1.3, 0.36), Vector3(0, 0.65, -0.02))
	Geo.collider(body, Vector3(0.46, 0.55, 0.65), Vector3(0, 0.275, 0.42))
	Geo.collider(body, Vector3(ASHTRAY_SIZE.x * 2, ASHTRAY_SIZE.y, ASHTRAY_SIZE.x * 2), ASHTRAY + Vector3.UP * ASHTRAY_SIZE.y / 2)


func _ashtray(geo: Geo) -> void:
	var steel := Geo.material(Color(0.55, 0.56, 0.58), 0.35, 0.85)
	var dark := Geo.material(Color(0.06, 0.06, 0.065), 0.6, 0.4)
	geo.cylinder(dark, ASHTRAY_SIZE.x, 0.03, ASHTRAY + Vector3.UP * 0.015, Vector3.ZERO, -1.0, 24)
	geo.cylinder(steel, 0.04, 0.78, ASHTRAY + Vector3.UP * 0.42, Vector3.ZERO, -1.0, 16)
	geo.cylinder(steel, 0.06, 0.1, ASHTRAY + Vector3.UP * 0.85, Vector3.ZERO, 0.125, 24)
	geo.ring(steel, 0.125, 0.007, ASHTRAY + Vector3.UP * 0.906)
	geo.cylinder(Geo.textured("concrete", Color(0.62, 0.55, 0.43), 2.0), 0.116, 0.012, ASHTRAY + Vector3.UP * 0.897, Vector3.ZERO, -1.0, 24)
	var white := Geo.material(Color(0.86, 0.85, 0.81), 0.9)
	var filter := Geo.material(Color(0.72, 0.4, 0.14), 0.9)
	var ash := Geo.material(Color(0.07, 0.065, 0.06), 1.0)
	for i in 8:
		var turn := i * 2.4
		var way := Vector3(cos(i * 1.7), 0.0 if i % 3 else 1.6, sin(i * 1.7)).normalized()
		# Die Mitte jeder Kippe liegt höchstens 7,5 cm außen, so bleibt sie ganz im Sand (11,6 cm).
		var at := ASHTRAY + Vector3(cos(turn), 0, sin(turn)) * (0.022 + 0.0075 * i) + Vector3.UP * 0.906 - Vector3(way.x, 0, way.z) * 0.017
		geo.rod(ash, 0.0042, at, at + way * 0.004, 6)
		geo.rod(white, 0.004, at + way * 0.004, at + way * 0.014, 6)
		geo.rod(filter, 0.0041, at + way * 0.014, at + way * 0.034, 6)


## Ein paar weiche Flecken im Raum der Welt, sonst zöge der Rauch mit der Hand mit.
func _fumes(amount: int, lasts_for: float, size: float, way: Vector3, speed: float, thick: float) -> CPUParticles3D:
	var cloud := CPUParticles3D.new()
	cloud.mesh = _puff()
	cloud.amount = amount
	cloud.lifetime = lasts_for
	cloud.local_coords = false
	cloud.direction = way
	cloud.spread = 9.0
	cloud.initial_velocity_min = speed * 0.7
	cloud.initial_velocity_max = speed
	cloud.damping_min = speed * 0.35
	cloud.damping_max = speed * 0.5
	cloud.gravity = Vector3(0.03, 0.07, 0.02)
	cloud.angle_max = 360.0
	cloud.scale_amount_min = size
	cloud.scale_amount_max = size * 1.6
	var grow := Curve.new()
	grow.max_value = 3.0
	grow.add_point(Vector2(0, 0.3))
	grow.add_point(Vector2(1, 2.6))
	cloud.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.set_color(0, Color(0.8, 0.82, 0.85, thick))
	fade.set_color(1, Color(0.8, 0.82, 0.85, 0.0))
	cloud.color_ramp = fade
	cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cloud.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	return cloud


## Wie eine Staubwolke, nur klein: Dafür muss das Bild die Größe der Teilchen beachten.
static func _puff() -> QuadMesh:
	var quad := Dust.quad().duplicate() as QuadMesh
	var look := quad.material.duplicate() as StandardMaterial3D
	look.billboard_keep_scale = true
	look.proximity_fade_distance = 0.06
	quad.material = look
	return quad


func use(by: Node3D) -> void:
	if not _allows(by):
		return
	super(by)
	_friend = by
	if by is Player:
		(by as Player).greet()


## Ein Gruß nach dem anderen.
func _allows(_by: Node3D) -> bool:
	return _greeting <= 0.0


func _changed() -> void:
	_friend = _nearest()
	_greeting = GREETING
	_nod = NOD_AFTER
	_drag = 0.0
	_next = maxf(_next, GREETING + 1.0)


func is_nodding() -> bool:
	return _avatar.is_agreeing()


func _process(delta: float) -> void:
	super(delta)
	_greeting = maxf(_greeting - delta, 0.0)
	if _nod > 0.0:
		_nod -= delta
		if _nod <= 0.0:
			_avatar.agree()
	var seen := _is_seen()
	if seen != _avatar.visible:
		_avatar.visible = seen
		_avatar.process_mode = Node.PROCESS_MODE_INHERIT if seen else Node.PROCESS_MODE_DISABLED
	if seen:
		_do_smoke(delta)
		_look_around(delta)
		_avatar.update(null, 0.0, false, _gaze.x, false, _gaze.y)


## Von Norden verdecken ihn Halle und Flur, außer sie sind von oben offen.
func _is_seen() -> bool:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return false
	var at := camera.global_position
	return at.distance_to(global_position) < SEEN and (at.z > Hall.MAX_SOUTH - 3.0 or at.y > Hall.CUT + 2.0)


func _do_smoke(delta: float) -> void:
	if _drag > 0.0:
		_drag -= delta
		if _drag <= 0.0:
			_blow = BLOW_AFTER
	else:
		_next -= delta
		if _next <= 0.0:
			_next = randf_range(DRAG_EVERY.x, DRAG_EVERY.y)
			_drag = DRAG_TIME
	_avatar.draw_smoke(_drag > 0.0)
	# Beim Ziehen glüht die Spitze auf.
	var glow := 6.0 if _drag > 0.0 and _drag < DRAG_TIME - 0.7 else 1.4
	_ember.emission_energy_multiplier = lerpf(_ember.emission_energy_multiplier, glow, 1.0 - exp(-6.0 * delta))
	if _blow > 0.0:
		_blow -= delta
		if _blow <= 0.0:
			_breath.rotation.y = _gaze.x
			_breath.restart()


func _look_around(delta: float) -> void:
	_gaze_for -= delta
	var friend := _friend if _greeting > 0.0 and is_instance_valid(_friend) else null
	if friend == null and _gaze_for <= 0.0:
		_gaze_for = randf_range(2.5, 6.0)
		_gaze = Vector2(randf_range(-0.8, 0.8), randf_range(-0.12, 0.1))
		var near := _nearest()
		if near and randf() < 0.6:
			friend = near
	if friend:
		var way := to_local(friend.global_position)
		_gaze = Vector2(clampf(atan2(way.x, way.z), -1.1, 1.1), 0.12)
	# Mit der Zigarette am Mund hält er den Kopf still.
	if _drag > 0.0:
		# Genau 0 hieße, dass er sich nach der Kamera umsieht, siehe WorkerRig.
		_gaze = Vector2(0.06, 0.0)


## Wer am nächsten bei ihm steht, höchstens ein paar Schritte weg.
func _nearest() -> Node3D:
	var best: Node3D
	var closest := WorkerFace.NOTICE
	for other: Node3D in get_tree().get_nodes_in_group("avatars"):
		var away := other.global_position.distance_to(global_position)
		if other.is_visible_in_tree() and away < closest:
			closest = away
			best = other
	return best
