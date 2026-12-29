class_name MotionBuffer
extends RefCounted
## Glättet eine Bewegung aus dem Netz: Gezeigt wird immer der Stand von eben (NetRules.BLEND), überblendet zwischen zwei
## Paketen. Eine Bewegung ist eine Liste von Zahlen; welche davon Winkel sind, sagt der Anfang.

const MOST := 12

var _angles: Array[int]
var _times: Array[float] = []
var _states: Array[PackedFloat32Array] = []
## Uhr hier minus Uhr dort, gemessen am schnellsten Paket.
var _offset := INF
## Gezeigte Stelle auf der Uhr des Absenders. Sie läuft gleichmäßig und holt sanft auf, sonst ruckte jedes schnelle Paket.
var _cursor := NAN
var _shown := 0.0


func _init(angles: Array[int]) -> void:
	_angles = angles


## Steht genau hier, ohne Überblenden.
func jump(state: PackedFloat32Array) -> void:
	_times.clear()
	_states.clear()
	_offset = INF
	_cursor = NAN
	_states.append(state)
	_times.append(-INF)


## sent: Uhr des Absenders. Überholtes fällt weg.
func push(sent: float, state: PackedFloat32Array, now: float) -> bool:
	if not _times.is_empty() and sent <= _times[-1]:
		return false
	# Uhren laufen nie ganz gleich: Der Abstand folgt langsam nach, nach einem Aussetzer sofort.
	var gap := now - sent
	_offset = gap if gap < _offset or gap > _offset + 1.0 else lerpf(_offset, gap, 0.02)
	_times.append(sent)
	_states.append(state)
	if _times.size() > MOST:
		_times.pop_front()
		_states.pop_front()
	return true


func newest() -> PackedFloat32Array:
	return _states[-1] if _states else PackedFloat32Array()


func is_empty() -> bool:
	return _states.is_empty()


func sample(now: float) -> PackedFloat32Array:
	if _states.size() < 2:
		return newest()
	var goal := now - _offset - NetRules.BLEND
	_cursor += now - _shown
	_shown = now
	_cursor = goal if is_nan(_cursor) or absf(goal - _cursor) > 0.3 else lerpf(_cursor, goal, 0.08)
	var at := _cursor
	for i in range(_times.size() - 1, 0, -1):
		if _times[i - 1] <= at or i == 1:
			var span := _times[i] - _times[i - 1]
			if not is_finite(span) or at < _times[i - 1]:
				return _states[i - 1] if at < _times[i] else _states[i]
			# Über das letzte Paket hinaus geht es nur kurz weiter.
			return _between(_states[i - 1], _states[i], minf(at - _times[i - 1], span + NetRules.FORESEE) / span)
	return newest()


func _between(a: PackedFloat32Array, b: PackedFloat32Array, part: float) -> PackedFloat32Array:
	var result := a.duplicate()
	for i in mini(a.size(), b.size()):
		result[i] = a[i] + (wrapf(b[i] - a[i], -PI, PI) if i in _angles else b[i] - a[i]) * part
	return result
