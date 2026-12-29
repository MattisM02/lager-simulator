class_name GuestWorld
extends Node
## Die Welt eines Gasts: ein Spiegel des Gastgebers. Eigene Handgriffe zeigt der Gast sofort und bittet zugleich darum;
## sobald der Gastgeber darüber entschieden hat (ack), gilt dessen Stand. Was nicht ging, springt dann zurück.

static var _makes := {"BT": PalletJack, "Großer BT": LongJack, "Gabelstapler": Forklift, "Fahrrad": Bicycle, "Scheuersaugmaschine": Scrubber}
## In dieser Reihenfolge: Paletten brauchen Lagerplatz und Fahrzeug, Leute ihr Fahrzeug.
const KINDS: Array[StringName] = [&"stores", &"vehicles", &"pallets", &"lying", &"people", &"game"]
const BLOCKED := "Das macht der Host"

var _net: NetSession
var _game: Game
var _truth := {}
var _nodes := {}
## Was nachzusehen ist: Art -> Nummer.
var _open := {}
var _others := {}
## Selbst hingestellt und vom Gastgeber noch nicht bestätigt.
var _ghosts: Array[Node] = []
var _asked := 0
var _heard := 0
var _waiting := 0.0
var _started := false
var _pose_wait := 0.0
var _pay_wait := 0.0
var _told := []
var _quiet := 0.0
var _said := -10.0
## Selbst Geworfenes fliegt hier zu Ende: Nummer -> seit wann.
var _own_throws := {}


func _init(net: NetSession, game: Game) -> void:
	name = "GuestWorld"
	_net = net
	_game = game
	process_mode = PROCESS_MODE_ALWAYS
	for kind in KINDS:
		_truth[kind] = {}
		_open[kind] = {}


func _ready() -> void:
	# Das Spiegelbild kommt gleich vollständig; was die Szene selbst hingestellt hat, zählt nicht.
	for vehicle in get_tree().get_nodes_in_group("vehicles"):
		vehicle.remove_from_group("vehicles")
		vehicle.queue_free()
	_game.day.running = true
	_game.player.did.connect(_on_did)
	add_child(PlanSigns.new(_game))
	_net.ready_to_play()


func _exit_tree() -> void:
	# Endet die Runde, geht sie manchmal vor der Szene.
	if is_instance_valid(_net):
		_net.detach(self)


## Was in der ersten Ausbaustufe nur der Gastgeber darf.
func refuse() -> void:
	# Eine Taste kann mehrmals hier ankommen.
	if _net.clock - _said > 1.0:
		_said = _net.clock
		_game.message.emit(BLOCKED)


# --- Hinaus ---------------------------------------------------------------------------------------


func _physics_process(delta: float) -> void:
	_waiting += delta
	if _started and _asked > _heard and _waiting > NetRules.PATIENCE:
		_fit()
	if _started:
		_run_clocks(delta)
		_land_throws()
	_pose_wait -= delta
	_quiet += delta
	if _started and _pose_wait <= 0.0:
		_pose_wait += 1.0 / NetRules.MOVE_RATE
		_send_pose(Transport.LATEST)


func _send_pose(lane: int) -> void:
	var pose := HostWorld.pose_of(_game.player)
	# Wer steht, meldet sich nur ab und zu.
	if lane == Transport.LATEST and pose == _told and _quiet < 0.5:
		return
	_told = pose
	_quiet = 0.0
	_net.tell(0, [NetSession.POSE, _net.clock, pose[0], pose[1]], lane)


func _ask(what: StringName, args: Array) -> void:
	_asked += 1
	_waiting = 0.0
	_net.tell(0, [NetSession.WISH, _asked, what, args])


## Bittet um etwas, das niemand vorwegnimmt: Stempeln, Wünsche, Vorschläge.
func ask(what: StringName, args: Array) -> void:
	_send_pose(Transport.SURE)
	_ask(what, args)


