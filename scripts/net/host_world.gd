class_name HostWorld
extends Node
## Der Gastgeber führt die Welt. Mehrmals je Sekunde sieht er nach, was sich geändert hat, und schickt nur das.
## Er braucht dafür keine Meldungen aus dem Spiel: Beobachtet werden die Gruppen (stores, vehicles, pallets, lying) und
## ein paar Zahlen aus Game. Neues in diesen Gruppen kommt darum ohne Zutun bei den Gästen an.
## Wünsche der Gäste führt er nach Prüfung mit deren Figur (RemotePlayer) aus.

## Nur ankommen, nicht gezeigt: kleiner als das ist keine Bewegung.
const STILL := 0.01

var people := {}

var _net: NetSession
var _game: Game
## Art -> Nummer -> letzter Stand, der hinausging.
var _last := {&"stores": {}, &"vehicles": {}, &"pallets": {}, &"lying": {}, &"people": {}, &"game": {}}
var _nodes := {}
var _next := 1
var _guests := {}
var _world_wait := 0.0
var _move_wait := 0.0
var _slow_wait := 0.0
var _slow := {}


func _init(net: NetSession, game: Game) -> void:
	name = "HostWorld"
	_net = net
	_game = game
	process_mode = PROCESS_MODE_ALWAYS


func _ready() -> void:
	_game.message.connect(func(text: String) -> void: _tell_all([NetSession.EVENT, &"message", text, TranslationServer.get_locale()]))
	_game.paid.connect(func(amount: int, at: Vector3, by_hand: bool) -> void: _tell_all([NetSession.EVENT, &"paid", amount, at, by_hand]))


func _exit_tree() -> void:
	_net.detach(self)


func _tell_all(message: Array, lane := Transport.SURE) -> void:
	for peer: int in _guests:
		if _guests[peer].ready:
			_net.tell(peer, message, lane)


## Kommen und Gehen, hier wie bei den Gästen.
func announce(text: String, who: String) -> void:
	_game.message.emit.call_deferred(tr(text) % who)


# --- Gäste ----------------------------------------------------------------------------------------


## Womit ein Gast sein Lager lädt: der Spielstand ohne alles, was gleich als Weltstand folgt.
func snapshot_for(peer: int) -> Dictionary:
	var at := _spot_beside(_game.player)
	if not people.has(peer):
		people[peer] = RemotePlayer.enter_world(_game, peer, _net.people[peer], at)
		_dress(people[peer])
	_guests[peer] = {"ready": false, "ack": 0, "told": -1, "way": NetRules.JUMP_FREE, "clock": _net.clock}
	var data := _game.to_save()
	for list: String in ["pallets", "racks", "floors", "vehicles", "lying", "carried"]:
		data[list] = []
	data.player = [at, _game.player.rig.yaw if _game.player.vehicle == null else 0.0, 0.0, -1]
	return data


## Neben den Gastgeber, wo Platz ist.
func _spot_beside(host: Player) -> Vector3:
	var middle := host.global_position if host.vehicle == null else host.vehicle.global_position
	for far: float in [1.2, 2.0, 3.0, 4.5]:
		for i in 8:
			var spot := Vector3(middle.x, 0.02, middle.z) + Vector3(far, 0, 0).rotated(Vector3.UP, i * TAU / 8 + people.size())
			if host._is_free(spot + Vector3.UP * 0.05) and not host._wall_between(spot):
				return spot
	return Vector3(middle.x, 0.02, middle.z)


## Ein Gast ist weg: Kisten fallen, wo er stand, sein Fahrzeug ist frei.
func release(peer: int) -> void:
	_guests.erase(peer)
	var person: RemotePlayer = people.get(peer)
	people.erase(peer)
	if not is_instance_valid(person):
		return
	person.get_off(person.vehicle.to_global(Vector3(-1.05, 0, person.vehicle.seat.z)) if person.vehicle else person.claimed)
	var i := 0
	for good in person.carried:
		LooseCrate.drop(_game, good, Transform3D(Basis.IDENTITY, person.claimed + Vector3(0, 0.1 + i * Goods.CRATE_SIZE.y, 0)))
		i += 1
	person.queue_free()


func release_all() -> void:
	for peer: int in people.keys():
		release(peer)


func _dress(person: RemotePlayer) -> void:
	var progress := _game.progress
	person.max_carried = _game.player.max_carried
	person.walk_factor = progress.walk_factor()
	person.equip(progress.count(&"schuhe"), progress.count(&"tragen"), progress.level)


