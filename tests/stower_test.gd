extends TestCase
## Der Einlagerer: räumt den Wareneingang in freie Fächer, ohne jemandem etwas wegzunehmen.

const MINUTE := 60 * 60
## Bis zu drei Minuten Spielzeit.
const TEST_SECONDS := {&"test_he_clears_the_inbound": 60.0}

var _game: Game


func _start(hired := true) -> void:
	_game = add_scene("res://scenes/main.tscn")
	_game.weather._left = INF
	_game.orders.clear()
	_game._order_timer = INF
	_game._rush_timer = INF
	_game._demand_timer = INF
	for pallet: Pallet in get_tree().get_nodes_in_group("pallets"):
		if pallet.rack == null:
			pallet.free()
	if hired:
		_game.progress.owned[&"fahrer_stapler"] = 1
	_game.player.global_position = Vector3(0, 0, 9)
	await physics_frames(3)


func _until(done: Callable, frames := MINUTE * 2) -> bool:
	for i in frames / 10:
		if done.call():
			return true
		await physics_frames(10)
	return done.call()


func _free_slots(kind: StringName) -> int:
	var free := 0
	for store: Store in get_tree().get_nodes_in_group("stores"):
		if store.kind() == kind:
			free += store.slots.count(null)
	return free


func test_he_is_for_sale_at_his_level() -> void:
	await _start(false)
	_game.money = _game.progress.price(&"fahrer_stapler")
	_game.progress.level = Balance.ROLES[&"fahrer_stapler"].level - 1
	check(not _game.staff.hire(&"fahrer_stapler"), "Zu früh zu haben")
	_game.progress.level += 1
	check(_game.stower.truck == null, "Er ist schon da")
	check(_game.staff.hire(&"fahrer_stapler") and _game.money == 0, "Nicht zu haben")
	await physics_frames(3)
	check(_game.stower.truck != null, "Er kommt nicht")
	check(not _game.stower.truck.is_in_group("vehicles") and _game.stower.truck.collision_layer == Layers.VEHICLE, "Man läuft durch ihn hindurch oder steigt bei ihm auf")


func test_he_clears_the_inbound() -> void:
	await _start()
	var pallets := [_game._spawn_inbound(&"aepfel", 0), _game._spawn_inbound(&"gurken", 6), _game._spawn_inbound(&"zitronen", 3)]
	var money := _game.money
	# Der Wareneingang liegt im Südwesten: Für drei Fahrten braucht er gemessen 144 s, ohne je zu stehen.
	check(await _until(func() -> bool: return pallets.all(func(one: Pallet) -> bool: return one.rack != null), MINUTE * 3),
			"Nach drei Minuten eingelagert: %s" % [pallets.map(func(one: Pallet) -> bool: return one.rack != null)])
	# Das letzte Stück rutscht eine Palette sichtbar an ihren Platz.
	await physics_frames(40)
	for pallet: Pallet in pallets:
		if pallet.rack == null:
			continue
		check(pallet.rack.takes(pallet) and pallet.rack.slots[pallet.rack_slot] == pallet, "Falsches Fach")
		check(pallet.global_position.distance_to(pallet.rack.slot_transform(pallet.rack_slot).origin) < 0.02, "Steht daneben")
		check(not pallet.fresh and pallet.collision_layer != 0, "Noch als neu geführt oder nicht greifbar")
	check(_game.money == money and _game.progress.stat(&"stored") == 0, "Er kassiert die Prämie")
	check(_game.progress.stat(&"stowed") == 3 and Briefing.count(_game.progress, &"stored") == 3, "Zählt nicht fürs Ziel des Teams")
	check(await _until(func() -> bool: return Stower.HOMES.any(func(at: Vector3) -> bool: return at.distance_to(_game.stower.truck.position) < 0.1)), "Er fährt nicht heim")


