class_name TurnGate
extends RefCounted
## Einlass am Wendeplatz und der Bereitstellung davor: Dort dreht oder schiebt immer nur ein Gerät ein, die anderen warten außerhalb.
## Zuerst der beladene BT, dann der leere, dann der Stapler, dann die Hand-Ameisen. Wer nur vorbeifährt und dem Drehkreis fernbleibt,
## fährt weiter. Der Spieler wartet nie. Wer dran ist, wird bei jedem Blick neu geprüft, deshalb bleibt nichts belegt, wenn jemand
## absteigt, geht oder etwas anderes tut. Alle Werte stehen in Balance.CREW_GATE.

static var ZONE := Areas.TURNING.merge(Areas.STAGING)

var _crew: Crew
var _game: Game
## Wessen Gerät dran ist, sonst null, und wie lange (s) schon.
var _owner: Vehicle
var _since := 0.0
## Dreht oder fährt er, oder steht er dort nur?
var _busy := false
## Gerät -> so lange (s) kommt es nicht wieder dran, weil es die Höchstzeit überzogen hat.
var _late := {}
## Gerät -> so lange (s) wartet es schon.
var _waits := {}
## Gerät -> so lange (s) wartet es nicht mehr, weil es schon zu lange stand.
var _passes := {}


func _init(crew: Crew, game: Game) -> void:
	_crew = crew
	_game = game


## Wer gerade dran ist.
func owner() -> Vehicle:
	return _owner if is_instance_valid(_owner) else null


## Wartet dieses Gerät gerade davor?
func keeps_waiting(on: Vehicle) -> bool:
	return on in _waits


func watch(delta: float) -> void:
	if Balance.CREW_GATE.most <= 0.0:
		_owner = null
		return
	for rests: Dictionary in [_late, _passes]:
		for one: Variant in rests.keys():
			rests[one] -= delta
			if rests[one] <= 0.0:
				rests.erase(one)
	var all := _users()
	_since += delta
	var mine := all.filter(func(user: Dictionary) -> bool: return user.on == owner())
	if mine.is_empty() or not (mine[0].needs or mine[0].inside):
		_owner = null
	elif _since > Balance.CREW_GATE.most:
		_late[_owner] = Balance.CREW_GATE.rest
		_owner = null
	elif mine[0].deep < 2 and all.any(func(user: Dictionary) -> bool: return user.deep == 2 and user.needs and not user.on in _late):
		# Dort dreht schon jemand, der nicht dran war: Er kommt zuerst heraus.
		_owner = null
	if owner() == null:
		_admit(all)
	_busy = all.any(func(user: Dictionary) -> bool: return user.on == owner() and user.busy)
	var held := {}
	for user in all:
		if owner() and user.on != _owner and _must_wait(user):
			var waited: float = _waits.get(user.on, 0.0) + delta
			if waited > Balance.CREW_GATE.patience:
				_passes[user.on] = Balance.CREW_GATE.rest
				continue
			held[user.on] = waited
			_hold(user, waited)
	_waits = held


## Alle fahrenden Geräte des Personals: {on, drive, rank, needs, inside, way}.
func _users() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for member in _crew.members():
		if member.jack and member.errand.rides():
			var drive := member.errand.drive
			var rank := RightOfWay.rank(drive) + (Balance.CREW_GATE.bt if drive.vehicle is LongJack else 0.0)
			result.append(_user(drive.vehicle, drive, rank, drive._moves, StaffDrive.Move.DRIVE, StaffDrive.Move.SLIDE, drive.next_way() if drive.is_driving() else PackedVector3Array()))
	for stower in _game.stowers():
		if stower.truck:
			result.append(_user(stower.truck, stower, Balance.CREW_GATE.stower, stower._steps, Stower.Step.DRIVE, Stower.Step.SLIDE, stower._way if stower.is_driving() else PackedVector3Array()))
	return result