# --- Hinaus ---------------------------------------------------------------------------------------


func _physics_process(delta: float) -> void:
	if people.is_empty():
		return
	_move_wait -= delta
	if _move_wait <= 0.0:
		_move_wait += 1.0 / NetRules.MOVE_RATE
		_send_moves()
	for peer: int in _guests:
		var guest: Dictionary = _guests[peer]
		guest.way = minf(guest.way + _fastest(people[peer]) * NetRules.PACE_EXTRA * delta, NetRules.JUMP_FREE)
	for person: RemotePlayer in people.values():
		if person.vehicle and not get_tree().paused:
			_game._ride(person.vehicle, delta)
	_world_wait -= delta
	_slow_wait -= delta
	if _world_wait <= 0.0:
		_world_wait += 1.0 / NetRules.WORLD_RATE
		_send_world()


## So schnell kann diese Figur gerade höchstens sein.
func _fastest(person: RemotePlayer) -> float:
	if person.vehicle:
		return maxf(person.vehicle.max_forward, person.vehicle.max_reverse) * person.vehicle.drive_factor
	return Player.WALK_SPEED * person.walk_factor * Player.SPRINT


func _send_moves() -> void:
	var list := [[0, _net.clock, pose_of(_game.player)]]
	for peer: int in people:
		var pose: Array = people[peer].get_meta(&"pose", [])
		if pose:
			list.append([peer, pose[0], pose[1]])
	for peer: int in _guests:
		if _guests[peer].ready:
			_net.tell(peer, [NetSession.MOVES, list.filter(func(entry: Array) -> bool: return entry[0] != peer)], Transport.LATEST)


## [am Steuer?, Zahlen] einer Figur mit eigenen Tasten, siehe RemotePlayer.
static func pose_of(player: Player) -> Array:
	var vehicle := player.vehicle
	if vehicle:
		return [true, PackedFloat32Array([vehicle.global_position.x, vehicle.global_position.z, vehicle.global_rotation.y,
				vehicle.speed, vehicle.steer, vehicle.fork_height, player.rig.yaw, player.rig.pitch])]
	var at := player.global_position
	return [false, PackedFloat32Array([at.x, at.y, at.z, player.rig.yaw, player.rig.pitch])]


func _send_world() -> void:
	var changes := _look_around()
	var body := NetPack.pack(changes) if changes else PackedByteArray()
	for peer: int in _guests:
		var guest: Dictionary = _guests[peer]
		if guest.ready and (changes or guest.told != guest.ack):
			guest.told = guest.ack
			_net.tell(peer, [NetSession.WORLD, guest.ack, body])


## Was sich seit dem letzten Mal geändert hat: Art -> Nummer -> Stand. Weg ist null, verladen die Nummer der Bahn.
func _look_around() -> Dictionary:
	var changes := {}
	_compare(changes, &"stores", _stores())
	_compare(changes, &"vehicles", _vehicles())
	_compare(changes, &"pallets", _pallets())
	_compare(changes, &"lying", _lying())
	_compare(changes, &"people", _people())
	_compare(changes, &"game", _numbers())
	return changes


func _compare(changes: Dictionary, kind: StringName, now: Dictionary) -> void:
	var before: Dictionary = _last[kind]
	var news := {}
	for id: Variant in now:
		if not before.has(id) or before[id] != now[id]:
			news[id] = now[id]
	for id: Variant in before:
		if not now.has(id):
			news[id] = _gone(id) if kind == &"pallets" else null
			_nodes.erase(id)
	_last[kind] = now
	if news:
		changes[kind] = news


## Eine bezahlte Palette geht auf den Lkw, das sehen auch die Gäste. Sonst ist sie einfach weg.
func _gone(id: int) -> Variant:
	var pallet: Variant = _nodes.get(id)
	if not is_instance_valid(pallet) or pallet.is_queued_for_deletion():
		return null
	for lane in _game.served_lanes():
		if pallet.get_parent() == _game.truck_at(lane) or _game._waiting[lane].any(func(entry: Dictionary) -> bool: return entry.pallet == pallet):
			return lane
	return null


func _id(node: Node) -> int:
	if not node.has_meta(&"net"):
		node.set_meta(&"net", _next)
		_next += 1
	var id: int = node.get_meta(&"net")
	_nodes[id] = node
	return id