## Er fährt um Regale herum, nicht hindurch, und springt nie.
func test_he_drives_around_the_racks() -> void:
	await _start()
	var pallet := _game._spawn_inbound(&"aepfel", 8)
	var last := Vector3.INF
	var worst := 0.0
	for i in MINUTE * 2:
		await physics_frames(1)
		var truck := _game.stower.truck
		if last.is_finite():
			worst = maxf(worst, last.distance_to(truck.position))
		last = truck.position
		for store: Store in get_tree().get_nodes_in_group("stores"):
			var local := store.to_local(truck.position).abs()
			check(local.x > Store.LENGTH / 2 or local.z > store.depth() / 2, "Mitten im Lagerplatz")
		if pallet.rack:
			break
	check(pallet.rack != null, "Nicht eingelagert")
	check(worst < Balance.STOWER.speed / 60.0 * 1.05, "Sprung um %.2f m" % worst)


func test_he_leaves_what_you_stand_at() -> void:
	await _start()
	var pallet := _game._spawn_inbound(&"aepfel", 7)
	_game.player.global_position = pallet.global_position + Vector3(0, 0, 1.2)
	await physics_frames(MINUTE / 2)
	check(pallet.rack == null and pallet.collision_layer != 0, "Er nimmt sie einem vor der Nase weg")
	# Mitten in der Anfahrt kommt man dazu.
	_game.player.global_position = Vector3(0, 0, 9)
	check(await _until(func() -> bool: return _game.stower._pallet == pallet), "Er kümmert sich nicht darum")
	_game.player.global_position = pallet.global_position + Vector3(1.0, 0, 0)
	await physics_frames(10)
	check(_game.stower._pallet == null and pallet.collision_layer != 0, "Er lässt sie nicht los")


## Was dem angefangenen Auftrag fehlt und sonst nirgends liegt, bleibt, wo man es zuletzt gesehen hat.
func test_he_leaves_what_your_order_needs() -> void:
	await _start()
	for store: Store in get_tree().get_nodes_in_group("stores"):
		for pallet in store.slots:
			if pallet and &"zitronen" in pallet.crates:
				pallet.set_carried(true)
				pallet.free()
	var order := Order.new()
	order.number = 100
	order.lines = {&"aepfel": 4, &"zitronen": 4}
	order.reward = 100
	_game.orders.append(order)
	var jack: Vehicle = get_tree().get_nodes_in_group("vehicles").filter(func(one: Vehicle) -> bool: return one is PalletJack)[0]
	var started := Pallet.create(&"aepfel", 4)
	jack.grab(started)
	_game.player.global_position = jack.global_position + Vector3(1.2, 0, 0)
	var lemons := _game._spawn_inbound(&"zitronen", 7)
	var apples := _game._spawn_inbound(&"aepfel", 9)
	await physics_frames(3)
	check(Guide.left_work(_game).get("order") == order, "Der Auftrag gilt nicht als angefangen")
	check(_game.stower.is_needed(lemons) and not _game.stower.is_needed(apples), "Falsch entschieden")
	check(await _until(func() -> bool: return apples.rack != null), "Die Äpfel bleiben stehen")
	check(lemons.rack == null and lemons.collision_layer != 0, "Die Zitronen sind weg")
	check(order in _game.orders and order.helper < 0 and jack.load_pallet == started, "Der Auftrag ist weg")


func test_a_full_store_stops_him_only_for_now() -> void:
	await _start()
	var last: Array
	for store: Store in get_tree().get_nodes_in_group("stores"):
		for i in store.slots.size():
			if store.kind() == &"boden" and store.slots[i] == null:
				var filler := Pallet.create(&"gurken", 4)
				_game.add_child(filler)
				filler.global_transform = store.slot_transform(i)
				store.put(filler, i)
				last = [store, i, filler]
	check(_free_slots(&"boden") == 0 and last, "Das Lager ist nicht voll")
	var pallet := _game._spawn_inbound(&"aepfel", 7)
	await physics_frames(MINUTE / 3)
	check(pallet.rack == null and pallet.collision_layer != 0 and _game.stower.cargo().is_empty(), "Er fährt mit ihr herum")
	check(_game.stower._full, "Er sagt es nicht")
	last[2].set_carried(true)
	last[2].free()
	check(await _until(func() -> bool: return pallet.rack != null), "Mit freiem Fach geht es nicht weiter")


