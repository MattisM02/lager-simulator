class_name PlanView
extends Node3D
## Die Kamera in der Vogelperspektive: Zeiger am Rand, mittlere Maustaste, Zoom auf den Zeiger, rechter Stick.
## Bis man sie verschiebt, folgt sie der Figur; die Leertaste holt sie zurück. Alle Werte stehen hier.

## So breit ist der Rand, an dem der Zeiger schiebt. Tafeln stehen genau so weit weg, liegen also nie darin.
const EDGE := Ui.MARGIN
## Ganz außen schiebt er auch über einer Tafel.
const RIM := 3.0
## Schon am Anfang des Randes geht es mit diesem Anteil los, ganz außen mit vollem Tempo.
const LEAST := 0.35
## Volles Tempo gegenüber dem rechten Stick; dazu kommt die Einstellung „randtempo“.
const PACE := 1.3
## Anlauf und Auslauf: so schnell gleicht sich das Tempo an.
const EASE := 11.0
## So schnell folgt die Kamera der Figur.
const FOLLOW := 5.0
## So weit außerhalb der Halle endet die Vogelperspektive.
const OUTSIDE := 1.0

var following := true
var focused := true

var _player: Player
var _pointer := Vector2.INF
var _speed := Vector2.ZERO
## Nach dem Umschalten schiebt der Rand erst, wenn der Zeiger einmal davon weg war.
var _armed := false
var _was_plan := false
var _was_inside := false
## Stelle am Boden, die unter dem Zeiger bleibt: beim Ziehen und beim Zoomen.
var _grip := Vector3.INF
var _dragging := false
var _last_focus := Vector3.INF
var _last_zoom := 0.0
var _ring := MeshInstance3D.new()


func _init(player: Player) -> void:
	_player = player
	# Nach der Figur: Dann steht die Kamera dieses Bildes schon.
	process_priority = 5
	top_level = true
	var shape := TorusMesh.new()
	shape.inner_radius = 0.86
	shape.outer_radius = 1.0
	shape.rings = 40
	shape.ring_segments = 4
	_ring.mesh = shape
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.no_depth_test = true
	look.albedo_color = Ui.ACCENT
	_ring.material_override = look
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.scale.y = 0.05
	_ring.visible = false
	add_child(_ring)


## Steht die Figur im Lager? Nur von dort geht es nach oben.
static func can_open(player: Player) -> bool:
	var game := player.get_parent() as Game
	if game == null:
		return true
	return game.plan_area().grow(OUTSIDE).has_point(Vector2(player.global_position.x, player.global_position.z))


## Der Zeiger bleibt im Fenster, solange man von oben schaut. In Menüs und wenn ein anderes Programm dran ist, ist er frei.
func mouse_mode() -> Input.MouseMode:
	if not _player.rig.is_plan() and not _player.in_menu:
		return Input.MOUSE_MODE_CAPTURED
	return Input.MOUSE_MODE_CONFINED if focused and not _player.in_menu else Input.MOUSE_MODE_VISIBLE


## Wie weit der Rand gerade schieben will, je Achse -1 bis 1.
func edge_push() -> Vector2:
	if not _pointer.is_finite():
		return Vector2.ZERO
	var size := get_viewport().get_visible_rect().size
	var at := _pointer.clamp(Vector2.ZERO, size)
	var wide := RIM if get_viewport().gui_get_hovered_control() else EDGE
	return Vector2(_depth(size.x - at.x, wide) - _depth(at.x, wide), _depth(size.y - at.y, wide) - _depth(at.y, wide)).limit_length()


static func _depth(away: float, wide: float) -> float:
	return lerpf(LEAST, 1.0, clampf(1.0 - (away - RIM) / maxf(EDGE - RIM, 0.01), 0.0, 1.0)) if away < wide else 0.0


## Schiebt die Kamera, input wie ein Stick. Danach bleibt sie, wo sie ist.
func push(input: Vector2, delta: float) -> void:
	if input == Vector2.ZERO:
		return
	following = false
	_player.rig.pan(input, delta, _area())
	_last_focus = _player.rig.plan_focus


## Zurück zur Figur und ihr wieder nach.
func center() -> void:
	following = true
	_grip = Vector3.INF
	_dragging = false


func _area() -> Rect2:
	return (_player.get_parent() as Game).plan_area()


