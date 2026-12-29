class_name HostWorld
extends Node
## Der Gastgeber führt die Welt. Mehrmals je Sekunde sieht er nach, was sich geändert hat, und schickt nur das.
## Er braucht dafür keine Meldungen aus dem Spiel: Beobachtet werden die Gruppen (stores, vehicles, pallets, lying) und
## ein paar Zahlen aus Game. Neues in diesen Gruppen kommt darum ohne Zutun bei den Gästen an.
## Wünsche der Gäste führt er nach Prüfung mit deren Figur (RemotePlayer) aus.

## Nur ankommen, nicht gezeigt: kleiner als das ist keine Bewegung.
const STILL := 0.01
## Was nur die Person am Bildschirm des Gastgebers angeht.
const OWN: Array[String] = ["BT zu weit weg", "BT kommt nicht durch", NetSession.ENOUGH]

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
var _summons := {}
var _puddles := {}
var _wet := -1
var _wet_wait := 0.0


## Diese Meldung gilt nur dem Host.
var _private := false


func _init(net: NetSession, game: Game) -> void:
	name = "HostWorld"
	_net = net
	_game = game
	process_mode = PROCESS_MODE_ALWAYS


func _ready() -> void:
	_game.message.connect(func(text: String) -> void:
		# Neues im Sortiment meldet jedem sein eigenes Spiel, sonst stünde es bei Gästen doppelt.
		if text not in OWN and not _private and not text.begins_with(tr("Neu im Sortiment: %s").get_slice("%", 0)):
			_tell_all([NetSession.EVENT, &"message", text, TranslationServer.get_locale()]))
	_game.day.began.connect(_bring_back)
	add_child(PlanSigns.new(_game))
	if not _game.has_node("LoanJacks"):
		var loans := LoanJacks.new(_game)
		loans.name = "LoanJacks"
		_game.add_child(loans)
	_game.spills.spilled.connect(func(at: Vector3, kind: StringName, liters: float) -> void: _tell_all([NetSession.EVENT, &"spill", at, kind, liters]))
	_game.paid.connect(func(amount: int, at: Vector3, by_hand: bool) -> void: _tell_all([NetSession.EVENT, &"paid", amount, at, by_hand]))


func _exit_tree() -> void:
	# Endet die Runde, geht sie manchmal vor der Szene.
	if is_instance_valid(_net):
		_net.detach(self)


func _tell_all(message: Array, lane := Transport.SURE) -> void:
	for peer: int in _guests:
		if _guests[peer].ready:
			_net.tell(peer, message, lane)


func _tell_one(peer: int, text: String) -> void:
	_net.tell(peer, [NetSession.EVENT, &"message", tr(text), TranslationServer.get_locale()])


## Wer etwas vorschlägt, weiß es selbst: Die Meldung bekommen nur die anderen.
func suggested(peer: int, text: String) -> void:
	_private = true
	_game.message.emit(text)
	_private = false
	for other: int in _guests:
		if other != peer and _guests[other].ready:
			_tell_one(other, text)


## Kommen und Gehen, hier wie bei den Gästen.
func announce(text: String, who: String) -> void:
	_game.message.emit.call_deferred(tr(text) % who)


# --- Gäste ----------------------------------------------------------------------------------------


## Womit ein Gast sein Lager lädt: der Spielstand ohne alles, was gleich als Weltstand folgt.
## back: was er zurückließ, wenn nur seine Leitung riss, siehe release.
func snapshot_for(peer: int, back := {}) -> Dictionary:
	var at: Vector3 = back.spot if back else _spot_beside(_game.player)
	if not people.has(peer):
		people[peer] = RemotePlayer.enter_world(_game, peer, _net.people[peer], at)
		_dress(people[peer])
		var summon := Summon.new(_game, people[peer])
		summon.said.connect(func(text: String) -> void: _tell_one(peer, text))
		_game.add_child(summon)
		_summons[peer] = summon
		if back:
			_give_back(people[peer], back)
	_guests[peer] = {"ready": false, "ack": 0, "told": -1, "way": NetRules.JUMP_FREE, "clock": _net.clock}
	var data := _game.to_save()
	for list: String in ["pallets", "racks", "floors", "vehicles", "lying", "fallen", "carried", "scraps"]:
		data[list] = []
	data.hurt = {}
	data.call = [-1, true]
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