func _on_did(what: StringName, args: Array) -> void:
	var vehicle := _game.player.vehicle
	# Der Gastgeber soll den Handgriff von dort sehen, wo man jetzt steht.
	if what != &"enter" and what != &"leave":
		_send_pose(Transport.SURE)
	_open[&"people"][_net.me] = true
	match what:
		&"take", &"put":
			_ask(what, [_touch(&"pallets", args[0]), args[1], args[2]])
		&"pick":
			if vehicle and vehicle.load_pallet:
				_touch(&"pallets", vehicle.load_pallet)
			_ask(what, [_touch(&"lying", args[0])])
		&"drop", &"throw", &"lay":
			_ghosts.append(args[0])
			_ask(what, args.slice(1))
		&"set", &"unset":
			_ask(what, [_touch(&"pallets", args[0])] + args.slice(1))
		&"scrap":
			_ask(what, [_touch(&"lying", args[0])])
		&"sweep":
			_open[&"game"][&"shards"] = true
			_ask(what, args)
		&"empty", &"call":
			_ask(what, args)
		&"enter":
			_ask(what, [_touch(&"vehicles", args[0])])
		&"leave":
			_touch(&"vehicles", args[0])
			_ask(what, [args[1]])
		&"fork":
			var id := _touch(&"pallets", args[0])
			if id == 0:
				_ghosts.append(args[0])
			_ask(what, [id])
		&"lower":
			_touch(&"pallets", args[0])
			_ask(what, [_id(args[1].rack), args[1].index] if args[1] else [0, 0])
		&"jolt", &"scrub":
			_ask(what, [args[0]])


func point(at: Vector3, node: Node3D) -> void:
	_ask(&"point", [at, _id(node) if node else 0])


func _touch(kind: StringName, node: Node) -> int:
	var id := _id(node)
	if id:
		_open[kind][id] = true
	return id


func _id(node: Node) -> int:
	return node.get_meta(&"net", 0)


# --- Herein ---------------------------------------------------------------------------------------


func hear(message: Array) -> void:
	match message[0]:
		NetSession.WORLD:
			_heard = message[1]
			var parts := NetPack.unpack(message[2]) if message[2] else [true, {}]
			for kind: StringName in parts[1]:
				for id: Variant in parts[1][kind]:
					_truth[kind][id] = parts[1][kind][id]
					_open[kind][id] = true
			if _heard >= _asked or not _started:
				_fit()
		NetSession.MOVES:
			for entry: Array in message[1]:
				if is_instance_valid(_others.get(entry[0])):
					(_others[entry[0]] as RemotePlayer).feed(entry[1], entry[2][0], entry[2][1])
		NetSession.EVENT:
			_show(message)
		NetSession.PLACE:
			_put_back(message[1])


func person(peer: int) -> RemotePlayer:
	return _others[peer] if is_instance_valid(_others.get(peer)) else null


func _show(message: Array) -> void:
	match message[1]:
		&"message":
			# Der Satz ist beim Gastgeber fertig zusammengesetzt; in fremder Sprache hilft er nicht.
			if message[3] == TranslationServer.get_locale():
				_game.message.emit(message[2])
		&"paid":
			_game.paid.emit(message[2], message[3], message[4])
			_game.show_amount(message[2], message[3])
		&"point":
			_net.mark(message[2], message[3], _known(message[4]) as Node3D)
		&"greet":
			if person(message[2]):
				person(message[2])._avatar.cheer()
			if message[3] == _net.me:
				_game.message.emit(tr("%s grüßt dich") % _net.people.get(message[2], ""))
		&"spill":
			Spills.pour(message[2], message[3], message[4])
		&"fell":
			var pallet := _known(message[2]) as Pallet
			if pallet:
				var goods: Array[StringName] = []
				for i in range(0, message[3].size(), 2):
					for k: int in message[3][i + 1]:
						goods.append(message[3][i])
				PackNoises.collapse(_game, pallet.global_position, goods)
				Dust.puff(_game, pallet.global_position, Vector2(1.6, 2.0), pallet.global_rotation.y, 0.7)


func _put_back(at: Vector3) -> void:
	var player := _game.player
	if player.vehicle:
		player.vehicle.speed = 0.0
		player.vehicle.global_position = Vector3(at.x, 0, at.z)
		player.vehicle.reset_physics_interpolation()
	else:
		player.velocity = Vector3.ZERO
		player.global_position = at
		player.reset_physics_interpolation()


