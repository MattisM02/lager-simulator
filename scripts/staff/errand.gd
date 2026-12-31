class_name Errand
extends RefCounted
## Führt einen Auftrag aus, siehe Duty: geht hin, greift, trägt, steigt auf, fährt. Bricht er ab, räumt sie erst auf:
## Ware aus den Händen kommt zurück, vom Fahrzeug steigt sie ab.

const TAKE_SIDES: Array[Vector3] = [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]

var who: CrewMember
var drive: StaffDrive
## Dorthin schaut sie gerade.
var look := Vector3.INF

var _duty: Duty
## Der Schritt läuft schon.
var _begun := false
## Geht dieser Griff fließend in den nächsten über?
var _flows := false
## Sie ist auf dem Weg zu Fuß.
var _walks := false
var _left := 0.0
## Warum er enden soll, sobald aufgeräumt ist.
var _ending := &""
var _cancelled := false
## Woher die Ware in den Händen kam.
var _from: Pallet
var _climb := 0.0
var _climb_from := Transform3D.IDENTITY
var _climbs := 0
var _mounted := false
var _tries := 0
## So nah kam sie der Ware schon, und so lange geht es nicht weiter.
var _nearest := INF
var _stalls := 0.0
## Ab diesem Bild sieht er wieder nach, ob vor der Ware Platz ist.
var _looks_again := 0
## Stellen am Gerät, die er nicht erreicht hat: Beim nächsten Mal geht er an eine andere Seite.
var _shut: Array[Vector3] = []
var _mount_at := Vector3.INF
## Wie lange sie schon nicht vorankommt, seit wo und bei welchem Schritt.
var _stall := 0.0
var _stall_at := Vector3.ZERO
var _stall_mark := []
var _restarts := 0
## Wie lange sie beim Fahren schon in diesem Umkreis hin und her rangiert.
var _circles := 0.0
var _circles_at := Vector3.ZERO


## Wer neu ansetzen musste, für Prüfungen.
static var restarted: PackedStringArray = []


func _init(member: CrewMember) -> void:
	who = member
	drive = StaffDrive.new(member, member.lanes)


func is_busy() -> bool:
	return _duty != null


func rides() -> bool:
	return _mounted


func is_climbing() -> bool:
	return _climbs != 0


## Hände an einem freien Handgriff.
func reaches() -> bool:
	return _duty != null and _begun and not _walks and not _duty.step().is_empty() and _duty.step()[0] == Duty.Step.USE and _ending == &""


func haste() -> float:
	return who.pace() * who.skill * brisk()


## So viel flotter gehen Obstkisten von der Hand, siehe CREW_CRATE.
func brisk() -> float:
	return Balance.CREW_CRATE_EASY / Balance.CREW_CRATE if _is_at_fruit() else 1.0


## Greift oder stellt sie gerade Obst, eine Kiste nach der anderen?
func _is_at_fruit() -> bool:
	if _begun:
		return _flows
	var now := _duty.step() if _duty else []
	if now.is_empty() or _mounted:
		return false
	var good: StringName = now[3] if now[0] == Duty.Step.TAKE else who.grip.goods[0] if now[0] == Duty.Step.PUT and who.grip.goods else &""
	return good != &"" and not Goods.is_pack(good)


## Mitten im Griff schon dorthin drehen, wo es weitergeht: angehoben zur eigenen Palette, losgelassen zur nächsten Kiste.
func _turns_on() -> void:
	var next: Array = _duty.steps[_duty.at + 1] if _duty.at + 1 < _duty.steps.size() else []
	if next and next[0] in [Duty.Step.TAKE, Duty.Step.PUT] and is_instance_valid(next[1]) and who.grip.is_past(Balance.CREW_TURNS_ON):
		look = (next[1] as Pallet).global_position


func begin(duty: Duty) -> void:
	_duty = duty
	_ending = &""
	_cancelled = false
	_next()


## Aufhören, aber anständig: Der Handgriff und das Rangieren gehen zu Ende, die Ware kommt zurück, dann erst ist Schluss.
func cancel() -> void:
	if _duty == null:
		return
	_cancelled = true
	_try_cancel()


