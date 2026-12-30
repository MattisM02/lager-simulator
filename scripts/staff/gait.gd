class_name Gait
extends RefCounted
## Wie eine Arbeitskraft geht: dem Weg nach in weichen Bögen, vorausschauend um alles herum, was steht oder kommt, und nie
## hindurch. Der Körper stößt wirklich an, siehe _push(). Werte in Balance unter „Personal“.

## So oft je Sekunde wählt jemand neu, wohin er ausweicht; wenn es eng wird, öfter.
const LOOKS := 6.0
const LOOKS_URGENT := 20.0
## So weit voraus (Sekunden) prüft er.
const AHEAD: Array[float] = [0.2, 0.5, 0.9, 1.4]
## Abweichungen von der Wunschrichtung (rad), rechts ist negativ: Man geht rechts aneinander vorbei.
const TURNS: Array[float] = [0.0, -0.35, 0.35, -0.75, 0.75, -1.25, 1.25, -1.9, 1.9, PI]
## Ist er so lange kaum vorangekommen, braucht er einen anderen Weg.
const PATIENCE := 1.6

## So viel flotter dreht sie sich gerade als gewöhnlich.
var brisk := 1.0
var who: Node3D
var yaw := 0.0
var speed := 0.0
## Noch zu gehen. Leer: angekommen.
var way := PackedVector3Array()
var body := AnimatableBody3D.new()
## So oft fand er schon keinen Durchgang; Crew sucht dann einen neuen Weg.
var blocked := 0
var wants_way := false
## Will ganz nah an etwas heran, um zuzugreifen: Das letzte Stück geht er geradewegs, der Körper stößt trotzdem an.
var docks := false
var _docking := false
var _steps_in := false
const DOCK := 1.3
## Steht er in einem Regal oder im Spalt dahinter: das Regal, die Stelle davor, und wann er wieder nachsieht.
var _caught: Rack = null
var _column := 0
var _outlet := Vector3.INF
var _looks_in := 0.0

var _velocity := Vector2.ZERO
var _choice := Vector2.ZERO
var _clock := randf() / LOOKS
var _spin := 0.0
var _best := INF
var _since := 0.0
var _threat := false
var _motion := PhysicsTestMotionParameters3D.new()
var _result := PhysicsTestMotionResult3D.new()


func _init(owner: Node3D) -> void:
	who = owner
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = Balance.CREW_BODY
	capsule.height = 1.55
	shape.shape = capsule
	shape.position.y = 0.95
	body.add_child(shape)
	body.collision_layer = Layers.STAFF
	body.collision_mask = Layers.SOLID | Layers.PLAYER | Layers.STAFF
	body.sync_to_physics = false
	who.add_child(body)
	_motion.margin = 0.02
	_motion.max_collisions = 4


func moves() -> Vector3:
	return Vector3(_velocity.x, 0, _velocity.y)


func is_there() -> bool:
	return way.is_empty()


## So schnell dreht er sich gerade (rad/s).
func spin() -> float:
	return _spin


## Neuer Weg. Der erste Punkt ist der eigene Platz.
func go(path: PackedVector3Array) -> void:
	way = path.duplicate()
	if way.size() > 1:
		way.remove_at(0)
	_best = INF
	_since = 0.0
	wants_way = false
	blocked = 0


## Anderer Weg zum selben Ziel, weil einer versperrt war.
func reroute(path: PackedVector3Array) -> void:
	var tries := blocked
	go(path)
	blocked = tries


## Bleibt freiwillig stehen: Das zählt nicht als versperrter Weg.
func waits() -> void:
	_since = 0.0
	blocked = 0


func stop() -> void:
	way.clear()
	# Danach steigt er vielleicht auf und läuft erst viel später weiter: dann neu nachsehen.
	_looks_in = 0.0
	_outlet = Vector3.INF
	wants_way = false


func left_to_go() -> float:
	var result := 0.0
	var at := who.position
	for point in way:
		result += at.distance_to(point)
		at = point
	return result