## Gleicht alles Offene an den Stand des Gastgebers an.
func _fit() -> void:
	var first := not _started
	_started = true
	for ghost: Variant in _ghosts:
		if is_instance_valid(ghost) and ghost is Pallet:
			_unhand(ghost)
			ghost.remove_from_group("pallets")
			ghost.queue_free()
	for kind in KINDS:
		var ids: Array = _open[kind].keys()
		_open[kind] = {}
		if kind == &"game":
			_fit_game(ids, first)
			continue
		if kind == &"pallets":
			_free_places(ids)
			ids.sort_custom(func(a: int, b: int) -> bool: return _rank(a) < _rank(b))
		for id: int in ids:
			var state: Variant = _truth[kind].get(id)
			if not state is Array:
				_truth[kind].erase(id)
				_remove(kind, id, state)
				continue
			match kind:
				&"stores":
					_fit_store(id, state)
				&"vehicles":
					_fit_vehicle(id, state)
				&"pallets":
					_fit_pallet(id, state, first)
				&"lying":
					_fit_lying(id, state, first)
				&"people":
					_fit_person(id, state)
	# Was der Gastgeber nicht bestätigt hat, gibt es nicht.
	for ghost: Variant in _ghosts:
		if is_instance_valid(ghost) and not ghost is Pallet:
			ghost.remove_from_group("lying")
			ghost.queue_free()
	_ghosts.clear()
	if first:
		_game.rack_rows.count()
		_game.crew.find_new_ways()


## Auf dem großen BT zählt die Reihenfolge.
func _rank(id: int) -> int:
	var state: Variant = _truth[&"pallets"].get(id)
	return state[2][2] if state is Array and state[2][0] == 2 else -1


func _known(id: int) -> Node:
	var node: Variant = _nodes.get(id)
	return node if is_instance_valid(node) and not node.is_queued_for_deletion() else null


func _learn(id: int, node: Node) -> void:
	node.set_meta(&"net", id)
	_nodes[id] = node


func _remove(kind: StringName, id: int, state: Variant) -> void:
	if kind == &"people":
		if is_instance_valid(_others.get(id)):
			(_others[id] as RemotePlayer).get_off(_others[id].global_position)
			_others[id].queue_free()
		_others.erase(id)
		_net.people.erase(id)
		_net.changed.emit()
		return
	var node := _known(id)
	_nodes.erase(id)
	if node == null:
		return
	if node is Pallet:
		_unhand(node)
		node.set_carried(true)
		node.remove_from_group("pallets")
		if state is int:
			_game.send_off(node, state)
			return
	elif node is Vehicle:
		if _game.player.vehicle == node:
			_throw_out()
		node.remove_from_group("vehicles")
	elif node is Store:
		(node as Store).dismantle()
		return
	node.remove_from_group("lying")
	node.queue_free()


func _fit_store(id: int, state: Array) -> void:
	var store := _known(id) as Store
	if store and not store.global_transform.is_equal_approx(state[1]):
		store.dismantle()
		store = null
		for pallet: int in _truth[&"pallets"]:
			var where: Variant = _truth[&"pallets"][pallet]
			if where is Array and where[2][0] == 1 and where[2][1] == id:
				_open[&"pallets"][pallet] = true
	if store == null:
		var at: Transform3D = state[1]
		_learn(id, _game.add_store(state[0], at.origin, at.basis.get_euler().y, state[2]))
	elif store is Rack and store.wear() != state[2]:
		(store as Rack).use = state[2]
		RackWear.dress(store, (store as Rack)._visual)