func _try_cancel() -> void:
	if _climbs != 0 or who.grip.is_busy() or drive.is_committed():
		return
	_cancelled = false
	if _ending == &"":
		_fail(Duty.REPLACED)


## Sofort aufhören, wenn es niemand sieht oder die Person geht.
func stop(reason: StringName) -> void:
	if _duty == null:
		return
	if who.grip.has_lost():
		who.grip.let_go()
	if _ending == &"":
		_ending = reason
	if drive.vehicle:
		_get_off_now()
	if who.grip.uses_hands():
		_return_goods()
	_finish(_ending)


func _finish(reason: StringName) -> void:
	_duty = null
	_begun = false
	_walks = false
	look = Vector3.INF
	who.wants = Vector3.INF
	who.gait.stop()
	who.end_duty(reason)


func _next() -> void:
	who.gait.docks = false
	_begun = false
	_flows = false
	_walks = false
	_tries = 0
	_nearest = INF
	_stalls = 0.0


func _done() -> void:
	_duty.at += 1
	_next()
	if _duty.at >= _duty.steps.size():
		if drive.vehicle and not _duty.stays:
			# Wer das Absteigen vergisst, bleibt nicht darauf sitzen.
			_duty.dismount()
		else:
			_finish(_ending if _ending else Duty.DONE)


## Geht etwas nicht, bringt sie ihre Ware zurück und steigt ab, dann erst endet der Auftrag.
func _fail(reason: StringName) -> void:
	_ending = reason
	_duty.at = _duty.steps.size()
	if who.grip.goods and is_instance_valid(_from):
		_duty.put(_from)
	if drive.vehicle and not _duty.stays:
		_duty.dismount()
	_next()
	if _duty.at >= _duty.steps.size():
		_leave_goods()
		_finish(reason)


## Kommt sie nicht voran, legt sie zurück, was sie hat, und fängt neu an. Hilft auch das nicht, hört sie ganz auf.
func watch(delta: float) -> void:
	var mark := [_duty, _duty.at, who.grip.goods.size()] if _duty else []
	# Wer gerade Platz macht, rangiert nicht vergeblich.
	_circles += 0.0 if drive.gives_way() else delta
	if mark != _stall_mark or not _duty or not _duty.step() or _duty.step()[0] != Duty.Step.DRIVE \
			or who.position.distance_to(_circles_at) > Balance.CREW_CIRCLES.within:
		_circles = 0.0
		_circles_at = who.position
	if _duty == null or who.position.distance_to(_stall_at) > 0.6 or mark != _stall_mark:
		if _stall_mark and mark and who.position.distance_to(_stall_at) > 5.0:
			_restarts = 0
		_stall = 0.0
		_stall_at = who.position
		_stall_mark = mark
		return
	# Wer vor jemandem wartet, der packt, klemmt nicht. Das endet von selbst, spätestens nach Balance.CREW_DRIVE.packs.
	if drive.is_patient():
		return
	_stall += delta
	if _stall < Balance.CREW_STALLS:
		return
	restart()


## Fährt und kommt doch nicht vom Fleck, weil ihm einer entgegenkommt.
func circles() -> bool:
	return _duty != null and _circles > Balance.CREW_CIRCLES.after


## Er hat einem anderen Platz gemacht. Die Zeit zählt nicht als vergeblich.
func starts_over() -> void:
	_stalls = 0.0
	_nearest = INF
	_stall = 0.0


## Vor dieser Palette wartet er, bis Platz wird, sonst unendlich.
func lacks_room() -> Vector3:
	return look if not _walks and _duty != null and Engine.get_physics_frames() < _looks_again else Vector3.INF


func stalled() -> float:
	return _stall if _duty else 0.0


## Bricht sauber ab: Was sie in den Händen hat, kommt zurück. Danach macht sie erst einmal Platz, siehe Picking.
func restart() -> void:
	if _duty == null:
		return
	_stall = 0.0
	_restarts += 1
	if _duty.step() and _duty.step()[0] == Duty.Step.MOUNT and _mount_at.is_finite():
		_shut.append(_mount_at)
	restarted.append("%s %s %s %s" % [who.nickname, _duty.kind, _duty.step().slice(0, 1), who.position.snappedf(0.1)])
	if _restarts > 2:
		# Auch der Weg zurück zur Ware ist zu: Dann stellt sie sie hier ab.
		_restarts = 0
		_from = null
	if drive.vehicle and _mounted and not drive.is_idle():
		drive.result = Duty.NO_WAY
	else:
		_fail(Duty.NO_WAY)


