class_name StaffDrive
extends RefCounted
## Wie das Personal ein Fahrzeug bewegt: auf Wegen aus dem Wegenetz für Fahrzeuge, vorausschauend und nie durch jemanden
## hindurch. Aufnehmen und Absetzen laufen als kleine Schritte: ausrichten, heben, hinein, greifen, zurück.

## So viele Formen meldet eine Probe höchstens.
const MOST := 24

enum Move {DRIVE, LIFT, SLIDE, GRAB, DROP, BACK}

## So weit vor einer Stellfläche (m) dreht der BT, sonst streift die Gabel die vordere Reihe.
const IN_FRONT := 3.2
const MASK := Layers.SOLID | Layers.LOOSE | Layers.PLAYER | Layers.STAFF
## Mitte (m) aller Prüfkörper, die 1 m hoch sind: Sie beginnen 10 cm über dem Boden und sehen so auch eine leere Palette.
const LOOKS := 0.6
## Auf dem letzten Stück (m) in ein Fach oder heraus sieht er nicht mehr voraus: Dort steht, wer neben ihm steht, nicht im Weg.
## Hinein fährt er trotzdem in nichts.
const NEARLY := 0.2
## Gabeln in diesem Umkreis (m) merkt er sich für so viele Bilder.
const NEARBY := 8.0
const NEARS_EVERY := 6
## Weniger (Bogenmaß je Bild) schwenkt die Deichsel gar nicht erst: Man sähe es nicht, geprüft werden müsste es trotzdem.
const STILL := 0.0003
## Wer steht und was hoch geladen ist, stößt auch an, was über Kopfhöhe des Geräts hängt, etwa eine angehobene Ladung: Mitte und
## Höhe (m) der Prüfform dafür.
const LOOKS_TALL := 0.95
const TALL := 1.6
## Halbe Breite (m) einer Gabel.
const FORK := 0.27
## Um so viel (m) schmaler prüft er zusätzlich: Streifen ist erlaubt, tiefer hinein geht es auf keiner Stufe.
const SLIMS: Array[float] = [0.04, 0.08, 0.12, 0.16, 0.2, 0.26, 0.32, 0.4, 0.5, 0.6, 0.8]
## So weit voraus schaut er auf seinem Weg (m).
const SIGHT: Array[float] = [0.6, 1.3, 2.1]
## Wer die Hand-Ameise zieht, geht weit vor ihr: Er muss auch vor sich selbst rechtzeitig halten.
const SIGHT_ON_FOOT: Array[float] = [0.6, 1.3, 2.1, 2.9]
## So viel Weg zum Ausrichten vor einem Platz.
const RUN_UP := 1.45
## So viele Punkte seiner Spur setzt er zurück, und so weit liegen sie auseinander (m).
const BACK := 8
## So weit (m) weg beachtet er beim Planen, was für die Karte unsichtbar ist: leere Gabeln.
const FORKS_FROM := 25.0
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
## Näher (m) kommt niemand an den Wendeplatz heran, solange ein anderer darauf ist.
const QUEUES_OFF := 2.5
## So lange (s) dreht er ungefähr andersherum, bis er weiß, ob es dort geht.
const TURNS_BACK := 2.0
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
var _speed := 0.0
var _blocked := 0.0
## Was ihm im Weg stand, wo und bis zu welchem Bild er darum herumfährt: Die Karte kennt nur, was immer dort steht.
var _avoids: Array[Array] = []
var _tries := 0
## Hier stand er, als er für einen BT Platz machte.
var _cleared := Vector3.INF
## Auf wen oder was er gerade wartet, und in welchem Bild zuletzt.
var _waits_on: Variant = null
var _waited_at := -1000
## So oft hat er an dieser Stelle schon vergeblich gedreht. Das Ausweichen unterwegs zählt nicht mit.
var _swings := 0
var _shunting: Shunting = null
var _plans := 0
var _wedged_at := -100000
var _nears: Array[Vehicle] = []
var _nears_at := 0
## Beim Drehen gestreift: so lange schon, und ob er es gerade andersherum versucht.
var _stopped := 0.0
var _other_way := false
## Woher er kam: Geht es vor ihm nicht weiter, setzt er auf demselben Weg zurück.
var _trail: Array[Transform3D] = []
var _retreat := 0
## An wem er gerade vorbeifährt, und bis zu welchem Bild er dafür keinen neuen Weg sucht.
var _passes := {}
var _until_free := false
var _tugs := 0
## So lange (Sekunden) hat er auf dieser Fahrt schon ruhig gewartet, bis jemand fertig gepackt hat.
var _patient := 0.0
var _patient_at := 0
## So lange (Sekunden) wartet er schon darauf, dass die Person zum Drehen an die Deichsel herankommt.
var _closing := 0.0
## Bleibt er nach dem Aufnehmen mit der Gabel zwischen den Paletten, und steht er jetzt noch dort?
var _stays_in := false
var _inside := false
## Die Palette steht schon an ihrem Platz, es fehlt nur noch das Stück heraus.
var _served := false
## Von hier schiebt er gerade, und so weit (m) setzt er dabei für einen anderen wieder zurück.
var _slid_from := Vector3.INF
var _gives := 0.0
var _gave := false
## Was ihm zuletzt im Weg stand, und in wie vielen Bildern er wieder hinsieht.
var _seen: Variant = null
var _looks := 0
var _tight := false
var _tight_looks := 0
## Drehsinn auf dem langen Weg.
var _spin := 0.0
var _creep := Vector3.ZERO
## So lange (s) hält ihn schon etwas auf, das sein Umriss sonst träfe.
var _bumped := 0.0
## So lange (s) wartet er schon vor dem Wendeplatz.
var _queued := 0.0
## So lange (s) wartet er noch, bis ein BT vorbei ist.
var _holds := 0.0
var _box := BoxShape3D.new()
var _query := PhysicsShapeQueryParameters3D.new()


func _init(member: Node3D, lanes: WalkGrid) -> void:
	who = member
	grid = lanes


func board(target: Vehicle) -> void:
	vehicle = target
	_nears_at = 0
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


## In welcher Richtung er dort ankommt. Um ein Regal herum ist das eine ganz andere als die Luftlinie.
func _comes_along(to: Vector3, straight: Vector3) -> Vector3:
	var path := grid.path(vehicle.position, to)
	for i in range(path.size() - 2, -1, -1):
		var leg := (to - path[i]) * Vector3(1, 0, 1)
		if leg.length() > 1.0:
			return leg.normalized()
	return straight.normalized()


## Kommt er von der falschen Seite und dort nicht herum, etwa am Gangende, dreht er weiter vorn und schiebt rückwärts hinein.
func _turns_before(to: Vector3, yaw: float) -> Vector3:
	var out := Vector3(-sin(yaw), 0, -cos(yaw))
	var way := (to - vehicle.position) * Vector3(1, 0, 1)
	if not vehicle is HandJack or _comes_along(to, way).dot(out) > 0.3 or absf(angle_difference(vehicle.rotation.y, yaw)) < 0.3 and way.length() < 1.0:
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
	_inside = _stays_in and (cargo() != null or _served)
	_stays_in = false
	_served = false
	_slid_from = Vector3.INF
	_gives = 0.0
	_gave = false
	result = &""
	_end = Duty.DONE
	_way.clear()
	_blocked = 0.0
	_stopped = 0.0
	_other_way = false
	_retreat = 0
	_tugs = 0
	_patient = 0.0
	_closing = 0.0
	_creep = Vector3.ZERO
	_tries = 0
	_swings = 0
	_plans = 0
	_shunting = null