## Stellt man ihm unterwegs das Fach zu, sucht er ein anderes; ist keins mehr frei, behält er die Palette, bis eins frei wird.
func test_a_taken_slot_is_no_trouble() -> void:
	await _start()
	var pallet := _game._spawn_inbound(&"aepfel", 7)
	check(await _until(func() -> bool: return not _game.stower.cargo().is_empty() and not _game.stower._slot.is_empty() and _game.stower._steps.size() > 4), "Er lädt nicht")
	var slot: Dictionary = _game.stower._slot
	var filler := Pallet.create(&"gurken", 4)
	_game.add_child(filler)
	filler.global_transform = slot.rack.slot_transform(slot.index)
	(slot.rack as Store).put(filler, slot.index)
	check(await _until(func() -> bool: return pallet.rack != null), "Er findet kein anderes Fach")
	check(filler.rack == slot.rack and slot.rack.slots[slot.index] == filler, "Er schiebt die andere hinaus")


## Er hält vor einem an, und wer mitten im Weg stehen bleibt, um den fährt er herum.
func test_he_stops_for_people() -> void:
	await _start()
	var pallet := _game._spawn_inbound(&"aepfel", 7)
	var drives := func() -> bool:
		var he := _game.stower
		return he.cargo().size() == 1 and he._way.size() > 0 and he._steps and he._steps[0][0] == Stower.Step.DRIVE
	check(await _until(drives), "Er fährt nicht")
	var truck := _game.stower.truck
	var least := INF
	_game.player.global_position = truck.position.move_toward(_game.stower._way[-1], 3.0)
	for i in MINUTE * 2:
		await physics_frames(1)
		least = minf(least, truck.position.distance_to(_game.player.global_position))
		if pallet.rack:
			break
	check(least > 0.9, "Er fährt einen an: %.2f m" % least)
	check(pallet.rack != null, "Er bleibt hängen")


## Was er gerade fährt, geht beim Speichern nicht verloren und steht nicht doppelt da.
func test_saving_keeps_his_pallet() -> void:
	await _start()
	var before: int = _game.stock().get(&"aepfel", 0)
	_game._spawn_inbound(&"aepfel", 7)
	var crates := Goods.per_pallet(&"aepfel")
	check(await _until(func() -> bool: return _game.stower.cargo().size() == 1), "Er lädt nicht")
	for i in 2:
		var data := _game.to_save()
		var sum := 0
		for entry: Array in data.pallets:
			sum += (entry[1] as Array).count(&"aepfel")
		for entry: Array in data.racks + data.floors:
			for inside: Variant in entry[1]:
				sum += (inside as Array).count(&"aepfel") if inside else 0
		check(sum == before + crates, "%d statt %d Kisten im Spielstand" % [sum, before + crates])
		# Beim zweiten Mal ohne Ziel.
		_game.stower._slot = {}
	check(_game.stock().get(&"aepfel", 0) == before + crates, "Unterwegs fehlt sie im Bestand")


## Das Personal bucht auch von seiner Gabel, und mit der letzten Kiste ist sie leer.
func test_the_crew_may_use_up_his_load() -> void:
	await _start()
	var pallet := _game._spawn_inbound(&"aepfel", 7)
	check(await _until(func() -> bool: return _game.stower.cargo().size() == 1), "Er lädt nicht")
	while pallet.crates.size() > 0:
		pallet.crates.pop_back()
	pallet.remove_from_group("pallets")
	pallet.queue_free()
	await physics_frames(2)
	_game._spawn_inbound(&"gurken", 9)
	check(await _until(func() -> bool: return _game.progress.stat(&"stowed") == 1), "Danach geht es nicht weiter")


