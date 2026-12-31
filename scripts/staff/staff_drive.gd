class_name StaffDrive
extends RefCounted
## Wie das Personal ein Fahrzeug bewegt: auf Wegen aus dem Wegenetz für Fahrzeuge, vorausschauend und nie durch jemanden
## hindurch. Aufnehmen und Absetzen laufen als kleine Schritte: ausrichten, heben, hinein, greifen, zurück.

enum Move {DRIVE, LIFT, SLIDE, GRAB, DROP}

## So weit vor einer Stellfläche (m) dreht der BT, sonst streift die Gabel die vordere Reihe.
const IN_FRONT := 3.2
const MASK := Layers.SOLID | Layers.LOOSE | Layers.PLAYER | Layers.STAFF
## So weit voraus schaut er auf seinem Weg (m).
const SIGHT: Array[float] = [0.6, 1.3, 2.1]
## Wer die Hand-Ameise zieht, geht weit vor ihr: Er muss auch vor sich selbst rechtzeitig halten.
const SIGHT_ON_FOOT: Array[float] = [0.6, 1.3, 2.1, 2.9]
## So viel Weg zum Ausrichten vor einem Platz.
const RUN_UP := 1.45
## So viele Punkte seiner Spur setzt er zurück, und so weit liegen sie auseinander (m).
const BACK := 8
const TRAIL := 0.2
## So weit gerade heraus, bevor er wieder dreht (m).
const CREEP := 0.9
## Abstand zweier Paletten auf der Gabel des BT, mit etwas Luft.
const PLACE := BtModel.SPACING + 0.01
## Alle so viele Bilder sieht er nach, was vor ihm ist: Bei Schritttempo sind das keine 20 cm.
const SIGHT_EVERY := 4
## So weit hinaus zum Umkehren (m, voraus und zur Seite).
const WIDE := 1.4
const TRAVEL_HEIGHT := 0.12
## So hoch über das Fach, bevor er hineinfährt.
const CLEARANCE := 0.08

var vehicle: Vehicle
var who: Node3D
var grid: WalkGrid
## Leer, solange es läuft; danach Duty.DONE oder warum es nicht geht.
var result := &""

## Womit es endet, wenn die Schritte durch sind: Ging etwas schief, fährt er erst wieder heraus.
var _end := &""
var _moves: Array[Array] = []
var _way := PackedVector3Array()
## Richtung des letzten Stücks.
var _along := Vector3.ZERO
## Wie es fährt und lenkt.
var _motion: Steering
## Wo es vor der Drehung am Platz stehen will (damit es sich um die Lastachse dreht) und wo es danach stehen soll.
var _stop := Vector3.INF
var _place := Vector3.INF
## Zu eng für einen Bogen: Bis zum nächsten Wegpunkt rangiert es wie auf der Stelle.
var _cramped := false
## An dieser Ecke ist kein Bogen möglich.
var _corner_at := Vector3.INF
## Beim Rangieren ist Platz, um die Lastachse zu drehen statt um die Mitte.
var _on_axle := false
var _blocked := 0.0
## Was ihm im Weg stand, wo und bis zu welchem Bild er darum herumfährt: Die Karte kennt nur, was immer dort steht.
var _avoids: Array[Array] = []
var _tries := 0
## Beim Drehen gestreift: so lange schon, und ob er es gerade andersherum versucht.
var _stopped := 0.0
var _other_way := false
## Woher er kam: Geht es vor ihm nicht weiter, setzt er auf demselben Weg zurück.
var _trail: Array[Transform3D] = []
var _retreat := 0
var _until_free := false
var _tugs := 0
## Bleibt er nach dem Aufnehmen mit der Gabel zwischen den Paletten, und steht er jetzt noch dort?
var _stays_in := false
var _inside := false
## Was ihm zuletzt im Weg stand, und in wie vielen Bildern er wieder hinsieht.
var _seen: Variant = null
var _looks := 0
var _tight := false
var _tight_looks := 0
## Drehsinn auf dem langen Weg.
var _spin := 0.0
var _creep := Vector3.ZERO
## So lange kommt er schon nicht vom Fleck, gemessen von _held_at.
var _held := 0.0
var _held_at := Vector3.ZERO
var _box := BoxShape3D.new()
var _query := PhysicsShapeQueryParameters3D.new()


func _init(member: Node3D, lanes: WalkGrid) -> void:
	who = member
	grid = lanes


func board(target: Vehicle) -> void:
	vehicle = target
	_motion = Steering.new(target)
	vehicle.worker = who
	vehicle.set_physics_process(false)
	vehicle.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if vehicle.get_rid() not in grid.skip:
		grid.skip.append(vehicle.get_rid())
	var led := vehicle as HandJack
	if led:
		# Sie geht das letzte Stück selbst an die Deichsel.
		led.staffed = true
		led.seat = led.to_local(who.global_position) * Vector3(1, 0, 1)
	_query.shape = _box


func leave() -> void:
	if is_instance_valid(vehicle):
		grid.skip.erase(vehicle.get_rid())
		vehicle.speed = 0.0
		vehicle.wish = 0.0
		vehicle.worker = null
		if vehicle is HandJack:
			(vehicle as HandJack).let_go()
		vehicle.set_physics_process(true)
		vehicle.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_INHERIT
	vehicle = null
	_moves.clear()


func is_idle() -> bool:
	return _moves.is_empty()


## Steckt gerade unter einer Palette oder im Regal: Das bringt er erst zu Ende.
func is_committed() -> bool:
	return not _moves.is_empty() and result == &"" and _moves[0][0] != Move.DRIVE


func cargo() -> Pallet:
	return vehicle.load_pallet if is_instance_valid(vehicle) and is_instance_valid(vehicle.load_pallet) else null


# --- Aufträge -----------------------------------------------------------------------------------


func drive(to: Vector3, look := Vector3.INF) -> void:
	_begin()
	if not look.is_finite():
		_moves = _way_out()
		_moves.append([Move.DRIVE, to])
		return
	var yaw := atan2(to.x - look.x, to.z - look.z)
	var turns := _turns_before(to, yaw)
	_moves = _way_out()
	_moves.append_array([[Move.DRIVE, turns], [Move.LIFT, vehicle.fork_height, yaw]])
	if turns != to:
		_moves.append([Move.SLIDE, to])