## Ein Bild weiter. pace: gewünschtes Tempo; faces: dorthin schaut er im Stehen, unendlich heißt egal.
func step(delta: float, pace: float, faces: Vector3, around: Surroundings, grid: WalkGrid) -> void:
	if _steps_out(delta):
		return
	var here := Surroundings.flat(who.position)
	var wish := _wish(here, pace)
	_clock -= delta
	if _clock <= 0.0:
		_choice = _choose(here, wish, around, grid)
		_clock = 1.0 / (LOOKS_URGENT if _threat else LOOKS)
	elif _docking and way.size() == 1:
		_choice = wish
	elif not _threat and _choice.length_squared() > 0.0001 and wish.length_squared() > 0.0001:
		# Zwischen zwei Entscheidungen folgt die Richtung schon dem Bogen des Wegs.
		_choice = _choice.lerp(wish.rotated(clampf(wish.angle_to(_choice), -1.2, 1.2)).limit_length(_choice.length()), minf(6.0 * delta, 1.0))
	var goal := _choice
	# Vorwärts gehen heißt, erst hinschauen. Nur zum Ausweichen tritt man auch zur Seite oder zurück.
	var off := 0.0
	if goal.length() > 0.05:
		off = absf(angle_difference(yaw, atan2(-goal.x, -goal.y)))
	# Die letzten Schritte bis zum Griff schaut er schon auf die Ware und tritt nur noch heran.
	_steps_in = _docking and not _threat and way.size() == 1 and here.distance_to(Surroundings.flat(way[0])) < 0.5
	if not _threat and not _steps_in:
		goal *= clampf(1.35 - off / 1.4, 0.0, 1.0)
	_velocity = _velocity.move_toward(goal, (Balance.CREW_DODGE_START if _threat else Balance.CREW_START) * delta)
	_turn(delta, faces, off)
	var before := who.position
	if _velocity.length_squared() > 0.0001:
		_push(_velocity * delta)
	var made := Surroundings.flat(who.position - before)
	speed = made.length() / maxf(delta, 0.0001)
	if _velocity.length() > 0.05 and speed < _velocity.length() * 0.5:
		_velocity = _velocity.lerp(made / maxf(delta, 0.0001), minf(12.0 * delta, 1.0))
	_watch(delta)


## Beim Rangieren gerät man an der Deichsel schon einmal in ein leeres Fach. Von dort geht es immer heraus auf den Gang,
## geradewegs und sichtbar, nur nie weiter hinein.
func _steps_out(delta: float) -> bool:
	_looks_in -= delta
	if _looks_in <= 0.0:
		_looks_in = 0.25
		var was_in := _outlet.is_finite()
		_find_outlet()
		if was_in and not _outlet.is_finite():
			_plan_anew()
	if not _outlet.is_finite() or not is_instance_valid(_caught):
		return false
	var to := Surroundings.flat(_outlet - who.position)
	if to.length() < 0.08:
		_outlet = Vector3.INF
		_velocity = Vector2.ZERO
		_plan_anew()
		return false
	# Im Spalt erst bis vor das Fach, dann gerade hindurch.
	var inside := _caught.to_local(who.global_position)
	var beside := _caught.to_local(_outlet).x - inside.x
	if absf(inside.z) > _caught.depth() / 2 and absf(beside) > 0.06 and signf(inside.z) != signf(_caught.to_local(_outlet).z):
		to = Surroundings.flat(_caught.global_basis.x * beside)
	_choice = Vector2.ZERO
	_velocity = _velocity.move_toward(to.normalized() * minf(Balance.CREW_WALK * 0.6, to.length() * 4.0), Balance.CREW_START * delta)
	var before := who.position
	# Nur für diesen einen Schritt: Danach stößt er wieder an alles an, was auch immer mit dem Regal geschieht.
	_motion.exclude_bodies = [_caught.get_rid()]
	if is_instance_valid(_caught.slots[_column]):
		_motion.exclude_bodies = [_caught.get_rid(), _caught.slots[_column].get_rid()]
	_push(_velocity * delta)
	_motion.exclude_bodies = []
	speed = Surroundings.flat(who.position - before).length() / maxf(delta, 0.0001)
	_turn(delta, Vector3.INF, 0.0)
	return true


## Der alte Weg begann im Regal und führte gleich wieder hinein: Von draußen sucht er einen neuen zum selben Ziel.
func _plan_anew() -> void:
	if way:
		who.set("wants", way[-1])
		way.clear()