## Wie weit er nach hinten reicht: bis hinter die Last, leer bis zur Gabelspitze.
func _tip() -> float:
	if vehicle is LongJack:
		return BtModel.FORK_TIP + 0.1
	var deep := _deep()
	return deep + signf(deep) * 0.7 if cargo() else vehicle.fork_tip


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
		# Wo er selbst schon steht, ist auf der Karte womöglich er es, der das Feld belegt.
		if vehicle is LongJack or grid.is_free(at) or vehicle.position.distance_to(at) < 0.5:
			at = _turning_place(at, out, atan2(back.x, back.z))
			if not grid.is_free(at) and vehicle.position.distance_to(at) >= 0.5:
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
			trap = trap or _is_dead_end(at, yaw)
			found.append({"at": at, "goal": goal, "yaw": yaw, "full": tight or pallet != null and _is_barred(pallet, out, absf(deep) + RUN_UP),
					"trap": trap})
	found.sort_custom(func(one: Dictionary, other: Dictionary) -> bool:
		if one.trap != other.trap:
			return other.trap
		if one.full != other.full:
			return other.full
		return vehicle.position.distance_squared_to(one.at) < vehicle.position.distance_squared_to(other.at))
	return found


## Zwischen Stellplatz und Wand kommt auch die Hand-Ameise nicht herum. Dann lieber von der anderen Seite.
func _is_dead_end(at: Vector3, yaw: float) -> bool:
	if not vehicle is HandJack or absf(angle_difference(vehicle.rotation.y, yaw)) < 0.3 and vehicle.position.distance_to(at) < 1.0:
		return false
	var there := _turns_before(at, yaw)
	return there == at and not _turns_free(at, yaw)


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
	if _shunting:
		_brake(delta)
		_plan_on()
	elif _moves and result == &"":
		_do(_moves[0], delta)
	else:
		_brake(delta)
	var moved := vehicle.global_position - before.origin
	vehicle.speed = moved.dot(-vehicle.global_basis.z) / delta
	var turned := angle_difference(before.basis.get_euler().y, vehicle.global_rotation.y) / delta
	# Räder, Lenkrad und Hände folgen der Kurve, die er wirklich fährt.
	var bend := clampf(atan2(turned * vehicle.wheelbase, maxf(absf(vehicle.speed), 0.4)) * (1.0 if vehicle.speed >= 0.0 else -1.0), -vehicle.max_steer, vehicle.max_steer)
	var led := vehicle as HandJack
	if led and absf(bend) > 0.0001 and not led._room_at(led._goal(lerpf(led.steer, bend, 1.0 - exp(-8.0 * delta) + 0.15))):
		# Wer zieht, schwenkt nicht ins Regal: Dann bleibt er vor dem Gerät.
		bend = 0.0
	var steered := lerpf(vehicle.steer, bend, 1.0 - exp(-8.0 * delta))
	var held := vehicle.steer
	if led and absf(steered - held) < STILL:
		steered = held
	vehicle.steer = move_toward(vehicle.steer, steered, Balance.CREW_STEERS * delta) if led else steered
	if led and vehicle.steer != held and (led.steps_into(held) or _steers_into(held)):
		# Auch zurück zur Mitte schwenkt niemand in etwas hinein, auch nicht, wer es schon streift.
		vehicle.steer = held
	vehicle.wish = move_toward(vehicle.wish, clampf(vehicle.speed / maxf(_top(), 0.1), -1.0, 1.0), delta * 3.0)
	vehicle.global_position.y = Hall.ground_at(vehicle.global_position)
	vehicle._animate(delta)
	if _moves.is_empty() and result == &"":
		result = _end


## Schwenkte die Deichsel mit diesem Einschlag tiefer in etwas hinein als mit dem vorigen?
func _steers_into(held: float) -> bool:
	var now := vehicle.steer
	for slim in SLIMS:
		var hits := _touches(vehicle.rotation.y, [], vehicle.position, slim)
		if hits.is_empty():
			return false
		vehicle.steer = held
		var known := _touches(vehicle.rotation.y, [], vehicle.position, slim)
		vehicle.steer = now
		if hits.any(func(what: Variant) -> bool: return what not in known):
			return true
	return false


func _do(move: Array, delta: float) -> void:
	match move[0]:
		Move.DRIVE:
			_drive(move[1], delta)
		Move.LIFT:
			_brake(delta)
			var turns := _turn_to(move[2], delta)
			var height := move_toward(vehicle.fork_height, move[1], Vehicle.FORK_SPEED * vehicle.fork_factor * delta)
			vehicle.lifting = signi(roundi((height - vehicle.fork_height) * 100000.0))
			vehicle.set_fork(height)
			if turns and is_equal_approx(height, move[1]):
				vehicle.lifting = 0
				_moves.pop_front()
		Move.SLIDE:
			_slide(move[1], delta)
		Move.BACK:
			_reverse(move[1], delta)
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
	var up := Vector3.UP * LOOKS
	var ray := PhysicsRayQueryParameters3D.create(led.position + up, led.to_global(led._goal()) + up, Layers.WORLD)
	var free := led._room_at(led._goal()) and led.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
	led.nearness = was
	_tight = not free
	return _tight


func _brake(delta: float) -> void:
	_speed = move_toward(_speed, 0.0, vehicle.braking * delta)


func _drive(goal: Vector3, delta: float) -> void:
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
	if vehicle.position.distance_to(goal) < 0.04:
		if _is_aside():
			_holds = Balance.CREW_MEETS.lets_pass
			_tries = 0
		_speed = 0.0
		_way.clear()
		_moves.pop_front()
		return
	_holds -= delta
	if _holds > 0.0 and not _is_aside():
		# Auch das ist kein Klemmen: Er fährt danach auf seinem Weg weiter.
		_blocked = 0.0
		_brake(delta)
		return
	if not _is_aside():
		_cleared = Vector3.INF
	if not _is_aside() and waits_for_turn(goal):
		# Das ist kein Klemmen: Weg und Versuche fangen danach frisch an.
		_queued += delta
		_blocked = 0.0
		_way.clear()
		_brake(delta)
		return
	if _way.is_empty():
		if not _find_way(goal):
			if _is_aside():
				_moves.pop_front()
				_tries = 0
			else:
				result = Duty.NO_WAY
		return
	if _is_blocked(delta):
		return
	while _way.size() > 1 and _is_past(_way[0]):
		_way.remove_at(0)
	var next := _way[0]
	var gap := next - vehicle.position
	gap.y = 0.0
	var yaw := atan2(-gap.x, -gap.z)
	# Ganz kurze Stücke rollt er so, wie er steht.
	var turns := gap.length() > 0.3
	if turns and _is_close_in(yaw):
		_closing = 0.0
		_turn_to(yaw, delta)
	elif turns:
		# Kommt die Person nicht an die Deichsel heran, weil dort etwas steht, dreht er hier nicht, sondern ein Stück weiter.
		_closing += delta
		if _closing > Balance.CREW_DRIVE.closes:
			_closing = 0.0
			_get_loose(yaw, true)
			return
	var off := absf(angle_difference(vehicle.rotation.y, yaw)) if turns else 0.0
	var left := gap.length()
	for i in range(1, _way.size()):
		left += _way[i - 1].distance_to(_way[i])
	var want := minf(_top() * clampf(1.0 - off / 0.7, 0.0, 1.0), sqrt(2.0 * vehicle.braking * 0.5 * left) + 0.05)
	_speed = move_toward(_speed, want, (vehicle.acceleration if want > _speed else vehicle.braking) * delta)
	_roll(gap.normalized() * minf(_speed * delta, gap.length()), MASK, delta)
	if _way.size() == 1 and gap.length() <= 0.04:
		_way.clear()


## Nah genug an diesem Wegpunkt? Die Ecke kürzt er nur ab, wenn dort nichts steht, sonst führe er immer wieder dagegen.
func _is_past(point: Vector3) -> bool:
	var far := vehicle.position.distance_to(point)
	return far < 0.15 or far < Balance.CREW_DRIVE.ahead and not grid.is_cut([_way[1]], vehicle.position) and not _grazes(_way[1])