func _user(on: Vehicle, drive: Object, rank: float, steps: Array, goes: int, slides: int, way: PackedVector3Array) -> Dictionary:
	var needs := steps.any(func(step: Array) -> bool: return (step[0] == goes or step[0] == slides) and step[-1] is not StringName and _is_in(step[1]))
	var inside := _is_in(on.position)
	# Wer dort steht und noch etwas zu tun hat, belegt ihn auch, und der BT mit seiner langen Gabel immer.
	needs = needs or inside and (on is LongJack or steps.is_empty())
	var enters := steps.any(func(step: Array) -> bool: return step[0] == goes and step[-1] is not StringName and Areas.TURNING.has_point(Vector2(step[1].x, step[1].z)))
	# Auf dem Wendeplatz selbst zählt mehr als auf der Bereitstellung.
	var deep := int(inside) + int(Areas.TURNING.has_point(Vector2(on.position.x, on.position.z)))
	var busy: bool = not steps.is_empty() or drive is StaffDrive and (drive as StaffDrive).is_turning()
	return {"on": on, "drive": drive, "rank": rank, "needs": needs, "inside": inside, "deep": deep, "enters": enters, "busy": busy, "way": way}


static func _is_in(at: Vector3) -> bool:
	return ZONE.has_point(Vector2(at.x, at.z))


## Dran kommt, wer dort etwas vorhat und schon drin oder gleich da ist. Wer drin ist, geht vor.
func _admit(all: Array[Dictionary]) -> void:
	var best := {}
	for user in all:
		if not user.needs or user.on in _late or not (user.inside or _gap(user.on.position) < Balance.CREW_GATE.near):
			continue
		if best.is_empty() or user.deep > best.deep or user.deep == best.deep and user.rank > best.rank:
			best = user
	if best:
		_owner = best.on
		_since = 0.0


## Abstand (m) bis zum Rand.
static func _gap(at: Vector3) -> float:
	var flat := Vector2(at.x, at.z)
	return flat.distance_to(flat.clamp(ZONE.position, ZONE.end))


## Er steht draußen kurz davor und will selbst hinein oder käme dem Drehkreis zu nah.
func _must_wait(user: Dictionary) -> bool:
	if user.way.is_empty() or _gap(user.on.position) > Balance.CREW_GATE.stops or user.on in _passes:
		return false
	if user.inside:
		# Wer drin ist, fährt zu Ende. Nur von der Bereitstellung aus fährt er nicht noch vor den, der gerade dran ist.
		return user.enters and user.deep == 1
	if user.needs and (_busy or user.on is LongJack):
		return true
	if not _busy:
		# Er steht nur da: Vorbei darf man, nur ein zweiter BT hat daneben keinen Platz.
		return false
	var middle := _owner.position
	var wide: float = Balance.CREW_GATE.circle if _owner is LongJack else Balance.CREW_GATE.circle_small
	# Wer schon im Kreis ist, bleibt nicht darin stehen.
	if user.on.position.distance_to(middle) < wide:
		return false
	var from: Vector3 = user.on.position
	for to: Vector3 in user.way:
		if Geometry3D.get_closest_point_to_segment(middle, from, to).distance_to(middle) < wide:
			return true
		from = to
	return false


## Er bremst. Dauert es länger, stellt er sich, außer dem Stapler, auf einen der festen Plätze neben den Fahrwegen.
func _hold(user: Dictionary, waited: float) -> void:
	user.drive.hold(RightOfWay.EVERY * 2.0, _owner)
	if user.drive is Stower or waited < Balance.CREW_GATE.steps_off or waited - RightOfWay.EVERY >= Balance.CREW_GATE.steps_off:
		return
	var at := _place_for(user)
	if at.is_finite():
		var out: Vector3 = at - user.on.position
		user.drive.pull_over(at, atan2(-out.x, -out.z))


func _place_for(user: Dictionary) -> Vector3:
	var best := Vector3.INF
	var least: float = Balance.CREW_GATE.detour
	for at: Vector3 in Balance.CREW_GATE.places:
		var far: float = user.on.position.distance_to(at)
		var out: Vector3 = at - user.on.position
		if far < least and far > 0.5 and _is_empty(at, user.on) and user.drive.has_room_at(at, atan2(-out.x, -out.z)) and _crew._grid.is_straight(user.on.position, at):
			least = far
			best = at
	return best


func _is_empty(at: Vector3, but: Vehicle) -> bool:
	return _users().all(func(user: Dictionary) -> bool: return user.on == but or user.on.position.distance_to(at) > 3.0)