func _fit_vehicle(id: int, state: Array) -> void:
	var vehicle := _known(id) as Vehicle
	var at: Transform3D = state[1]
	if vehicle == null:
		if not _makes.has(state[0]):
			return
		vehicle = _makes[state[0]].new()
		vehicle.worn = state[3]
		_game.add_vehicle(vehicle, at.origin, at.basis.get_euler().y)
		vehicle.jolted.connect(func(force: float) -> void:
			if vehicle.driver == _game.player:
				_on_did(&"jolt", [force]))
		vehicle.did.connect(func(what: StringName, args: Array) -> void:
			if vehicle.driver == _game.player:
				_on_did(what, args))
		_learn(id, vehicle)
	if vehicle is PalletJack:
		var summon := _game.summon
		if state[5] >= 0 and summon.jack != vehicle:
			summon.show_on(vehicle)
		elif state[5] < 0 and summon.jack == vehicle:
			summon.show_on(null)
	if vehicle is Scrubber:
		var scrubber := vehicle as Scrubber
		# Sie saugt hier mit; angeglichen wird erst, was auseinanderläuft.
		if absf(scrubber.dirty - state[7]) > NetRules.TANK_STEP:
			scrubber.dirty = state[7]
			scrubber._show_tank()
		scrubber.set_working(state[6])
	if state[2] == _net.me:
		return
	if vehicle.driver == _game.player:
		# Jemand war schneller.
		_throw_out()
	if state[2] < 0:
		if vehicle.driver:
			(vehicle.driver as RemotePlayer).get_off(vehicle.driver.global_position)
		if vehicle.global_position.distance_to(at.origin) > HostWorld.STILL or absf(angle_difference(vehicle.global_rotation.y, at.basis.get_euler().y)) > HostWorld.STILL:
			if state[5] >= 0 and vehicle.global_position.distance_to(at.origin) < 1.5:
				# Kommt von selbst: zwischen zwei Ständen gleiten.
				_glide(vehicle, at)
			else:
				vehicle.global_transform = at
				vehicle.reset_physics_interpolation()
		vehicle.speed = 0.0
		if vehicle.has_fork:
			vehicle.set_fork_height(state[4])


func _throw_out() -> void:
	var player := _game.player
	player.vehicle.speed = 0.0
	player.did.disconnect(_on_did)
	player.leave()
	player.did.connect(_on_did)


## Erst alle Plätze räumen, dann belegen: Zwei Paletten können getauscht haben.
func _free_places(ids: Array) -> void:
	for id: int in ids:
		var pallet := _known(id) as Pallet
		var state: Variant = _truth[&"pallets"].get(id)
		if pallet and state is Array and not _is_there(pallet, state[2]):
			_unhand(pallet)
			if pallet.rack:
				pallet.rack.slots[pallet.rack_slot] = null
				pallet.rack = null
				pallet.rack_slot = -1


func _unhand(pallet: Pallet) -> void:
	var vehicle := _carrier_of(pallet)
	if vehicle:
		vehicle.release(pallet)


func _carrier_of(pallet: Pallet) -> Vehicle:
	return pallet.get_parent().get_parent() as Vehicle if pallet.get_parent() else null


func _is_there(pallet: Pallet, where: Array) -> bool:
	match where[0]:
		1:
			return pallet.rack != null and _id(pallet.rack) == where[1] and pallet.rack_slot == where[2]
		2:
			var vehicle := _carrier_of(pallet)
			return vehicle != null and _id(vehicle) == where[1] and vehicle.loads().find(pallet) == where[2]
	return pallet.rack == null and _carrier_of(pallet) == null and pallet.global_position.distance_to((where[1] as Transform3D).origin) < HostWorld.STILL \
			and (pallet.collision_layer == 0) == where[2]


func _fit_pallet(id: int, state: Array, first: bool) -> void:
	# Frei gestapelt je Block eine Liste, sonst Ware und Anzahl im Wechsel.
	var stacked: bool = state[0] and state[0][0] is Array
	var crates: Array = state[0] if stacked else []
	for i in range(0, 0 if stacked else state[0].size(), 2):
		for k: int in state[0][i + 1]:
			crates.append(state[0][i])
	var pallet := _known(id) as Pallet
	var where: Array = state[2]
	if pallet == null:
		pallet = _game._add_pallet(crates, where[1] if where[0] == 0 else Transform3D.IDENTITY)
		_learn(id, pallet)
	elif pallet.data() != crates:
		var before := pallet.crates.size()
		pallet.fill(crates)
		if not first and pallet.crates:
			if Goods.is_pack(pallet.crates[0]):
				PackNoises.hit(_game, pallet.crates[-1], pallet.global_position + Vector3.UP * 0.6, 0.6)
			else:
				Noises.play(_game, &"crate" if pallet.crates.size() < before else &"crate_put", pallet.global_position + Vector3.UP * 0.6)
	if pallet.fresh != state[1]:
		pallet.fresh = state[1]
	pallet.begun = state[3][0]
	pallet.driven = Progress.CLEAN_WAY if state[3][1] else 0.0
	pallet.jolted = state[3][2]
	pallet.strain = state[3][3]
	pallet.carrier = state[3][4]
	if _is_there(pallet, where):
		return
	match where[0]:
		0:
			var at: Transform3D = where[1]
			pallet.set_carried(where[2])
			if pallet.global_position.distance_to(at.origin) < 1.5 and not first:
				# Rollt herein: zwischen zwei Ständen gleiten.
				var tween := pallet.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
				tween.tween_property(pallet, "global_position", at.origin, 1.0 / NetRules.WORLD_RATE)
				pallet.global_basis = at.basis
			else:
				pallet.global_transform = at
				pallet.reset_physics_interpolation()
		1:
			var store := _known(where[1]) as Store
			if store:
				pallet.set_carried(false)
				pallet.global_transform = _turned(pallet, store.slot_transform(where[2]))
				pallet.reset_physics_interpolation()
				store.put(pallet, where[2])
				pallet.show_bonus()
		2:
			var vehicle := _known(where[1]) as Vehicle
			if vehicle:
				vehicle.grab(pallet)


