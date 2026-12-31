class_name Standoff
extends RefCounted
## Warten zwei aufeinander, zu Fuß oder mit Fahrzeug, auch über Dritte, kommt von selbst keiner mehr weg. Nach kurzer Zeit räumt dann genau
## einer seine Stelle: der mit dem niedrigsten Rang, siehe RightOfWay.rank, und wenn der gerade nicht kann, der nächste.
## Er kommt zurück, sobald der andere vorbei ist. Vom Spieler wird nichts verlangt. Zeiten stehen in Balance.CREW_STANDOFF.

## So nah (m) steht ein Fahrzeug jemandem zu Fuß im Weg.
const NEAR := 1.3
## So weit (m) reicht ein Fahrzeug auf der Seite ohne Gabel.
const BODY := 1.6
## Weiter weg (m) sucht nur, wer einer schwenkenden Gabel ausweicht.
const FAR: Array[float] = [5.0, 6.0, 7.0, 8.0]

var _crew: Crew
var _game: Game
## Wer wartet: so lange (s) steckt er schon in einem Kreis.
var _stuck := {}
## Wer gerade räumt: [für wen, von welcher Stelle, wie lange schon, ob für dessen Drehung].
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
		if member.jack and member.errand.rides() or not member.errand.rides() and not member.is_resting():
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
		var next := _owner(_waiting_on(ring[-1], everyone), everyone)
		if next == who and i > 0:
			return ring
		if next == null or next in ring:
			break
		ring.append(next)
	return [] as Array[Node3D]


static func _waiting_on(who: Node3D, everyone: Array[Node3D]) -> Node3D:
	if _walks(who):
		return _in_his_way(who, everyone)
	return (who as Stower).waiting_on() if who is Stower else (who as CrewMember).errand.drive.waiting_on()


## Ist er fertig, bleibt er womöglich hier stehen.
static func _is_done(who: Node3D) -> bool:
	return (who as Stower)._steps.is_empty() if who is Stower else (who as CrewMember).errand.drive.is_idle()


static func _vehicle(who: Node3D) -> Vehicle:
	return (who as Stower).truck if who is Stower else null if _walks(who) else (who as CrewMember).jack


static func _walks(who: Node3D) -> bool:
	return who is CrewMember and not (who as CrewMember).errand.rides()


static func _place(who: Node3D) -> Vector3:
	return who.position if _vehicle(who) == null else _vehicle(who).position


## Will er weitergehen und steht doch, dann wegen des besetzten Fahrzeugs dicht neben ihm. Hat er vor der Ware keinen Platz,
## dann wegen dem, das davor steht.
static func _in_his_way(member: CrewMember, everyone: Array[Node3D]) -> Node3D:
	var lacks := member.errand.lacks_room()
	if not lacks.is_finite() and (member.gait.is_there() or member.gait.speed > 0.1):
		return null
	var at := Surroundings.flat(lacks if lacks.is_finite() else member.position)
	var least := NEAR
	var found: Node3D = null
	for block in member.around.blocks:
		var gap := block.gap(at)
		if gap < least and _owner(block.thing, everyone) != null:
			least = gap
			found = block.thing
	return found


static func _owner(thing: Node3D, everyone: Array[Node3D]) -> Node3D:
	if thing == null:
		return null
	for who in everyone:
		var rides := _vehicle(who)
		if thing == who or rides != null and thing in [rides, rides.load_pallet] or who is CrewMember and thing == (who as CrewMember).gait.body:
			return who
	return null


static func _rank(who: Node3D) -> float:
	if _walks(who):
		return -2.0 - who.get_index() / 1000.0
	# Stapler kommen nach allen, die am Boden arbeiten.
	return -1.0 - who.get_index() / 1000.0 if who is Stower else RightOfWay.rank((who as CrewMember).errand.drive)


func _resolve(ring: Array[Node3D]) -> void:
	ring.sort_custom(func(a: Node3D, b: Node3D) -> bool: return _rank(a) < _rank(b))
	for who in ring:
		var other: Node3D = ring[-1] if ring[-1] != who else ring[0]
		if not is_clearing(who) and _clear(who, other):
			_clears[who] = [other, _place(who), 0.0, _swings(other)]
			return