## Die Karte misst nur grob. Hielte er auf der Abkürzung gleich vor etwas an, das dort steht, fährt er die Ecke aus.
func _grazes(to: Vector3) -> bool:
	var way := (to - vehicle.position) * Vector3(1, 0, 1)
	var far := minf(way.length(), SIGHT_ON_FOOT[-1] + 0.5)
	if not vehicle is HandJack or far < 0.2:
		return false
	return _hit(vehicle.position + way.normalized() * (far + 0.1) / 2.0, atan2(-way.x, -way.z), Vector3(1.0, 1.0, far - 0.1)) is StaticBody3D


## Auf dem Wendeplatz ist nur Platz für einen BT: Er ist mit Gabel über fünf Meter lang und schwenkt weit aus. Wer später
## kommt, wartet davor, bis der andere fertig ist, statt sich vor ihn zu stellen.
func waits_for_turn(goal: Vector3) -> bool:
	var zone := Areas.TURNING.grow(1.0)
	var at := Vector2(vehicle.position.x, vehicle.position.z)
	if zone.has_point(at) or not zone.has_point(Vector2(goal.x, goal.z)):
		_queued = 0.0
		return false
	if not vehicle is LongJack:
		return _keeps_off_who_turns(zone)
	if _queued > Balance.CREW_DRIVE.queue or not zone.grow(QUEUES_OFF).has_point(at):
		return false
	var ahead := (who.get_parent() as Crew).haulers().filter(func(other: CrewMember) -> bool:
		# Wer selbst gerade Platz macht, lässt ihn vor.
		return other != who and other.jack != null and other.errand.rides() and other.duty != null and not other.errand.drive.cleared().is_finite() \
				and zone.has_point(Vector2(other.jack.position.x, other.jack.position.z)))
	if ahead.is_empty():
		_queued = 0.0
		return false
	# Steht er ihm dabei selbst im Weg, muss Standoff das merken.
	_notes(ahead[0].jack)
	return true


## Dreht dort gerade ein BT, wartet auch ein Packer weit genug weg: Stünde er am Rand, käme der mit seiner langen Gabel nicht herum.
func _keeps_off_who_turns(zone: Rect2) -> bool:
	if _queued > Balance.CREW_DRIVE.queue:
		return false
	for other in (who.get_parent() as Crew).haulers():
		if other.jack == null or not other.errand.rides() or not other.errand.drive.is_turning() or not zone.has_point(Vector2(other.jack.position.x, other.jack.position.z)):
			continue
		var gap := other.jack.position.distance_to(vehicle.position)
		# Wer schon näher ist, bleibt nicht stehen, sondern fährt weiter.
		if gap < Balance.CREW_DRIVE.off and gap > Balance.CREW_DRIVE.off - 1.5:
			_notes(other.jack)
			return true
	_queued = 0.0
	return false


## Dreht er gerade, oder versucht er es und kommt nicht herum?
func is_turning() -> bool:
	return swings() or _tugs > 0 or _stopped > 0.0


## Kam er eben beim Drehen nicht herum?
func is_wedged() -> bool:
	return _shunting != null or Engine.get_physics_frames() - _wedged_at < Balance.CREW_DRIVE.lets_pass * Engine.physics_ticks_per_second


## Wartet er gerade vor dem Wendeplatz?
func is_queued() -> bool:
	return _queued > 0.0 and _queued <= Balance.CREW_DRIVE.queue


## Mehrmals ging es nicht: Dann sucht er sich in Ruhe eine Folge aus Vor, Zurück und Drehen, siehe Shunting.
func _starts_plan() -> bool:
	if _shunting or _plans >= Balance.CREW_SHUNTS.plans or _moves.is_empty() or _is_aside() or _moves[0][0] not in [Move.DRIVE, Move.LIFT]:
		return false
	var to := vehicle.position
	var faces := INF
	if _moves[0][0] == Move.LIFT:
		faces = _moves[0][2]
	else:
		# Reicht es so nah nicht, liegt das Ziel beim nächsten Mal weiter draußen.
		var far: float = Balance.CREW_SHUNTS.ahead * (1.0 + 0.8 * _plans)
		for next in grid.path(vehicle.position, _moves[0][1]):
			var gap := to.distance_to(next)
			var towards := to.direction_to(next)
			to = to.move_toward(next, far)
			far -= gap
			if far <= 0.0:
				# Von dort muss es weitergehen, also steht er dann schon in Fahrtrichtung.
				faces = atan2(-towards.x, -towards.z)
				break
		if far > 0.0 and _moves.size() > 1 and _moves[1][0] == Move.LIFT:
			faces = _moves[1][2]
	_plans += 1
	var here := vehicle.position
	var known := _touches(vehicle.rotation.y)
	_shunting = Shunting.new(here, vehicle.rotation.y, to, faces, func(at: Vector3, yaw: float) -> bool:
		return _touches(yaw, known if at.distance_to(here) < 0.6 else [], at).is_empty(), vehicle is LongJack)
	return true


func _plan_on() -> void:
	_shunting.think()
	if not _shunting.is_done:
		return
	var planned: Array[Array] = []
	for one: Array in _shunting.moves:
		if one[0] in [Shunting.Step.LEFT, Shunting.Step.RIGHT]:
			planned.append([Move.LIFT, vehicle.fork_height, one[2], &"rangiert"])
		else:
			planned.append([Move.BACK, one[1], &"rangiert"])
	_shunting = null
	_retreat = 0
	_creep = Vector3.ZERO
	_way.clear()
	if planned.is_empty():
		return
	if _moves[0][0] == Move.LIFT:
		# Zum Einschieben steht er danach wieder genau hier.
		planned.append([Move.DRIVE, vehicle.position])
	_moves = planned + _moves
	_other_way = false
	_tugs = 0
	_tries = 0


func _is_planned() -> bool:
	return _moves and _moves[0][-1] is StringName and _moves[0][-1] == &"rangiert"


## Der Plan geht nicht mehr auf, etwa weil jemand dazwischenkam.
func _drops_plan() -> bool:
	if not _is_planned():
		return false
	while _is_planned():
		_moves.pop_front()
	return true


## Kein Platz zum Drehen: erst gerade ein Stück heraus, vorwärts oder rückwärts, sonst auf der eigenen Spur zurück.
func _get_loose(yaw: float, not_here := false) -> void:
	_tugs += 1
	_wedged_at = Engine.get_physics_frames()
	if _drops_plan() or _tugs >= Balance.CREW_SHUNTS.after and _starts_plan():
		return
	if vehicle is LongJack and _tugs % 6 == 0 and not _trail.is_empty():
		# So wird es nichts. Er setzt auf seiner Spur zurück, bis er wieder Platz zum Drehen hat.
		_retreat = _trail.size()
		_until_free = true
		return
	if _moves[0][0] != Move.DRIVE and cleared().is_finite():
		# In der Lücke steht er gut genug, längs muss nicht sein.
		_moves.pop_front()
		return
	if _moves[0][0] != Move.DRIVE:
		_other_way = not _other_way
		_swings += 1
		if _swings > Balance.CREW_DRIVE.tries:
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
			if far == 0.0 and (not_here or _tugs > 4):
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
	if _moves.is_empty() or _moves[0][0] != Move.LIFT:
		return
	if _moves.size() < 2 or _moves[1][0] != Move.SLIDE:
		_turn_elsewhere(yaw)
		return
	var out: Vector3 = ((vehicle.position - _moves[1][1]) * Vector3(1, 0, 1)).normalized()
	for far: float in [1.0, 1.8, 2.6]:
		var at := vehicle.position + out * far
		if grid.is_free(at) and (_swings_free(at, yaw, false) or _swings_free(at, yaw, true)):
			_other_way = false
			_way.clear()
			_moves.push_front([Move.DRIVE, at])
			return
	# Dahinter steht etwas, und dafür drehen kann er hier auch nicht: gerade hinaus, wie er steht, und von dort wieder vor den Platz.
	var goal: Vector3 = _moves[1][1]
	var known := _touches(vehicle.rotation.y)
	for far: float in [1.0, 1.8, 2.6]:
		var at := vehicle.position - vehicle.basis.z * far
		var before := goal + out * (at - goal).dot(out)
		if [far - 0.5, far].any(func(on: float) -> bool: return not _touches(vehicle.rotation.y, known, vehicle.position - vehicle.basis.z * on).is_empty()):
			return
		if (before - goal).dot(out) > 0.3 and grid.is_free(at) and grid.is_free(before) and (_swings_free(at, yaw, false) or _swings_free(at, yaw, true)):
			_other_way = false
			_way.clear()
			_moves.push_front([Move.DRIVE, before])
			_moves.push_front([Move.SLIDE, at])
			return