func step(delta: float) -> void:
	if _duty == null:
		if _mounted and is_instance_valid(drive.vehicle):
			drive.step(delta)
		return
	if _climbs != 0:
		_do_climb(delta)
		return
	if _cancelled:
		_try_cancel()
		if _duty == null:
			return
	if not _mounted and drive.vehicle is HandJack and not drive.vehicle.is_physics_processing() and not (drive.vehicle as HandJack).is_upright():
		# Losgelassen richtet sich die Deichsel auf.
		drive.vehicle._animate(delta)
	var now := _duty.step()
	if now.is_empty():
		_finish(_ending if _ending else Duty.DONE)
		return
	match now[0]:
		Duty.Step.GO:
			_do_go(now[1], now[2])
		Duty.Step.TAKE, Duty.Step.PUT:
			_do_crates(now, delta)
		Duty.Step.WAIT:
			_left = _left - delta if _begun else float(now[1])
			_begun = true
			if _left <= 0.0:
				_done()
		Duty.Step.USE:
			_do_use(now, delta)
		Duty.Step.MOUNT:
			_do_mount(now[1])
		Duty.Step.DISMOUNT:
			_do_dismount()
		_:
			_do_drive(now, delta)
	if _mounted and drive.vehicle and (now[0] in [Duty.Step.WAIT, Duty.Step.GO, Duty.Step.MOUNT]):
		drive.step(delta)


# --- Zu Fuß -------------------------------------------------------------------------------------


## Geht dorthin; true, sobald sie da ist. near: so weit weg darf sie am Ende stehen, sonst geht es nicht.
func _walk(to: Vector3, near := 0.7) -> bool:
	if not _walks:
		_walks = true
		who.gait.docks = near < 0.7 or not _duty.step().is_empty() and _duty.step()[0] != Duty.Step.GO
		who.wants = to
		return false
	if who.wants.is_finite() or not who.gait.is_there():
		return false
	if Vector2(who.position.x - to.x, who.position.z - to.z).length() > near:
		_tries += 1
		if _tries >= Balance.CREW_TRIES:
			_give_up(Duty.NO_WAY)
			return false
		who.wants = to
		return false
	return true


func _give_up(reason: StringName) -> void:
	if _ending:
		# Schon beim Aufräumen: Dann bleibt es eben hier.
		_leave_goods()
		_finish(_ending)
	else:
		_fail(reason)


func _do_go(to: Vector3, at: Vector3) -> void:
	if _mounted:
		_climb_down()
		return
	look = at
	if _walk(to):
		_done()


func _do_crates(now: Array, delta: float) -> void:
	var pallet: Pallet = now[1] if is_instance_valid(now[1]) else null
	if pallet == null or not pallet.is_inside_tree():
		if _ending:
			_give_up(_ending)
		else:
			_fail(Duty.NO_GOODS)
		return
	if _mounted:
		_climb_down()
		return
	var takes: bool = now[0] == Duty.Step.TAKE
	if _begun:
		if who.grip.has_lost():
			who.grip.let_go()
			_fail(Duty.NO_GOODS)
		elif not who.grip.is_busy():
			if takes and who.grip.goods.is_empty():
				_fail(Duty.NO_GOODS)
			else:
				_done()
		elif _flows:
			_turns_on()
		return
	if not takes and who.grip.goods.is_empty() and not who.grip.is_busy():
		# Beim Absetzen abgebrochen: Es stand schon, zurückzulegen ist nichts mehr.
		_done()
		return
	look = pallet.global_position
	if who.position.distance_to(look) < _nearest - 0.3:
		_nearest = who.position.distance_to(look)
		_stalls = 0.0
	_stalls += delta
	if _stalls > Balance.CREW_GIVES_UP:
		# Sie kommt nicht heran: Platz und Ware gehören wieder den Kollegen.
		_give_up(Duty.NO_WAY)
		return
	if not _walks:
		_from = pallet if takes else _from
		if Engine.get_physics_frames() < _looks_again:
			return
		var spot := stand_beside(pallet)
		if not spot.is_finite():
			# Davor steht gerade ein Kollege oder sein Gerät, der ist gleich fertig. Wegfahren und neu planen dauert viel länger.
			_looks_again = Engine.get_physics_frames() + 15
			if _stalls > Balance.CREW_WAITS_BESIDE:
				_give_up(Duty.NO_WAY)
			return
		_walk(spot, 0.45)
		return
	if not _walk(who.wants if who.wants.is_finite() else _goal(pallet), 0.45) or not _faces(look):
		return
	_flows = _is_at_fruit()
	_begun = who.grip.take(pallet, now[2], now[3]) if takes else who.grip.put(pallet, now[2])
	if not _begun:
		if _ending:
			_give_up(_ending)
		else:
			_fail(Duty.NO_GOODS if takes else Duty.NO_SPACE)