## Ist sie weg, bevor er da ist, lässt er es und macht mit der nächsten weiter. So geschehen im Botlauf.
func test_a_pallet_may_vanish_on_his_way() -> void:
	await _start()
	for phase: int in [Stower.Step.DRIVE, Stower.Step.LIFT, Stower.Step.SLIDE]:
		var pallet := _game._spawn_inbound(&"aepfel", 7)
		check(await _until(func() -> bool: return _game.stower._pallet == pallet and _game.stower._steps and _game.stower._steps[0][0] == phase and _game.stower.cargo().is_empty(), MINUTE), "Er kommt nicht")
		pallet.free()
		await physics_frames(5)
		check(_game.stower.cargo().is_empty(), "Er hat nichts auf der Gabel")
	var next := _game._spawn_inbound(&"gurken", 9)
	check(await _until(func() -> bool: return next.rack != null), "Danach geht es nicht weiter")


## Beim Gast entscheidet er nichts, er zeigt nur, was der Host schickt.
func test_a_guest_only_watches() -> void:
	await _start()
	_game.stower.remote = true
	var pallet := _game._spawn_inbound(&"aepfel", 7)
	var before := get_tree().get_node_count_in_group("pallets")
	_game.stower.follow({"at": Vector3(1, 0, 2), "yaw": 1.0, "fork": 0.5, "full": true})
	await physics_frames(120)
	check(_game.stower.truck.position == Vector3(1, 0, 2) and _game.stower._speech.visible, "Er zeigt den Stand nicht")
	check(pallet.rack == null and get_tree().get_node_count_in_group("pallets") == before, "Er mischt sich in den Bestand ein")
	check("load" not in _game.stower.shared() and _game.stower.shared().full, "Falscher Stand für die Mitspieler")
	# Ein leerer Stand nimmt ihn weg, der nächste bringt ihn wieder.
	_game.stower.follow({})
	check(_game.stower.truck == null and _game.stower.shared().is_empty(), "Er bleibt stehen")
	_game.stower.follow({"at": Vector3(1, 0, 2), "yaw": 1.0, "fork": 0.0, "full": false})
	await physics_frames(3)
	check(_game.stower.truck != null and _game.stower.truck.is_inside_tree(), "Er kommt nicht wieder")


## Fehlt der Ausbau, etwa in einem anderen Spielstand, geht auch er; seine Palette bleibt da.
func test_without_the_upgrade_he_leaves() -> void:
	await _start()
	var pallet := _game._spawn_inbound(&"aepfel", 7)
	check(await _until(func() -> bool: return not _game.stower.cargo().is_empty()), "Er nimmt nichts auf")
	_game.progress.owned.erase(&"fahrer_stapler")
	# Er bringt zu Ende, was er auf der Gabel hat, stellt den Stapler ab und geht: Niemand verschwindet mitten in der Halle.
	await physics_frames(3)
	check(not _game.stower.is_hired() and _game.staff.count_of(&"fahrer_stapler") == 0, "Er bleibt ohne Ausbau eingestellt")
	check(await _until(func() -> bool: return _game.stower.truck == null, MINUTE * 3), "Er arbeitet ohne Ausbau weiter")
	check(is_instance_valid(pallet) and pallet.is_inside_tree() and pallet.collision_layer == Layers.GOODS and pallet.rack != null, "Seine Palette ist verloren")


## Eine verschobene Palette holt er auch neben dem Wareneingang, schief wie sie steht.
func test_he_finds_a_pushed_pallet() -> void:
	await _start()
	var pallet := _game._spawn_inbound(&"aepfel", 7)
	var area := Hall.INBOUND_AREA
	pallet.global_position = Vector3(area.get_center().x, 0, area.end.y + 1.5)
	pallet.rotation.y += 0.35
	check(await _until(func() -> bool: return pallet.rack != null, MINUTE * 3), "Verschobenes bleibt liegen: %s" % pallet.global_position)