## Unterwegs ausgewichen und deshalb anders herum angekommen als geplant: Vor dem Regal kommt er so nicht herum. Er fährt
## daran entlang bis dorthin, wo Platz ist, dreht dort und schiebt sich gerade zurück an seinen Platz.
func _turn_elsewhere(yaw: float) -> void:
	# Erst beide Richtungen, auch mit dem knapperen Maß ab dem fünften Versuch, siehe _touches: Oft geht es dann doch hier.
	if not vehicle is HandJack or _swings < 6:
		return
	var here := vehicle.position
	var out := Vector3(-sin(yaw), 0, -cos(yaw))
	for far: float in [1.0, 2.0, 3.0, 4.0, 5.0]:
		for way: Vector3 in [out, -out]:
			var at := here + way * far
			var along := atan2(-way.x, -way.z)
			if grid.is_free(at) and (_swings_free(here, along, false) or _swings_free(here, along, true)) and _turns_free(at, yaw) \
					and range(1, int(far * 2.0)).all(func(i: int) -> bool: return _touches(yaw, [], here + way * i * 0.5).is_empty()):
				_moves.insert(1, [Move.SLIDE, here])
				_moves.push_front([Move.DRIVE, at])
				# Unterwegs verbrauchte Versuche zählen für diesen neuen Weg nicht.
				_tries = 0
				_other_way = false
				_way.clear()
				return
	# Auch längs ist kein Platz: So weit gerade vor oder zurück, bis er herumkommt. Dann steht er eben etwas daneben.
	for far: float in [0.3, 0.6, 0.9, 1.2]:
		for way: float in [1.0, -1.0]:
			var at := here + vehicle.basis.z * way * far
			if (_swings_free(at, yaw, false) or _swings_free(at, yaw, true)) and can_back_to(at):
				_moves.push_front([Move.BACK, at])
				_other_way = not _swings_free(at, yaw, false)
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
	if _touches(vehicle.rotation.y, _touches(vehicle.rotation.y), vehicle.position + by) or _deepens(vehicle.rotation.y, vehicle.position + by):
		_creep = Vector3.ZERO
	else:
		vehicle.position += by
		_creep -= by
	if _creep.length() < 0.005:
		_creep = Vector3.ZERO
		_way.clear()


## Der einzige Weg voran: Käme der Umriss mit diesem Schritt neu in etwas hinein, bleibt er stehen. Der Blick voraus in _is_blocked
## bremst nur sanft und kennt weder Ladung noch Gabel. Dauert es, setzt er zurück und sucht einen anderen Weg.
func _roll(step: Vector3, mask: int, delta: float) -> void:
	var hits := _deepens(vehicle.rotation.y, vehicle.position + step, mask)
	if hits.is_empty():
		if step.length() > 0.001 * delta:
			# Er kommt voran: Dass er sich dabei noch nicht eindrehen kann, ist kein Verkeilen.
			_stopped = 0.0
		vehicle.position += step
		_bumped = maxf(_bumped - delta, 0.0)
		return
	_speed = 0.0
	_notes_mate(hits)
	if _is_planned():
		_bumped += delta
		if _bumped > Balance.CREW_SHUNTS.gives_up:
			_bumped = 0.0
			_drops_plan()
		return
	var thing := instance_from_id(PhysicsServer3D.body_get_object_instance_id(hits[0])) as Node3D
	if _moves[0][0] == Move.DRIVE and _waits_for_packing(thing, delta):
		return
	if _moves[0][0] == Move.DRIVE and vehicle.position.distance_to(_moves[0][1]) < 0.5 and (_moves.size() == 1 or _moves[1][0] == Move.DRIVE):
		# Nur ein Punkt unterwegs, und näher kommt er nicht heran.
		_way.clear()
		_moves.pop_front()
		return
	_bumped += delta
	if _bumped > Balance.CREW_DRIVE.patience + who.get_index() % 4 * 0.6 and _moves[0][0] == Move.DRIVE:
		_bumped = 0.0
		if thing:
			# Sonst plante er denselben Weg noch einmal und stieße wieder an.
			_avoid(thing)
		_retreat = BACK
		_way.clear()


## Woran er damit tiefer hineinkäme als jetzt. Was er nur streift, zählt nicht: Sonst käme er daran nie wieder vorbei.
func _deepens(yaw: float, at: Vector3, mask := MASK) -> Array:
	for slim in SLIMS:
		var hits := _touches(yaw, [], at, slim).filter(func(what: Variant) -> bool:
			return PhysicsServer3D.body_get_collision_layer(what[0]) & mask != 0)
		if hits.is_empty():
			return hits
		var known := _touches(vehicle.rotation.y, [], vehicle.position, slim)
		hits = hits.filter(func(what: Variant) -> bool: return what not in known)
		if hits:
			return hits.map(func(what: Array) -> RID: return what[0])
		if slim == SLIMS[0]:
			# Die Stufen allein reichen nicht: Rücken zwei abwechselnd nach, jeder nur bis zu seiner nächsten Stufe, stehen sie am
			# Ende doch ineinander. Wer schon streift, darf deshalb gar nicht näher.
			var now := _depths(vehicle.rotation.y, vehicle.position, mask)
			var then := _depths(yaw, at, mask)
			if range(now.size()).any(func(i: int) -> bool: return then[i] > now[i] + 0.0001):
				return known.map(func(what: Array) -> RID: return what[0])
	return []


## Wie tief (m) er dort in anderen steckt: das Gerät und, wer davor geht, je für sich.
func _depths(yaw: float, at: Vector3, mask: int) -> Array[float]:
	var turned := Basis(Vector3.UP, yaw)
	var deep := _deep()
	var tip := _tip()
	var nose := BtModel.FRONT if vehicle is LongJack else -signf(deep) * 0.3
	_box.size = Vector3(BtModel.HALF * 2.0 if vehicle is LongJack else 0.84, TALL if cargo() else 1.0, absf(tip - nose))
	_query.collision_mask = MASK & mask
	_query.exclude = [vehicle.get_rid(), (who as CrewMember).gait.body.get_rid()] as Array[RID]
	_query.transform = Transform3D(turned, at + turned * Vector3(0, LOOKS_TALL if cargo() else LOOKS, (tip + nose) * 0.5))
	var result: Array[float] = [_deepest()]
	if vehicle is HandJack:
		_box.size = Vector3(0.44, TALL, 0.44)
		_query.collision_mask &= ~Layers.GOODS
		# Rückt er noch nach, ist er an zwei Stellen: wo er gerade steht und wohin er geht.
		for seat: Vector3 in [(vehicle as HandJack).stand(), vehicle.seat]:
			_query.transform = Transform3D(turned, at + turned * (seat * Vector3(1, 0, 1) + Vector3.UP * LOOKS_TALL))
			result.append(_deepest())
	return result


