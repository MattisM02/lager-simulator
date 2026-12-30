class_name DrawbarBody
extends RefCounted
## Rumpf und Hüfte an der Deichsel der Hand-Ameise, abgelesen aus der wirklichen Bewegung der Figur: Wer rückwärts zieht,
## hängt sich mit gebeugten Knien zurück, wer schiebt, lehnt sich dagegen, und beim Bremsen stemmt man sich ein.
## Alle Winkel im Bogenmaß.

## Neigung nach vorn beim Ziehen vorwärts, beim Ziehen rückwärts und beim Schieben
const AHEAD := 0.03
const BACKWARDS := -0.13
const PUSHING := 0.06
## Ab diesem Tempo (m/s) gilt die volle Haltung.
const FULL := 0.9
## Neigung je m/s² Anfahren oder Bremsen und die Grenze dafür
const EFFORT := 0.035
const EFFORT_MOST := 0.12
## So tief gehen die Knie beim Ziehen rückwärts, in Metern.
const KNEES := 0.025
## Beim Ziehen bleibt die Schulter am Griff zurück, beim Lenken dreht sich der Oberkörper weiter zum Gerät.
const SHOULDER := 0.12
const STEERING := 0.75
const TURNED_MOST := 0.6
## Schneller (m/s) geht niemand an der Deichsel.
const JUMPS := 6.0
## So schnell folgt der Körper (je Sekunde): Tempo, Neigung
const FEELS := 12.0
const FOLLOWS := 7.0

## Neigung vor und zur Seite wie WorkerRig.sway, Drehung der Schultern wie WorkerRig.twist, Höhe der Hüfte
var lean := Vector2.ZERO
var twist := 0.0
var sinks := 0.0
## Welche Hand zieht: 1 links, -1 rechts
var _side := -1.0
var _at := Vector3.INF
var _speed := Vector3.ZERO
var _push := Vector3.ZERO


func follow(body: Transform3D, steer: float, faces_jack: bool, hands: Array[Node3D], step: float) -> void:
	var both := hands.size() == 2 and hands[0] != null and hands[1] != null
	if hands.size() == 2 and (hands[0] == null) != (hands[1] == null):
		_side = 1.0 if hands[1] == null else -1.0
	var last := _at
	_at = body.origin
	if step <= 0.0 or not last.is_finite():
		_speed = Vector3.ZERO
		_push = Vector3.ZERO
		return
	if last.distance_to(_at) > JUMPS * step:
		# Versetzt, nicht gelaufen
		return
	var before := _speed
	_speed = _speed.lerp((_at - last) / step, 1.0 - exp(-FEELS * step))
	_push = _push.lerp((_speed - before) / step, 1.0 - exp(-FEELS * step))
	# Die Figur schaut nach −Z.
	var ahead := -(body.basis.inverse() * _speed).z
	var push := (body.basis.inverse() * _push * EFFORT).limit_length(EFFORT_MOST)
	var goes := clampf(ahead / FULL, -1.0, 1.0)
	var steady := goes * (PUSHING if faces_jack else AHEAD) if goes > 0.0 else -goes * BACKWARDS
	var soft := 1.0 - exp(-FOLLOWS * step)
	lean = lean.lerp(Vector2(steady - push.z, push.x), soft)
	sinks = lerpf(sinks, KNEES * maxf(-goes, 0.0), soft)
	# Eine Hand hält hinter dem Rücken: Die Schultern drehen sich zu ihr. Halten beide, bleiben sie gerade.
	var turned := 0.0 if faces_jack or both else _side * minf(SHOULDER + STEERING * absf(steer), TURNED_MOST) * clampf(_speed.length() / FULL * 2.0, 0.0, 1.0)
	twist = lerpf(twist, turned, soft)


## Wirkliches Tempo der Figur über dem Boden (m/s) und wohin sie vom Körper aus geht, siehe Legs.way.
func pace() -> float:
	return _speed.length()


func way(body: Basis) -> Vector2:
	var goes := body.inverse() * _speed
	return Vector2(-goes.x, -goes.z).normalized()


func rest() -> void:
	_at = Vector3.INF
	_speed = Vector3.ZERO
	_push = Vector3.ZERO
	lean = Vector2.ZERO
	twist = 0.0
	sinks = 0.0
