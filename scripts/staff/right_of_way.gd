class_name RightOfWay
extends RefCounted
## Vorfahrt in der Halle: Wer BT fährt, hat Vorrang vor allen anderen im Team. Wer zu Fuß geht oder etwas anderes fährt, macht
## früh Platz oder wartet neben der Fahrspur, auch mit Ware in der Hand. Der BT fährt deshalb nicht blind: Er bremst wie immer
## vor Leuten, Hindernissen und dem Spieler, und dem Spieler wird hier nie etwas vorgeschrieben. Kann der andere nicht weg,
## wartet der BT und setzt zurück, siehe StaffDrive. Rangfolge und Zeiten stehen in Balance.CREW_RIGHT_OF_WAY.

const EVERY := 0.2
## Probeschritte (m) auf einem Weg.
const STRIDE := 0.3
## So weit (m) sucht ein Fahrzeug den Platz neben der Spur: lieber schräg voraus als quer.
const BESIDE: Array[float] = [2.3, 3.0, 1.7, 4.0, 1.2]
## Weiter weg (m) sucht nur, wer zurücksetzt oder einer schwenkenden oder einfahrenden Gabel ausweicht.
const FAR: Array[float] = [5.0, 6.0, 7.0, 8.0]
## Was höchstens 60 Grad neben seiner Fahrtrichtung liegt, gilt als voraus.
const AHEAD := 0.5

var _crew: Crew
var _game: Game
var _rest := 0.0
var standoff: Standoff
var gate: TurnGate
## Wer wartet: [so lange schon, danach so lange Ruhe].
var _waits := {}


func _init(crew: Crew, game: Game) -> void:
	_crew = crew
	_game = game
	standoff = Standoff.new(crew, game)
	gate = TurnGate.new(crew, game)


## Rang im Fahrzeugverkehr: erst das Gerät, dann wer beladen ist, dann die niedrigere Nummer.
static func rank(drive: StaffDrive) -> float:
	var ranks: Dictionary = Balance.CREW_RIGHT_OF_WAY
	return (ranks.bt if drive.vehicle is LongJack else 0.0) + (ranks.loaded if drive.cargo() else 0.0) - drive.who.get_index() / 1000.0


func watch(delta: float) -> void:
	_rest -= delta
	if _rest > 0.0 or Balance.CREW_RIGHT_OF_WAY.sees <= 0.0:
		return
	_rest = EVERY
	gate.watch(EVERY)
	standoff.watch(EVERY)
	var lanes: Array[Array] = []
	for hauler in _crew.haulers():
		if hauler.jack and hauler.errand.rides():
			var pace := hauler.errand.drive._top()
			var lane := hauler.errand.drive.lane(maxf(Balance.CREW_RIGHT_OF_WAY.least, pace * Balance.CREW_RIGHT_OF_WAY.sees))
			if lane.size() > 1:
				lanes.append([lane, pace, hauler.jack, hauler.errand.drive])
	for member in _crew.members():
		if member.errand.rides():
			if member.jack and not member.jack is LongJack:
				_let_drive(member, lanes)
		elif member.can_step_aside():
			_let_walk(member, lanes)
	for stower in _game.stowers():
		if stower.truck and stower.is_driving():
			_let_stower(stower, lanes)


func _let_walk(member: CrewMember, lanes: Array[Array]) -> void:
	var wide := BtModel.HALF + Balance.CREW_ROOM + Balance.CREW_CLEARANCE
	var lane := _in_the_way(member, member.position, member.gait.way, Balance.CREW_WALK, wide, lanes)
	if lane.is_empty():
		return
	if not _is_on(member.position, lane[0], wide):
		member.hold(EVERY * 2.0)
		return
	var at := spot(member.position, lane[0], wide + 0.1, func(spot: Vector3) -> bool:
		return _crew._grid.is_straight(member.position, spot) and member.errand.fits(spot))
	if at.is_finite():
		member.step_aside(at)


