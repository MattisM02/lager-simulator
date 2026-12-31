class_name Standoff
extends RefCounted
## Warten zwei Fahrzeuge aufeinander, auch über Dritte, kommt von selbst keiner mehr weg. Nach kurzer Zeit räumt dann genau
## einer seine Stelle: der mit dem niedrigsten Rang, siehe RightOfWay.rank, und wenn der gerade nicht kann, der nächste.
## Er kommt zurück, sobald der andere vorbei ist. Vom Spieler wird nichts verlangt. Zeiten stehen in Balance.CREW_STANDOFF.

var _crew: Crew
var _game: Game
## Wer wartet: so lange (s) steckt er schon in einem Kreis.
var _stuck := {}
## Wer gerade räumt: [für wen, von welcher Stelle, wie lange schon].
var _clears := {}


func _init(crew: Crew, game: Game) -> void:
	_crew = crew
	_game = game


func watch(delta: float) -> void:
	if Balance.CREW_STANDOFF.after <= 0.0:
		return
	_end_clearing(delta)
	var everyone: Array[Node3D] = []
	for member in _crew.members():
		if member.jack and member.errand.rides():
			everyone.append(member)
	for stower in _game.stowers():
		if stower.truck:
			everyone.append(stower)
	for who in everyone:
		var ring := _ring(who, everyone)
		if ring.is_empty():
			_stuck.erase(who)
			continue
		_stuck[who] = _stuck.get(who, 0.0) + delta
		if _stuck[who] >= Balance.CREW_STANDOFF.after:
			_resolve(ring)
			for one in ring:
				_stuck[one] = -Balance.CREW_STANDOFF.again


## Räumt er gerade seine Stelle oder wartet daneben?
func is_clearing(who: Node3D) -> bool:
	return _clears.has(who)


## Der Kreis, in dem er wartet, sonst leer.
func _ring(who: Node3D, everyone: Array[Node3D]) -> Array[Node3D]:
	var ring: Array[Node3D] = [who]
	for i in everyone.size():
		var next := _owner(_waiting_on(ring[-1]), everyone)
		if next == who and i > 0:
			return ring
		if next == null or next in ring:
			break
		ring.append(next)
	return [] as Array[Node3D]


static func _waiting_on(who: Node3D) -> Node3D:
	return (who as Stower).waiting_on() if who is Stower else (who as CrewMember).errand.drive.waiting_on()


## Ist er fertig, bleibt er womöglich hier stehen.
static func _is_done(who: Node3D) -> bool:
	return (who as Stower)._steps.is_empty() if who is Stower else (who as CrewMember).errand.drive.is_idle()


static func _vehicle(who: Node3D) -> Vehicle:
	return (who as Stower).truck if who is Stower else (who as CrewMember).jack


func _owner(thing: Node3D, everyone: Array[Node3D]) -> Node3D:
	if thing == null:
		return null
	for who in everyone:
		if thing == who or thing == _vehicle(who) or thing == _vehicle(who).load_pallet or who is CrewMember and thing == (who as CrewMember).gait.body:
			return who
	return null


static func _rank(who: Node3D) -> float:
	# Stapler kommen nach allen, die am Boden arbeiten.
	return -1.0 - who.get_index() / 1000.0 if who is Stower else RightOfWay.rank((who as CrewMember).errand.drive)


func _resolve(ring: Array[Node3D]) -> void:
	ring.sort_custom(func(a: Node3D, b: Node3D) -> bool: return _rank(a) < _rank(b))
	for who in ring:
		var other: Node3D = ring[-1] if ring[-1] != who else ring[0]
		if not is_clearing(who) and _clear(who, _vehicle(other)):
			_clears[who] = [other, _vehicle(who).position, 0.0]
			return


func _clear(who: Node3D, other: Vehicle) -> bool:
	var mine := _vehicle(who)
	var ahead := -other.global_basis.z * Balance.CREW_STANDOFF.apart
	var lane := PackedVector3Array([other.position - ahead * 0.3, other.position + ahead])
	var is_open := func(at: Vector3) -> bool:
		if at.distance_to(other.position) < Balance.CREW_STANDOFF.apart:
			return false
		return (who as Stower).has_room_at(at) if who is Stower else (who as CrewMember).errand.drive.has_room_at(at, mine.rotation.y)
	if who is Stower and not (who as Stower).can_clear() or who is CrewMember and not (who as CrewMember).errand.drive.can_clear():
		return false
	var at := RightOfWay.spot(mine.position, lane, BtModel.HALF + 0.6, is_open, RightOfWay.BESIDE)
	if not at.is_finite():
		return false
	if who is Stower:
		(who as Stower).pull_over(at, mine.rotation.y)
	else:
		(who as CrewMember).errand.drive.pull_over(at, mine.rotation.y)
	return true


## Weiter geht es, sobald der andere von der geräumten Stelle weg ist, spätestens nach einer Weile.
func _end_clearing(delta: float) -> void:
	for who: Variant in _clears.keys():
		var clears: Array = _clears[who]
		clears[2] += delta
		if not is_instance_valid(who) or not is_instance_valid(clears[0]) or _vehicle(who) == null or _vehicle(clears[0]) == null:
			_clears.erase(who)
			continue
		var gone: bool = _vehicle(clears[0]).position.distance_to(clears[1]) > Balance.CREW_STANDOFF.apart + 0.5 or _is_done(clears[0])
		if gone or clears[2] > Balance.CREW_STANDOFF.longest:
			_clears.erase(who)
			if who is CrewMember:
				(who as CrewMember).errand.drive.drive_on()
		elif who is CrewMember and not (who as CrewMember).errand.drive.cleared().is_finite():
			(who as CrewMember).errand.drive.hold(RightOfWay.EVERY * 2.0)