func _process(delta: float) -> void:
	var rig := _player.rig
	var plan := rig.is_plan()
	if plan != _was_plan:
		_was_plan = plan
		_was_inside = can_open(_player)
		_armed = false
		_speed = Vector2.ZERO
		_last_focus = rig.plan_focus
		_last_zoom = rig.zoom_target
		_pointer = Vector2.INF
		center()
	_ring.visible = plan and rig.aerial() < 0.5
	if not plan:
		return
	# Der Blick bleibt immer über der Halle, auch wenn die Figur draußen steht.
	var kept := rig.plan_focus.is_equal_approx(_last_focus)
	rig.pan(Vector2.ZERO, 0.0, _area())
	if kept:
		_last_focus = rig.plan_focus
	_ring.global_position = _player.get_global_transform_interpolated().origin + Vector3.UP * 0.06
	var size := clampf(rig.distance * 0.03, 0.55, 1.6)
	_ring.scale = Vector3(size, 0.05, size)
	if not can_open(_player):
		if _was_inside:
			_player.toggle_plan()
		return
	_was_inside = true
	if _player.in_menu or not focused:
		_speed = Vector2.ZERO
		_dragging = false
		_last_zoom = rig.zoom_target
		return
	# Führt das Spiel den Blick irgendwohin, bleibt er dort.
	if not rig.plan_focus.is_equal_approx(_last_focus):
		following = false
	_push_by_edge(delta)
	_hold_ground(rig)
	if following:
		var goal := rig.focus_near(_player.get_global_transform_interpolated().origin)
		rig.plan_focus = rig.plan_focus.lerp(goal, 1.0 - exp(-FOLLOW * delta))
	_last_focus = rig.plan_focus


func _push_by_edge(delta: float) -> void:
	var pace := Settings.value(&"randtempo") / 100.0 * PACE
	var wish := Vector2.ZERO if Pad.active or _dragging or pace <= 0.0 else edge_push()
	if not _armed:
		_armed = _pointer.is_finite() and wish == Vector2.ZERO
		wish = Vector2.ZERO
	_speed = _speed.lerp(wish * pace, 1.0 - exp(-EASE * delta))
	if wish == Vector2.ZERO and _speed.length() < 0.01:
		_speed = Vector2.ZERO
	# Wer schiebt, will nicht mehr auf die alte Stelle zoomen.
	if wish != Vector2.ZERO:
		_grip = Vector3.INF
	push(_speed, delta)


## Beim Ziehen und Zoomen bleibt der Boden unter dem Zeiger, wo er war.
func _hold_ground(rig: CameraRig) -> void:
	if rig.zoom_target != _last_zoom:
		var closer := rig.zoom_target < _last_zoom
		_last_zoom = rig.zoom_target
		# Beim Herauszoomen darf sie der Figur weiter folgen.
		if not _dragging and not Pad.active and _pointer.is_finite() and (closer or not following):
			_grip = _ground()
	if not _grip.is_finite():
		return
	var now := _ground()
	if now.is_finite():
		following = false
		var area := _area()
		var to := rig.plan_focus + _grip - now
		rig.plan_focus = Vector3(clampf(to.x, area.position.x, area.end.x), 0, clampf(to.z, area.position.y, area.end.y))
	if not _dragging and is_equal_approx(rig.zoom, rig.zoom_target):
		_grip = Vector3.INF


func _ground() -> Vector3:
	var camera := _player.rig.camera
	var from := camera.project_ray_origin(_pointer)
	var way := camera.project_ray_normal(_pointer)
	return from - way * (from.y / way.y) if way.y < -0.05 else Vector3.INF


func _input(event: InputEvent) -> void:
	if event is InputEventMouse:
		_pointer = event.position
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_MIDDLE and not event.pressed and _dragging:
		_dragging = false
		_grip = Vector3.INF


func _unhandled_input(event: InputEvent) -> void:
	if not _player.rig.is_plan() or _player.in_menu:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_MIDDLE and event.pressed:
		_grip = _ground()
		_dragging = _grip.is_finite()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("center_view"):
		center()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		focused = what == NOTIFICATION_APPLICATION_FOCUS_IN
		_armed = false
		_dragging = false
		_grip = Vector3.INF
		_player.update_mouse()