## Schiebt sie jemand weg, während er anfährt, plant er neu, statt ins Leere zu greifen.
func test_he_plans_again_when_the_pallet_moves() -> void:
	await _start()
	var pallet := _game._spawn_inbound(&"aepfel", 7)
	var he := _game.stower
	check(await _until(func() -> bool: return he._pallet == pallet and not he._steps.is_empty()), "Er fährt nicht los")
	check(Shoving.move(pallet, Vector3(0, 0, 0.6), 0.2), "Sie lässt sich nicht schieben")
	await physics_frames(2)
	check(he._pallet != pallet or he._from.distance_to(pallet.global_position) < 0.05, "Er fährt zur alten Stelle")
	check(await _until(func() -> bool: return pallet.rack != null, MINUTE * 3), "Er findet sie nicht wieder")


## Was gerade jemand auf die Gabel nimmt oder schiebt, lässt er stehen.
func test_he_leaves_what_someone_moves() -> void:
	await _start(false)
	var pallet := _game._spawn_inbound(&"aepfel", 7)
	var he := _game.stower
	check(not he.is_needed(pallet), "Schon ohne Fahrzeug gebraucht")
	var vehicle: Vehicle = get_tree().get_nodes_in_group("vehicles")[0]
	vehicle.contact.pushes = pallet
	check(he.is_needed(pallet), "Er nimmt sie einem beim Schieben weg")
	vehicle.contact.pushes = null
	vehicle.contact.inside.assign([pallet])
	check(he.is_needed(pallet), "Er nimmt sie einem von der Gabel")
	vehicle.contact.inside.clear()


## Er ist fest wie jedes Fahrzeug. Wer in ihm steckt, kommt trotzdem heraus, und einsteigen kann man nicht.
func test_he_is_solid_but_traps_nobody() -> void:
	await _start()
	var he := _game.stower
	await physics_frames(3)
	he.set_physics_process(false)
	he.truck.position = Vector3(0, 0, 4)
	he.truck.rotation.y = PI / 2
	he.set_physics_process(true)
	he._pause = 1000.0
	he._steps.clear()
	await physics_frames(3)
	check(he.truck.collision_layer == Layers.VEHICLE, "Man läuft durch ihn hindurch")
	var player := _game.player
	player.global_position = Vector3(0, 0, 6.5)
	player.rig.yaw = 0.0
	Input.action_press("move_forward")
	await physics_frames(90)
	Input.action_release("move_forward")
	check(player.global_position.z > 4.4, "Man steht in ihm: %s" % player.global_position)
	check(not player._usable(he.truck), "Man kann in seinen Stapler steigen")
	# Mitten in ihm: Er gibt nach.
	he.truck.position = Vector3(player.global_position.x, 0, player.global_position.z)
	await physics_frames(3)
	check(he.is_letting_out() or player.global_position.distance_to(he.truck.position) > 0.8 and player.is_on_floor(),
			"Er klemmt jemanden ein: %s" % player.global_position)
	Input.action_press("move_forward")
	await physics_frames(90)
	Input.action_release("move_forward")
	check(player.global_position.distance_to(he.truck.position) > 1.0 and player.global_position.y < 0.2, "Man kommt nicht heraus: %s" % player.global_position)
	await physics_frames(3)
	check(not he.is_letting_out(), "Danach bleibt er durchlässig")
	# Für alle anderen ist er immer fest, auch wenn ihn ein Gerät streift. Sonst fahren sie durch ihn hindurch.
	var parked := HandJack.new()
	_game.add_child(parked)
	parked.position = he.truck.position + Vector3(0.3, 0, 0)
	await physics_frames(3)
	check(he.truck.collision_layer == Layers.VEHICLE, "Ein Gerät streift ihn, schon ist er für alle weg")