## Wohin sie gerade wollte: Steht sie nah genug, ist es dort, wo sie ist.
func _goal(pallet: Pallet) -> Vector3:
	var local := pallet.to_local(who.global_position).abs()
	var off := Vector2(maxf(local.x - Pallet.SIZE.x / 2, 0.0), maxf(local.z - Pallet.SIZE.z / 2, 0.0)).length()
	return who.position if off < Balance.CREW_BESIDE + 0.4 else stand_beside(pallet)


func _faces(at: Vector3) -> bool:
	return absf(angle_difference(who.gait.yaw, atan2(who.position.x - at.x, who.position.z - at.z))) < (Balance.CREW_LEANS_IN if _is_at_fruit() else 0.35)


## Der nächste freie Platz an einer Palette, unendlich, wenn keiner frei ist.
func stand_beside(pallet: Pallet) -> Vector3:
	var best := Vector3.INF
	var least := INF
	for side in TAKE_SIDES:
		var out := absf(side.x) * Pallet.SIZE.x / 2 + absf(side.z) * Pallet.SIZE.z / 2 + Balance.CREW_BESIDE
		var at := pallet.global_transform * (side * out)
		at.y = Hall.ground_at(at)
		if not _is_open(at, pallet):
			continue
		var far := at.distance_to(who.position)
		if far < least:
			least = far
			best = at
	return best


func _is_open(at: Vector3, pallet: Pallet) -> bool:
	# Im Regal steht zwischen den Paletten niemand, nur davor.
	if pallet.rack:
		var inside := pallet.rack.to_local(at).abs()
		if inside.z < pallet.rack.depth() / 2 + 0.1:
			return false
		# Rücken an Rücken bleibt hinter einem Regal nur ein Spalt: Dort kommt niemand hin, ohne durch das Regal zu steigen.
		if who.gait.is_between_racks(at):
			return false
	var spot := Surroundings.flat(at)
	if not fits(at, pallet):
		return false
	for walker in who.around.walkers:
		if walker.thing != who and walker.at.distance_to(spot) < Balance.CREW_BODY * 2.0:
			return false
	var query := PhysicsPointQueryParameters3D.new()
	query.position = at + Vector3.UP * 0.9
	query.collision_mask = Layers.WORLD
	return who.get_world_3d().direct_space_state.intersect_point(query, 1).is_empty()


## Passt man dort hin? Es gilt derselbe Abstand wie im Gehen, auch der größere zu allem, was fährt: Sonst käme man nie an
## und liefe endlos davor herum.
func fits(at: Vector3, except: Node3D = null) -> bool:
	var spot := Surroundings.flat(at)
	return not who.around.blocks.any(func(block: Surroundings.Block) -> bool:
		return block.thing != except and block.gap(spot) < Balance.CREW_ROOM + (Balance.CREW_CLEARANCE if block.drives else 0.0))


