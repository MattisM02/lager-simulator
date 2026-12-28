class_name ForkLaser
extends MeshInstance3D
## Zielhilfe am Stapler: zeichnet die Höhe und die Mitte der Gabel an das Fach oder die Palette davor.
## Beide Linien werden einzeln grün, sobald sie passen.

const AHEAD := 3.6
const ASIDE := 0.85
const ANGLE := deg_to_rad(25.0)
## Ausschnitt der Zeichenfläche um das Ziel, in Metern.
const AREA := Rect2(-1.5, -1.2, 3.0, 3.6)

var side_fits := false
var height_fits := false
var _vehicle: Vehicle
var _paint := ShaderMaterial.new()
var _strength := 0.0
var _wait := 0.0
## {at: Transform3D am Boden des Ziels, high: Höhe des Rahmens} oder leer.
var _goal := {}


func _init(vehicle: Vehicle) -> void:
	_vehicle = vehicle
	name = "ForkLaser"
	top_level = true
	visible = false
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	var corners := PackedVector2Array([AREA.position, Vector2(AREA.end.x, AREA.position.y), AREA.end, Vector2(AREA.position.x, AREA.end.y)])
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array(Array(corners).map(func(at: Vector2) -> Vector3: return Vector3(at.x, at.y, 0)))
	arrays[Mesh.ARRAY_TEX_UV] = corners
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	var sheet := ArrayMesh.new()
	sheet.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh = sheet
	_paint.shader = preload("res://assets/shaders/fork_laser.gdshader")
	_paint.render_priority = 2
	material_override = _paint


func update(delta: float) -> void:
	var on := _vehicle.driver != null and not _vehicle.driver.rig.is_plan()
	_wait -= delta
	if not on:
		_goal = {}
	elif _wait <= 0.0:
		_wait = 0.1
		_goal = _find()
	_strength = move_toward(_strength, 1.0 if _goal else 0.0, delta * 5.0)
	visible = _strength > 0.0 and (on or _strength > 0.01)
	_paint.set_shader_parameter("strength", _strength)
	if _goal.is_empty():
		return
	var at: Transform3D = _goal.at
	# Von der Seite, von der man kommt.
	var turned := Basis(Vector3.UP, PI if at.basis.z.dot(_vehicle.global_basis.z) < 0.0 else 0.0)
	var face := Transform3D(at.basis * turned, at.origin)
	face.origin += face.basis.z * (Pallet.SIZE.z / 2.0 + 0.02)
	global_transform = face
	var fork := face.affine_inverse() * _vehicle.load_point()
	side_fits = absf(fork.x) <= Game.PRECISE
	height_fits = fork.y > -0.05 and fork.y < 0.5 if _vehicle.load_pallet else absf(fork.y) < 0.3
	_paint.set_shader_parameter("frame", Vector2(0.86, _goal.high))
	# Die Zinken liegen etwas über dem Bezugspunkt der Gabel.
	_paint.set_shader_parameter("fork", Vector2(fork.x, clampf(fork.y + 0.06, AREA.position.y + 0.1, AREA.end.y - 0.1)))
	_paint.set_shader_parameter("side_fits", float(side_fits))
	_paint.set_shader_parameter("height_fits", float(height_fits))


## Mit Last das freie Fach, sonst die Palette, die am ehesten gemeint ist.
func _find() -> Dictionary:
	var best := {}
	var least := INF
	if _vehicle.load_pallet:
		for rack: Store in get_tree().get_nodes_in_group("stores"):
			if rack.global_position.distance_to(_vehicle.global_position) > 7.0 or not rack.takes(_vehicle.load_pallet):
				continue
			for index in rack.slots.size():
				if rack.slots[index]:
					continue
				var at := rack.slot_transform(index)
				var score := _score(at)
				if score < least:
					least = score
					best = {"at": at, "high": Pallet.TALL}
	else:
		for pallet in Pallet.near(get_tree(), _vehicle.load_point(), AHEAD + 1.0):
			if pallet.collision_layer == 0:
				continue
			var score := _score(pallet.global_transform)
			if score < least:
				least = score
				best = {"at": pallet.global_transform, "high": maxf(pallet.height(), 0.5)}
	return best


## Je kleiner, desto eher gemeint; INF = kommt nicht infrage.
func _score(at: Transform3D) -> float:
	var offset := _vehicle.to_local(at.origin) - _vehicle.to_local(_vehicle.load_point())
	if absf(offset.x) > ASIDE or offset.z > 0.5 or offset.z < -AHEAD:
		return INF
	var angle := absf(wrapf(at.basis.get_euler().y - _vehicle.global_rotation.y, -PI, PI))
	if minf(angle, PI - angle) > ANGLE:
		return INF
	return absf(offset.x) + absf(offset.y) - offset.z * 0.4