## Kommt er von der falschen Seite und dort nicht herum, etwa am Gangende, dreht er weiter vorn und schiebt rückwärts hinein.
func _turns_before(to: Vector3, yaw: float) -> Vector3:
	var out := Vector3(-sin(yaw), 0, -cos(yaw))
	var way := (to - vehicle.position) * Vector3(1, 0, 1)
	if not vehicle is HandJack or way.normalized().dot(out) > 0.3 or absf(angle_difference(vehicle.rotation.y, yaw)) < 0.3 and way.length() < 1.0:
		return to
	# Gedreht wird mit steiler Deichsel, dicht am Gerät.
	var seat := vehicle.seat
	vehicle.seat = (HandJackModel.handle(0.0, Balance.CREW_DRAWBAR_NEAR) + HandJack.Walk.pull) * Vector3(1, 0, 1)
	var found := to
	for far: float in [0.0, 1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0]:
		var there := to + out * far
		if not grid.is_free(there):
			break
		if _turns_free(there, yaw):
			found = there
			break
	vehicle.seat = seat
	return found


## Kommt er hier aus der Gegenrichtung herum, links oder rechts? Dem BT genügt die Vierteldrehung, er kommt von der Seite.
func _turns_free(there: Vector3, yaw: float) -> bool:
	for side: float in [1.0, -1.0]:
		if not range(0, 6 if vehicle is LongJack else 11).any(func(i: int) -> bool: return not _touches(yaw + side * PI * i / 10.0, [], there).is_empty()):
			return true
	return false


## Steht eine Stütze in der Zufahrt der langen Gabel?
func _is_post_ahead(at: Vector3, out: Vector3, goal: Vector3) -> bool:
	var tip := goal - out * BtModel.FORK_TIP
	return Hall.columns().any(func(post: Vector2) -> bool:
		return Geometry2D.get_closest_point_to_segment(post, Vector2(at.x, at.z), Vector2(tip.x, tip.z)).distance_to(post) < Hall.COLUMN / 2 + BtModel.HALF + 0.05)


## Alles auf der Gabel, von innen nach außen.
func loads() -> Array[Pallet]:
	if vehicle is LongJack:
		return (vehicle as LongJack).loads()
	var one: Array[Pallet] = []
	if cargo():
		one.append(cargo())
	return one


## Wo auf der Gabel die nächste Palette hinkommt: beim BT immer an die Spitze.
func _room_for_next() -> float:
	return BtModel.LOADS[-1] if vehicle is LongJack else _deep()


## Liegt vorn auf der langen Gabel schon eine, setzt er sie kurz ab, schiebt die Gabel einen Platz weiter darunter und hebt wieder an.
func _shift() -> Array[Array]:
	var moves: Array[Array] = []
	if not vehicle is LongJack or cargo() == null or _deep() < BtModel.LOADS[-1] - 0.4:
		return moves
	var here := vehicle.position * Vector3(1, 0, 1)
	var yaw := vehicle.rotation.y
	moves = [[Move.LIFT, CLEARANCE, yaw], [Move.DROP, cargo().global_transform, {}], [Move.SLIDE, here + vehicle.basis.z * PLACE],
			[Move.GRAB, cargo(), Vector3.INF, loads()], [Move.LIFT, TRAVEL_HEIGHT, yaw]]
	return moves


func lift(height: float) -> void:
	_begin()
	_moves = [[Move.LIFT, clampf(height, 0.0, vehicle.fork_max), vehicle.rotation.y]]


## stays: Gleich kommt die nächste dran, er bleibt mit der Gabel darunter stehen.
func grab(pallet: Pallet, stays := false) -> void:
	_begin()
	var ends := _ends(pallet.global_transform, _room_for_next(), pallet)
	if ends.is_empty():
		result = Duty.NO_WAY
		return
	var end := ends[0]
	var high := maxf(pallet.global_position.y, 0.0)
	var from := vehicle.position * Vector3(1, 0, 1)
	var here := _shift()
	if here:
		from += vehicle.basis.z * PLACE
	var ahead := ends.filter(func(one: Dictionary) -> bool: return _is_in_line(one, from))
	if ahead and _inside:
		# Sie steht gleich dahinter: einfach geradeaus weiter.
		end = ahead[0]
		_moves = here
	else:
		_moves = _way_out()
		if here and _moves:
			# Beim Nachschieben der Gabel kommt er wieder ein Stück näher.
			_moves[0][1] -= vehicle.basis.z * PLACE
			var gone: Vector3 = _moves[0][1] - vehicle.position * Vector3(1, 0, 1)
			(here[2] as Array)[1] += gone
			(here[1] as Array)[1] = (here[1][1] as Transform3D).translated(gone)
		_moves.append_array(here)
		_moves.append([Move.DRIVE, end.at])
	_moves.append_array([[Move.LIFT, high, end.yaw], [Move.SLIDE, end.goal], [Move.GRAB, pallet, pallet.global_position],
			[Move.LIFT, minf(high + TRAVEL_HEIGHT, vehicle.fork_max), end.yaw]])
	if not stays:
		_moves.append_array([[Move.SLIDE, end.at], [Move.LIFT, TRAVEL_HEIGHT, end.yaw]])
	_stays_in = stays


## Steht er noch zwischen den Paletten, setzt er zuerst gerade zurück: der BT so weit, bis er drehen kann.
func _way_out() -> Array[Array]:
	var moves: Array[Array] = []
	var here := vehicle.position * Vector3(1, 0, 1)
	var there := here - vehicle.basis.z * RUN_UP if _inside else here
	if vehicle is LongJack:
		there = _turning_place(there, -vehicle.basis.z, vehicle.rotation.y)
	if there != here:
		moves = [[Move.SLIDE, there]]
	return moves


func _is_in_line(end: Dictionary, from: Vector3) -> bool:
	var way: Vector3 = end.goal - from
	return absf(angle_difference(vehicle.rotation.y, end.yaw)) < 0.06 and absf(way.dot(vehicle.basis.x)) < 0.08 and way.dot(vehicle.basis.z) > 0.0 and way.length() < 3.0