## Stellt sich jemand vor das Fach, in das er gerade einfährt, wartet er mit Abstand und fährt weiter, sobald frei ist.
func test_he_keeps_his_distance_to_people() -> void:
	await _start()
	var pallet := _game._spawn_inbound(&"aepfel", 0)
	check(await _until(func() -> bool: return not _game.stower.cargo().is_empty() and _game.stower._steps and _game.stower._steps[0][0] == Stower.Step.LIFT and _game.stower._slot), "Kommt nicht bis vor das Fach")
	var truck: Vehicle = _game.stower.truck
	var goal: Vector3 = _game.stower.claims()[0]
	var yaw: float = _game.stower._steps[0][2]
	# Zwischen Gabel und Fach.
	var spot := goal + Basis(Vector3.UP, yaw) * Vector3(0.9, 0, -0.6)
	_game.player.global_position = spot
	var near := INF
	for i in 60 * 20:
		_game.player.global_position = spot
		await physics_frames(1)
		var local := truck.to_local(spot)
		if absf(local.x) < 1.2 and local.z < 0.0:
			near = minf(near, -local.z)
	check(near > 2.1, "Kommt bis auf %.2f m heran" % near)
	check(pallet.rack == null, "Stellt sie jemandem vor die Füße")
	_game.player.global_position = Vector3(0, 0, 9)
	check(await _until(func() -> bool: return pallet.rack != null), "Fährt danach nicht weiter")


## Zwischen Gabel und Regal kommt jemand nicht heraus, solange er dort steht: Er setzt zurück und macht danach weiter.
func test_he_backs_out_when_someone_cannot_get_away() -> void:
	await _start()
	var pallet := _game._spawn_inbound(&"aepfel", 0)
	check(await _until(func() -> bool: return not _game.stower.cargo().is_empty() and _game.stower._steps and _game.stower._steps[0][0] == Stower.Step.LIFT and _game.stower._steps.any(func(one: Array) -> bool: return one[0] == Stower.Step.DROP)), "Kommt nicht bis vor das Fach")
	var truck: Vehicle = _game.stower.truck
	var goal: Vector3 = _game.stower._steps[1][1]
	var spot := goal + Basis(Vector3.UP, _game.stower._steps[0][2]) * Vector3(0.9, 0, -0.6)
	var stood := truck.position
	var most := 0.0
	var hit := false
	for i in 60 * 40:
		_game.player.global_position = spot
		await physics_frames(1)
		most = maxf(most, truck.position.distance_to(stood))
		hit = hit or _game.stower.is_letting_out()
		if most > 0.7:
			break
	check(most > 0.7 and not hit, "Setzt nicht zurück: %.1f m, durchlässig %s, %s bei %s, gebeten %d, Spieler %s" % [most, hit, _game.stower._steps.slice(0, 2), truck.position, _game.stower._vain, spot])
	check(pallet in _game.stower.cargo(), "Verliert dabei die Palette")
	_game.player.global_position = Vector3(0, 0, 9)
	check(await _until(func() -> bool: return pallet.rack != null), "Fährt danach nicht weiter")


## Unten liegt noch etwas, aber für den Auftrag zu wenig: So wird der Greifplatz nie leer. Die Reserve muss trotzdem herunter.
func test_he_refills_when_the_rest_is_too_little() -> void:
	await _start()
	_game.money = 100000
	_game.buy_upgrade(&"gang")
	_game.flow.phase = maxi(_game.flow.phase, 2)
	await physics_frames(60)
	var stores := get_tree().get_nodes_in_group("stores")
	var good := &""
	var reserve: Pallet
	var low: Pallet
	for store: Store in stores:
		for column in Store.PER_LEVEL:
			if low == null and store.slots[column] and store.slots[column].crates.size() > 4 and store.reserve_above(column).any(func(p: Pallet) -> bool: return p.crates and p.crates[0] == store.slots[column].crates[0]):
				low = store.slots[column]
				good = low.crates[0]
				reserve = store.reserve_above(column)[0]
	check(low != null, "Kein Fach mit Reserve")
	if low == null:
		return
	for pallet: Pallet in _game.pick_sources(good):
		while pallet.crates.size() > (3 if pallet == low else 0):
			pallet.remove_crate(good)
	var order := Order.new()
	order.lines = {good: 20} as Dictionary[StringName, int]
	_game.orders.append(order)
	check(await _until(func() -> bool: return reserve.global_position.y < 0.5 and reserve.rack != null, MINUTE * 3), "Reserve bleibt oben: %s" % [_game.flow.waiting([Flow.NACHSTELLEN]).map(func(work: Flow.Work) -> Vector3: return work.to)])
	check(low.crates.size() == 3, "Der Rest ist weg")