## So herum, wie sie ohnehin schon steht.
func _turned(pallet: Pallet, at: Transform3D) -> Transform3D:
	return at.rotated_local(Vector3.UP, PI) if absf(angle_difference(pallet.global_rotation.y, at.basis.get_euler().y)) > PI / 2 else at


func _fit_lying(id: int, state: Array, first: bool) -> void:
	if state.size() > 4:
		_fit_heap(id, state, first)
		return
	var crate := _known(id) as LooseCrate
	var at: Transform3D = state[1]
	var fresh := crate == null or not crate.is_in_group("lying")
	if fresh:
		crate = _adopt(state[0], at.origin, false) as LooseCrate
		if crate and crate.flying:
			_own_throws[id] = _net.clock
		elif crate == null:
			crate = LooseCrate.drop(_game, state[0], at)
		_learn(id, crate)
	if state[2] and not crate.broken:
		crate.crush()
	if state[3] != crate.damage:
		crate.damage = state[3]
	if _own_throws.has(id):
		return
	# Fallen und rollen rechnet nur der Gastgeber.
	crate.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	crate.freeze = true
	var goal := at.translated_local(Vector3.UP * crate.size.y / 2)
	if fresh and crate.global_position.distance_to(goal.origin) < HostWorld.STILL:
		return
	var way := (goal.origin - crate.global_position) * NetRules.WORLD_RATE
	var before: Vector3 = crate.get_meta(&"way", Vector3.ZERO)
	crate.set_meta(&"way", way)
	if before.length() - way.length() > NetRules.THUD:
		PackNoises.hit(_game, crate.good, crate.global_position, before.length())
	_glide(crate, goal)


func _glide(node: Node3D, to: Transform3D) -> void:
	node.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).tween_property(node, "global_transform", to, 1.0 / NetRules.WORLD_RATE)


## Ausgerollt: Ab jetzt gilt, wo die Kiste beim Gastgeber liegt.
func _land_throws() -> void:
	for id: int in _own_throws.keys():
		var crate := _known(id) as LooseCrate
		if crate == null or not crate.flying or _net.clock - _own_throws[id] > NetRules.OWN_THROW:
			_own_throws.erase(id)
			_open[&"lying"][id] = true
			if _heard >= _asked:
				_fit()


func _fit_heap(id: int, state: Array, first: bool) -> void:
	var heap := _known(id) as Fallen
	if heap == null or not heap.is_in_group("lying"):
		heap = _adopt(state[0], state[1], true) as Fallen
		if heap == null:
			var from: Array[Transform3D] = []
			for i: int in state[3] if not first and (state[6] as Vector3).distance_to(state[1]) > 0.1 else 0:
				from.append(Transform3D(Basis.IDENTITY, state[6] + Stack.cell(state[0], i)))
			heap = Fallen.drop(_game, state[0], state[3], state[4], state[1], from, state[2], state[5])
		_learn(id, heap)
	if heap.count != state[3] or heap.hurt != state[4]:
		heap.count = state[3]
		heap.hurt = state[4]
		heap._from.clear()
		heap._scatter()
	if heap.global_position.distance_to(state[1]) > HostWorld.STILL:
		_glide(heap, Transform3D(heap.global_basis, state[1]))