## slot: {rack, index} oder leer für den Boden.
func drop(place: Transform3D, slot := {}) -> void:
	_begin()
	if cargo() == null:
		result = Duty.NO_GOODS
		return
	if not _is_open(slot):
		result = Duty.NO_SPACE
		return
	var ends := _ends(place, vehicle.to_local(cargo().global_position).z)
	if ends.is_empty():
		result = Duty.NO_WAY
		return
	var end := ends[0]
	_moves = _way_out()
	_moves.append_array([[Move.DRIVE, end.at], [Move.LIFT, minf(maxf(place.origin.y, 0.0) + CLEARANCE, vehicle.fork_max), end.yaw], [Move.SLIDE, end.goal],
			[Move.DROP, place, slot]])
	var more := loads()
	if more.size() > 1 and slot.is_empty():
		# Am Boden stehen erst einmal alle. Er zieht die Gabel unter der äußeren heraus und nimmt die anderen wieder auf.
		var out: Vector3 = (end.at - end.goal).normalized()
		_moves.append_array([[Move.SLIDE, end.goal + out * PLACE], [Move.GRAB, more[-2], Vector3.INF, more.slice(0, -1)], [Move.LIFT, TRAVEL_HEIGHT, end.yaw], [Move.SLIDE, end.goal + out * (PLACE + 0.4)]])
	else:
		_moves.append_array([[Move.SLIDE, end.at], [Move.LIFT, 0.0, end.yaw]])


func _begin() -> void:
	_inside = _stays_in and cargo() != null
	_stays_in = false
	result = &""
	_end = Duty.DONE
	_way.clear()
	_blocked = 0.0
	_stopped = 0.0
	_other_way = false
	_stop = Vector3.INF
	_place = Vector3.INF
	_cramped = false
	_on_axle = false
	_corner_at = Vector3.INF
	_retreat = 0
	_tugs = 0
	_creep = Vector3.ZERO
	_tries = 0


## Wo die Palette auf der Gabel sitzt. Eine einzelne trägt der BT an der Spitze: Dann fährt er nicht unter die dahinter.
func _deep() -> float:
	if cargo():
		return vehicle.to_local(cargo().global_position).z
	return BtModel.LOADS[-1] if vehicle is LongJack else vehicle._load_z()


static func _is_open(slot: Dictionary) -> bool:
	return slot.is_empty() or is_instance_valid(slot.rack) and (slot.rack as Store).is_inside_tree() and (slot.rack as Store).slots[slot.index] == null


## Von welcher Seite er herankommt, die nächste zuerst: [{at, goal, yaw}]. deep: Lage der Last am Fahrzeug.
## pallet: die er holen will. Steht eine andere davor, fährt er lieber von der anderen Seite heran.
func _ends(place: Transform3D, deep: float, pallet: Pallet = null) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for side: float in [1.0, -1.0]:
		var out := (place.basis.z * side).normalized()
		out = Vector3(out.x, 0, out.z).normalized()
		# So zeigt die Gabel zur Palette, ob sie vorn oder hinten am Fahrzeug sitzt.
		var back := out * -signf(deep)
		var goal := Vector3(place.origin.x, 0, place.origin.z) - back * deep
		var at := goal + out * RUN_UP
		# Der BT fährt schon weiter draußen gerade ein: Dort muss Platz sein, nicht dicht an der Palette.
		if vehicle is LongJack or grid.is_free(at):
			at = _turning_place(at, out, atan2(back.x, back.z))
			if not grid.is_free(at):
				continue
			# Quer abgestellt kommt er nicht gerade von draußen heran: nur, wenn es anders nicht geht.
			var tight := vehicle is LongJack and _to_edge(at, out) > 0.1
			if vehicle is LongJack and _is_post_ahead(at, out, goal):
				continue
			var yaw := atan2(back.x, back.z)
			# Zwischen Palette und Wand käme er mit der langen Gabel nicht wieder heraus.
			var trap := vehicle is LongJack and not _turns_free(at, yaw)
			if trap and pallet:
				continue
			found.append({"at": at, "goal": goal, "yaw": yaw, "full": tight or pallet != null and _is_barred(pallet, out, absf(deep) + RUN_UP),
					"trap": trap})
	found.sort_custom(func(one: Dictionary, other: Dictionary) -> bool:
		if one.trap != other.trap:
			return other.trap
		if one.full != other.full:
			return other.full
		return vehicle.position.distance_squared_to(one.at) < vehicle.position.distance_squared_to(other.at))
	return found


## Mit der langen Gabel dreht er erst dort ein, wo er herumkommt, und fährt das letzte Stück gerade. Zwischen den Paletten
## ist es enger, als die Karte zum Fahren verlangt: Hier zählt, ob das Gerät selbst durchpasst. Auf den Stellflächen dreht er
## nie, auch wenn dort gerade Platz ist: Bis er ankommt, steht vielleicht etwas da.
func _turning_place(at: Vector3, out: Vector3, yaw: float) -> Vector3:
	if not vehicle is LongJack:
		return at
	var least := _to_edge(at, out)
	var found := at
	for step in 9:
		var there := at + out * (least if step == 0 else least + step)
		if range(1, 5).any(func(i: int) -> bool: return there != at and not _touches(yaw, [], found.lerp(there, i / 4.0)).is_empty()) or step + least > 0.0 and not grid.is_free(there):
			break
		if _turns_free(there, yaw):
			return there
		if step == 0:
			found = there
	return found


## So weit ist es noch bis vor die Stellfläche, auf der die Gabel gerade steht oder hin soll, 0 außerhalb.
static func _to_edge(at: Vector3, out: Vector3) -> float:
	var tip := at - out * BtModel.LOADS[-1]
	for field: Rect2 in [Hall.INBOUND_AREA, Areas.STAGING, Areas.SHIPPING]:
		if field.grow(0.5).has_point(Vector2(tip.x, tip.z)):
			var edge := field.grow(IN_FRONT)
			if absf(out.x) > absf(out.z):
				return maxf(edge.end.x - at.x, 0.0) if out.x > 0.0 else maxf(at.x - edge.position.x, 0.0)
			return maxf(edge.end.y - at.z, 0.0) if out.z > 0.0 else maxf(at.z - edge.position.y, 0.0)
	return 0.0


