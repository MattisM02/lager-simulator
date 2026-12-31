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
## Ganz draußen: Luftbild vom Gelände, das Dach ist wieder zu.
const AERIAL := 1.3
const AERIAL_DISTANCE := 145.0
const AERIAL_PITCH := deg_to_rad(-76.0)
const WHEEL_STEP := 0.03
const SMOOTH_TIME := 0.34
## Ankunft am neuen Standort: so lange steht das Luftbild, so gemächlich geht es hinunter.
const ARRIVAL_PAUSE := 1.1
const ARRIVAL_TIME := 1.5
## Der Flug zwischen Boden und Planung darf länger dauern, sonst kippt der Blick zu hastig.
const FLIGHT_TIME := 0.6
## Beim Rückwärtsfahren blickt die dritte Person steiler nach unten, damit man das Heck sieht.
const BACKING_PITCH := deg_to_rad(-38.0)
## Höher steigt sie dabei nicht, sonst hängt sie zwischen Rohren und Lampen.
const BACKING_HEIGHT := 4.4
## So weit senkt sich der Blick beim Aufsteigen, damit man Lenker und Hände sieht.
const MOUNT_PITCH := -0.24
const PLAN_PITCH := deg_to_rad(-64.0)

## 0 bis 1: Beim Rennen weitet sich der Blick etwas.
var sprint := 0.0
var pitch := 0.0
## Zu Fuß die Blickrichtung, im Fahrzeug relativ zu dessen Vorderseite.
var yaw := 0.0
var zoom := 0.0
var zoom_target := 0.0
var plan_focus := Vector3.ZERO
var plan_yaw := 0.0
## Anteil der Bildhöhe, den die Leiste der Planung unten verdeckt.
var covered := 0.0
var distance := 0.0
## Grundriss der Halle (x/z). Beim Übergang bleibt die Kamera auf ihrer Seite der Wände.
var room := Rect2()
## Der freigeschaltete Teil davon: Darüber öffnet sich die Planung, wenn man dort steht.
var used := Rect2()

var _zoom_speed := 0.0
var _arriving := false
var _pause := 0.0
## Was vom Blick auf den Lenker noch fehlt.
var _nod := 0.0
## Zusätzliches Sichtfeld (Grad) beim Ausholen und Loslassen, siehe Throwing.
var strain := 0.0
var _before_plan := 0.0
## Darf diese Person gerade in die Planung? Sonst endet das Herauszoomen bei der Außenansicht.
var may_plan := func() -> bool: return true
var _vehicle_yaw := 0.0
## Dorthin dreht sich der Blick von allein; INF = nirgendhin.
var _turn_goal := INF
var _idle := 0.0
## Abstand, den Hindernisse gerade zulassen.
var _held := 0.0
## 0 = fährt vorwärts oder steht, 1 = rangiert rückwärts.
var _backing := 0.0

@onready var camera: Camera3D = $Camera


func is_plan() -> bool:
	return zoom_target > THIRD_FAR


## 0 am Boden, 1 sobald die Kamera klar auf dem Weg nach oben ist.
func lift() -> float:
	return smoothstep(THIRD_FAR, 0.56, zoom)


## 0 bis zur Planung, 1 im Luftbild.
func aerial() -> float:
	return smoothstep(1.02, AERIAL - 0.03, zoom)


func is_first_person() -> bool:
	return distance < 0.55


## Ganz in der Ich-Ansicht, nicht auf dem Weg hinein oder hinaus. Eine Wand im Rücken der Außenansicht zählt nicht.
func is_in_eyes() -> bool:
	return zoom < 0.01 and zoom_target < 0.01 and not _arriving


## Vom Luftbild in einem Zug bis zur Figur. Wer steuert, ist sofort unten.
func arrive() -> void:
	var goal := zoom_target
	_enter_plan(AERIAL)
	zoom_target = goal
	zoom = AERIAL
	_zoom_speed = 0.0
	_arriving = true
	_pause = ARRIVAL_PAUSE


func is_arriving() -> bool:
	return _arriving


func hurry() -> void:
	_arriving = false