## Wer nur kurz weg war, hat wieder in der Hand, was noch daliegt, oder sitzt wieder auf seinem Fahrzeug, wenn es niemand nahm.
func _give_back(person: RemotePlayer, back: Dictionary) -> void:
	person.tidy.fill(back.scraps)
	if is_instance_valid(back.vehicle):
		var vehicle: Vehicle = back.vehicle
		if vehicle.driver == null and vehicle.pilot == null and vehicle.global_position.distance_to(back.spot) < NetRules.BACK_REACH:
			person.enter(vehicle)
			return
	var things: Array = back.things
	things.reverse()
	for thing: Variant in things:
		if is_instance_valid(thing) and thing.is_in_group("lying") and not Tidy.is_broken(thing) and person.room_for(thing.good) > 0 \
				and (thing as Node3D).global_position.distance_to(back.spot) < NetRules.BACK_REACH:
			person.pick(thing)


## Ein Gast ist weg: Kisten fallen, wo er stand, sein Fahrzeug ist frei.
## Gibt zurück, was er hatte: {spot, vehicle, scraps, things}.
func release(peer: int) -> Dictionary:
	_guests.erase(peer)
	if is_instance_valid(_summons.get(peer)):
		(_summons[peer] as Summon)._halt()
		_summons[peer].queue_free()
	_summons.erase(peer)
	var person: RemotePlayer = people.get(peer)
	people.erase(peer)
	if not is_instance_valid(person):
		return {}
	var left := {"vehicle": person.vehicle, "scraps": person.tidy.scraps.duplicate(), "things": []}
	person.get_off(person.vehicle.to_global(Vector3(-1.05, 0, person.vehicle.seat.z)) if person.vehicle else person.claimed)
	var i := 0
	while person.carried:
		if Goods.is_pack(person.carried.back()):
			left.things.append(person.lay(person.claimed + Vector3(0.7, 0, 0).rotated(Vector3.UP, i * 1.3)))
		else:
			left.things.append(person.let_fall(Transform3D(Basis.IDENTITY, person.claimed + Vector3(0, 0.1 + i * Goods.CRATE_SIZE.y, 0)), Vector3.ZERO))
		i += 1
	left.spot = person.claimed
	person.queue_free()
	return left


## Wo jemand steht, 0 ist der Gastgeber selbst. null, solange er noch lädt.
func place_of(peer: int) -> Variant:
	if peer == 0:
		return _game.player.global_position
	return (people[peer] as RemotePlayer).claimed if _guests.has(peer) and _guests[peer].ready and is_instance_valid(people.get(peer)) else null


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
	# Auch wenn der letzte Gast ging: Sonst wartete der Tag auf niemanden.
	_net.together.tick(delta)
	_net.plans.tick()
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
			person.measure(delta)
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
		var guest: Dictionary = _guests[peer]
		if not guest.ready:
			continue
		var others := list.filter(func(entry: Array) -> bool: return entry[0] != peer)
		# Stehen alle still, reicht ab und zu ein Zeichen.
		var poses := others.map(func(entry: Array) -> Array: return entry[2])
		if poses == guest.get("posed") and _net.clock - guest.moved < 0.5:
			continue
		guest.posed = poses
		guest.moved = _net.clock
		_net.tell(peer, [NetSession.MOVES, others], Transport.LATEST)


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
		if node is Pallet:
			(node as Pallet).collapsed.connect(_on_collapsed.bind(node))
	var id: int = node.get_meta(&"net")
	_nodes[id] = node
	return id


func _on_collapsed(pieces: Array[Stack.Piece], pallet: Pallet) -> void:
	var goods := []
	for piece in pieces:
		goods.append_array([piece.good, piece.count])
	_tell_all([NetSession.EVENT, &"fell", _id(pallet), goods])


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
		result[_id(store)] = [store.kind(), store.global_transform, store.wear()]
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
				before[4] if moves else vehicle.fork_height, _caller_of(vehicle)]
		if vehicle is Scrubber:
			result[id].append_array([vehicle.working, snappedf(vehicle.dirty, NetRules.TANK_STEP)])
	return result


