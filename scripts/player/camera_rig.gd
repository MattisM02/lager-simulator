class_name CameraRig
extends Node3D
## Eine einzige Kamera für alles. "zoom" läuft stufenlos von 0 (Ich-Perspektive) über die
## dritte Person bis 1 (Planung von oben) - deshalb gibt es nirgends einen Schnitt.

const MAX_PITCH := deg_to_rad(88.0)
const THIRD_NEAR := 0.12
const THIRD := 0.2
const THIRD_FAR := 0.3
const PLAN_NEAR := 0.7
const PLAN := 0.82
const WHEEL_STEP := 0.03
const SMOOTH_TIME := 0.34
const PLAN_PITCH := deg_to_rad(-64.0)

var pitch := 0.0
## Zu Fuß die Blickrichtung, im Fahrzeug relativ zu dessen Vorderseite.
var yaw := 0.0
var zoom := 0.0
var zoom_target := 0.0
var plan_focus := Vector3.ZERO
var plan_yaw := 0.0
var distance := 0.0

var _zoom_speed := 0.0
var _before_plan := 0.0
var _vehicle_yaw := 0.0
var _idle := 0.0

@onready var camera: Camera3D = $Camera


func is_plan() -> bool:
	return zoom_target > THIRD_FAR


func is_first_person() -> bool:
	return distance < 0.55


func toggle_plan() -> void:
	if is_plan():
		zoom_target = _before_plan
	else:
		_enter_plan(PLAN)


func toggle_view() -> void:
	if not is_plan():
		zoom_target = THIRD if zoom_target < THIRD_NEAR else 0.0


## steps > 0 zoomt heraus. Springt über die Lücken zwischen den drei Bereichen.
func wheel(steps: int) -> void:
	var next := clampf(zoom_target + steps * WHEEL_STEP, 0.0, 1.0)
	if steps > 0:
		if zoom_target < 0.01:
			next = THIRD_NEAR
		elif not is_plan() and next > THIRD_FAR:
			_enter_plan(PLAN_NEAR)
			return
	else:
		if is_plan() and next < PLAN_NEAR:
			next = THIRD_FAR
		elif not is_plan() and next < THIRD_NEAR:
			next = 0.0
	zoom_target = next


func look(mouse_delta: Vector2, sensitivity: float) -> void:
	yaw = wrapf(yaw - mouse_delta.x * sensitivity, -PI, PI)
	pitch = clampf(pitch - mouse_delta.y * sensitivity, -MAX_PITCH, MAX_PITCH)
	_idle = 0.0


func pan(input: Vector2, delta: float, bounds: Rect2) -> void:
	var step := Vector3(input.x, 0, input.y).rotated(Vector3.UP, plan_yaw) * distance * 0.75 * delta
	plan_focus += step
	plan_focus.x = clampf(plan_focus.x, bounds.position.x, bounds.end.x)
	plan_focus.z = clampf(plan_focus.z, bounds.position.y, bounds.end.y)


func set_vehicle(vehicle: Vehicle) -> void:
	if vehicle:
		_vehicle_yaw = vehicle.global_rotation.y
		yaw = 0.0
		pitch = minf(pitch, -0.08)


## Pro Bild: eye ist der Augpunkt der Figur.
func follow(eye: Vector3, vehicle: Vehicle, exclude: Array[RID], delta: float) -> void:
	_ease_zoom(delta)
	var plan := smoothstep(THIRD_FAR, PLAN_NEAR, zoom)
	var third := smoothstep(0.0, THIRD_NEAR, zoom)

	var facing := yaw
	if vehicle:
		var real := vehicle.get_global_transform_interpolated().basis.get_euler().y
		# In der dritten Person zieht die Kamera weich nach, innen sitzt sie fest.
		_vehicle_yaw = lerp_angle(_vehicle_yaw, real, 1.0 - exp(-6.0 * delta))
		facing += lerp_angle(real, _vehicle_yaw, third)
		_idle += delta
		if _idle > 1.6 and vehicle.speed > 1.0:
			yaw = lerp_angle(yaw, 0.0, 1.0 - exp(-1.8 * third * delta))

	var angle := Vector3(lerpf(pitch, PLAN_PITCH, plan), lerp_angle(facing, plan_yaw, plan), 0)
	global_basis = Basis.from_euler(angle)
	var near := remap(clampf(zoom, 0.0, THIRD_NEAR), 0.0, THIRD_NEAR, 0.0, 2.6)
	var middle := remap(clampf(zoom, THIRD_NEAR, THIRD_FAR), THIRD_NEAR, THIRD_FAR, 0.0, 5.4)
	var far := pow(maxf(zoom - THIRD_FAR, 0.0) / (1.0 - THIRD_FAR), 2.0) * 48.0
	var wanted := near + middle + far
	var focus := eye.lerp(plan_focus, plan) + global_basis.x * 0.35 * third * (1.0 - plan) * (0.0 if vehicle else 1.0)
	if plan <= 0.0 and wanted > 0.05:
		wanted = _free_distance(focus, wanted, exclude)
		# Hindernis: sofort heran, danach weich zurück.
		distance = wanted if wanted < distance else lerpf(distance, wanted, 1.0 - exp(-10.0 * delta))
	else:
		distance = wanted
	global_position = focus + global_basis.z * distance
	var rush := clampf(absf(vehicle.speed) / 6.4, 0.0, 1.0) * 6.0 if vehicle else 0.0
	camera.fov = lerpf(lerpf(75.0, 66.0, third) + rush, 50.0, plan)


## Gedämpfte Feder: fährt sanft an und kommt sanft an, egal wie weit der Weg ist.
func _ease_zoom(delta: float) -> void:
	var omega := 2.0 / SMOOTH_TIME
	var offset := zoom - zoom_target
	var pull := (_zoom_speed + omega * offset) * delta
	var decay := exp(-omega * delta)
	_zoom_speed = (_zoom_speed - omega * pull) * decay
	zoom = zoom_target + (offset + pull) * decay
	if absf(zoom - zoom_target) < 0.0005 and absf(_zoom_speed) < 0.005:
		zoom = zoom_target
		_zoom_speed = 0.0


func _enter_plan(target: float) -> void:
	_before_plan = zoom_target
	plan_focus = Vector3((get_parent() as Node3D).global_position.x, 0, (get_parent() as Node3D).global_position.z)
	plan_yaw = snappedf(global_rotation.y, PI / 2)
	zoom_target = target


func _free_distance(from: Vector3, wanted: float, exclude: Array[RID]) -> float:
	var shape := SphereShape3D.new()
	shape.radius = 0.18
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY, from)
	query.motion = global_basis.z * wanted
	query.collision_mask = Layers.WORLD | Layers.GOODS
	query.exclude = exclude
	var result := get_world_3d().direct_space_state.cast_motion(query)
	return maxf(wanted * result[0], 0.0)