## Wohin „vorwärts“ geht: von oben ist das im Bild nach oben.
func walk_yaw() -> float:
	return plan_yaw if is_plan() else yaw


func toggle_plan() -> void:
	if is_plan():
		zoom_target = _before_plan
	elif may_plan.call():
		_enter_plan(PLAN)


func toggle_view() -> void:
	if not is_plan():
		zoom_target = THIRD if zoom_target < THIRD_NEAR else 0.0


## steps > 0 zoomt heraus. Springt über die Lücken zwischen den drei Bereichen.
func wheel(steps: int) -> void:
	var next := clampf(zoom_target + steps * WHEEL_STEP, 0.0, 1.0)
	if steps > 0:
		if zoom_target >= 0.999:
			zoom_target = AERIAL
			return
		if zoom_target < 0.01:
			next = THIRD_NEAR
		elif not is_plan() and next > THIRD_FAR:
			if may_plan.call():
				_enter_plan(PLAN_NEAR)
			else:
				zoom_target = THIRD_FAR
			return
	else:
		if zoom_target > 1.0:
			next = 1.0
		if is_plan() and next < PLAN_NEAR:
			next = THIRD_FAR
		elif not is_plan() and next < THIRD_NEAR:
			next = 0.0
	zoom_target = next


func look(mouse_delta: Vector2, sensitivity: float) -> void:
	mouse_delta *= Settings.look()
	yaw = wrapf(yaw - mouse_delta.x * sensitivity, -PI, PI)
	pitch = clampf(pitch - mouse_delta.y * sensitivity, -MAX_PITCH, MAX_PITCH)
	if mouse_delta != Vector2.ZERO:
		_turn_goal = INF
	_idle = 0.0
	_nod = 0.0


## Der Blick geht weich in diese Richtung, bis man selbst umherschaut.
func turn_to(to_yaw: float) -> void:
	_turn_goal = to_yaw


## Blick wie beim letzten Mal, ohne das Nicken beim Aufsteigen.
func set_look(to_yaw: float, to_pitch: float) -> void:
	yaw = to_yaw
	pitch = clampf(to_pitch, -MAX_PITCH, MAX_PITCH)
	_nod = 0.0


func pan(input: Vector2, delta: float, bounds: Rect2) -> void:
	var step := Vector3(input.x, 0, input.y).rotated(Vector3.UP, plan_yaw) * minf(distance, 60.0) * 0.75 * delta
	plan_focus += step
	plan_focus.x = clampf(plan_focus.x, bounds.position.x, bounds.end.x)
	plan_focus.z = clampf(plan_focus.z, bounds.position.y, bounds.end.y)


func set_vehicle(vehicle: Vehicle) -> void:
	if vehicle:
		_vehicle_yaw = vehicle.global_rotation.y
		yaw = 0.0
		pitch = minf(pitch, -0.08)
		# Im Stapler sitzt man hoch und braucht die Gabel im Blick.
		_nod = minf(MOUNT_PITCH - pitch, 0.0) if is_first_person() and not vehicle is Forklift else 0.0