func _do_use(now: Array, delta: float) -> void:
	var point: Node3D = now[1] if is_instance_valid(now[1]) else null
	if point == null:
		_fail(Duty.NO_GEAR)
		return
	if _mounted:
		_climb_down()
		return
	look = point.global_position
	if not _begun:
		var away := point.global_basis.z
		away.y = 0.0
		if _walk(Vector3(point.global_position.x, who.position.y, point.global_position.z) + away.normalized() * 0.55, 0.6) and _faces(look):
			_begun = true
			_walks = false
			_left = now[2]
		return
	_left -= delta
	var at := who.to_local(point.global_position)
	who.reach_for(HoldPose.hands(HoldPose.REACH, AABB(at - Vector3(0.12, 0.05, 0.03), Vector3(0.24, 0.1, 0.06))), clampf(1.0 - at.y / Balance.STOOP_FROM, 0.0, 1.0) * Balance.STOOP_MOST)
	if _left <= 0.0:
		if (now[3] as Callable).is_valid():
			(now[3] as Callable).call()
		_done()


# --- Fahrzeug -----------------------------------------------------------------------------------


func _is_shut(at: Vector3) -> bool:
	return _shut.any(func(spot: Vector3) -> bool: return Surroundings.flat(spot).distance_to(Surroundings.flat(at)) < 0.4)


## Wo man neben dem Fahrzeug steht, der nächste freie Platz.
func _beside(vehicle: Vehicle) -> Vector3:
	var best := Vector3.INF
	var least := INF
	var seat := vehicle.seat
	if vehicle is HandJack:
		# Nicht, wo zuletzt jemand stand: Das kann im Regal gewesen sein, und dann käme keiner mehr an die Deichsel.
		seat = (vehicle as HandJack).stand()
		var at := vehicle.to_global(seat)
		at.y = Hall.ground_at(at)
		if not _is_shut(at) and who.grid.is_free(at) and fits(at, vehicle):
			return at
	for offset: Vector3 in [Vector3(-1.05, 0, 0), Vector3(1.05, 0, 0), Vector3(0, 0, 1.9), Vector3(0, 0, -1.9)]:
		var at := vehicle.global_transform * (offset + Vector3(seat.x, 0, seat.z) * 0.6)
		at.y = Hall.ground_at(at)
		if not fits(at) or not who.grid.is_free(at) or _is_shut(at):
			continue
		if at.distance_to(who.position) < least:
			least = at.distance_to(who.position)
			best = at
	return best


func _do_mount(target: Variant) -> void:
	var vehicle: Vehicle = target if is_instance_valid(target) else null
	if _mounted and drive.vehicle == vehicle:
		_done()
		return
	if is_instance_valid(drive.vehicle) and drive.vehicle != vehicle:
		# Erst vom alten herunter.
		if _mounted:
			_climb_down()
		else:
			drive.leave()
		return
	if vehicle == null or not vehicle.is_inside_tree() or vehicle.driver or vehicle.worker and vehicle.worker != who:
		_fail(Duty.NO_GEAR)
		return
	if vehicle.worker == null:
		# Gleich vergeben, damit nicht zwei zum selben laufen.
		vehicle.worker = who
		drive.vehicle = vehicle
	look = vehicle.global_position
	var spot := _beside(vehicle) if not _walks else Vector3.INF
	if not _walks and not spot.is_finite():
		_shut.clear()
		_fail(Duty.NO_WAY)
		return
	if spot.is_finite():
		_mount_at = spot
	if _walk(spot if not _walks else (who.wants if who.wants.is_finite() else who.position), 0.8):
		drive.board(vehicle)
		if vehicle is HandJack:
			_mounted = true
			_done_mounting()
			return
		_climb = 0.0
		_climbs = 1
		_climb_from = who.global_transform
		who.gait.body.collision_layer = 0


func _do_dismount() -> void:
	if _mounted:
		_climb_down()
		return
	if drive.vehicle:
		drive.leave()
	_done()


## Steigt ab, das Fahrzeug bleibt ihres: Nach dem Packen fährt sie damit weiter.
func _climb_down() -> void:
	if absf(drive.vehicle.speed) > 0.05:
		drive.step(who.get_process_delta_time())
		return
	var spot := _beside(drive.vehicle) if not drive.vehicle is HandJack else who.global_position
	if not spot.is_finite():
		return
	_mounted = false
	if drive.vehicle is HandJack:
		if _is_walled_off(drive.vehicle):
			who.global_position = who.lanes.free_spot(drive.vehicle.global_position)
		# Sie steht schon am Boden und lässt nur los.
		who.global_position.y = Hall.ground_at(who.global_position)
		(drive.vehicle as HandJack).let_go()
		who.gait.body.collision_layer = Layers.STAFF
		who.gait.stop()
		return
	_climb = 0.0
	_climbs = -1
	_climb_from = Transform3D(Basis(Vector3.UP, who.gait.yaw), spot)