## Der alte Stand, solange sich nur Bruchteile rühren.
func _steady(kind: StringName, id: int, slot: int, now: Transform3D) -> Transform3D:
	var before: Variant = _last[kind].get(id)
	if before is Array and before[slot] is Transform3D:
		var old: Transform3D = before[slot]
		if old.origin.distance_to(now.origin) < STILL and old.basis.z.distance_to(now.basis.z) < STILL and old.basis.y.distance_to(now.basis.y) < STILL:
			return old
	return now


func _stores() -> Dictionary:
	var result := {}
	for store: Store in get_tree().get_nodes_in_group("stores"):
		result[_id(store)] = [store.kind(), store.global_transform, store.use]
	return result


func _vehicles() -> Dictionary:
	var result := {}
	for vehicle: Vehicle in get_tree().get_nodes_in_group("vehicles"):
		var id := _id(vehicle)
		var driver := -1
		if vehicle.driver:
			driver = (vehicle.driver as RemotePlayer).peer if vehicle.driver is RemotePlayer else 0
		# Unterwegs reisen Ort und Gabel mit den Bewegungen.
		var before: Variant = _last[&"vehicles"].get(id)
		var moves: bool = driver >= 0 and before != null
		result[id] = [vehicle.title, before[1] if moves else _steady(&"vehicles", id, 1, vehicle.global_transform), driver, vehicle.worn,
				before[4] if moves else vehicle.fork_height]
	return result


## [Kisten als Ware, Anzahl, …; frisch; wo; Fahrt] mit wo: [0, Lage, unterwegs?], [1, Lagerplatz, Fach] oder [2, Fahrzeug, wievielte]]
func _pallets() -> Dictionary:
	var result := {}
	var on_forks := {}
	for vehicle: Vehicle in get_tree().get_nodes_in_group("vehicles"):
		var loads := vehicle.loads()
		for i in loads.size():
			on_forks[loads[i]] = [2, _id(vehicle), i]
	for pallet: Pallet in get_tree().get_nodes_in_group("pallets"):
		var id := _id(pallet)
		var where: Array
		if pallet.rack:
			where = [1, _id(pallet.rack), pallet.rack_slot]
		elif on_forks.has(pallet):
			where = on_forks[pallet]
		else:
			var before: Variant = _last[&"pallets"].get(id)
			var at := pallet.global_transform
			if before and before[2][0] == 0 and (before[2][1] as Transform3D).origin.distance_to(at.origin) < STILL:
				at = before[2][1]
			where = [0, at, pallet.collision_layer == 0]
		# Woran der Lohn hängt, grob gerundet: Sonst ginge jede Palette unterwegs zehnmal je Sekunde hinaus.
		result[id] = [_in_runs(pallet.crates), pallet.fresh, where,
				[pallet.begun, pallet.rides_clean(), pallet.jolted, snappedf(pallet.strain, 0.1), pallet.carrier]]
	return result


static func _in_runs(crates: Array[StringName]) -> Array:
	var result := []
	for good in crates:
		if result and result[-2] == good:
			result[-1] += 1
		else:
			result.append_array([good, 1])
	return result


func _lying() -> Dictionary:
	var result := {}
	for crate: Node3D in get_tree().get_nodes_in_group("lying"):
		var id := _id(crate)
		result[id] = [crate.good, _steady(&"lying", id, 1, crate.frame())]
	return result


func _people() -> Dictionary:
	var result := {0: _person(_net.my_name, _game.player)}
	for peer: int in people:
		result[peer] = _person(_net.people.get(peer, ""), people[peer])
	return result


func _person(title: String, who: Player) -> Array:
	return [title, who.carried.duplicate(), _id(who.vehicle) if who.vehicle else 0]


## Zahlen und Listen aus dem Spiel. Was nur mitläuft (Uhren, Fristen), geht seltener hinaus.
func _numbers() -> Dictionary:
	var result := {
		# Rückt in Zehnerschritten vor und stimmt darum genau im Augenblick des Wechsels.
		&"clock": floorf(_game._clock / 10.0) * 10.0,
		&"money": _game.money, &"demand": _game.demand, &"tour": _game.tour, &"south": _game.hall.south,
		&"phase": [_game.day.phase, _game.day.number], &"rain": _game.weather._raining,
		&"orders": _game.orders.map(func(order: Order) -> Array: return [order.number, order.lane, order.reward, order.lines.duplicate(),
				order.quirks.map(func(quirk: Quirk) -> Array: return [quirk.id, quirk.grade]), order.helper, order.gripped, order.rush > 0.0]),
	}
	if _slow_wait <= 0.0:
		_slow_wait = 1.0 / NetRules.SLOW_RATE
		for person: RemotePlayer in people.values():
			if person.max_carried != _game.player.max_carried or person.walk_factor != _game.player.walk_factor:
				_dress(person)
		var progress := _game.progress.to_save()
		# Läuft nur mit und stieße sonst jedes Mal alle Anzeigen an.
		(progress.variety as Dictionary).erase("day_left")
		_slow = {
			&"clocks": [_game.demand_left, _game.call_left, _game._order_timer, _game.tour_left, _game.day.minutes, _game.weather._left],
			&"work": _game.orders.map(func(order: Order) -> Array: return [order.rush, order.work, order.held,
					order.quirks.map(func(quirk: Quirk) -> Array: return quirk.to_save())]),
			&"progress": progress,
			&"trucks": range(Hall.INBOUND_GATES.size()).map(func(i: int) -> int: return _game.hall.trucks[i].loads),
			&"lanes": [_game._lane_pay.duplicate(), _game._lane_own.duplicate()],
		}
	result.merge(_slow)
	return result