## Steht zwischen ihm und der Palette noch eine andere am Boden?
func _is_barred(pallet: Pallet, out: Vector3, far: float) -> bool:
	for other: Pallet in vehicle.get_tree().get_nodes_in_group("pallets"):
		if other == pallet or other.collision_layer == 0 or other.global_position.y > 0.5:
			continue
		var gap := other.global_position - pallet.global_position
		if gap.dot(out) > 0.3 and gap.dot(out) < far and absf(gap.dot(out.cross(Vector3.UP))) < 0.8:
			return true
	return false


# --- Fahren -------------------------------------------------------------------------------------


func step(delta: float) -> void:
	var before := vehicle.global_transform
	if _moves and result == &"":
		_do(_moves[0], delta)
	else:
		_brake(delta)
	var moved := vehicle.global_position - before.origin
	vehicle.speed = moved.dot(-vehicle.global_basis.z) / delta
	var turned := angle_difference(before.basis.get_euler().y, vehicle.global_rotation.y) / delta
	_motion.room = _room_to_bend()
	_motion.settle(vehicle.speed, turned, delta)
	vehicle.wish = move_toward(vehicle.wish, clampf(vehicle.speed / maxf(_top(), 0.1), -1.0, 1.0), delta * 3.0)
	vehicle.global_position.y = Hall.ground_at(vehicle.global_position)
	vehicle._animate(delta)
	if _moves.is_empty() and result == &"":
		result = _end


## Wie weit darf die Deichsel ausschlagen, ohne dass die Person davor im Regal steht?
func _room_to_bend() -> float:
	var led := vehicle as HandJack
	if led == null:
		return 1.0
	for share: float in [1.0, 0.7, 0.4]:
		if led._room_at(led._goal(clampf(led.steer * share + 0.15 * signf(led.steer), -led.max_steer, led.max_steer))):
			return share
	return 0.0


func _do(move: Array, delta: float) -> void:
	match move[0]:
		Move.DRIVE:
			_drive(move[1], delta)
		Move.LIFT:
			_brake(delta)
			var turns := _turn_to(move[2], delta, _place)
			if turns:
				_place = Vector3.INF
			var height := move_toward(vehicle.fork_height, move[1], Vehicle.FORK_SPEED * vehicle.fork_factor * delta)
			vehicle.lifting = signi(roundi((height - vehicle.fork_height) * 100000.0))
			vehicle.fork_height = height
			vehicle.fork.position.y = height
			if turns and is_equal_approx(height, move[1]):
				vehicle.lifting = 0
				_moves.pop_front()
		Move.SLIDE:
			_slide(move[1], delta)
		Move.GRAB:
			_grab(move[1], move[2], move[3] if move.size() > 3 else [])
		Move.DROP:
			_drop(move[1], move[2])


func _top() -> float:
	return vehicle.max_forward * vehicle.drive_factor * (1.0 if vehicle is HandJack else float(Balance.CREW_DRIVE.pace)) * clampf((who as CrewMember).errand.haste(), 0.8, 1.3)


## Vor einer engen Drehung kommt die Person erst an die Deichsel heran.
func _is_close_in(yaw: float) -> bool:
	var led := vehicle as HandJack
	if led == null:
		return true
	var off := absf(angle_difference(vehicle.rotation.y, yaw))
	led.near = off > (0.2 if led.near else 0.5) or _is_tight(led)
	return not led.near or led.nearness == 1.0 and led.seat.distance_to(led._goal()) < 0.15


## Ist vor der Deichsel in voller Länge kein Platz?
func _is_tight(led: HandJack) -> bool:
	_tight_looks -= 1
	if _tight_looks > 0:
		return _tight
	_tight_looks = SIGHT_EVERY
	var was := led.nearness
	led.nearness = 0.0
	# Auch keine Wand dazwischen.
	var up := Vector3.UP * 0.75
	var ray := PhysicsRayQueryParameters3D.create(led.position + up, led.to_global(led._goal()) + up, Layers.WORLD)
	var free := led._room_at(led._goal()) and led.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
	led.nearness = was
	_tight = not free
	return _tight


func _brake(delta: float) -> void:
	_motion.pace(0.0, delta, true)


func _drive(goal: Vector3, delta: float) -> void:
	_held += delta
	if vehicle.position.distance_to(_held_at) > 1.0:
		_held = 0.0
		_held_at = vehicle.position
	if _creep:
		_creep_on(delta)
		return
	if _retreat > 0:
		_back_off(delta)
		return
	if _trail.is_empty() or _trail[-1].origin.distance_to(vehicle.position) > TRAIL or _trail[-1].basis.z.angle_to(vehicle.basis.z) > 0.15:
		_trail.append(vehicle.transform)
		if _trail.size() > BACK * (10 if vehicle is LongJack else 3):
			_trail.pop_front()
	if _way.is_empty() and vehicle.position.distance_to(goal) >= 0.04:
		if not _find_way(goal):
			result = Duty.NO_WAY
			return
		_plan_stop(goal)
		_cramped = not _bends_clear(_way[0])
	var end := _stop if _stop.is_finite() else goal
	var out := (end - vehicle.position) * Vector3(1, 0, 1)
	if out.length() < 0.08 or _is_past(out):
		_place = goal
		_stop = Vector3.INF
		_way.clear()
		_moves.pop_front()
		return
	if _is_blocked(delta):
		# Es rollt aus, statt zu stehen wie angenagelt.
		_roll_on(delta)
		return
	var lead := vehicle.position - vehicle.basis.z * -_motion.lead()
	while _way.size() > 1 and minf(vehicle.position.distance_to(_way[0]), lead.distance_to(_way[0]) + 0.35) < Balance.CREW_DRIVE.ahead:
		if vehicle.position.distance_to(_way[0]) > 0.06 and (_corner_at == _way[0] or not _bends_clear(_way[1])):
			# Im Bogen streifte es etwas: gerade bis an die Ecke, dort drehen.
			_corner_at = _way[0]
			_cramped = true
			break
		_cramped = _corner_at == _way[0]
		_corner_at = Vector3.INF
		_way.remove_at(0)
	if not _cramped and not _motion.reaches(_way[0]):
		if _way.size() > 1 and _motion.reaches(_way[1]) and _is_open_line(vehicle.position, _way[1]):
			_way.remove_at(0)
		else:
			_cramped = true
			var turn := angle_difference(vehicle.rotation.y, _yaw_to(_way[0]))
			_on_axle = _swings_clear(vehicle.position, vehicle.rotation.y, turn, _around_axle(turn))
	var gap := (_way[0] - vehicle.position) * Vector3(1, 0, 1)
	var left := gap.length()
	for i in range(1, _way.size()):
		left += _way[i - 1].distance_to(_way[i])
	var want := minf(_top(), _motion.slows_to(0.03, left))
	if _way.size() > 1:
		var bend := (_way[0] - vehicle.position).signed_angle_to(_way[1] - _way[0], Vector3.UP)
		want = minf(want, _motion.slows_to(_motion.corner(bend, _top()), gap.length() - Balance.CREW_DRIVE.ahead))
	if _cramped or left < 0.5:
		_shunt(gap, want, delta)
		return
	# Das Rad folgt dem Weg, am Ende ein Stück darüber hinaus, bis das Gerät selbst dort steht.
	var target := _way[0]
	if _way.size() == 1:
		target += _along * -_motion.lead()
	var off := absf(angle_difference(vehicle.rotation.y, atan2(vehicle.position.x - target.x, vehicle.position.z - target.z)))
	if _motion.room < 1.0 and off > 0.3:
		_cramped = true
	var led := vehicle as HandJack
	if led and not _is_close_in(vehicle.rotation.y + off):
		want *= 0.5
	var next := _motion.arc(target, want, delta)
	var yaw := next.basis.get_euler().y
	if absf(angle_difference(vehicle.rotation.y, yaw)) > 0.0005 and _touches(yaw, _touches(vehicle.rotation.y), next.origin):
		_cramped = true
		return
	vehicle.transform = next