func _deepest() -> float:
	var pairs := vehicle.get_world_3d().direct_space_state.collide_shape(_query, MOST)
	var most := 0.0
	for i in range(0, pairs.size() - 1, 2):
		most = maxf(most, ((pairs[i] - pairs[i + 1]) * Vector3(1, 0, 1)).length())
	return most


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
	if _touches(yaw, _touches(vehicle.rotation.y), at) or _deepens(yaw, at):
		_retreat = 0
		_way.clear()
		return
	vehicle.position = at
	vehicle.rotation.y = yaw
	_speed = 0.0
	if gap.length() < 0.01 and absf(turn) <= most:
		_trail.pop_back()
		_retreat -= 1
		if _until_free and (_swings_free(at, yaw + PI, false) or _swings_free(at, yaw + PI, true)):
			_retreat = 0
		if _retreat == 0:
			_until_free = false
			_way.clear()


func _find_way(goal: Vector3) -> bool:
	_tries += 1
	if _tries > Balance.CREW_DRIVE.tries:
		return false
	_mind_others()
	var way := grid.path(vehicle.position, goal)
	way.remove_at(0)
	if _tries > Balance.CREW_SHUNTS.after + 1 and _starts_plan():
		return true
	var first := (way[0] if way else goal) - vehicle.position
	if _tries == 1 and first.length() > 1.0 and -vehicle.basis.z.dot(first.normalized()) < -0.2:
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
	_mind_forks()
	_mind_packers()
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


## Ein BT ist über fünf Meter lang. Neben einem abgestellten Gerät passt er gerade noch vorbei, kommt dort aber nicht mehr herum.
## Er nimmt deshalb lieber eine Gasse, in der niemand packt.
func _mind_packers() -> void:
	if not vehicle is LongJack:
		return
	for mate in (who.get_parent() as Crew).members():
		if mate != who and mate.jack is HandJack and not mate.errand.rides() and mate.jack.position.distance_to(vehicle.position) < FORKS_FROM:
			grid.bar(mate.jack.position * Vector3(1, 0, 1), Balance.CREW_DRIVE.berth)


## Leere Gabeln haben keinen Körper, die Karte kennt sie nicht. Er sähe sie erst dicht davor und käme dort oft nicht mehr weg.
func _mind_forks() -> void:
	# Wer gefahren wird, ist gleich wieder weg.
	var ridden := (who.get_parent() as Crew).members().filter(func(mate: CrewMember) -> bool: return mate.errand.rides()).map(func(mate: CrewMember) -> Vehicle: return mate.jack)
	for other in (who.get_parent() as Crew).forks():
		if not is_instance_valid(other) or other == vehicle or other in ridden or other.driver != null or other.global_position.distance_to(vehicle.position) > FORKS_FROM:
			continue
		var long := other is LongJack
		var tip := BtModel.FORK_TIP if long else other.fork_tip
		for i in range(1, ceili(absf(tip) / 0.5) + 1):
			var at := other.global_transform * Vector3(0, 0, signf(tip) * minf(i * 0.5, absf(tip)))
			grid.bar(at * Vector3(1, 0, 1), WIDE / 2.0 + (BtModel.HALF if long else FORK))


## Kommt jemand entgegen, ziehen beide schon von weitem nach rechts, statt erst voreinander zu halten. Geht das hier nicht,
## bleibt es beim alten Weg.
func _keep_right() -> void:
	var here := vehicle.position * Vector3(1, 0, 1)
	for other in (who.get_parent() as Crew).members():
		if other == who or other.jack == null or other.jack == vehicle or _passes.get(other, 0) > Engine.get_physics_frames():
			continue
		var gap := (other.jack.position - vehicle.position) * Vector3(1, 0, 1)
		if gap.length() < 2.5 or _comes_towards(other.jack) == null or not heads(gap.normalized()) or not _is_too_close(other.errand.drive):
			continue
		_passes[other] = Engine.get_physics_frames() + int(Balance.CREW_DRIVE.passes * Engine.physics_ticks_per_second)
		var ahead := gap.normalized()
		var left := Vector3.UP.cross(ahead)
		var spots: Array[Vector3] = []
		for far in range(2, ceili(gap.length()) + 2):
			spots.append(here + ahead * far + left * 0.7)
		var way := grid.path_off(vehicle.position, _moves[0][1], spots, 1.3)
		way.remove_at(0)
		var at := here
		var fits := true
		for next in way:
			for far in range(3, ceili(gap.length()) + 1):
				var middle := here + ahead * far
				fits = fits and Geometry3D.get_closest_point_to_segment(middle, at, next).distance_to(middle) > 0.4
			at = next
		if fits and way:
			_way = way
		return


## Führen die nächsten Stücke beider Wege zu dicht aneinander vorbei?
func _is_too_close(other: StaffDrive) -> bool:
	if _way.is_empty() or other._way.is_empty():
		return false
	var near := Geometry3D.get_closest_points_between_segments(vehicle.position, _way[0], other.vehicle.position, other._way[0])
	return near[0].distance_to(near[1]) < Balance.CREW_DRIVE.apart


## Ein Kollege, der mir fahrend entgegenkommt.
func _comes_towards(thing: Node3D) -> CrewMember:
	var gap := (thing.global_position - vehicle.position) * Vector3(1, 0, 1)
	if gap.length() > 7.0:
		return null
	for other in (who.get_parent() as Crew).members():
		if other != who and (other.jack == thing or other.gait.body == thing):
			return other if other.errand.drive.heads(-gap.normalized()) else null
	return null


## Feste Vorfahrt, siehe RightOfWay.
func goes_before(other: StaffDrive) -> bool:
	return RightOfWay.rank(self) > RightOfWay.rank(other)


## Die nächsten Meter seines Wegs. Leer, wenn er rangiert, zurücksetzt oder selbst wartet.
func lane(far: float) -> PackedVector3Array:
	var result := PackedVector3Array()
	if self.result == &"" and _moves and _moves[0][0] == Move.SLIDE and Balance.CREW_RIGHT_OF_WAY.out > 0.0:
		# Aus einem Platz heraus oder hinein kann er nicht ausweichen, und dahinter braucht er noch Luft.
		var to: Vector3 = _moves[0][1]
		var way := (to - vehicle.position) * Vector3(1, 0, 1)
		if way.length() > 0.05:
			return PackedVector3Array([vehicle.position, to + way.normalized() * float(Balance.CREW_RIGHT_OF_WAY.out)])
	if not is_driving() or _way.is_empty() or _retreat > 0 or is_queued():
		return result
	result.append(vehicle.position)
	for next in _way:
		var gap := result[-1].distance_to(next)
		if gap > 0.01:
			result.append(result[-1].move_toward(next, far))
		far -= gap
		if far <= 0.0:
			break
	return result


## Fährt er gerade eine Strecke, statt zu rangieren oder schon beiseite zu fahren?
func is_driving() -> bool:
	return result == &"" and not _moves.is_empty() and _moves[0][0] == Move.DRIVE and not _is_aside()


func _is_aside() -> bool:
	return not _moves.is_empty() and _moves[0][0] == Move.DRIVE and _moves[0].size() > 2


func next_way() -> PackedVector3Array:
	return _way


## Wartet kurz, bis der andere vorbei ist.
func hold(seconds: float, on: Node3D = null) -> void:
	_holds = maxf(_holds, seconds)
	_notes(on)


func _notes(thing: Variant) -> void:
	_waits_on = thing
	_waited_at = Engine.get_physics_frames()


## Steht beim Drehen ein besetztes Gerät im Weg, wartet er auf das. Er dreht danach erst einmal andersherum, so lange gilt es.
func _notes_mate(hits: Array) -> void:
	for mate in (who.get_parent() as Crew).members():
		if mate != who and mate.jack and mate.errand.rides() and mate.jack.get_rid() in hits:
			_notes(mate.jack)
			_waited_at += int(TURNS_BACK * Engine.physics_ticks_per_second)
			return


## Worauf er gerade wartet, sonst null, siehe Standoff.
func waiting_on() -> Node3D:
	return _waits_on if is_instance_valid(_waits_on) and Engine.get_physics_frames() - _waited_at < 20 else null


