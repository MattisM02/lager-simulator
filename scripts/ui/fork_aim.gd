class_name ForkAim
extends Control
## Zielhilfe an der Gabel in Zeichen: Pfeile laufen von der Last dorthin, wo sie hin muss. Ist es genau, steht dort ein Haken.
## Sagt dasselbe wie Player.prompt(), nur ohne Worte; die stehen mit F1 da.

## So weit neben der Mitte zeigt kein Pfeil mehr die Richtung, in Bildpunkten.
const TOO_SHORT := 3.0
## Ab diesem Anteil in Blickrichtung heißt der Weg „hinein“ und zeigt nach oben. In der Perspektive liefe er sonst abwärts.
const AHEAD := 0.8
const CHEVRONS := 3
const CHEVRON := 16.0
const SPACING := 22.0
## Abstand vom Bildrand, in dem auch eine Gabel außerhalb des Bilds noch ihren Pfeil bekommt: links und rechts, oben, unten.
const FREE := [330.0, 150.0, 170.0]

var _aim := {}
var _at := Vector3.ZERO


func _init() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE


## {key, way, fits, pay} oder leer, wenn die Gabel gerade nichts zu zielen hat.
## way ist die Richtung in der Welt, fits heißt: genau hier. Die Werte kommen vom Fahrzeug und vom Spiel.
static func read(player: Player) -> Dictionary:
	var vehicle := player.vehicle
	if vehicle == null or not vehicle.has_fork:
		return {}
	if vehicle.load_pallet:
		var slot := vehicle.slot_in_reach()
		if not slot.is_empty():
			var way := vehicle.offset_to(slot)
			var fresh := vehicle.load_pallet.fresh
			var fits := not fresh or way.length() <= Game.PRECISE
			return _step("F", vehicle.global_basis * way, fits, (Pallet.precise_bonus if fits else Pallet.bonus) if fresh else "")
	elif vehicle.pallet_in_reach() or vehicle.empty_stack_in_reach():
		return {}
	if vehicle.fork_travels():
		return {}
	if vehicle.level_suits():
		return _step("W", vehicle.global_basis * Vector3(0, 0, signf(vehicle.load_z))) if vehicle.fork_height > 1.0 else {}
	if vehicle.next_level() >= 0:
		return _step("R", Vector3.UP)
	return _step("F", Vector3.DOWN) if vehicle.can_sink() else {}


static func _step(key: String, way: Vector3, fits := false, pay := "") -> Dictionary:
	return {"key": key, "way": way, "fits": fits, "pay": pay}


## Geht es mit der Gabel hoch oder runter, statt mit dem Fahrzeug weiter?
static func lifts(aim: Dictionary) -> bool:
	var way: Vector3 = aim.way
	return absf(way.y) > maxf(absf(way.x), absf(way.z))


## Drehung des Pfeils in der Tastenanzeige: von oben gesehen, wie man gerade blickt. Hoch und runter zeigen hoch und runter.
static func turn(aim: Dictionary, yaw: float) -> float:
	var way: Vector3 = aim.way
	if lifts(aim):
		return 0.0 if way.y > 0.0 else PI
	var view := Basis(Vector3.UP, yaw)
	return Vector2(way.dot(view.x), way.dot(view.z)).angle() + PI / 2


func show_aim(aim: Dictionary, player: Player) -> void:
	if _aim.is_empty() and aim.is_empty():
		return
	_aim = aim
	if aim:
		_at = player.vehicle.load_point() + Vector3.UP * 0.15
	queue_redraw()


func _draw() -> void:
	var camera := get_viewport().get_camera_3d()
	if _aim.is_empty() or camera == null or camera.is_position_behind(_at):
		return
	var from := camera.unproject_position(_at)
	var spot := from.clamp(Vector2(FREE[0], FREE[1]), (size - Vector2(FREE[0], FREE[2])).max(Vector2(FREE[0], FREE[1])))
	if _aim.fits:
		draw_circle(spot, 17.0, Ui.GLASS, true, -1.0, true)
		draw_arc(spot, 17.0, 0, TAU, 32, Ui.MONEY, 3.0, true)
		draw_polyline([spot + Vector2(-7, 0), spot + Vector2(-2, 6), spot + Vector2(8, -6)], Ui.MONEY, 3.0, true)
		return
	var course := (_aim.way as Vector3).normalized()
	var to := _at + course * 0.4
	var ahead := course.dot(-camera.global_basis.z) > AHEAD or camera.is_position_behind(to)
	var along := Vector2.ZERO if ahead else camera.unproject_position(to) - from
	var way := along.normalized() if along.length() > TOO_SHORT else Vector2.UP
	var beat := fmod(Time.get_ticks_msec() / 700.0, 1.0)
	for i in CHEVRONS:
		var tip := spot + way * SPACING * (i + 1)
		var strength := 0.35 + 0.65 * maxf(1.0 - absf(beat * CHEVRONS - i - 0.5), 0.0)
		var line := PackedVector2Array([tip - (way + way.orthogonal()) * CHEVRON, tip, tip - (way - way.orthogonal()) * CHEVRON])
		draw_polyline(line, Color(0, 0, 0, 0.55 * strength), 11.0, true)
		draw_polyline(line, Color(Ui.ACCENT, strength), 6.0, true)
