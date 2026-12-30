class_name HelmetMotion
extends Node3D
## Leben am Spaßhelm: Der Schlauch schwingt leicht nach, und aus dem Ring des Seifenblasenhelms steigen beim Gehen ab und
## zu ein paar Blasen, beim Rennen etwas mehr. Hängt am Netz des Helms (FunHelmets.finish), dort, wo es schwingt oder pustet.
## Misst sein Tempo selbst an der eigenen Lage, die Figur muss nichts melden.

## So weit schwingt das lose Ende höchstens (m), so schnell (Hz) und so gedämpft (1: ohne Nachschwingen).
const REACH := 0.012
const BEAT := 2.3
const CALM := 0.32
## Langsamer als das (m/s) entsteht keine Blase.
const BLOW_FROM := 1.2
## Pause zwischen zwei Stößen (s, von bis) und Blasen je Stoß: beim Gehen und beim Rennen.
const PAUSE_WALK := Vector2(0.65, 1.2)
const PAUSE_RUN := Vector2(0.3, 0.6)
const PUFF_WALK := Vector2i(1, 3)
const PUFF_RUN := Vector2i(3, 5)
## Abstand zwischen zwei Blasen eines Stoßes (s).
const GAP := Vector2(0.07, 0.16)
## In der Ich-Sicht ist der eigene Kopf weggeschrumpft: Dann pustet es so weit über und hinter der Kamera.
const OVER_EYES := Vector2(0.55, 0.2)

## Pustet dieser Helm Seifenblasen?
var blows := false
## So weit ist das lose Ende des Schlauchs gerade ausgelenkt, in den Achsen des Netzes (m).
var sway := Vector3.ZERO

var _piece: GeometryInstance3D
## Das Skelett der Figur: Daran misst sich, ob der Kopf weggeschrumpft ist.
var _frame: Node3D
var _started := false
var _was := Vector3.ZERO
## Die träge Masse am Schlauch, in der Welt.
var _bob := Vector3.ZERO
var _bob_speed := Vector3.ZERO
var _pace := 0.0
var _wait := 1.5
var _left := 0
var _gap := 0.0


func _ready() -> void:
	_piece = get_parent() as GeometryInstance3D
	_frame = _piece.get_parent().get_parent() as Node3D


func _process(delta: float) -> void:
	if delta <= 0.0 or not is_visible_in_tree():
		_started = false
		return
	var at := global_position
	# Frisch aufgesetzt oder versetzt: nichts nachschwingen, nichts pusten.
	if not _started or at.distance_squared_to(_was) > 4.0:
		_started = true
		_was = at
		_bob = at
		_bob_speed = Vector3.ZERO
	var speed := (at - _was) / delta
	_was = at
	_pace = lerpf(_pace, Vector2(speed.x, speed.z).length(), minf(delta * 6.0, 1.0))
	var unseen := global_basis.get_scale().y < 0.5 * (_frame.global_basis.get_scale().y if _frame else 1.0)
	if not unseen:
		_swing(at, delta)
	if blows:
		_blow(at, speed, delta, unseen)


## Feder mit Dämpfung: Die Masse hinkt dem Kopf nach, der Schlauch zeigt den Rückstand.
func _swing(at: Vector3, delta: float) -> void:
	var steps := clampi(ceili(delta / 0.012), 1, 4)
	var step := delta / steps
	var turn := TAU * BEAT
	for i in steps:
		_bob_speed += ((at - _bob) * turn * turn - _bob_speed * 2.0 * CALM * turn) * step
		_bob += _bob_speed * step
	var lag := _bob - at
	if lag.length() > REACH * 6.0:
		_bob = at + lag.limit_length(REACH * 6.0)
		lag = _bob - at
	# Weich begrenzt: mehr als REACH wird es nie.
	lag *= REACH / (REACH + lag.length())
	var local := _piece.global_basis.inverse() * lag
	# Nach hinten läge das Gesicht im Weg, und auf und ab hüpft ein Schlauch kaum.
	local.z = maxf(local.z, 0.0)
	local.y *= 0.3
	sway = local
	_piece.set_instance_shader_parameter(&"sway", sway)


func _blow(at: Vector3, speed: Vector3, delta: float, unseen: bool) -> void:
	if _left > 0:
		_gap -= delta
		if _gap <= 0.0:
			_gap = randf_range(GAP.x, GAP.y)
			_left -= 1
			var from := at
			var camera := get_viewport().get_camera_3d()
			if unseen and camera:
				# Der Ring ist mit dem Kopf weggeschrumpft und liegt am Hals: Maß nimmt hier die Kamera.
				var behind := camera.global_basis.z
				from = camera.global_position + Vector3.UP * OVER_EYES.x + Vector3(behind.x, 0.0, behind.z).normalized() * OVER_EYES.y
			from += Vector3(randf_range(-0.012, 0.012), randf_range(-0.012, 0.012), randf_range(-0.012, 0.012))
			if not SoapBubbles.of(self).blow(get_instance_id(), from, Vector3(speed.x, 0.0, speed.z)):
				_left = 0
		return
	if _pace < BLOW_FROM:
		return
	_wait -= delta
	if _wait > 0.0:
		return
	var run := clampf(inverse_lerp(Balance.WALK_SPEED * 1.05, Balance.WALK_SPEED * Balance.SPRINT * 0.95, _pace), 0.0, 1.0)
	var pause := PAUSE_WALK.lerp(PAUSE_RUN, run)
	_wait = randf_range(pause.x, pause.y)
	_left = randi_range(roundi(lerpf(PUFF_WALK.x, PUFF_RUN.x, run)), roundi(lerpf(PUFF_WALK.y, PUFF_RUN.y, run)))
	_gap = 0.0