## Pro Bild: eye ist der Augpunkt der Figur.
func follow(eye: Vector3, vehicle: Vehicle, exclude: Array[RID], delta: float) -> void:
	_ease_zoom(delta)
	var nod := _nod * (1.0 - exp(-6.0 * delta))
	pitch += nod
	_nod -= nod
	var plan := smoothstep(THIRD_FAR, PLAN_NEAR, zoom)
	var third := smoothstep(0.0, THIRD_NEAR, zoom)

	if vehicle == null:
		_turn_goal = INF
	if is_finite(_turn_goal):
		yaw = lerp_angle(yaw, _turn_goal, 1.0 - exp(-Assist.TURN_PACE * delta))
		if absf(angle_difference(yaw, _turn_goal)) < 0.01:
			_turn_goal = INF
	var facing := yaw
	if vehicle:
		var real := vehicle.get_global_transform_interpolated().basis.get_euler().y
		# In der dritten Person zieht die Kamera weich nach, innen sitzt sie fest.
		_vehicle_yaw = lerp_angle(_vehicle_yaw, real, 1.0 - exp(-6.0 * delta))
		facing += lerp_angle(real, _vehicle_yaw, third)
		_idle += delta
		if _idle > 1.6 and vehicle.speed > 1.0:
			yaw = lerp_angle(yaw, 0.0, 1.0 - exp(-1.8 * third * delta))
	# Wer selbst umherschaut, behält seinen Blick.
	var backs := vehicle != null and vehicle.path != null and vehicle.path.active and _idle > 0.5
	_backing = lerpf(_backing, 1.0 if backs else 0.0, 1.0 - exp((-8.0 if vehicle and vehicle.speed > PathHint.ROLLS else -2.5) * delta))
	var behind := _backing * third * (1.0 - plan)

	# Erst kippen, dann wegfahren: So steigt die Kamera, statt weit nach hinten zu fahren.
	var angle := Vector3(lerpf(lerpf(lerpf(pitch, minf(pitch, BACKING_PITCH), behind), PLAN_PITCH, lift()), AERIAL_PITCH, aerial()), lerp_angle(facing, plan_yaw, plan), 0)
	global_basis = Basis.from_euler(angle)
	var near := remap(clampf(zoom, 0.0, THIRD_NEAR), 0.0, THIRD_NEAR, 0.0, 2.6)
	var middle := remap(clampf(zoom, THIRD_NEAR, THIRD_FAR), THIRD_NEAR, THIRD_FAR, 0.0, 5.4)
	var far := pow(maxf(minf(zoom, 1.0) - THIRD_FAR, 0.0) / (1.0 - THIRD_FAR), 2.0) * 48.0
	far += (AERIAL_DISTANCE - far) * smoothstep(1.0, AERIAL, zoom)
	var wanted := near + middle + far
	if vehicle:
		wanted += vehicle.reach * 0.7 * third * (1.0 - plan) + behind
	var focus := eye.lerp(plan_focus.lerp(Vector3(0, 0, 26), 0.7 * aerial()), plan) + global_basis.x * 0.35 * third * (1.0 - plan) * (0.0 if vehicle else 1.0)
	if behind > 0.001 and vehicle and vehicle.path:
		# Der Blickpunkt wandert zum Heck, aber nicht durch die Wand dahinter.
		var way := vehicle.get_global_transform_interpolated().basis.z
		focus += way * _free_distance(focus, (vehicle.path.tail * 0.7 + 1.5) * behind, exclude, way)
		wanted = lerpf(wanted, minf(wanted, (BACKING_HEIGHT - focus.y) / maxf(-sin(angle.x), 0.05)), behind)
	if plan < 0.3 and wanted > 0.05:
		# Hindernis: sofort heran, danach weich zurück. Auf dem Weg nach oben verliert es
		# nach und nach seine Wirkung, sonst spränge die Kamera hindurch.
		var free := _free_distance(focus, wanted, exclude)
		_held = free if free < _held else lerpf(_held, free, 1.0 - exp(-10.0 * delta))
		distance = lerpf(_held, wanted, smoothstep(0.0, 0.3, plan))
	else:
		distance = wanted
		_held = wanted
	var at := focus + global_basis.z * distance
	if plan > 0.0 and room.has_area():
		var hold := smoothstep(0.0, 0.1, plan) * (1.0 - smoothstep(5.0, 20.0, at.y))
		at = at.lerp(_beside_walls(at, eye), hold)
		# Näher dran heißt steiler: Der Blick folgt nach und nach der Figur.
		var back := Vector3(sin(angle.y), 0, cos(angle.y))
		var down := maxf(-atan2(at.y - focus.y, maxf((at - focus).dot(back), 0.01)), -MAX_PITCH)
		angle.x = lerpf(angle.x, down, smoothstep(0.0, 0.55, plan))
		global_basis = Basis.from_euler(angle)
	# Erst über dem Dach, damit der Weg nach oben ruhig bleibt.
	global_position = at + _above_bar(angle.x, distance) * plan * (1.0 - 0.7 * aerial()) * smoothstep(9.0, 22.0, at.y)
	set_view(vehicle)