## Durch ein leeres Fach hinaus, nie in den Spalt zum Regal dahinter. Ist keines leer, durch das mit der wenigsten Ware.
func _find_outlet() -> void:
	_outlet = Vector3.INF
	var gap := is_between_racks(who.position)
	var least := INF
	for rack: Rack in who.get_tree().get_nodes_in_group("racks"):
		var inside := rack.to_local(who.global_position)
		if absf(inside.x) > Store.LENGTH / 2 or absf(inside.z) > rack.depth() / 2 + (GAP if gap else 0.0):
			continue
		for column in Store.PER_LEVEL:
			var goods := 0.0 if rack.slots[column] == null else 100.0 + rack.slots[column].crates.size()
			var x := rack.to_local(rack.slot_transform(column).origin).x
			for side: float in [-1.0, 1.0]:
				var at := rack.to_global(Vector3(x, 0, side * (rack.depth() / 2 + Balance.CREW_BODY + 0.1)))
				at.y = who.global_position.y
				var far := at.distance_to(who.global_position) + goods
				if far < least and not is_between_racks(at):
					least = far
					_caught = rack
					_column = column
					_outlet = at


const GAP := 0.7


## Rücken an Rücken: hinter dem einen Regal und schon fast im nächsten.
func is_between_racks(at: Vector3) -> bool:
	var sides := {}
	for rack: Rack in who.get_tree().get_nodes_in_group("racks"):
		var local := rack.to_local(at)
		if absf(local.x) < Store.LENGTH / 2 and absf(local.z) > rack.depth() / 2 and absf(local.z) < rack.depth() / 2 + GAP:
			sides[signf((rack.global_basis.z * local.z).dot(rack.global_basis.z.abs()))] = true
	return sides.size() > 1


## Wohin es ohne Hindernisse ginge.
func _wish(here: Vector2, pace: float) -> Vector2:
	while way.size() > 1 and here.distance_to(Surroundings.flat(way[0])) < Balance.CREW_CORNER:
		way.remove_at(0)
		_best = INF
	if way.is_empty():
		return Vector2.ZERO
	var to := Surroundings.flat(way[0]) - here
	var far := to.length()
	if way.size() == 1:
		if far < (0.07 if docks else 0.04):
			way.clear()
			return Vector2.ZERO
		# Vor dem Ziel wird er langsamer und bleibt weich stehen.
		pace = minf(pace, maxf(sqrt(2.0 * 1.6 * far), 0.12))
	return to / maxf(far, 0.001) * pace


## Probiert Richtungen und Tempi durch und nimmt die beste: möglichst dorthin, wo es hingehen soll, ohne in den nächsten
## Augenblicken jemandem zu nahe zu kommen.
func _choose(here: Vector2, wish: Vector2, around: Surroundings, grid: WalkGrid) -> Vector2:
	var near: Array[Surroundings.Block] = []
	var others: Array[Surroundings.Walker] = []
	_threat = false
	_docking = false
	for block in around.blocks:
		var gap := block.gap(here)
		if gap < 1.0 or block.drives and gap < Balance.CREW_SEES:
			near.append(block)
			if (block.drives or block.spin != 0.0) and _comes(block, here):
				_threat = true
	for walker in around.walkers:
		if walker.thing != who and walker.at.distance_to(here) < 2.6 + walker.moves.length() * 0.6:
			others.append(walker)
	if near.is_empty() and others.is_empty():
		return wish
	if docks and not _threat and way.size() == 1 and here.distance_to(Surroundings.flat(way[0])) < DOCK \
			and not others.any(func(walker: Surroundings.Walker) -> bool: return walker.at.distance_to(here) < 0.8):
		_docking = true
		return wish
	var moving := wish.length() > 0.05
	if not moving and not _threat:
		return _make_room(here, others)
	var along := wish.normalized()
	if not moving:
		for block in near:
			if block.drives or block.spin != 0.0:
				along = (here - block.middle).normalized()
	var paces: Array[float] = [wish.length(), wish.length() * 0.45]
	if _threat:
		paces = [Balance.CREW_DODGE, 1.2]
	var best := Vector2.ZERO
	var least := _cost(here, Vector2.ZERO, near, others, grid) + (1.1 if moving else 0.0)
	for turn in TURNS:
		for pace in paces:
			var move := along.rotated(-turn) * pace
			var cost := absf(turn) * (0.55 if moving else 0.1) + (0.02 if turn > 0.0 else 0.0) + (0.0 if pace == paces[0] else 0.3)
			# Nicht hin und her: Was er gerade tut, hat Vorrang.
			cost += 0.25 * minf((move - _choice).length(), 2.0)
			if cost < least:
				cost += _cost(here, move, near, others, grid)
			if cost < least:
				least = cost
				best = move
	return best