## Was man selbst eben hingelegt oder geworfen hat, wird zu dem Ding, das der Gastgeber daraus gemacht hat.
func _adopt(good: StringName, at: Vector3, heap: bool) -> Node3D:
	for ghost: Variant in _ghosts:
		if is_instance_valid(ghost) and ghost is Fallen == heap and not ghost is Pallet and ghost.good == good \
				and (ghost as Node3D).global_position.distance_to(at) < (1.0 if heap else 4.0):
			_ghosts.erase(ghost)
			return ghost
	return null


func _fit_person(id: int, state: Array) -> void:
	var vehicle := _known(state[2]) as Vehicle if state[2] else null
	if _net.people.get(id) != state[0]:
		_net.people[id] = state[0]
		_net.changed.emit()
	if id == _net.me:
		var player := _game.player
		if player.carried != state[1] or _broken(player) != state[3]:
			player.carry(state[1])
			player.hurt = state[3].duplicate()
		if player.tidy.scraps != state[4]:
			player.tidy.fill(state[4])
		if vehicle and player.vehicle == null and vehicle.driver == null:
			player.enter(vehicle)
		elif vehicle == null and player.vehicle:
			_throw_out()
		return
	var person: RemotePlayer = _others.get(id)
	if person == null:
		person = RemotePlayer.enter_world(_game, id, state[0], Vector3(0, -20, 0))
		_others[id] = person
		_dress(person)
	if person.carried != state[1]:
		person.carry(state[1])
	person.tidy.fill(state[4])
	if person.vehicle != vehicle:
		if person.vehicle:
			person.get_off(person.global_position)
		if vehicle and vehicle.driver == null:
			person.enter(vehicle)


func _broken(player: Player) -> Dictionary:
	var result := {}
	for good: StringName in player.hurt:
		if player.hurt[good] > 0:
			result[good] = player.hurt[good]
	return result


func _dress(person: RemotePlayer) -> void:
	person.equip(_game.progress.count(&"schuhe"), _game.progress.count(&"tragen"), _game.progress.level)


# --- Zahlen ---------------------------------------------------------------------------------------


func _run_clocks(delta: float) -> void:
	if get_tree().paused:
		return
	var numbers: Dictionary = _truth[&"game"]
	# Was hier zur Anzeige mitgezählt wurde, gilt nicht: Geld gibt es nur einmal.
	_game.money = numbers.get(&"money", _game.money)
	_game.demand_left = maxf(_game.demand_left - delta, 0.0)
	_game.call_left = maxf(_game.call_left - delta, 0.0)
	_game._order_timer = maxf(_game._order_timer - delta, 0.0)
	for order in _game.orders:
		if order.rush > 0.0:
			order.rush = maxf(order.rush - delta, 0.01)
	_game._rush_sign.show_order(_game.rush_order(), delta)
	_pay_wait -= delta
	if _pay_wait <= 0.0:
		_pay_wait = 0.25
		_game._time_own_work()


func _fit_game(keys: Array, first: bool) -> void:
	var numbers: Dictionary = _truth[&"game"]
	for key: StringName in keys:
		var now: Variant = numbers.get(key)
		match key:
			&"clock":
				_game._clock = now
			&"money":
				_game.money = now
			&"demand":
				var news: bool = now != &"" and now != _game.demand
				_game.demand = now
				if news:
					_game.demanded.emit(now)
			&"tour":
				_game.tour = now
				_game._show_storing_pay()
			&"south":
				if now > _game.hall.south and not _game.hall.is_building:
					_game._grow_hall()
			&"phase":
				_fit_day(now[0], now[1], now[2], now[3])
			&"round":
				_net.together.follow(now)
			&"plans":
				_net.plans.follow(now)
			&"coming":
				_game.follow_deliveries(now)
			&"parcels":
				_game.parcels.follow(now)
			&"easy":
				Stack.easy = now
			&"shards":
				_fit_shards(now, first)
			&"puddles":
				if now:
					# Scherben führt die Liste daneben.
					_game.spills.from_save((now as Dictionary).merged({"shards": Shards.to_save(_game.spills)}))
			&"rain":
				_game.weather._raining = now
			&"clocks":
				_game.demand_left = now[0]
				_game.call_left = now[1]
				_game._order_timer = now[2]
				_game.tour_left = now[3]
				_game.day.minutes = now[4]
				_game.weather._left = maxf(now[5], 2.0)
			&"progress":
				var level := _game.progress.level
				(now.variety as Dictionary)["day_left"] = _game.progress.variety.day_left
				_game.progress.from_save(now)
				if _game.progress.level > level:
					_game.progress.leveled.emit(_game.progress.level)
				for person: RemotePlayer in _others.values():
					_dress(person)
			&"trucks":
				for i in now.size():
					var truck := _game.hall.trucks[i]
					while truck.has_room() and truck.loads < now[i]:
						truck.unload()
			&"lanes":
				_game._lane_pay.assign(now[0])
				_game._lane_own.assign(now[1])
	if &"orders" in keys or &"work" in keys:
		_fit_orders(numbers.get(&"orders", []), numbers.get(&"work", []), &"work" in keys)