## Das Sichtfeld aus den Einstellungen gilt für die Ich-Perspektive, die dritte Person ist etwas enger.
func set_view(vehicle: Vehicle) -> void:
	var third := smoothstep(0.0, THIRD_NEAR, zoom)
	var rush := clampf(absf(vehicle.speed) / 6.4, 0.0, 1.0) * 6.0 if vehicle else sprint * 6.0
	if Assist.calm():
		rush = 0.0
	var wide := float(Settings.value(&"sichtfeld"))
	camera.fov = lerpf(lerpf(wide, wide - 9.0, third) + rush + strain, 50.0, smoothstep(THIRD_FAR, PLAN_NEAR, zoom))


## So weit rückt die Kamera zurück, damit plan_focus mitten im freien Bild liegt und nicht hinter der Leiste.
func _above_bar(down: float, away: float) -> Vector3:
	var turn := atan(covered * tan(deg_to_rad(25.0)))
	var height := -sin(down) * away
	if height <= 0.0 or -down - turn < 0.3:
		return Vector3.ZERO
	return Vector3(sin(plan_yaw), 0, cos(plan_yaw)) * height * (1.0 / tan(-down - turn) - 1.0 / tan(-down))


## Gedämpfte Feder: fährt sanft an und kommt sanft an, egal wie weit der Weg ist.
func _ease_zoom(delta: float) -> void:
	_arriving = _arriving and not is_plan() and zoom > THIRD_FAR
	if _arriving and _pause > 0.0:
		_pause -= delta
		return
	var omega := 2.0 / (ARRIVAL_TIME if _arriving else FLIGHT_TIME if is_plan() or zoom > THIRD_FAR else SMOOTH_TIME)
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
	plan_focus = focus_near((get_parent() as Node3D).global_position)
	plan_yaw = snappedf(global_rotation.y, PI / 2)
	zoom_target = target


## Blickpunkt von oben, wenn es um diese Stelle geht.
func focus_near(at: Vector3) -> Vector3:
	var result := Vector3(at.x, 0, at.z)
	# Nicht zu nah an die Außenwand, sonst zeigt das halbe Bild nur den leeren Hof.
	var area := used if used.has_point(Vector2(at.x, at.z)) else room
	if area.has_area() and area.has_point(Vector2(at.x, at.z)):
		var middle := area.grow_individual(-minf(9.0, area.size.x / 2.0), -minf(6.0, area.size.y / 2.0), -minf(9.0, area.size.x / 2.0), -minf(14.0, area.size.y / 2.0))
		result.x = clampf(result.x, middle.position.x, middle.end.x)
		result.z = clampf(result.z, middle.position.y, middle.end.y)
	return result


## Derselbe Ort, aber auf der Seite der Hallenwände, auf der die Figur steht.
func _beside_walls(at: Vector3, eye: Vector3) -> Vector3:
	const GAP := 0.4
	if room.has_point(Vector2(eye.x, eye.z)):
		at.x = clampf(at.x, room.position.x + GAP, room.end.x - GAP)
		at.z = clampf(at.z, room.position.y + GAP, room.end.y - GAP)
		return at
	if eye.x < room.position.x:
		at.x = minf(at.x, room.position.x - GAP)
	elif eye.x > room.end.x:
		at.x = maxf(at.x, room.end.x + GAP)
	if eye.z < room.position.y:
		at.z = minf(at.z, room.position.y - GAP)
	elif eye.z > room.end.y:
		at.z = maxf(at.z, room.end.y + GAP)
	return at


func _free_distance(from: Vector3, wanted: float, exclude: Array[RID], way := global_basis.z) -> float:
	var shape := SphereShape3D.new()
	shape.radius = 0.18
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY, from)
	query.motion = way * wanted
	query.collision_mask = Layers.WORLD | Layers.GOODS
	query.exclude = exclude
	var result := get_world_3d().direct_space_state.cast_motion(query)
	return maxf(wanted * result[0], 0.0)
