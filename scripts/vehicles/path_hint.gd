class_name PathHint
extends MeshInstance3D
## Rückfahrhilfe: zwei Linien auf dem Boden zeigen, wohin das Heck beim jetzigen Einschlag rollt,
## mit einem Strich je Meter. Ab der Stelle, an der man anstößt, sind sie rot.

const LENGTH := 3.0
const STEPS := 12
const WIDTH := 0.07
const HALF := 0.4
const FREE := Color(1.0, 0.75, 0.1)
const HIT := Color(1.0, 0.1, 0.06)
## So lange bleibt sie nach dem Anhalten stehen.
const LINGER := 0.8

## Erster Schritt, bei dem das Fahrzeug anstößt; STEPS + 1 = freie Bahn.
var blocked := STEPS + 1
var _vehicle: Vehicle
## So weit liegt das Heck hinter dem Ursprung des Fahrzeugs.
var tail := 0.0
var _left := 0.0
var _lines := ImmediateMesh.new()


func _init(vehicle: Vehicle) -> void:
	_vehicle = vehicle
	name = "PathHint"
	top_level = true
	visible = false
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	# Beim BT liegt die Gabel hinten, beim Stapler das Gegengewicht.
	tail = vehicle.load_z + vehicle.reach + 0.6 if vehicle.load_z > 0.0 else 1.2
	mesh = _lines
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	material_override = paint


## Einmal je Physikschritt: Fährt man rückwärts oder will es gerade?
func update(backing: bool, delta: float) -> void:
	_left = LINGER if backing else maxf(_left - delta, 0.0)
	visible = _left > 0.0
	if not visible:
		return
	blocked = STEPS + 1
	for step in range(1, STEPS + 1):
		if _vehicle.would_hit(_turn(step), _shift(step)):
			blocked = step
			break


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
	_lines.clear_surfaces()
	_lines.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for step in STEPS:
		for side: float in [-HALF, HALF]:
			_quad(poses[step], poses[step + 1], side - WIDTH / 2, side + WIDTH / 2, step)
	for metre in range(1, int(LENGTH) + 1):
		var step := metre * STEPS / int(LENGTH)
		var at := poses[step]
		var color := _color(step)
		_corners([at * Vector3(-HALF, 0, tail - WIDTH / 2), at * Vector3(HALF, 0, tail - WIDTH / 2),
				at * Vector3(HALF, 0, tail + WIDTH / 2), at * Vector3(-HALF, 0, tail + WIDTH / 2)], color, color)
	_lines.surface_end()


func _quad(from: Transform3D, to: Transform3D, left: float, right: float, step: int) -> void:
	_corners([from * Vector3(left, 0, tail), from * Vector3(right, 0, tail), to * Vector3(right, 0, tail), to * Vector3(left, 0, tail)],
			_color(step), _color(step + 1))


func _corners(points: Array[Vector3], near: Color, far: Color) -> void:
	for i: int in [0, 1, 2, 0, 2, 3]:
		_lines.surface_set_color(near if i < 2 else far)
		_lines.surface_add_vertex(Vector3(points[i].x, 0.025, points[i].z))


func _color(step: int) -> Color:
	var color := HIT if step >= blocked else FREE
	color.a = lerpf(0.9, 0.15, float(step) / STEPS) * minf(_left / LINGER * 2.0, 1.0)
	return color