func _let_drive(member: CrewMember, lanes: Array[Array]) -> void:
	var drive := member.errand.drive
	if standoff.is_clearing(member):
		return
	var cleared := drive.left_for()
	if cleared.is_finite() and not lanes.any(func(lane: Array) -> bool: return _is_on(cleared, lane[0], BtModel.HALF + 0.55)):
		drive.drive_on()
		return
	if not drive.is_driving():
		return
	var wide := BtModel.HALF + 0.55
	var lane := _in_the_way(member, drive.vehicle.position, drive.next_way(), drive._top(), wide, lanes)
	if lane.is_empty():
		return
	if not _is_on(drive.vehicle.position, lane[0], wide):
		if lane[3].is_wedged() and drive.vehicle.position.distance_to(lane[2].position) < Balance.CREW_DRIVE.off - 1.5:
			# Der BT kommt hier nicht herum. Bliebe man daneben stehen, um ihn vorzulassen, warteten beide aufeinander.
			return
		drive.hold(EVERY * 2.0, lane[2])
		return
	var yaw := _along_it(drive.vehicle.rotation.y, lane[0], drive.vehicle.position)
	make_room(drive, lane[0], wide + 0.05, yaw, func(_at: Vector3) -> bool: return true, BESIDE)


func _let_stower(stower: Stower, lanes: Array[Array]) -> void:
	var wide := BtModel.HALF + 0.75
	var lane := _in_the_way(stower, stower.truck.position, stower._way, stower._pace(), wide, lanes)
	if lane.is_empty():
		return
	if not _is_on(stower.truck.position, lane[0], wide):
		stower.hold(EVERY * 2.0, lane[2])
		return
	var at := spot(stower.truck.position, lane[0], wide + 0.05, stower.has_room_at, BESIDE)
	if at.is_finite():
		stower.pull_over(at, _along_it(stower.truck.rotation.y, lane[0], stower.truck.position))


## Die Spur [Weg, Tempo], der er in den Weg kommt oder schon im Weg ist, sonst leer. Wer rechtzeitig vorbei ist, geht weiter.
## Dauert es zu lange, zählt es eine Weile nicht: Sonst käme er nie an.
func _in_the_way(who: Object, at: Vector3, way: PackedVector3Array, pace: float, wide: float, lanes: Array[Array]) -> Array:
	var waits: Array = _waits.get(who, [0.0, 0.0])
	waits[1] = maxf(waits[1] - EVERY, 0.0)
	_waits[who] = waits
	if waits[1] > 0.0:
		return []
	for lane in lanes:
		if not _meets(at, way, pace, wide, lane):
			continue
		waits[0] += EVERY
		if waits[0] > Balance.CREW_RIGHT_OF_WAY.waits:
			_waits[who] = [0.0, Balance.CREW_RIGHT_OF_WAY.rest]
			return []
		return lane
	waits[0] = maxf(waits[0] - EVERY * 0.5, 0.0)
	return []


func _meets(at: Vector3, way: PackedVector3Array, pace: float, wide: float, lane: Array) -> bool:
	var from := at
	var gone := 0.0
	var enters := INF
	var arrives := INF
	if _is_on(at, lane[0], wide):
		enters = 0.0
		arrives = _along(at, lane[0]) / maxf(lane[1], 0.1)
	for next in way:
		while from.distance_to(next) > 0.01 and gone < Balance.CREW_RIGHT_OF_WAY.near + (4.0 if is_finite(enters) else 0.0):
			from = from.move_toward(next, STRIDE)
			gone += STRIDE
			var on := _is_on(from, lane[0], wide)
			if on and is_inf(enters):
				enters = gone
			if on:
				arrives = minf(arrives, _along(from, lane[0]) / maxf(lane[1], 0.1))
			elif is_finite(enters):
				# Hier ist er wieder heraus.
				return gone / maxf(pace, 0.1) + Balance.CREW_RIGHT_OF_WAY.spare > arrives
	return is_finite(enters)