## Dieselben Auftrag-Objekte behalten: Anzeigen halten sie fest.
func _fit_orders(list: Array, work: Array, clocks: bool) -> void:
	var known := {}
	for order in _game.orders:
		known[order.number] = order
	var next: Array[Order] = []
	for i in list.size():
		var entry: Array = list[i]
		var order: Order = known.get(entry[0])
		if order == null:
			order = Order.new()
			order.number = entry[0]
			for quirk: Array in work[i][3] if i < work.size() and work.size() == list.size() else []:
				if Quirk.from_save(quirk):
					order.quirks.append(Quirk.from_save(quirk))
		order.lane = entry[1]
		order.reward = entry[2]
		if order.lines != entry[3]:
			order.lines = entry[3]
		order.helper = entry[5]
		order.gripped = entry[6]
		var rushes := order.rush > 0.0
		if not entry[7]:
			order.rush = 0.0
		elif not rushes:
			order.rush = Game.RUSH_TIME
			_game.rushed.emit(order)
		if clocks and work.size() == list.size():
			order.rush = work[i][0] if entry[7] else 0.0
			order.work = work[i][1]
			order.held = work[i][2]
			if order.quirks.size() != entry[4].size():
				order.quirks.clear()
				for quirk: Array in work[i][3]:
					if Quirk.from_save(quirk):
						order.quirks.append(Quirk.from_save(quirk))
		next.append(order)
	_game.orders = next


func _fit_shards(list: Array, first: bool) -> void:
	var there := list.duplicate()
	for shards: Shards in get_tree().get_nodes_in_group("shards"):
		var known := there.filter(func(entry: Array) -> bool: return entry[0].origin.distance_to(shards.global_position) < HostWorld.STILL)
		if known:
			there.erase(known[0])
		else:
			shards.remove_from_group("shards")
			shards.queue_free()
	for entry: Array in there:
		Shards.put(_game.spills, entry[0], entry[1], entry[2])
		if not first:
			Noises.play(_game, Spills.SOUNDS.smash, entry[0].origin)


func _fit_day(phase: int, number: int, focus: StringName, goal: int) -> void:
	var day := _game.day
	var before := day.phase
	if number != day.number:
		day.number = number
		day.arrive()
		before = Day.Phase.MORNING
	# Nach Hause fährt jeder für sich.
	if phase == Day.Phase.HOME:
		phase = Day.Phase.EVENING
	if phase != Day.Phase.EVENING or before != Day.Phase.HOME:
		day.phase = phase as Day.Phase
	if phase == Day.Phase.EVENING and before == Day.Phase.WORK:
		day.stepped.emit(&"ausstempeln")
	if phase == Day.Phase.MEETING and before == Day.Phase.MORNING:
		day.stepped.emit(&"stempeln")
	if phase == Day.Phase.WORK and before != Day.Phase.WORK:
		day.changed = true
		_game.player.dress(true)
		day.stepped.emit(&"stempeln")
	if before == Day.Phase.MEETING and phase != Day.Phase.MEETING:
		day.meeting.dismiss()
		_game.crew.dismiss()
	day.focus = focus
	day.goal = goal
	day._apply_focus()