func _bends_clear(target: Vector3) -> bool:
	var known := _touches(vehicle.rotation.y)
	return _motion.foresee(target).all(func(at: Transform3D) -> bool: return _touches(at.basis.get_euler().y, known, at.origin).is_empty())


func _yaw_to(target: Vector3) -> float:
	return atan2(vehicle.position.x - target.x, vehicle.position.z - target.z)


## Wo das Gerät steht, wenn es sich hier um turn um seine Lastachse gedreht hat.
func _around_axle(turn: float) -> Vector3:
	var axle := vehicle.basis * Vector3(0, 0, vehicle.axle_z)
	return vehicle.position + axle - Basis(Vector3.UP, turn) * axle


## Am Ziel vorbei, aber nah genug: Den Rest nimmt die Drehung am Platz mit.
func _is_past(out: Vector3) -> bool:
	return _way.size() == 1 and out.length() < 0.35 and out.dot(-vehicle.basis.z) <= 0.02


func _roll_on(delta: float) -> void:
	if _motion.speed > 0.0:
		vehicle.position -= vehicle.basis.z * _motion.speed * cos(vehicle.steer) * delta


## Rangieren, wo kein Bogen passt: erst drehen, dann gerade weiter.
func _shunt(gap: Vector3, want: float, delta: float) -> void:
	var yaw := atan2(-gap.x, -gap.z)
	# Ganz kurze Stücke rollt er so, wie er steht.
	var turns := gap.length() > 0.3
	var off := absf(angle_difference(vehicle.rotation.y, yaw)) if turns else 0.0
	if off > 0.02:
		if _is_close_in(yaw):
			_turn_to(yaw, delta, _around_axle(angle_difference(vehicle.rotation.y, yaw)) if _on_axle else Vector3.INF)
		else:
			_brake(delta)
		if off > 0.3:
			return
	else:
		_on_axle = false
		if gap.length() > 1.5 and not _corner_at.is_finite():
			_cramped = false
	_motion.pace(want * (1.0 - off / 0.3), delta)
	vehicle.position += gap.normalized() * minf(_motion.speed * delta, gap.length())


## Dreht er am Ziel, hält er so davor, dass er es um die Lastachse kann. Ist dort kein Platz, rückt der Drehpunkt nach vorn.
func _plan_stop(goal: Vector3) -> void:
	_stop = Vector3.INF
	_cramped = false
	_on_axle = false
	_corner_at = Vector3.INF
	# Das Wegenetz endet oft mit einem kurzen Haken: Den fährt niemand aus.
	_cut_hook()
	_along = _heading(goal)
	# Der BT dreht nur auf seinen Wendeplätzen, zwischen den Stellflächen reicht es nicht.
	if vehicle is LongJack or _moves.size() < 2 or _moves[1][0] != Move.LIFT:
		return
	var yaw: float = _moves[1][2]
	for share: float in [1.0, 0.7, 0.4]:
		var from := _way[-2] if _way.size() > 1 else vehicle.position
		var at := goal
		var heading := 0.0
		# Die Richtung, aus der er kommt, hängt vom Haltepunkt ab: zweimal rechnen genügt.
		for i in 2:
			heading = atan2(from.x - at.x, from.z - at.z)
			at = Steering.before_turn(goal, yaw, heading, vehicle.axle_z, share)
		var turn := angle_difference(heading, yaw)
		if from.distance_to(at) < 0.8 or absf(turn) < 0.3 or not grid.is_free(at):
			continue
		if _is_open_line(from, at) and _has_room_ahead(at, heading) and _swings_clear(at, heading, turn, goal):
			_stop = at
			_way[-1] = at
			_cut_hook()
			_along = Vector3(-sin(heading), 0, -cos(heading))
			return


## Wer zu Fuß vor dem Gerät geht, braucht auch dort noch Platz, sonst steht er beim Drehen in der Wand.
func _has_room_ahead(at: Vector3, heading: float) -> bool:
	if not vehicle.walks:
		return true
	var far := vehicle.seat.length()
	return _hit(at - Vector3(sin(heading), 0, cos(heading)) * far, heading, Vector3(0.8, 1.0, 1.0), true) == null


func _cut_hook() -> void:
	while _way.size() > 1 and _way[-2].distance_to(_way[-1]) < 1.4 and _is_open_line(_way[-3] if _way.size() > 2 else vehicle.position, _way[-1]):
		_way.remove_at(_way.size() - 2)


func _is_open_line(from: Vector3, to: Vector3) -> bool:
	var steps := ceili(from.distance_to(to) / 0.3)
	if range(1, steps).any(func(i: int) -> bool: return not grid.is_free(from.lerp(to, float(i) / steps))):
		return false
	var way := (to - from) * Vector3(1, 0, 1)
	return way.length() < 0.1 or _hit(from + way * 0.5, atan2(-way.x, -way.z), Vector3(1.05, 1.0, way.length())) == null