## Wer steht, rückt nur, wenn jemand auf ihn zukommt, auch eine geworfene Kiste.
func _make_room(here: Vector2, others: Array[Surroundings.Walker]) -> Vector2:
	var push := Vector2.ZERO
	for walker in others:
		var gap := here - walker.at
		# Was geflogen kommt, sieht man früher kommen: Sonst ist es da, bevor er das nächste Mal hinsieht.
		var early := maxf(walker.moves.length() - 2.0, 0.0) * 0.3
		if walker.moves.length() > 0.2 and gap.length() < walker.radius + Balance.CREW_BODY + 0.35 + early and gap.dot(walker.moves) > 0.0:
			push += gap.normalized() * 0.8
	return push.limit_length(0.8)


func _cost(here: Vector2, move: Vector2, near: Array[Surroundings.Block], others: Array[Surroundings.Walker], grid: WalkGrid) -> float:
	var result := 0.0
	const ROOM := Balance.CREW_BODY + 0.05
	for block in near:
		var wide := ROOM + (Balance.CREW_CLEARANCE if block.drives else 0.0)
		var now := block.gap(here)
		for t in AHEAD:
			var gap := block.gap(here + move * t, t)
			# Wer schon dicht dran steht, darf weg, aber nicht näher heran.
			if gap < minf(wide, now - 0.02):
				result += (6.0 if gap < ROOM else 2.0) * (1.6 - t)
				break
	for walker in others:
		var wide := walker.radius + Balance.CREW_BODY + 0.06
		var now := walker.at.distance_to(here)
		for t in AHEAD:
			var gap := (walker.at + walker.moves * t).distance_to(here + move * t)
			if gap < minf(wide + 0.2, now - 0.02):
				result += (4.0 if gap < wide else 1.0) * (1.6 - t)
				break
	if move != Vector2.ZERO:
		var next := here + move * 0.35
		if grid.is_free(Vector3(here.x, 0, here.y)) and not grid.is_free(Vector3(next.x, 0, next.y)):
			result += 1.5
	return result


## Fährt es gleich hierher?
func _comes(block: Surroundings.Block, here: Vector2) -> bool:
	for t in AHEAD:
		if block.gap(here, t) < Balance.CREW_BODY + Balance.CREW_CLEARANCE:
			return true
	return false


## Dreht den Körper zur Laufrichtung oder im Stehen zum Ziel, mit Anlauf und nie schneller, als Füße mitkommen.
func _turn(delta: float, faces: Vector3, off: float) -> void:
	var goal := yaw
	if _choice.length() > 0.1 and not _steps_in and not (_threat and off > 1.2):
		goal = atan2(-_choice.x, -_choice.y)
	elif faces.is_finite() and Surroundings.flat(faces - who.position).length() > 0.05:
		goal = atan2(who.position.x - faces.x, who.position.z - faces.z)
	var most := minf(Balance.CREW_TURN * brisk, Balance.CREW_TURN_MOST)
	var wanted := clampf(angle_difference(yaw, goal) * 6.0 * brisk, -most, most)
	_spin = move_toward(_spin, wanted, 22.0 * brisk * delta)
	yaw = wrapf(yaw + _spin * delta, -PI, PI)


## Schiebt den Körper weiter, an allem Festen entlang. Steckt etwas in ihm, etwa ein Fahrzeug, drückt es ihn heraus.
func _push(way_now: Vector2) -> void:
	var left := Vector3(way_now.x, 0, way_now.y)
	for i in 3:
		_motion.from = Transform3D(Basis.IDENTITY, who.global_position)
		_motion.motion = left
		var hit := PhysicsServer3D.body_test_motion(body.get_rid(), _motion, _result)
		var made := _result.get_travel()
		made.y = 0.0
		who.global_position += made
		if not hit:
			break
		var normal := _result.get_collision_normal(0)
		normal.y = 0.0
		left = _result.get_remainder()
		left.y = 0.0
		if normal.length_squared() < 0.01 or left.length_squared() < 0.0000001:
			break
		left = left.slide(normal.normalized())


## Kommt er dem nächsten Punkt nicht näher, bittet er um einen anderen Weg.
func _watch(delta: float) -> void:
	if way.is_empty():
		return
	var far := Surroundings.flat(way[0] - who.position).length()
	if far < _best - 0.15:
		_best = far
		_since = 0.0
		return
	_since += delta
	if _since > PATIENCE:
		_since = 0.0
		_best = INF
		blocked += 1
		wants_way = true