func has_room_at(at: Vector3, yaw: float) -> bool:
	var way := at - vehicle.position
	var along := atan2(-way.x, -way.z)
	if not grid.is_free(at) or not _touches(along, [], at).is_empty() or not _touches(yaw, [], at).is_empty():
		return false
	# Mit seinen echten Maßen: Auf der Karte sind rings um ihn alle Felder belegt, sobald jemand dicht vor ihm steht.
	var known := _touches(along)
	var steps := ceili(way.length() / 0.5)
	return range(1, steps).all(func(i: int) -> bool: return _touches(along, known, vehicle.position + way * i / steps).is_empty())


## Fährt aus der Spur eines BT und danach weiter, wohin er wollte.
func pull_over(at: Vector3, yaw: float, back := false) -> void:
	_cleared = vehicle.position
	_drops_plan()
	_shunting = null
	if _is_nearly_out():
		# Abgesetzt ist abgesetzt: Wer nur noch heraus wollte, kommt dafür nicht zurück. Dreht er sich dort wieder in die Lücke,
		# steht womöglich längst etwas im Weg.
		_moves = _moves.filter(func(move: Array) -> bool: return move[0] == Move.LIFT)
		for move in _moves:
			move[2] = yaw
		_slid_from = Vector3.INF
	elif _moves and _moves[0][0] == Move.SLIDE:
		# Danach setzt er genau hier wieder an, sonst schöbe er schräg hinein.
		_moves.push_front([Move.LIFT, vehicle.fork_height, vehicle.rotation.y])
		_moves.push_front([Move.DRIVE, vehicle.position])
		_slid_from = Vector3.INF
	_moves.push_front([Move.LIFT, vehicle.fork_height, yaw, &"vorfahrt"])
	_moves.push_front([Move.BACK if back else Move.DRIVE, at, &"vorfahrt"])
	_way = PackedVector3Array([at])
	_creep = Vector3.ZERO
	_retreat = 0
	_tries = 0


## Kann er dorthin losfahren, ohne beim Drehen etwas mitzunehmen?
func can_head_for(at: Vector3) -> bool:
	var way := at - vehicle.position
	var turn := angle_difference(vehicle.rotation.y, atan2(-way.x, -way.z))
	var steps := maxi(ceili(absf(turn) / 0.3), 1)
	return range(1, steps + 1).all(func(i: int) -> bool: return _deepens(vehicle.rotation.y + turn * i / steps, vehicle.position).is_empty())


## Kann er gerade zurücksetzen, mit der Gabel voran?
func can_back_to(at: Vector3) -> bool:
	if not grid.is_free(at):
		return false
	var steps := ceili(vehicle.position.distance_to(at) / 0.5)
	return range(1, steps + 1).all(func(i: int) -> bool: return _deepens(vehicle.rotation.y, vehicle.position.lerp(at, float(i) / steps)).is_empty())


## Rückwärts und langsam, ohne zu drehen.
func _reverse(goal: Vector3, delta: float) -> void:
	var gap := (goal - vehicle.position) * Vector3(1, 0, 1)
	if gap.length() < 0.05:
		_moves.pop_front()
		return
	_speed = move_toward(_speed, minf(_top() * 0.4, sqrt(1.5 * gap.length())), vehicle.acceleration * delta)
	_roll(gap.normalized() * minf(_speed * delta, gap.length()), MASK, delta)


## Wohin er gerade einschiebt oder herausfährt, sonst unendlich.
func slides_to() -> Vector3:
	return _moves[0][1] if _moves and _moves[0][0] == Move.SLIDE else Vector3.INF


## Dreht er sich gerade auf der Stelle, mit einem guten Stück vor sich?
func swings() -> bool:
	return _moves and _moves[0][0] == Move.LIFT and absf(angle_difference(vehicle.rotation.y, _moves[0][2])) > 0.2


## Die Stelle, die er gerade für einen BT räumt, sonst unendlich.
func cleared() -> Vector3:
	return _cleared if _moves and _moves[0][-1] is StringName and _moves[0][-1] == &"vorfahrt" else Vector3.INF


## Dieselbe Stelle, auch wenn er schon in der Lücke steht und nur noch wartet: Ist der BT dort vorbei, soll er gleich weiter.
func left_for() -> Vector3:
	return _cleared if _holds > 0.0 else cleared()


## Steht er schon fast ganz draußen und hat dort nichts mehr zu tun?
func _is_nearly_out() -> bool:
	return _moves and _moves[0][0] == Move.SLIDE and vehicle.position.distance_to(_moves[0][1]) < Balance.CREW_DRIVE.nearly_out \
			and _moves.all(func(move: Array) -> bool: return move[0] in [Move.SLIDE, Move.LIFT])


## Lässt er gerade jemanden vorbei, im Stehen oder zur Seite?
func gives_way() -> bool:
	return _holds > 0.0 or cleared().is_finite()


## Kann er seine Stelle jetzt räumen? Halb in einem Platz oder unter einer Palette nicht.
func can_clear() -> bool:
	if result != &"" or _moves.is_empty() or _retreat > 0 or _creep:
		return false
	if _moves[0][0] == Move.SLIDE:
		return not _slid_from.is_finite() or vehicle.position.distance_to(_slid_from) < 0.1
	return _moves[0][0] == Move.DRIVE


## Der BT ist vorbei: sofort weiter, auch wenn er noch gar nicht ganz in der Lücke steht.
func drive_on() -> void:
	while cleared().is_finite():
		_moves.pop_front()
	_cleared = Vector3.INF
	_holds = 0.0
	_way.clear()
	_creep = Vector3.ZERO
	_other_way = false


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
		_keep_right()
		_seen = _in_sight()
	var thing: Variant = _seen
	if thing == null:
		_blocked = maxf(_blocked - delta * 0.5, 0.0)
		return false
	_brake(delta)
	_blocked += delta
	_notes(thing)
	var mate := _comes_towards(thing)
	if mate and mate.errand.drive.goes_before(self):
		# Er lässt den anderen vorbei und rangiert dabei nicht. Kommt der nicht durch, macht er nach einer Weile doch Platz.
		if _blocked < Balance.CREW_DRIVE.lets_pass:
			return true
		_retreat = BACK
	# Außen herum ging es mehrmals nicht, und der andere packt nur fertig: Dann wartet er ruhig, statt zu rangieren und aufzugeben.
	if _waits_for_packing(thing, delta):
		_blocked = 0.0
		return true
	# Stehen sich zwei gegenüber, gibt einer zuerst nach.
	if _blocked > Balance.CREW_DRIVE.patience + who.get_index() % 4 * 0.6:
		_blocked = 0.0
		_avoid(thing)
		if _tries % 2 == 1:
			_retreat = BACK
		_way.clear()
	return true


## Wartet er gerade ruhig, bis jemand fertig gepackt hat?
func is_patient() -> bool:
	return _patient_at > 0 and Engine.get_physics_frames() - _patient_at < 3


func _waits_for_packing(thing: Node3D, delta: float) -> bool:
	if _tries < Balance.CREW_DRIVE.looks or _patient >= Balance.CREW_DRIVE.packs or not _is_packing_at(thing):
		return false
	_patient += delta
	_patient_at = Engine.get_physics_frames()
	return true


## Steht dort jemand oder sein Gerät, weil er zu Fuß packt? Das geht von selbst vorbei.
func _is_packing_at(thing: Node3D) -> bool:
	return (who.get_parent() as Crew).members().any(func(mate: CrewMember) -> bool:
		return mate != who and mate.duty and mate.duty.kind == &"packen" and not mate.errand.rides() \
				and (thing == mate.jack or thing == mate.gait.body or mate.jack and thing == mate.jack.load_pallet))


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