## Dreht er gerade Gabel und Ladung herum?
static func _swings(who: Node3D) -> bool:
	if _walks(who):
		return false
	return (who as Stower).swings() if who is Stower else (who as CrewMember).errand.drive.swings()


## Ragte er dort mit seiner Länge in den Kreis, den der andere mit der Gabel beschreibt?
static func _in_swing(at: Vector3, mine: Vehicle, other: Vehicle) -> bool:
	var long := mine.global_basis.z * mine.fork_tip
	var nearest := Geometry3D.get_closest_point_to_segment(other.position, at - long.normalized() * BODY, at + long)
	return nearest.distance_to(other.position) < absf(other.fork_tip) + Balance.CREW_STANDOFF.swing


func _clear(who: Node3D, waits: Node3D) -> bool:
	var other := _vehicle(waits)
	if other == null:
		return false
	if _walks(who):
		return _steps_aside(who, other)
	var mine := _vehicle(who)
	var ahead := -other.global_basis.z * Balance.CREW_STANDOFF.apart
	var lane := PackedVector3Array([other.position - ahead * 0.3, other.position + ahead])
	var swings := _swings(waits)
	var is_open := func(at: Vector3) -> bool:
		if at.distance_to(other.position) < Balance.CREW_STANDOFF.apart or swings and _in_swing(at, mine, other):
			return false
		return (who as Stower).has_room_at(at) if who is Stower else (who as CrewMember).errand.drive.has_room_at(at, mine.rotation.y)
	if who is Stower and not (who as Stower).can_clear() or who is CrewMember and not (who as CrewMember).errand.drive.can_clear():
		return false
	var at := RightOfWay.spot(mine.position, lane, BtModel.HALF + 0.6, is_open, RightOfWay.BESIDE + FAR if swings else RightOfWay.BESIDE)
	if not at.is_finite():
		return false
	if who is Stower:
		(who as Stower).pull_over(at, mine.rotation.y)
	else:
		(who as CrewMember).errand.drive.pull_over(at, mine.rotation.y)
	return true


func _steps_aside(member: CrewMember, other: Vehicle) -> bool:
	if not member.can_step_aside():
		return false
	var lane := PackedVector3Array([other.position, other.position - other.global_basis.z])
	var at := RightOfWay.spot(member.position, lane, 0.5, func(spot: Vector3) -> bool:
		if spot.distance_to(other.position) < Balance.CREW_STANDOFF.apart or not _crew._grid.is_free(spot) or not member.errand.fits(spot):
			return false
		# Das erste Stück führt noch am Fahrzeug entlang.
		var steps := ceili(member.position.distance_to(spot) / 0.3)
		return range(2, steps).all(func(i: int) -> bool: return member.errand.fits(member.position.lerp(spot, float(i) / steps))))
	if at.is_finite():
		member.step_aside(at)
	return at.is_finite()


## Weiter geht es, sobald der andere von der geräumten Stelle weg ist, spätestens nach einer Weile.
func _end_clearing(delta: float) -> void:
	for who: Variant in _clears.keys():
		var clears: Array = _clears[who]
		clears[2] += delta
		if not is_instance_valid(who) or not is_instance_valid(clears[0]) or _vehicle(clears[0]) == null:
			_clears.erase(who)
			continue
		# Wer für eine schwenkende Gabel wegfuhr, stand schon vorher weiter weg. Er wartet, bis die Drehung geschafft ist.
		var gone: bool = _vehicle(clears[0]).position.distance_to(clears[1]) > Balance.CREW_STANDOFF.apart + 0.5
		gone = (not _swings(clears[0]) if clears[3] else gone) or _is_done(clears[0])
		if gone or clears[2] > Balance.CREW_STANDOFF.longest:
			_clears.erase(who)
			if _walks(who):
				(who as CrewMember).errand.starts_over()
			elif who is CrewMember:
				(who as CrewMember).errand.drive.drive_on()
		elif _walks(who):
			(who as CrewMember).stays_aside(RightOfWay.EVERY * 2.0)
			(who as CrewMember).errand.starts_over()
		elif who is CrewMember and not (who as CrewMember).errand.drive.cleared().is_finite():
			(who as CrewMember).errand.drive.hold(RightOfWay.EVERY * 2.0)
