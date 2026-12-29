class_name PathHint
extends MeshInstance3D
## Rückfahrhilfe: eine leuchtende Spur auf dem Boden zeigt, wohin das Heck beim jetzigen Einschlag rollt,
## mit einem Strich je Meter. Ab der Stelle, an der man anstößt, ist sie rot.

const LENGTH := 3.0
const STEPS := 12
const HALF := 0.4
## Platz für den Schein neben den Rändern.
const GLOW := 0.16
## So lange bleibt sie nach dem Anhalten stehen.
const LINGER := 0.8
## Ab diesem Tempo (m/s) rollt das Fahrzeug.
const ROLLS := 0.05

## Erster Schritt, bei dem das Fahrzeug anstößt; STEPS + 1 = freie Bahn.
var blocked := STEPS + 1
## Geht es gerade nach hinten? Danach richten sich Bildschirm und Kamera, auch wo keine Spur am Boden liegt.
var active := false
var _vehicle: Vehicle
## So weit liegt das Heck hinter dem Ursprung des Fahrzeugs.
var tail := 0.0
var _left := 0.0
var _lines := ImmediateMesh.new()
var _paint := ShaderMaterial.new()


func _init(vehicle: Vehicle) -> void:
	_vehicle = vehicle
	name = "PathHint"
	top_level = true
	visible = false
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	# Bei der Ameise liegt die Gabel hinten, beim Stapler das Gegengewicht.
	tail = vehicle.load_z + vehicle.reach + 0.6 if vehicle.load_z > 0.0 else 1.2
	mesh = _lines
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_paint.shader = preload("res://assets/shaders/path_hint.gdshader")
	_paint.set_shader_parameter("half_width", HALF)
	_paint.set_shader_parameter("way", LENGTH)
	material_override = _paint


## Einmal je Physikschritt. Sie gilt nur dem Weg nach hinten: Wer vorwärts will oder rollt, sieht sie sofort nicht mehr,
## und beim Bremsen aus der Vorwärtsfahrt kommt sie erst, wenn es wirklich nach hinten geht.
func update(speed: float, throttle: float, delta: float) -> void:
	if throttle > 0.0 or speed > ROLLS:
		_left = 0.0
	elif speed < -ROLLS or throttle < 0.0:
		_left = LINGER
	else:
		_left = maxf(_left - delta, 0.0)
	active = _left > 0.0
	visible = active and _vehicle.track_on_floor
	if not active:
		return
	blocked = STEPS + 1
	for step in range(1, STEPS + 1):
		if _vehicle.would_hit(_turn(step), _shift(step)):
			blocked = step
			break


## Freie Strecke hinter dem Heck in Metern, höchstens LENGTH.
func space() -> float:
	return LENGTH * (blocked - 1) / STEPS


## Seite für den Bildschirm im Fahrzeug: Man sieht den Platz auch beim Blick nach vorn.
func page() -> Dictionary:
	var free := blocked > STEPS
	var words := "frei" if free else "Stopp" if blocked == 1 else Words.decimal(space()) + " m"
	return {"head": "ZURÜCK", "big": words, "bar": space() / LENGTH, "parts": 4, "warn": space() < 1.0,
			"rows": [["Platz hinten", &""]]}


func _process(_delta: float) -> void:
	if visible:
		_draw_lines(_vehicle.get_global_transform_interpolated())


## Gierwinkel und Weg der starren Achse nach so vielen Schritten, im Raum des Fahrzeugs.
func _turn(step: int) -> float:
	return -LENGTH * step / STEPS * tan(_vehicle.steer) / _vehicle.wheelbase


func _shift(step: int) -> Vector3:
	var way := Vector3.ZERO
	for i in step:
		way += Vector3.BACK.rotated(Vector3.UP, (_turn(i) + _turn(i + 1)) / 2.0) * LENGTH / STEPS
	return way


func _draw_lines(from: Transform3D) -> void:
	var poses: Array[Transform3D] = []
	for step in STEPS + 1:
		var axle := Vector3(0, 0, _vehicle.axle_z)
		var turn := Basis(Vector3.UP, _turn(step))
		poses.append(from * Transform3D(turn, axle + _shift(step) - turn * axle))
	_paint.set_shader_parameter("blocked", LENGTH * blocked / STEPS if blocked <= STEPS else 99.0)
	_paint.set_shader_parameter("strength", minf(_left / LINGER * 2.0, 1.0))
	_lines.clear_surfaces()
	_lines.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for step in STEPS + 1:
		for side: float in [-HALF - GLOW, HALF + GLOW]:
			var spot := poses[step] * Vector3(side, 0, tail)
			_lines.surface_set_uv(Vector2(side, LENGTH * step / STEPS))
			_lines.surface_add_vertex(Vector3(spot.x, 0.025, spot.z))
	_lines.surface_end()
