class_name Shunting
extends RefCounted
## Rangieren mit Plan: Kommt ein Fahrzeug mit Drehen und kurzem Zurücksetzen nicht frei, sucht es sich hier die Folge aus Vor, Zurück
## und Drehen auf der Stelle, die dorthin führt, wo es hinwill. Gerechnet wird über mehrere Bilder, so lange steht es und schaut.

## Vor, zurück, links, rechts.
enum Step {AHEAD, BACK, LEFT, RIGHT}
## So oft passt die kleinste Drehung in die übliche.
const FINE := 3.0

## Die Teilstücke in Reihenfolge: [Step, Ort, Richtung]. Leer, wenn es keinen Weg gibt.
var moves: Array[Array] = []
var is_done := false

var _to := Vector3.ZERO
## Richtung am Ziel, unendlich, wenn sie egal ist.
var _faces := INF
## (Ort, Richtung) -> bool
var _free: Callable
## Auch auf halber Drehung nachsehen: Eine lange Gabel überspringt sonst, was zwischen zwei Stellungen steht.
var _halves := false
var _from := Vector3.ZERO
## Noch offen, der aussichtsreichste zuletzt: [geschätzt, Schlüssel].
var _open: Array[Array] = []
## Schlüssel -> [Ort, Richtung, Kosten, Step, Schlüssel davor].
var _known := {}
var _closed := {}


func _init(from: Vector3, yaw: float, to: Vector3, faces: float, free: Callable, halves := false) -> void:
	_from = from
	_to = Vector3(to.x, from.y, to.z)
	_faces = faces
	_free = free
	_halves = halves
	var key := _key(from, yaw)
	_known[key] = [from, yaw, 0.0, -1, null]
	_open.append([_left(from, yaw), key])


## Ein paar Stellungen weiter. Aufgerufen wird es je Bild, bis is_done gilt.
func think() -> void:
	for i in int(Balance.CREW_SHUNTS.looks):
		if _open.is_empty() or _closed.size() > Balance.CREW_SHUNTS.most:
			is_done = true
			return
		var key: Vector3i = _open.pop_back()[1]
		if key in _closed:
			continue
		_closed[key] = true
		var here: Array = _known[key]
		if _is_there(here[0], here[1]):
			_tell(key)
			is_done = true
			return
		for step: Step in Step.values():
			# Wo es eng ist, kommt es auf wenige Grad an.
			if not _look(key, here, step, Balance.CREW_SHUNTS.turn) and step in [Step.LEFT, Step.RIGHT]:
				_look(key, here, step, Balance.CREW_SHUNTS.turn / FINE)


## Merkt sich die nächste Stellung. Gibt zurück, ob dort Platz ist.
func _look(key: Vector3i, here: Array, step: Step, turn: float) -> bool:
	var at: Vector3 = here[0]
	var yaw: float = here[1]
	match step:
		Step.AHEAD:
			at -= Vector3(sin(yaw), 0, cos(yaw)) * Balance.CREW_SHUNTS.step
		Step.BACK:
			at += Vector3(sin(yaw), 0, cos(yaw)) * Balance.CREW_SHUNTS.step
		Step.LEFT:
			yaw = wrapf(yaw + turn, -PI, PI)
		Step.RIGHT:
			yaw = wrapf(yaw - turn, -PI, PI)
	var next := _key(at, yaw)
	if next in _closed:
		return true
	if at.distance_to(_from) > _from.distance_to(_to) + Balance.CREW_SHUNTS.far:
		return false
	# Wer oft die Richtung wechselt, wirkt unentschlossen: lieber ein Stück weiter fahren.
	var cost: float = here[2] + Balance.CREW_SHUNTS.step * (0.7 * turn / Balance.CREW_SHUNTS.turn if step in [Step.LEFT, Step.RIGHT] else 1.0) \
			+ (Balance.CREW_SHUNTS.change if here[3] != step and here[3] >= 0 else 0.0)
	if next in _known and _known[next][2] <= cost:
		return true
	if not _free.call(at, yaw) or _halves and yaw != here[1] and not _free.call(at, yaw + angle_difference(yaw, here[1]) / 2.0):
		return false
	_known[next] = [at, yaw, cost, step, key]
	var guess := cost + _left(at, yaw)
	var place := _open.bsearch_custom([guess], func(one: Array, other: Array) -> bool: return one[0] > other[0])
	_open.insert(place, [guess, next])
	return true


func _left(at: Vector3, yaw: float) -> float:
	return at.distance_to(_to) + (absf(angle_difference(yaw, _faces)) / Balance.CREW_SHUNTS.turn * Balance.CREW_SHUNTS.step * 0.7 if is_finite(_faces) else 0.0)


func _is_there(at: Vector3, yaw: float) -> bool:
	return at.distance_to(_to) < Balance.CREW_SHUNTS.step * 0.75 and (is_inf(_faces) or absf(angle_difference(yaw, _faces)) < Balance.CREW_SHUNTS.turn * 0.6)


func _key(at: Vector3, yaw: float) -> Vector3i:
	var fine: float = Balance.CREW_SHUNTS.step * 0.6
	return Vector3i(roundi((at.x - _from.x) / fine), roundi((at.z - _from.z) / fine), posmod(roundi(yaw / Balance.CREW_SHUNTS.turn * FINE), roundi(TAU / Balance.CREW_SHUNTS.turn * FINE)))


## Vom Ziel zurück, gleiche Teilstücke zusammengefasst; gedreht wird in höchstens Vierteln, damit klar bleibt, wie herum.
func _tell(key: Variant) -> void:
	var all: Array[Array] = []
	while key != null:
		var one: Array = _known[key]
		if one[3] >= 0:
			all.push_front([one[3], one[0], one[1]])
		key = one[4]
	var yaw := INF
	for one in all:
		if moves and moves[-1][0] == one[0] and absf(angle_difference(yaw, one[2])) <= PI / 2.0 + 0.01:
			moves[-1] = one
		else:
			yaw = moves[-1][2] if moves else _known[_key(_from, all[0][2])][1] if _key(_from, all[0][2]) in _known else one[2]
			moves.append(one)