func _heading(goal: Vector3) -> Vector3:
	var from := _way[-2] if _way.size() > 1 else vehicle.position
	return ((goal - from) * Vector3(1, 0, 1)).normalized()


## Streift es auf dem Bogen von at nach goal nichts?
func _swings_clear(at: Vector3, heading: float, turn: float, goal: Vector3) -> bool:
	var steps := ceili(absf(turn) / 0.3)
	var gap := goal - at
	var middle := gap * 0.5 + gap.cross(Vector3.DOWN) * 0.5 / tan(turn * 0.5)
	return not range(0, steps + 1).any(func(i: int) -> bool:
		var by := turn * i / steps
		return not _touches(heading + by, [], at + middle - Basis(Vector3.UP, by) * middle).is_empty())


## Kein Platz zum Drehen: erst gerade ein Stück heraus, vorwärts oder rückwärts, sonst auf der eigenen Spur zurück.
func _get_loose(yaw: float) -> void:
	_tugs += 1
	if _moves[0][0] == Move.LIFT and _place.is_finite() and _place.distance_to(vehicle.position) > 0.1:
		# Um die Lastachse geht es hier nicht herum: erst ganz an den Platz, dann drehen.
		_moves.push_front([Move.DRIVE, _place])
		_place = Vector3.INF
		_way.clear()
		return
	if vehicle is LongJack and _tugs % 6 == 0 and not _trail.is_empty():
		# So wird es nichts. Er setzt auf seiner Spur zurück, bis er wieder Platz zum Drehen hat.
		_retreat = _trail.size()
		_until_free = true
		return
	if _moves[0][0] != Move.DRIVE:
		_other_way = not _other_way
		_tries += 1
		if _tries > Balance.CREW_DRIVE.tries:
			result = Duty.NO_WAY
		elif _tugs % 2 == 0:
			_stand_back(yaw)
		return
	var known := _touches(vehicle.rotation.y)
	# Am besten dorthin, wo er danach ganz herumkommt, notfalls andersherum.
	for far: float in ([0.0, CREEP, CREEP * 2.0, CREEP * 3.0, CREEP * 4.0] if vehicle is LongJack else [0.0, CREEP, CREEP * 2.0]):
		for way: float in [-1.0, 1.0]:
			var by := vehicle.basis.z * way * far
			# Hier ging es schon mehrmals nicht: Die grobe Probe täuscht, er muss ein Stück weg.
			if far == 0.0 and _tugs > 4:
				continue
			if far > 0.0 and range(1, 5).any(func(i: int) -> bool: return not _touches(vehicle.rotation.y, known, vehicle.position + by * i / 4.0).is_empty()):
				continue
			for other: bool in [false, true]:
				if _swings_free(vehicle.position + by, yaw, other):
					_creep = by
					_other_way = other
					return
	for way: float in [-1.0, 1.0]:
		var there := vehicle.basis.z * way
		if _touches(vehicle.rotation.y, known, vehicle.position + there * CREEP).is_empty() and _touches(vehicle.rotation.y, known, vehicle.position + there * CREEP * 0.5).is_empty():
			_creep = there * CREEP
			return
	_retreat = BACK


## Dicht vor dem Platz kommt er nicht herum, weil daneben schon etwas steht: weiter hinten drehen und länger Anlauf nehmen.
func _stand_back(yaw: float) -> void:
	if _moves.size() < 2 or _moves[0][0] != Move.LIFT or _moves[1][0] != Move.SLIDE:
		return
	var out: Vector3 = ((vehicle.position - _moves[1][1]) * Vector3(1, 0, 1)).normalized()
	for far: float in [1.0, 1.8, 2.6]:
		var at := vehicle.position + out * far
		if grid.is_free(at) and (_swings_free(at, yaw, false) or _swings_free(at, yaw, true)):
			_other_way = false
			_way.clear()
			_moves.push_front([Move.DRIVE, at])
			return


## Kommt er an dieser Stelle auf diesem Weg herum, ohne etwas zu streifen?
func _swings_free(at: Vector3, yaw: float, other: bool) -> bool:
	var turn := angle_difference(vehicle.rotation.y, yaw)
	if other:
		turn -= TAU * signf(turn)
	var steps := ceili(absf(turn) / 0.3)
	return not range(1, steps + 1).any(func(i: int) -> bool: return not _touches(vehicle.rotation.y + turn * i / steps, [], at).is_empty())


func _creep_on(delta: float) -> void:
	var by := _creep.limit_length(_top() * 0.5 * delta)
	if _touches(vehicle.rotation.y, _touches(vehicle.rotation.y), vehicle.position + by):
		_creep = Vector3.ZERO
	else:
		vehicle.position += by
		_creep -= by
	if _creep.length() < 0.005:
		_creep = Vector3.ZERO
		_way.clear()


## Ein Stück der eigenen Spur zurück, dort war eben noch Platz.
func _back_off(delta: float) -> void:
	if _trail.is_empty():
		_retreat = 0
		return
	var goal := _trail[-1]
	var gap := goal.origin - vehicle.position
	gap.y = 0.0
	var at := vehicle.position + gap.normalized() * minf(_top() * 0.4 * delta, gap.length())
	# Beim Zurücksetzen dreht er so mit, wie er beim Hinfahren gedreht hat.
	var turn := angle_difference(vehicle.rotation.y, goal.basis.get_euler().y)
	var part := vehicle.position.distance_to(at) / gap.length() if gap.length() > 0.01 else 1.0
	var most := deg_to_rad(Balance.CREW_DRIVE.turn) * delta
	var yaw := vehicle.rotation.y + clampf(turn * part, -most, most)
	if _touches(yaw, _touches(vehicle.rotation.y), at):
		_retreat = 0
		_way.clear()
		return
	vehicle.position = at
	vehicle.rotation.y = yaw
	_motion.speed = 0.0
	if gap.length() < 0.01 and absf(turn) <= most:
		_trail.pop_back()
		_retreat -= 1
		if _until_free and (_swings_free(at, yaw + PI, false) or _swings_free(at, yaw + PI, true)):
			_retreat = 0
		if _retreat == 0:
			_until_free = false
			_way.clear()