func _hit(at: Vector3, yaw: float, room: Vector3) -> Node3D:
	_box.size = room
	_query.collision_mask = MASK
	_query.exclude = [vehicle.get_rid(), (who as CrewMember).gait.body.get_rid()] as Array[RID]
	_query.transform = Transform3D(Basis(Vector3.UP, yaw), at + Vector3.UP * LOOKS)
	var hits := vehicle.get_world_3d().direct_space_state.intersect_shape(_query, 4) + _forks_at(_query.transform, room)
	return hits[0].collider if hits else null


## Die leere Gabel eines anderen BT ragt weit heraus, hat aber keinen Körper: Sie soll ja unter Paletten passen.
## Im Weg ist sie trotzdem.
func _forks_at(there: Transform3D, room: Vector3, only_ridden := false) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var box := PackedVector2Array()
	var wide := room.length() / 2.0
	for other in _forks_near(there.origin, wide):
		if not is_instance_valid(other) or other.global_position.distance_to(there.origin) > _reach(other) + wide:
			continue
		if only_ridden and not _is_ridden(other):
			continue
		if box.is_empty():
			box = _outline(there, -room.x / 2.0, room.x / 2.0, -room.z / 2.0, room.z / 2.0)
		if not Geometry2D.intersect_polygons(box, fork_outline(other)).is_empty():
			found.append({"rid": other.get_rid(), "collider": other})
	return found


## Die Gabeln in der Nähe, ein paarmal je Sekunde zusammengesucht: Danach gefragt wird viele Male je Bild. Für weiter weg alle.
func _forks_near(at: Vector3, wide: float) -> Array[Vehicle]:
	var all := (who.get_parent() as Crew).forks()
	if vehicle == null or at.distance_to(vehicle.position) + wide > NEARBY - 1.0:
		return all.filter(func(other: Vehicle) -> bool: return other != vehicle)
	if Engine.get_physics_frames() >= _nears_at:
		_nears_at = Engine.get_physics_frames() + NEARS_EVERY
		_nears = all.filter(func(other: Vehicle) -> bool:
			return other != vehicle and other.global_position.distance_to(vehicle.position) < _reach(other) + NEARBY)
	return _nears


## So weit (m) reicht ein Gerät von seiner Mitte aus höchstens.
static func _reach(of: Vehicle) -> float:
	return (BtModel.FORK_TIP if of is LongJack else absf(of.fork_tip)) + 0.6


## Sitzt oder steht dort jemand und fährt gleich weiter? Die kurze Gabel einer Hand-Ameise zählt nicht, über sie steigt man.
func _is_ridden(what: Vehicle) -> bool:
	if what is HandJack:
		return false
	var crew := who.get_parent() as Crew
	return crew.members().any(func(mate: CrewMember) -> bool: return mate.jack == what and mate.errand.rides()) \
			or crew._game.stowers().any(func(stower: Stower) -> bool: return stower.truck == what)


## Umriss der Gabel, beim BT samt allem, was darauf steht.
static func fork_outline(of: Vehicle) -> PackedVector2Array:
	if of is LongJack:
		return _outline(of.global_transform, -BtModel.HALF, BtModel.HALF, BtModel.BACK, BtModel.FORK_TIP)
	return _outline(of.global_transform, -FORK, FORK, 0.0, of.fork_tip)


static func _outline(at: Transform3D, left: float, right: float, near: float, far: float) -> PackedVector2Array:
	var result := PackedVector2Array()
	for corner: Vector3 in [Vector3(left, 0, near), Vector3(right, 0, near), Vector3(right, 0, far), Vector3(left, 0, far)]:
		var point := at * corner
		result.append(Vector2(point.x, point.z))
	return result


## Gerade hinein oder heraus, langsam. Vor Leuten hält er immer.
func _slide(goal: Vector3, delta: float) -> void:
	var gap := goal - vehicle.position
	gap.y = 0.0
	if gap.length() < 0.008:
		vehicle.position = goal
		_speed = 0.0
		_slid_from = Vector3.INF
		_gave = false
		_moves.pop_front()
		return
	if not _slid_from.is_finite():
		_slid_from = vehicle.position
	if _gives > 0.0:
		_give_back(delta)
		return
	_box.size = Vector3(0.9, 1.0, 0.8)
	_query.collision_mask = Layers.PLAYER | Layers.STAFF | Layers.VEHICLE
	_query.exclude = [vehicle.get_rid(), (who as CrewMember).gait.body.get_rid()] as Array[RID]
	_query.transform = Transform3D(vehicle.global_basis, vehicle.position + gap.normalized() * 1.5 + Vector3.UP * LOOKS)
	var ahead := vehicle.get_world_3d().direct_space_state.intersect_shape(_query, 1)
	if ahead and gap.length() > NEARLY:
		_notes(ahead[0].collider)
		_brake(delta)
		_blocked += delta
		if _blocked > Balance.CREW_DRIVE.patience * 5.0:
			if _served and not _moves.any(func(move: Array) -> bool: return move[0] == Move.GRAB):
				# Abgesetzt ist abgesetzt. Heraus kommt er auch noch, wenn er danach losfährt.
				_moves.clear()
				_stays_in = true
			else:
				result = Duty.NO_WAY
		elif vehicle is LongJack and not _gave and _blocked > Balance.CREW_DRIVE.patience * 1.5 and vehicle.position.distance_to(_slid_from) > 0.5:
			_gives = Balance.CREW_DRIVE.gives
			_gave = true
			_blocked = 0.0
		return
	# Der BT fährt so auch die lange Gerade vor dem Wareneingang.
	_speed = move_toward(_speed, minf(_top() * (0.7 if vehicle is LongJack else 0.4), sqrt(1.5 * gap.length()) + 0.03), vehicle.acceleration * delta)
	# Unter Paletten und in Fächer gehört die Gabel hier hinein, in andere Geräte nicht.
	_roll(gap.normalized() * minf(_speed * delta, gap.length()), Layers.VEHICLE, delta)


## Vor ihm kommt jemand nicht heraus, etwa am Versand: Dann fährt der BT dorthin ein Stück zurück, wo er eben herkam, und wartet.
func _give_back(delta: float) -> void:
	_gives -= delta
	var back := (_slid_from - vehicle.position) * Vector3(1, 0, 1)
	var by := back.limit_length(_top() * 0.4 * delta)
	if vehicle.position.distance_to(_moves[0][1]) < Balance.CREW_DRIVE.back and _touches(vehicle.rotation.y, _touches(vehicle.rotation.y), vehicle.position + by).is_empty() \
			and _deepens(vehicle.rotation.y, vehicle.position + by).is_empty():
		vehicle.position += by
	_speed = 0.0


## Auf der Stelle schwenkt die Last weit aus: Streift sie dabei etwas, wartet er und dreht dann andersherum.
func _turn_to(yaw: float, delta: float) -> bool:
	var left := angle_difference(vehicle.rotation.y, yaw)
	if absf(left) < 0.005:
		_other_way = false
		_waits_on = null
		return true
	var turn := minf(_turning() * delta, absf(left)) * signf(left)
	if not _other_way:
		_spin = 0.0
	else:
		if _spin == 0.0:
			_spin = -signf(left)
		turn = _spin * _turning() * delta
		if signf(left) == _spin:
			# Über die Hälfte hinweg: Ab hier ist es die kurze Seite.
			_other_way = false
	var hits := _touches(vehicle.rotation.y + turn, _touches(vehicle.rotation.y))
	if hits.is_empty():
		hits = _deepens(vehicle.rotation.y + turn, vehicle.position)
	if hits:
		_notes_mate(hits)
		_stopped += delta
		if _stopped > Balance.CREW_DRIVE.wedged:
			_stopped = 0.0
			_get_loose(yaw)
		return false
	vehicle.rotation.y += turn
	return false