## Steht eine Wand zwischen ihr und dem Gerät?
func _is_walled_off(vehicle: Vehicle) -> bool:
	var up := Vector3.UP * 0.9
	var ray := PhysicsRayQueryParameters3D.create(vehicle.global_position + up, who.global_position + up, Layers.WORLD)
	return not who.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _done_mounting() -> void:
	_shut.clear()
	if _duty.step() and _duty.step()[0] == Duty.Step.MOUNT:
		_done()


func _do_climb(delta: float) -> void:
	var vehicle := drive.vehicle
	if not is_instance_valid(vehicle):
		_climbs = 0
		who.gait.body.collision_layer = Layers.STAFF
		_fail(Duty.NO_GEAR)
		return
	_climb += delta / Balance.CREW_CLIMB
	var seat := vehicle.body.global_transform * Transform3D(Basis(Vector3.UP, vehicle.seat_turn), vehicle.seat)
	var way := smoothstep(0.0, 1.0, _climb if _climbs > 0 else 1.0 - _climb)
	var at := _climb_from.origin.lerp(seat.origin, way)
	at.y += sin(way * PI) * 0.12
	who.global_position = at
	who.gait.yaw = lerp_angle(_climb_from.basis.get_euler().y, seat.basis.get_euler().y, way)
	if _climb < 1.0:
		return
	_mounted = _climbs > 0
	_climbs = 0
	if _mounted:
		_done_mounting()
	else:
		who.gait.body.collision_layer = Layers.STAFF
		who.gait.stop()


func _do_drive(now: Array, delta: float) -> void:
	if not is_instance_valid(drive.vehicle):
		drive.vehicle = null
		_mounted = false
		_fail(Duty.NO_GEAR)
		return
	if not _mounted:
		# Zurück aufs eigene Gerät.
		_do_mount(drive.vehicle)
		return
	if not _begun:
		if not who.lanes.is_usable():
			return
		_begun = true
		match now[0]:
			Duty.Step.DRIVE:
				drive.drive(now[1], now[2])
			Duty.Step.LIFT:
				drive.lift(now[1])
			Duty.Step.GRAB:
				if not is_instance_valid(now[1]):
					_fail(Duty.NO_GOODS)
					return
				var next: Array = _duty.steps[_duty.at + 1] if _duty.at + 1 < _duty.steps.size() else []
				drive.grab(now[1], not next.is_empty() and next[0] == Duty.Step.GRAB)
			Duty.Step.DROP:
				if not is_instance_valid(now[1]):
					_fail(Duty.NO_SPACE)
					return
				drive.drop((now[1] as Store).slot_transform(now[2]), {"rack": now[1], "index": now[2]})
			Duty.Step.SET_DOWN:
				drive.drop(now[1])
	drive.step(delta)
	if drive.result == Duty.DONE:
		_done()
	elif drive.result:
		_fail(drive.result)


# --- Aufräumen ----------------------------------------------------------------------------------


func _get_off_now() -> void:
	var vehicle := drive.vehicle
	if (_mounted or _climbs != 0) and is_instance_valid(vehicle):
		var spot := _beside(vehicle)
		who.position = spot if spot.is_finite() else Vector3(vehicle.position.x, 0, vehicle.position.z)
	_mounted = false
	_climbs = 0
	who.gait.body.collision_layer = Layers.STAFF
	drive.leave()


func _return_goods() -> void:
	if who.grip.goods and is_instance_valid(_from) and _from.is_inside_tree():
		_from.add_crates(who.grip.goods[0], who.grip.goods.size())
		who.grip.goods.clear()
	_leave_goods()


## Kein Platz mehr dafür: Dann liegt sie als einzelne Kiste neben ihr, verloren geht nichts.
func _leave_goods() -> void:
	if who.grip.goods and who.is_inside_tree():
		who.lost_goods.emit(who.grip.goods.duplicate(), who.global_position)
	who.grip.let_go()