## Längs der Spur steht ein Fahrzeug schmal da, so herum, wie es kam. Es zählt das Stück der Spur neben ihm: Macht sie vorher einen
## Knick, stünde es sonst schräg und ragte mit dem Heck doch hinein.
static func _along_it(yaw: float, lane: PackedVector3Array, at: Vector3) -> float:
	var way := lane[1] - lane[0]
	var least := INF
	for i in range(1, lane.size()):
		var off := _off(at, lane[i - 1], lane[i])
		if off < least and lane[i - 1].distance_to(lane[i]) > 0.1:
			least = off
			way = lane[i] - lane[i - 1]
	var along := atan2(-way.x, -way.z)
	return along if absf(angle_difference(yaw, along)) < PI / 2 else along + PI


## Räumt die Spur, möglichst ohne zu wenden: zuerst schräg voraus, dann gerade zurück. Geht beides nicht, dreht er dorthin um, wo
## er dabei niemanden streift. Erst danach nimmt er auch eine Stelle, für die er rangieren muss, bei sure gar nicht.
static func make_room(drive: StaffDrive, lane: PackedVector3Array, wide: float, yaw: float, suits: Callable, tries: Array[float], sure := false) -> bool:
	var mine := drive.vehicle
	var facing := mine.rotation.y
	var fits := func(at: Vector3) -> bool: return suits.call(at) and drive.has_room_at(at, yaw)
	var ahead := func(at: Vector3) -> bool:
		return (at - mine.position).normalized().dot(-mine.global_basis.z) > AHEAD and fits.call(at) and drive.can_head_for(at)
	var at := spot(mine.position, lane, wide, ahead, tries, facing)
	if not at.is_finite():
		var out := mine.global_basis.z * signf(mine.fork_tip)
		for far in BESIDE + FAR:
			var back := mine.position + out * far
			if not _is_on(back, lane, wide) and not _is_on(back - out * Standoff.BODY, lane, wide) and suits.call(back) and drive.can_back_to(back):
				drive.pull_over(back, facing, true)
				return true
		at = spot(mine.position, lane, wide, func(there: Vector3) -> bool: return fits.call(there) and drive.can_head_for(there), tries, facing)
	if not at.is_finite() and not sure:
		at = spot(mine.position, lane, wide, fits, tries, facing)
	if at.is_finite():
		drive.pull_over(at, yaw)
	return at.is_finite()


## Der nächste Platz neben der Spur, nicht auf dem Wendeplatz und nicht am Versand.
static func spot(from: Vector3, lane: PackedVector3Array, wide: float, is_open: Callable, tries: Array[float] = [0.8, 1.2, 1.7, 2.3, 3.0, 4.0], facing := 0.0) -> Vector3:
	for far in tries:
		for i in 16:
			# Erst voraus, dann abwechselnd immer weiter zu beiden Seiten: So muss er am wenigsten drehen.
			var turn := ceili(i / 2.0) * (1 if i % 2 else -1)
			var at := from + Vector3.FORWARD.rotated(Vector3.UP, facing + turn * TAU / 16) * far
			var spot := Vector2(at.x, at.z)
			if not _is_on(at, lane, wide) and not Areas.TURNING.has_point(spot) and not Areas.SHIPPING.grow(1.0).has_point(spot) and is_open.call(at):
				return at
	return Vector3.INF


## Liegt die Stelle in der Spur vor dem BT? Was hinter ihm ist, stört nicht.
static func _is_on(at: Vector3, lane: PackedVector3Array, wide: float) -> bool:
	if (at - lane[0]).dot(lane[1] - lane[0]) < 0.0:
		return false
	return range(1, lane.size()).any(func(i: int) -> bool: return _off(at, lane[i - 1], lane[i]) < wide)


static func _off(at: Vector3, from: Vector3, to: Vector3) -> float:
	var flat := Vector3(at.x, from.y, at.z)
	return Geometry3D.get_closest_point_to_segment(flat, from, to).distance_to(flat)


## So weit fährt der BT noch, bis er dort ist.
static func _along(at: Vector3, lane: PackedVector3Array) -> float:
	var best := INF
	var result := 0.0
	var gone := 0.0
	for i in range(1, lane.size()):
		var off := _off(at, lane[i - 1], lane[i])
		if off < best:
			best = off
			result = gone + lane[i - 1].distance_to(Geometry3D.get_closest_point_to_segment(at, lane[i - 1], lane[i]))
		gone += lane[i - 1].distance_to(lane[i])
	return result