## Drehtempo (Bogenmaß je Sekunde). Wer vor der Hand-Ameise geht, beschreibt den weitesten Bogen und soll dabei nicht rennen.
func _turning() -> float:
	var most := deg_to_rad(Balance.CREW_DRIVE.turn)
	if vehicle is HandJack:
		return minf(most, maxf(Balance.CREW_SWINGS - absf(_speed), 0.8) / maxf(vehicle.seat.length(), 0.5))
	return most


## Ist rings um Gerät, Last und Person gar nichts? Meist ja, und dann genügt dieser eine Blick statt der vielen genauen.
func _is_alone(yaw: float, at: Vector3) -> bool:
	var front := HandJackModel.footprint(vehicle.steer)
	var round := Rect2(-0.42, -0.3, 0.84, 0.6).expand(Vector2(0, _tip())).merge(front)
	for seat: Vector3 in [(vehicle as HandJack).stand(), vehicle.seat]:
		round = round.merge(Rect2(seat.x - 0.32, seat.z - 0.32, 0.64, 0.64))
	_box.size = Vector3(round.size.x, 1.65, round.size.y)
	_query.collision_mask = MASK
	_query.exclude = [vehicle.get_rid(), (who as CrewMember).gait.body.get_rid()] as Array[RID]
	var middle := round.get_center()
	_query.transform = Transform3D(Basis(Vector3.UP, yaw), at).translated_local(Vector3(middle.x, 0.925, middle.y))
	return vehicle.get_world_3d().direct_space_state.intersect_shape(_query, 1).is_empty() and _forks_at(_query.transform, _box.size).is_empty()


## Woran Fahrzeug und Last stoßen, wenn es so steht; was in known steht, zählt nicht mehr.
func _touches(yaw: float, known: Array = [], at := vehicle.position, slim := 0.0) -> Array:
	if vehicle is HandJack and _is_alone(yaw, at):
		return []
	var deep := _deep()
	# Von der Stirn bis hinter die Last.
	var high := LOOKS_TALL if cargo() else LOOKS
	var size := TALL if cargo() else 1.0
	var tip := _tip()
	var nose := BtModel.FRONT if vehicle is LongJack else -signf(deep) * 0.3
	_box.size = Vector3((BtModel.HALF * 2.0 if vehicle is LongJack else 0.84) - slim, size, maxf(absf(tip - nose) - slim, 0.04))
	_query.collision_mask = MASK
	_query.exclude = [vehicle.get_rid(), (who as CrewMember).gait.body.get_rid()] as Array[RID]
	var turned := Basis(Vector3.UP, yaw)
	_query.transform = Transform3D(turned, at + turned * Vector3(0, high, (tip + nose) * 0.5))
	var space := vehicle.get_world_3d().direct_space_state
	# Genug für ein dichtes Feld: Fiele das letzte weg, wäre es für ihn nicht da.
	var hits := space.intersect_shape(_query, MOST) + _forks_at(_query.transform, _box.size)
	var rump := hits.size()
	# Ab hier in der Liste: der Teil von ihm, der für sich zählt.
	var own := MOST * 9
	var inside: Array[Dictionary] = []
	if vehicle is HandJack:
		# Wer sie zieht, geht vor ihr und schwenkt mit. Findet sich so kein Weg, rückt man an der Ware vorbei, durch Geräte nie.
		_query.collision_mask = MASK if _tugs < 5 else MASK & ~Layers.GOODS
		if slim:
			# Zu Fuß rückt man vor Ware zur Seite, das hält das Gerät nicht auf.
			_query.collision_mask &= ~Layers.GOODS
		# Der Kasten reicht vom Gerät über die Deichsel bis dorthin, wohin er gerade nachrückt. Wo er noch ist, war schon frei.
		var seat := (vehicle as HandJack).stand()
		var reach := maxf(seat.length() - absf(nose), 0.0)
		_box.size = Vector3(maxf(0.44 - slim, 0.05), TALL, maxf(reach + 0.22 - slim, 0.05))
		_query.transform = Transform3D(turned, at) * Transform3D(Basis(Vector3.UP, atan2(seat.x, seat.z)), Vector3.UP * LOOKS_TALL).translated_local(Vector3(0, 0, absf(nose) + (reach + 0.22) / 2.0))
		# Auch über die Gabel eines BT, der gefahren wird, tritt sie nicht: Setzt der zurück, stünde sie sonst in ihm. Über eine
		# kurze oder abgestellte steigt sie, das Vorderrad aber nicht.
		var bar := maxf(reach - 0.22, 0.05)
		var along := _query.transform.translated_local(Vector3(0, 0, (bar - reach - 0.22) / 2.0))
		var pole := Vector3(maxf(0.3 - slim, 0.04), TALL, maxf(bar - slim, 0.04))
		var near := space.intersect_shape(_query, MOST) + _forks_at(_query.transform, _box.size, true)
		var touched := not near.is_empty()
		if touched and slim:
			# Deichsel und Person je für sich: Wo die Person etwas streift, schwenkte die Deichsel sonst unbemerkt mit hinein.
			_box.size = pole
			_query.transform = along
			near = space.intersect_shape(_query, MOST)
		var front := HandJackModel.footprint(vehicle.steer)
		near += _forks_at(Transform3D(turned, at + turned * Vector3(front.get_center().x, LOOKS, front.get_center().y)), Vector3(maxf(front.size.x - slim, 0.04), 1.0, maxf(front.size.y - slim, 0.04)))
		hits += near
		var lags := vehicle.seat
		if lags.distance_to(seat) > 0.1 and at.distance_to(vehicle.position) < 0.3:
			# Er rückt noch nach oder wechselt die Seite: Auch wo er gerade steht, muss Platz sein.
			_box.size = Vector3(maxf(0.44 - slim, 0.05), TALL, maxf(0.44 - slim, 0.05))
			_query.transform = Transform3D(turned, at + turned * (lags + Vector3.UP * LOOKS_TALL))
			hits += space.intersect_shape(_query, MOST)
		if slim and touched:
			_box.size = Vector3(maxf(0.44 - slim, 0.05), TALL, maxf(0.44 - slim, 0.05))
			_query.transform = Transform3D(turned, at + turned * (seat + Vector3.UP * LOOKS_TALL))
			own = hits.size()
			hits += space.intersect_shape(_query, MOST) + _forks_at(_query.transform, _box.size, true)
		if touched and not slim:
			# Streifen darf sie, was sie schon streift, aber nicht tiefer hinein.
			_query.transform = Transform3D(turned, at + turned * (seat + Vector3.UP * LOOKS))
			_box.size = Vector3(0.2, 1.0, 0.2)
			inside = space.intersect_shape(_query, MOST)
			# An Stützen und Wänden höchstens mit der Schulter.
			_box.size = Vector3(0.32, 1.0, 0.32)
			_query.collision_mask = Layers.WORLD
			inside += space.intersect_shape(_query, MOST)
	elif slim and vehicle is LongJack:
		# Rumpf für sich: Was über seiner Gabel steht, darf er deshalb noch nicht überfahren.
		_box.size.z = maxf(BtModel.BACK - BtModel.FRONT - slim, 0.04)
		_query.transform = Transform3D(turned, at + turned * Vector3(0, LOOKS, (BtModel.BACK + BtModel.FRONT) * 0.5))
		own = hits.size()
		hits += space.intersect_shape(_query, MOST)
	if slim:
		# Jede Form für sich, auch die eigenen: Wer die Person vor einer Ameise streift, darf deshalb noch nicht in die Ameise.
		# Und wessen Gerät etwas streift, der tritt nicht auch noch selbst hinein.
		return range(hits.size()).map(func(i: int) -> Array: return [hits[i].rid, hits[i].get("shape", -1), int(i >= rump) + int(i >= own)])
	var found := hits.map(func(hit: Dictionary) -> Variant: return hit.rid)
	found += inside.map(func(hit: Dictionary) -> Variant: return [hit.rid])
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
	_served = true