# --- Herein ---------------------------------------------------------------------------------------


## Eine Nachricht eines Gasts. false: unbrauchbar. Ein Wunsch, der gerade nicht geht, ist nicht unbrauchbar:
## Der Gast sieht am nächsten Weltstand, dass nichts daraus wurde.
func hear(peer: int, message: Array) -> bool:
	if not _guests.has(peer) or not is_instance_valid(people.get(peer)):
		return true
	var guest: Dictionary = _guests[peer]
	match message[0]:
		NetSession.READY:
			if not guest.ready:
				_let_in(peer, guest)
			return true
		NetSession.POSE:
			if not NetPack.fits(message, [TYPE_INT, TYPE_FLOAT, TYPE_BOOL, TYPE_PACKED_FLOAT32_ARRAY]):
				return false
			return _move(peer, guest, message[1], message[2], message[3])
		NetSession.WISH:
			if message.size() != 4 or not message[1] is int or not message[2] is StringName or not message[3] is Array:
				return false
			guest.ack = maxi(guest.ack, message[1])
			return _grant(people[peer], message[2], message[3])
	return false


func _let_in(peer: int, guest: Dictionary) -> void:
	guest.ready = true
	_net.transport.allow_silence(peer, NetRules.SILENCE)
	# Erst alle anderen auf Stand bringen, dann bekommt der Neue genau diesen Stand ganz.
	_send_world_except(peer)
	guest.told = guest.ack
	_net.tell(peer, [NetSession.WORLD, guest.ack, NetPack.pack(_last)])


func _send_world_except(peer: int) -> void:
	_guests[peer].ready = false
	_send_world()
	_guests[peer].ready = true


func _move(peer: int, guest: Dictionary, sent: float, seated: bool, state: PackedFloat32Array) -> bool:
	if state.size() != (RemotePlayer.SEAT_SIZE if seated else RemotePlayer.FOOT_SIZE):
		return false
	var person: RemotePlayer = people[peer]
	# Kurz nach dem Auf- und Absteigen kommt noch Altes an.
	if seated != (person.vehicle != null) or not guest.ready:
		return true
	var to := Vector3(state[0], 0, state[1]) if seated else Vector3(state[0], state[1], state[2])
	var way := Vector2(to.x - person.claimed.x, to.z - person.claimed.z).length()
	if way > guest.way or absf(to.x) > Truck.FAR or absf(to.z) > Truck.FAR or absf(to.y) > 10.0:
		_net.tell(peer, [NetSession.PLACE, person.claimed])
		return true
	guest.way -= way
	person.feed(sent, seated, state)
	person.set_meta(&"pose", [sent, [seated, state]])
	return true