## Verkeilt sich alles, geht der Betrieb vor: Nach langem Stillstand lassen sich Kollegen gegenseitig durch.
func _counts(hit: Dictionary) -> bool:
	if _held < Balance.CREW_DRIVE.jam:
		return true
	return not (who.get_parent() as Crew).is_ours(hit.collider)


func _find_way(goal: Vector3) -> bool:
	_tries += 1
	if _tries > Balance.CREW_DRIVE.tries:
		return false
	_mind_others()
	var way := grid.path(vehicle.position, goal)
	way.remove_at(0)
	var first := (way[0] if way else goal) - vehicle.position
	if _tries == 1 and first.length() > 1.0 and -vehicle.basis.z.dot(first.normalized()) < -0.6:
		# Umkehren geht nicht gleich neben dem Regal: erst schräg hinaus in die Mitte.
		for side: float in [1.0, -1.0]:
			var out := vehicle.position + vehicle.basis * Vector3(side, 0, -1) * WIDE
			if grid.is_free(out) and grid.is_free(out + vehicle.basis.x * side * 0.5):
				way = grid.path(out, goal)
				break
	_way = way if way else PackedVector3Array([goal])
	return true


func _avoid(thing: Node3D) -> void:
	_avoids = _avoids.filter(func(entry: Array) -> bool: return is_instance_valid(entry[0]) and entry[0] != thing)
	_avoids.append([thing, thing.global_position, Engine.get_physics_frames() + int(Balance.CREW_SHUNS * Engine.physics_ticks_per_second)])


## Sperrt vor jedem neuen Weg, was ihm eben im Weg stand und noch dort steht. Die Karte wird laufend neu gelesen und vergisst
## es sonst, bis er zurückgesetzt hat.
func _mind_others() -> void:
	_avoids = _avoids.filter(func(entry: Array) -> bool:
		return is_instance_valid(entry[0]) and entry[2] > Engine.get_physics_frames() \
				and (entry[1].distance_to((entry[0] as Node3D).global_position) < 0.5 or _comes_towards(entry[0])))
	for entry in _avoids:
		if not _comes_towards(entry[0]):
			grid.bar(entry[1], 1.3)
			continue
		# Gegenverkehr: Beide halten sich rechts, sonst weichen sie immer wieder zur selben Seite aus. Geht das nicht, jedes
		# dritte Mal, wie es gerade passt.
		var at: Vector3 = (entry[0] as Node3D).global_position * Vector3(1, 0, 1)
		grid.bar(at, 1.3)
		if _tries % 3 != 0:
			var left := Vector3.UP.cross((at - vehicle.position * Vector3(1, 0, 1)).normalized())
			grid.bar(at + left * 1.6, 1.3)


## Ein Kollege, der mir fahrend entgegenkommt.
func _comes_towards(thing: Node3D) -> CrewMember:
	var gap := (thing.global_position - vehicle.position) * Vector3(1, 0, 1)
	if gap.length() > 7.0:
		return null
	for other in (who.get_parent() as Crew).members():
		if other != who and (other.jack == thing or other.gait.body == thing):
			return other if other.errand.drive.heads(-gap.normalized()) else null
	return null


## Feste Vorfahrt: erst das größere Gerät, dann wer beladen ist, dann die Reihenfolge im Team.
func goes_before(other: StaffDrive) -> bool:
	return _rank() > other._rank()


func _rank() -> float:
	return (4.0 if vehicle is LongJack else 0.0) + (2.0 if cargo() else 0.0) - who.get_index() / 1000.0


## Fährt er gerade ungefähr in diese Richtung?
func heads(to: Vector3) -> bool:
	if _moves.is_empty() or _moves[0][0] != Move.DRIVE:
		return false
	return ((_moves[0][1] - vehicle.position) * Vector3(1, 0, 1)).normalized().dot(to) > 0.5


## Hält an, bevor es eng wird, und sucht nach einer Weile einen Weg außen herum.
func _is_blocked(delta: float) -> bool:
	_looks -= 1
	if _looks <= 0 or not is_instance_valid(_seen) and _seen != null:
		_looks = SIGHT_EVERY
		_seen = _in_sight()
	var thing: Variant = _seen
	if thing == null:
		_blocked = maxf(_blocked - delta * 0.5, 0.0)
		return false
	_brake(delta)
	_blocked += delta
	var mate := _comes_towards(thing)
	if mate and mate.errand.drive.goes_before(self):
		# Er lässt den anderen vorbei und rangiert dabei nicht. Kommt der nicht durch, macht er nach einer Weile doch Platz.
		if _blocked < Balance.CREW_DRIVE.lets_pass:
			return true
		_retreat = BACK
	# Stehen sich zwei gegenüber, gibt einer zuerst nach.
	if _blocked > Balance.CREW_DRIVE.patience + who.get_index() % 4 * 0.6:
		_blocked = 0.0
		_avoid(thing)
		if _tries % 2 == 1:
			_retreat = BACK
		_way.clear()
	return true


func _in_sight() -> Node3D:
	var looks := SIGHT_ON_FOOT if vehicle is HandJack else SIGHT
	var straight := (_way[0] - vehicle.position) * Vector3(1, 0, 1)
	if straight.length() > looks[-1]:
		# Geradeaus genügt ein langer Blick statt vieler kurzer.
		var from := looks[0] - 0.5
		var to := looks[-1] + 0.5
		return _hit(vehicle.position + straight.normalized() * (from + to) / 2.0, atan2(-straight.x, -straight.z), Vector3(1.0, 1.0, to - from))
	for far in looks:
		var at := vehicle.position
		for next in _way:
			var length := at.distance_to(next)
			at = at.move_toward(next, far)
			far -= length
			if far <= 0.0:
				break
		var way := at - vehicle.position
		var thing := _hit(at, atan2(-way.x, -way.z), Vector3(1.0, 1.0, 1.0))
		if thing:
			return thing
	return null


func _hit(at: Vector3, yaw: float, room: Vector3, walls := false) -> Node3D:
	_box.size = room
	# Die lange Gabel des BT reicht beim Schwenken bis an die Wand.
	_query.collision_mask = MASK if walls or vehicle is LongJack else MASK & ~Layers.WORLD
	_query.exclude = [vehicle.get_rid(), (who as CrewMember).gait.body.get_rid()] as Array[RID]
	_query.transform = Transform3D(Basis(Vector3.UP, yaw), at + Vector3.UP * 0.75)
	var hits := vehicle.get_world_3d().direct_space_state.intersect_shape(_query, 4).filter(_counts)
	return hits[0].collider if hits else null