## Zu wem er gerade von selbst fährt, -1 zu niemandem.
func _caller_of(vehicle: Vehicle) -> int:
	if vehicle.pilot == null:
		return -1
	var peer: Variant = _summons.find_key(vehicle.pilot)
	return peer if peer != null else 0


## [Kisten als Ware, Anzahl, … oder je Block eine Liste; frisch; wo; Fahrt] mit wo: [0, Lage, unterwegs?], [1, Lagerplatz, Fach] oder [2, Fahrzeug, wievielte]]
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
		result[id] = [pallet.data() if pallet.stack else _in_runs(pallet.crates), pallet.fresh, where,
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


## Kisten: [Ware, Lage, kaputt]. Haufen: [Ware, Ort, Bruch, Anzahl, eingedrückt, hingestellt, von wo sie fielen].
func _lying() -> Dictionary:
	var result := {}
	for thing: Node3D in get_tree().get_nodes_in_group("lying"):
		var id := _id(thing)
		if thing is Fallen:
			var heap := thing as Fallen
			if not heap.has_meta(&"start"):
				heap.set_meta(&"start", heap._from[0].origin if heap._from else heap.global_position)
			result[id] = [heap.good, heap.global_position, heap.broken, heap.count, heap.hurt, heap.neat, heap.get_meta(&"start")]
		else:
			var crate := thing as LooseCrate
			result[id] = [crate.good, _steady(&"lying", id, 1, crate.frame().orthonormalized()), crate.broken, crate.damage]
	return result


func _people() -> Dictionary:
	var result := {0: _person(_net.my_name, _game.player)}
	for peer: int in people:
		result[peer] = _person(_net.people.get(peer, ""), people[peer])
	return result


func _person(title: String, who: Player) -> Array:
	var broken := {}
	for good: StringName in who.hurt:
		if who.hurt[good] > 0:
			broken[good] = who.hurt[good]
	return [title, who.carried.duplicate(), _id(who.vehicle) if who.vehicle else 0, broken, who.tidy.scraps.duplicate()]


## Zahlen und Listen aus dem Spiel. Was nur mitläuft (Uhren, Fristen), geht seltener hinaus.
func _numbers() -> Dictionary:
	var result := {
		# Rückt in Zehnerschritten vor und stimmt darum genau im Augenblick des Wechsels.
		&"clock": floorf(_game._clock / 10.0) * 10.0,
		&"money": _game.money, &"demand": _game.demand, &"tour": _game.tour, &"south": _game.hall.south,
		&"phase": [_game.day.phase, _game.day.number, _game.day.focus, _game.day.goal], &"round": _net.together.shared(), &"plans": _net.plans.shared(), &"parcels": _game.parcels.shared(), &"coming": _game.shared_deliveries(), &"easy": Stack.easy,
		&"shards": Shards.to_save(_game.spills), &"rain": _game.weather._raining,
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
	_wet_wait -= 1.0 / NetRules.WORLD_RATE
	if _wet_wait <= 0.0 and _game.spills.version != _wet and Spills.is_calm():
		_wet_wait = NetRules.WET_EVERY
		_wet = _game.spills.version
		_puddles = _game.spills.to_save()
		_puddles.erase("shards")
	result[&"puddles"] = _puddles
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
		&"lower": [TYPE_INT, TYPE_INT], &"jolt": [TYPE_FLOAT], &"horn": [], &"call": [], &"scrub": [TYPE_BOOL], &"stamp": [], &"skip": [], &"ready": [], &"home": [TYPE_FLOAT, TYPE_INT, TYPE_FLOAT], &"errand": [TYPE_INT], &"eat": [],
		&"wish": [TYPE_STRING_NAME], &"buy": [TYPE_STRING_NAME], &"suggest": [TYPE_STRING_NAME, TYPE_STRING_NAME],
		&"plan": [TYPE_STRING_NAME, TYPE_STRING_NAME, TYPE_VECTOR3, TYPE_FLOAT, TYPE_VECTOR3], &"unplan": [TYPE_INT], &"greet": [TYPE_INT], &"point": [TYPE_VECTOR3, TYPE_INT], &"empty": [], &"scrap": [TYPE_INT], &"sweep": [TYPE_VECTOR3],
		&"lay": [TYPE_VECTOR3], &"throw": [TYPE_TRANSFORM3D, TYPE_VECTOR3, TYPE_VECTOR3],
		&"set": [TYPE_INT, TYPE_STRING_NAME, TYPE_INT, TYPE_VECTOR3, TYPE_BOOL], &"unset": [TYPE_INT, TYPE_STRING_NAME, TYPE_INT, TYPE_VECTOR3],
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
		&"set":
			_set_piece(person, _known(args[0]) as Pallet, args[1], args[2], args[3], args[4])
		&"unset":
			_unset_piece(person, _known(args[0]) as Pallet, args[1], args[2], args[3])
		&"drop":
			_let_fall(person, args[0], args[1])
		&"throw":
			_throw(person, args[0], args[1], args[2])
		&"lay":
			if person.vehicle == null and person.carried and Goods.is_pack(person.carried.back()) and _is_near(person, args[0]):
				person.lay(args[0])
		&"scrap":
			var scrap := _known(args[0]) as Node3D
			if scrap and scrap.is_in_group("lying") and Tidy.is_broken(scrap) and not person.tidy.is_full() and _is_near(person, scrap.global_position):
				person.tidy.fill(person.tidy.scraps + [scrap.take()])
		&"empty":
			var bin := person.tidy.nearest_bin()
			if bin and _is_near(person, bin.global_position):
				person.tidy.fill([])
				Noises.play(_game, &"crate", bin.global_position, -4.0, 0.7)
		&"sweep":
			for shards: Shards in get_tree().get_nodes_in_group("shards"):
				if shards.global_position.distance_to(args[0]) < 0.05 and _is_near(person, args[0]):
					shards.pick_up()
					break
		&"call":
			var peer: int = people.find_key(person)
			if is_instance_valid(_summons.get(peer)):
				_summons[peer].call_jack()
		&"enter":
			var vehicle := _known(args[0]) as Vehicle
			if vehicle and vehicle.driver == null and person.vehicle == null and person.carried.is_empty() \
					and _is_near(person, vehicle.global_position, NetRules.VEHICLE_REACH_EXTRA):
				person.enter(vehicle)
				person.claimed = vehicle.global_position
		&"leave":
			if person.vehicle and (args[0] as Vector3).distance_to(person.vehicle.global_position) < 6.5:
				person.get_off(args[0])
		&"fork":
			_lift(person, args[0])
		&"scrub":
			if person.vehicle is Scrubber:
				(person.vehicle as Scrubber).set_working(args[0])
		&"stamp":
			if _is_near(person, Entrance.CLOCK, Day.REACH):
				_net.together.act(people.find_key(person), what, args)
		&"home", &"ready", &"wish", &"buy":
			_net.together.act(people.find_key(person), what, args)
		&"plan":
			_net.plans.on_plan(people.find_key(person), args)
		&"unplan":
			_net.plans.on_unplan(people.find_key(person), args[0])
		&"suggest":
			var spot: Vector3 = {PlansTogether.CALL: Vector3(Hall.DESK_SPOT.get_center().x, 0, Hall.DESK_SPOT.get_center().y), PlansTogether.RADIO: Office.RADIO}.get(args[0], person.claimed)
			if _is_near(person, spot, 1.0):
				_net.plans.on_suggest(people.find_key(person), args[0], args[1])
		&"errand", &"eat":
			_game.day.incidents.act(what, args, func(at: Vector3) -> bool: return _is_near(person, at, Incidents.REACH))
		&"greet":
			var greeter: int = people.find_key(person)
			if _net.clock - person.get_meta(&"greeted", -INF) > NetRules.GREET_EVERY / 2 and args[0] != greeter:
				person.set_meta(&"greeted", _net.clock)
				greet(greeter, args[0])
		&"skip":
			_skip_way(person)
		&"point":
			var peer: int = people.find_key(person)
			if _net.clock - _net.marks.get(peer, {"since": -INF}).since > NetRules.POINT_EVERY / 2 and person.claimed.distance_to(args[0]) < NetRules.POINT_RANGE + 3.0:
				var thing := _known(args[1]) as Node3D
				_net.mark(peer, args[0], thing)
				pass_on(peer, args[0], thing)
		&"lower":
			_lower(person, args[0], args[1])
		&"jolt":
			if person.vehicle:
				Noises.play(_game, &"impact", person.vehicle.global_position, clampf(-13.0 + args[0] * 3.0, -11.0, 0.0))
				for pallet in person.vehicle.loads():
					pallet.jolted = true
					pallet.shake(clampf(args[0], 0.0, person.vehicle.max_forward) * Balance.ROUGH_BUMP)
	return true


## Gleich zur Besprechung, wie es der Host auch kann: neben ihn, nach außen versetzt.
func _skip_way(person: RemotePlayer) -> void:
	var day := _game.day
	if not day.running or person.vehicle:
		return
	if day.phase == Day.Phase.MORNING:
		day._stamp()
	if day.phase == Day.Phase.MEETING:
		var i := people.values().find(person)
		_place(person, day.meeting.spot() + Vector3(0.9 + 0.5 * i, 0, 0.9 * (i - 1)), PI / 2)


func _place(person: RemotePlayer, at: Vector3, yaw: float) -> void:
	person.claimed = at
	person._foot.jump(PackedFloat32Array([at.x, at.y, at.z, yaw, 0]))
	person.global_position = at
	_net.tell(people.find_key(person), [NetSession.PLACE, at])


## Neuer Tag: Alle stehen wieder am Auto, siehe Day.arrive.
func _bring_back(_number: int) -> void:
	_net.together.new_day()
	for person: RemotePlayer in people.values():
		if person.vehicle:
			person.get_off(person.vehicle.global_position)
		_place(person, Day.car_spot(people.find_key(person)), Entrance.CAR_YAW)


func greet(from: int, whom: int) -> void:
	var here: Variant = place_of(from)
	var there: Variant = place_of(whom)
	if here == null or there == null or (here as Vector3).distance_to(there) > NetRules.GREET_RANGE:
		return
	if people.has(from):
		people[from]._avatar.cheer()
	if whom == 0:
		_private = true
		_game.message.emit(tr("%s grüßt dich") % _net.people.get(from, ""))
		_private = false
	for peer: int in _guests:
		if _guests[peer].ready:
			_net.tell(peer, [NetSession.EVENT, &"greet", from, whom])


## Zeigt allen anderen, worauf jemand zeigt.
func pass_on(peer: int, at: Vector3, node: Node3D) -> void:
	for other: int in _guests:
		if other != peer and _guests[other].ready:
			_net.tell(other, [NetSession.EVENT, &"point", peer, at, _id(node) if node else 0])


func _known(id: int) -> Node:
	var node: Variant = _nodes.get(id)
	return node if is_instance_valid(node) and not node.is_queued_for_deletion() else null


func _is_near(person: RemotePlayer, at: Vector3, more := 0.0) -> bool:
	return Vector2(at.x - person.claimed.x, at.z - person.claimed.z).length() < Player.REACH + 0.7 + NetRules.REACH_EXTRA + more


func _move_crates(person: RemotePlayer, pallet: Pallet, puts: bool, count: int, good: StringName) -> void:
	if not _can_reach(person, pallet) or count < 1:
		return
	if puts:
		count = mini(count, _room_on(person, pallet, good))
		if count > 0 and person.carried and person.carried.back() == good and person.grip(pallet, true, count) == count and not Stacker.takes(pallet, good):
			person.put_on(pallet, count)
			_game._show_packed(pallet, person)
	elif pallet.crates and pallet.stack == null and person.room_for(good) >= count:
		# Hat inzwischen jemand anders hier zugegriffen, gilt der Griff nicht mehr. Falsches darf auch von unten heraus.
		if pallet.crates.back() == good and person.grip(pallet, false, count) == count \
				or not Goods.is_pack(good) and count <= Balance.GRIP_CRATES and pallet.contents().get(good, 0) >= count:
			person.take_from(pallet, count, good)


func _can_reach(person: RemotePlayer, pallet: Pallet) -> bool:
	return pallet != null and person.vehicle == null and pallet.is_in_group("pallets") and _is_near(person, pallet.global_position)


## Was von dieser Ware noch auf die Palette darf. Die Wünsche kommen nacheinander an: Greifen zwei zugleich, ist der zweite zu viel.
func _room_on(person: RemotePlayer, pallet: Pallet, good: StringName) -> int:
	var room := Guide.room_on(_game, pallet, good, person.carried)
	if room == 0:
		_tell_one(people.find_key(person), NetSession.ENOUGH)
	return room


## Setzt einen Block Regalware, wenn er dort auch nach der Rechnung des Gastgebers hält.
func _set_piece(person: RemotePlayer, pallet: Pallet, good: StringName, count: int, at: Vector3, turned: bool) -> void:
	if not _can_reach(person, pallet) or person.carried.is_empty() or person.carried.back() != good or not Goods.is_pack(good) or not Stacker.takes(pallet, good):
		return
	count = mini(count, _room_on(person, pallet, good))
	if count < 1 or count > mini(person.carried.count(good), Goods.grip(good)):
		return
	var stack := pallet.stack if pallet.stack else Stack.new()
	var piece := Stack.Piece.new(good, count)
	piece.at = Vector3(at.x, 0, at.z)
	piece.turned = turned
	var fills: Stack.Piece = null
	for each in stack.pieces:
		if each.good == good and each.at.distance_to(at) < STILL and each.count + count <= Goods.grip(good) and stack.is_free(each):
			fills = each
	if fills:
		piece.at = fills.at
		piece.turned = fills.turned
		piece.count += fills.count
		stack.pieces.erase(fills)
	var holds: bool = stack.check(piece).state != Stack.BAD
	if fills:
		stack.pieces.append(fills)
		stack.weigh()
	if holds:
		person.set_piece(pallet, piece, fills)
		_game._show_packed(pallet, person)


func _unset_piece(person: RemotePlayer, pallet: Pallet, good: StringName, count: int, at: Vector3) -> void:
	if not _can_reach(person, pallet) or pallet.stack == null:
		return
	for piece in pallet.stack.pieces:
		if piece.good == good and piece.count == count and piece.at.distance_to(at) < STILL:
			if pallet.stack.is_free(piece) and piece.count <= person._room_whole(piece):
				person.take_piece(pallet, piece)
			return


func _pick(person: RemotePlayer, thing: Node) -> void:
	if thing == null or not thing.is_in_group("lying") or Tidy.is_broken(thing) or not _is_near(person, (thing as Node3D).global_position, NetRules.VEHICLE_REACH_EXTRA if person.vehicle else 0.0):
		return
	if person.vehicle:
		var pallet := person.vehicle.load_pallet
		if thing is LooseCrate and pallet and not pallet.is_full() and pallet.accepts(thing.good) and _room_on(person, pallet, thing.good) > 0:
			person.pick(thing)
			_game._show_packed(pallet, person)
	elif person.room_for(thing.good) > 0:
		person.pick(thing)


func _let_fall(person: RemotePlayer, at: Transform3D, push: Vector3) -> void:
	if _is_in_hand(person, at):
		person.let_fall(at.orthonormalized(), push.limit_length(LooseCrate.FASTEST))
		Noises.play(_game, &"crate", at.origin, -6.0, 0.8)


func _throw(person: RemotePlayer, at: Transform3D, push: Vector3, spin: Vector3) -> void:
	if _is_in_hand(person, at):
		var crate := person.let_fall(at.orthonormalized(), Vector3.ZERO)
		# Nicht weiter, als es von Hand geht.
		crate.launch(push.limit_length(Throwing.speed(1.0, crate.mass) + _fastest(person) * 0.5), spin.limit_length(Assist.THROW_SPIN))


func _is_in_hand(person: RemotePlayer, at: Transform3D) -> bool:
	return person.vehicle == null and not person.carried.is_empty() and _is_near(person, at.origin) and at.origin.y > -0.5 and at.origin.y < 3.0 \
			and absf(at.basis.determinant() - 1.0) < 0.1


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