## Führt einen Wunsch aus, wenn er möglich ist. false nur bei Unsinn.
func _grant(person: RemotePlayer, what: StringName, args: Array) -> bool:
	const SHAPES := {
		&"take": [TYPE_INT, TYPE_INT, TYPE_STRING_NAME], &"put": [TYPE_INT, TYPE_INT, TYPE_STRING_NAME], &"pick": [TYPE_INT],
		&"drop": [TYPE_TRANSFORM3D, TYPE_VECTOR3], &"enter": [TYPE_INT], &"leave": [TYPE_VECTOR3], &"fork": [TYPE_INT],
		&"lower": [TYPE_INT, TYPE_INT], &"jolt": [TYPE_FLOAT], &"horn": [],
	}
	if not SHAPES.has(what) or not NetPack.fits(args, SHAPES[what]):
		return false
	if get_tree().paused:
		return true
	person.snap()
	match what:
		&"take", &"put":
			_move_crates(person, _known(args[0]) as Pallet, what == &"put", args[1], args[2])
		&"pick":
			_pick(person, _known(args[0]))
		&"drop":
			_let_fall(person, args[0], args[1])
		&"enter":
			var vehicle := _known(args[0]) as Vehicle
			if vehicle and vehicle.driver == null and not vehicle is Scrubber and person.vehicle == null and person.carried.is_empty() \
					and _is_near(person, vehicle.global_position, NetRules.VEHICLE_REACH_EXTRA):
				person.enter(vehicle)
				person.claimed = vehicle.global_position
		&"leave":
			if person.vehicle and (args[0] as Vector3).distance_to(person.vehicle.global_position) < 6.5:
				person.get_off(args[0])
		&"fork":
			_lift(person, args[0])
		&"lower":
			_lower(person, args[0], args[1])
		&"jolt":
			if person.vehicle:
				Noises.play(_game, &"impact", person.vehicle.global_position, clampf(-13.0 + args[0] * 3.0, -11.0, 0.0))
				for pallet in person.vehicle.loads():
					pallet.jolted = true
	return true


func _known(id: int) -> Node:
	var node: Variant = _nodes.get(id)
	return node if is_instance_valid(node) and not node.is_queued_for_deletion() else null


func _is_near(person: RemotePlayer, at: Vector3, more := 0.0) -> bool:
	return Vector2(at.x - person.claimed.x, at.z - person.claimed.z).length() < Player.REACH + 0.7 + NetRules.REACH_EXTRA + more


func _move_crates(person: RemotePlayer, pallet: Pallet, puts: bool, count: int, good: StringName) -> void:
	if pallet == null or person.vehicle or not pallet.is_in_group("pallets") or not _is_near(person, pallet.global_position):
		return
	var from := person.carried if puts else pallet.crates
	# Hat inzwischen jemand anders hier zugegriffen, gilt der Griff nicht mehr.
	if count < 1 or from.is_empty() or from.back() != good or person.grip(pallet, puts, count) != count:
		return
	if puts:
		person.put_on(pallet, count)
		_game._show_packed(pallet, person)
	else:
		person.take_from(pallet, count)


func _pick(person: RemotePlayer, crate: Node) -> void:
	if crate == null or not crate.is_in_group("lying") or not _is_near(person, (crate as Node3D).global_position, NetRules.VEHICLE_REACH_EXTRA if person.vehicle else 0.0):
		return
	if person.vehicle:
		if person.vehicle.load_pallet and not person.vehicle.load_pallet.is_full():
			person.pick(crate)
			_game._show_packed(person.vehicle.load_pallet, person)
	elif person.carried.size() < person.max_carried:
		person.pick(crate)


func _let_fall(person: RemotePlayer, at: Transform3D, push: Vector3) -> void:
	if person.vehicle or person.carried.is_empty() or not _is_near(person, at.origin) or at.origin.y < -0.5 or at.origin.y > 3.0 \
			or absf(at.basis.determinant() - 1.0) > 0.1:
		return
	person.let_fall(at.orthonormalized(), push)


func _lift(person: RemotePlayer, id: int) -> void:
	var vehicle := person.vehicle
	if vehicle == null or not vehicle.has_fork or not vehicle.can_take_more():
		return
	var pallet := _known(id) as Pallet
	if id == 0:
		if vehicle.global_position.distance_to(Hall.EMPTY_STACK) < 5.0:
			vehicle.grab(Pallet.create())
	elif pallet and pallet.is_in_group("pallets") and pallet.collision_layer != 0 and pallet.global_position.distance_to(vehicle.load_point()) < 2.5:
		vehicle.grab(pallet)


func _lower(person: RemotePlayer, store_id: int, slot: int) -> void:
	var vehicle := person.vehicle
	if vehicle == null or vehicle.load_pallet == null:
		return
	if store_id == 0:
		vehicle.set_fork_height(0.0)
		vehicle._drop(Transform3D(Basis(Vector3.UP, vehicle.load_pallet.global_rotation.y), vehicle.load_point()), {})
		return
	var store := _known(store_id) as Store
	if store == null or slot < 0 or slot >= store.slots.size() or store.slots[slot] != null or not store.takes(vehicle.load_pallet):
		return
	var at := store.slot_transform(slot)
	if at.origin.distance_to(vehicle.load_point()) < 1.2:
		vehicle._drop(at, {"rack": store, "index": slot})