## Gerade hinein oder heraus, langsam. Vor Leuten hält er immer.
func _slide(goal: Vector3, delta: float) -> void:
	var gap := goal - vehicle.position
	gap.y = 0.0
	if gap.length() < 0.008:
		vehicle.position = goal
		_motion.pace(0.0, delta, true)
		_moves.pop_front()
		return
	_box.size = Vector3(0.9, 1.0, 0.8)
	_query.collision_mask = Layers.PLAYER | Layers.STAFF | Layers.VEHICLE
	_query.exclude = [vehicle.get_rid(), (who as CrewMember).gait.body.get_rid()] as Array[RID]
	_query.transform = Transform3D(vehicle.global_basis, vehicle.position + gap.normalized() * 1.5 + Vector3.UP * 0.75)
	if vehicle.get_world_3d().direct_space_state.intersect_shape(_query, 1):
		_brake(delta)
		_blocked += delta
		if _blocked > Balance.CREW_DRIVE.patience * 5.0:
			result = Duty.NO_WAY
		return
	# Der BT fährt so auch die lange Gerade vor dem Wareneingang.
	_motion.pace(minf(_top() * (0.7 if vehicle is LongJack else 0.4), _motion.slows_to(0.03, gap.length() - 0.03)), delta)
	vehicle.position += gap.normalized() * minf(_motion.speed * delta, gap.length())


## Auf der Stelle schwenkt die Last weit aus: Streift sie dabei etwas, wartet er und dreht dann andersherum.
func _turn_to(yaw: float, delta: float, place := Vector3.INF) -> bool:
	var left := angle_difference(vehicle.rotation.y, yaw)
	var at := place if place.is_finite() and place.distance_to(vehicle.position) < 3.0 else vehicle.position
	if absf(left) < 0.005:
		_other_way = false
		var rest := (at - vehicle.position) * Vector3(1, 0, 1)
		vehicle.position += rest.limit_length(0.3 * delta)
		return rest.length() < 0.002
	if not _other_way:
		_spin = 0.0
	else:
		if _spin == 0.0:
			_spin = -signf(left)
		if signf(left) != _spin:
			left -= TAU * signf(left)
		else:
			# Über die Hälfte hinweg: Ab hier ist es die kurze Seite.
			_other_way = false
	var next := _motion.swing(left, at, delta)
	var turned := next.basis.get_euler().y
	if _touches(turned, _touches(vehicle.rotation.y), next.origin):
		_stopped += delta
		if _stopped > Balance.CREW_DRIVE.wedged:
			_stopped = 0.0
			_get_loose(yaw)
		return false
	vehicle.transform = next
	return false


## Woran Fahrzeug und Last stoßen, wenn es so steht; was in known steht, zählt nicht mehr.
func _touches(yaw: float, known: Array = [], at := vehicle.position) -> Array:
	var deep := _deep()
	# Von der Stirn bis hinter die Last.
	var tip := BtModel.FORK_TIP + 0.1 if vehicle is LongJack else deep + signf(deep) * (0.7 if cargo() else 0.3)
	var nose := BtModel.FRONT if vehicle is LongJack else -signf(deep) * 0.3
	_box.size = Vector3(BtModel.HALF * 2.0 if vehicle is LongJack else 0.84, 1.0, absf(tip - nose))
	# Die lange Gabel des BT reicht beim Schwenken bis an die Wand.
	_query.collision_mask = MASK if vehicle is LongJack else MASK & ~Layers.WORLD
	_query.exclude = [vehicle.get_rid(), (who as CrewMember).gait.body.get_rid()] as Array[RID]
	var turned := Basis(Vector3.UP, yaw)
	_query.transform = Transform3D(turned, at + turned * Vector3(0, 0.75, (tip + nose) * 0.5))
	var space := vehicle.get_world_3d().direct_space_state
	var hits := space.intersect_shape(_query, 6)
	var inside: Array[Dictionary] = []
	if vehicle is HandJack:
		# Wer sie zieht, geht vor ihr und schwenkt mit. Findet sich so kein Weg, zählen nur noch Wände.
		_query.collision_mask = MASK if _tugs < 5 else Layers.WORLD
		_box.size = Vector3(0.44, 1.0, 0.44)
		_query.transform = Transform3D(turned, at + turned * (vehicle.seat * Vector3(1, 0, 1) + Vector3.UP * 0.75))
		var near := space.intersect_shape(_query, 4)
		hits += near
		if near:
			# Streifen darf sie, was sie schon streift, aber nicht tiefer hinein.
			_box.size = Vector3(0.2, 1.0, 0.2)
			inside = space.intersect_shape(_query, 4)
	var found := hits.filter(_counts).map(func(hit: Dictionary) -> Variant: return hit.rid)
	found += inside.filter(_counts).map(func(hit: Dictionary) -> Variant: return [hit.rid])
	return found.filter(func(what: Variant) -> bool: return what not in known)


## all: was er nur kurz abgesetzt hatte, von innen nach außen.
func _grab(pallet: Variant, from: Vector3, all: Array = []) -> void:
	if not is_instance_valid(pallet) or not (pallet as Pallet).is_inside_tree() or from.is_finite() and (pallet as Pallet).global_position.distance_to(from) > 0.08:
		_end = Duty.NO_GOODS
		_moves.pop_front()
		return
	for each: Pallet in all if all else [pallet]:
		if each not in loads():
			vehicle.grab(each)
	_trail.clear()
	_moves.pop_front()


func _drop(place: Transform3D, slot: Dictionary) -> void:
	if cargo() == null or not _is_open(slot):
		_end = Duty.NO_GOODS if cargo() == null else Duty.NO_SPACE
		_moves.pop_front()
		return
	var pallet := cargo()
	# Die Meldung ans Spiel gilt dem Spieler: Punktlandung und Prämie sind seine.
	vehicle.set_block_signals(true)
	vehicle._drop(place, slot)
	vehicle.set_block_signals(false)
	pallet.reset_physics_interpolation()
	_moves.pop_front()
