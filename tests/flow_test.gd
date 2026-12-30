extends TestCase
## Die Kette des Lagers: Ein Auftrag läuft von der Warenannahme bis zur Warenabgabe, Geld gibt es erst dort,
## und es bremst immer genau eine Stelle.

const GOOD := &"aepfel"

var _game: Game
var _flow: Flow
var _order: Order
var _rack: Store


## Phase 2 mit Gang 1, dazu dieses Personal. Äpfel gibt es nur, wo der Test sie hinstellt.
func _start(staff := {}, shelves := true) -> void:
	Goods.moved = {}
	Goods.only_fruit = true
	if shelves:
		for good: StringName in Goods.CATALOG:
			Goods.moved[good] = &"regal"
	_game = add_scene("res://scenes/main.tscn")
	_game.weather._left = INF
	await physics_frames(5)
	_flow = _game.flow
	# Diese Proben rechnen die Kette nach Zeit: Die Stapler des Personals bleiben stehen.
	_game.staff.bodies = false
	_game.progress.level = 20
	_game.progress.owned.merge({&"gang": 1}, true)
	_game.progress.owned.merge(staff, true)
	for pallet: Pallet in get_tree().get_nodes_in_group("pallets"):
		if GOOD in pallet.crates or (pallet.fresh and pallet.rack == null):
			_remove(pallet)
	var racks := get_tree().get_nodes_in_group("racks")
	_rack = racks[0] if racks else null
	for pallet: Pallet in _rack.slots.duplicate() if _rack else []:
		if pallet:
			_remove(pallet)
	_order = _game.orders[0]
	_order.lines = {GOOD: 5}
	_order.quirks.clear()
	# Ein Auftrag aus einer Palette, damit die Abgabe sofort zahlt.
	if _order.job:
		_game.jobs.list.erase(_order.job)
		_order.job = null
	_game.orders.assign([_order])
	_flow.scan()


func clean_up() -> void:
	Goods.moved = {}
	Goods.only_fruit = false
	await super()


func _remove(pallet: Pallet) -> void:
	pallet.remove_from_group("pallets")
	pallet.set_carried(true)
	pallet.queue_free()


func _arrive() -> Pallet:
	var pallet := _game._spawn_inbound(GOOD, _game.free_inbound_slots()[0])
	_flow.scan()
	return pallet


func _in_rack(index: int, count: int) -> Pallet:
	var pallet := Pallet.create(GOOD, count)
	pallet.transform = _rack.slot_transform(index)
	_game.add_child(pallet)
	_rack.put(pallet, index)
	return pallet


## Lässt Kette und Personal arbeiten, bis die Bedingung gilt. Wahr, wenn sie rechtzeitig eintrat.
func _run(until: Callable, most := 300.0) -> bool:
	var time := 0.0
	while time < most:
		if until.call():
			return true
		_flow.tick(0.25)
		_game._let_staff_work(0.25)
		time += 0.25
	return until.call()


func _place_of(pallet: Pallet) -> StringName:
	if pallet.rack:
		return Flow.GREIFPLATZ if Flow.is_pick(pallet.rack, pallet.rack_slot) else Flow.RESERVE
	return Flow.station_at(pallet.global_position)


func test_order_runs_through_the_whole_chain() -> void:
	await _start({&"personal": 1, &"fahrer_stapler": 1, &"fahrer_bt": 1})
	check(_flow.phase >= 3 and Flow.dispatch, "Phase %d, noch kein Versandstellplatz" % _flow.phase)
	# Unten liegt ein Rest, zu wenig für den Auftrag. Der Nachschub kommt gerade an.
	var rest := _in_rack(0, 2)
	var supply := _arrive()
	var money := _game.money
	_game._let_staff_work(1.0)
	check(_order.helper < 0 and _flow.why_waiting(_order) == &"ware_fehlt", "Kommissionierer packt ohne Ware am Greifplatz: %s" % _flow.why_waiting(_order))
	check(_flow.gaps.size() == 1 and _flow.gaps[0].state == &"knapp", "Lücke am Greifplatz nicht erkannt: %s" % [_flow.gaps])
	check(_flow.find().get("id") == Flow.ANNAHME and _flow.find().get("task") == Flow.HOLEN, "Es bremst nicht die Warenannahme: %s" % _flow.find())
	var passed: Array[StringName] = []
	var watch := func() -> void:
		var place := _place_of(supply) if is_instance_valid(supply) else &""
		if place != &"" and place not in passed:
			passed.append(place)
	check(_run_watching(watch, func() -> bool: return _order.packed), "nicht gepackt, Palette kam bis %s, Arbeit: %s" % [passed, _tasks()])
	check(passed == [Flow.ANNAHME, Flow.BEREIT, Flow.RESERVE, Flow.GREIFPLATZ], "Weg des Nachschubs: %s" % [passed])
	check(_game.money == money and _game.orders.has(_order), "Geld schon vor der Warenabgabe")
	var packed: Array = get_tree().get_nodes_in_group("pallets").filter(func(pallet: Pallet) -> bool: return _order.matches(pallet))
	check(packed.size() == 1 and Flow.station_at(packed[0].global_position) == Flow.VERSAND, "fertige Palette steht nicht am Versandstellplatz")
	# Die leere Palette blieb im Fach, bis der Stapler sie geholt hat.
	var empties := _flow.empties
	check(_run_watching(watch, func() -> bool: return not _game.orders.has(_order)), "kam nicht zur Warenabgabe: %s" % _tasks())
	check(_game.money > money, "an der Warenabgabe kein Geld")
	check(_run_watching(watch, func() -> bool: return not is_instance_valid(rest) or rest.is_queued_for_deletion()), "leere Palette nicht abgeräumt")
	check(_flow.empties == empties + 1, "Leerpaletten nicht gezählt")
	check(_rack.slots[0] != rest, "Greifplatz noch blockiert")


func _run_watching(watch: Callable, until: Callable) -> bool:
	return _run(func() -> bool:
		watch.call()
		return until.call())


func _tasks() -> Array:
	return _flow.open().map(func(work: Flow.Work) -> String: return "%s%s" % [work.task, "!" if work.is_blocked() else ""])


func test_without_transport_it_jams() -> void:
	await _start({&"personal": 1})
	_in_rack(0, 28)
	_flow.scan()
	var money := _game.money
	check(_run(func() -> bool: return _order.packed), "nicht gepackt: %s" % _flow.why_waiting(_order))
	check(not _run(func() -> bool: return not _game.orders.has(_order), 60.0), "ohne BT-Fahrer verladen")
	var report := _flow.find()
	check(report.get("id") == Flow.VERSAND and report.get("why") == &"niemand" and report.get("remedy") == &"rolle:bt", "Stau am Versandstellplatz nicht erkannt: %s" % report)
	check(_flow.bottleneck() == Flow.VERSAND, "Engpass: %s" % _flow.bottleneck())
	var station: Dictionary = _flow.stations().filter(func(entry: Dictionary) -> bool: return entry.id == Flow.VERSAND)[0]
	check(station.state == Flow.STUCK and station.amount == 1 and station.remedy == &"rolle:bt", "Station für die Anzeige: %s" % station)
	# Ist der Versandstellplatz voll, fängt niemand mehr an.
	for index in Flow.room(Flow.VERSAND):
		var block := Pallet.create(GOOD, 3)
		block.position = Flow.slot(Flow.VERSAND, index)
		_game.add_child(block)
	var next := Order.new()
	next.lines = {GOOD: 2}
	_game.orders.append(next)
	_flow.scan()
	_game._let_staff_work(1.0)
	check(next.helper < 0 and _flow.why_waiting(next) == &"kein_platz", "packt weiter, obwohl kein Platz ist: %s" % _flow.why_waiting(next))
	# Der Spieler fährt die Palette selbst zur Warenabgabe.
	var pallet: Pallet = get_tree().get_nodes_in_group("pallets").filter(func(each: Pallet) -> bool: return _order.matches(each))[0]
	var lane := Hall.outbound_lane(_order.lane).get_center()
	pallet.global_position = Vector3(lane.x, 0, lane.y)
	_game._on_pallet_dropped(pallet)
	check(not _game.orders.has(_order) and _game.money > money, "Abgabe von Hand zählt nicht")


func test_phases_follow_investments() -> void:
	var progress := Progress.new()
	progress.level = 20
	check(Flow.phase_of(progress) == 1, "Beginn ist nicht das Tutorial")
	progress.owned[&"personal"] = 1
	check(Flow.phase_of(progress) == 1, "Phase 3 ohne Gang 1")
	progress.owned[&"gang"] = 1
	check(Flow.phase_of(progress) == 3, "Gang 1 und Personal sind nicht Phase 3")
	progress.owned[&"obst"] = 1
	check(Flow.phase_of(progress) == 4, "Obst ist kein Lagerwachstum")
	progress.owned[&"rolltor"] = 1
	check(Flow.phase_of(progress) == 4, "Das Rolltor allein ist schon Automatisierung")
	progress.owned[&"leitstand"] = 1
	check(Flow.phase_of(progress) == 5, "Leitstand ist keine Automatisierung")
	for entry: Dictionary in Balance.PHASES:
		check((entry.needs as Dictionary).keys().all(func(id: StringName) -> bool: return Progress.is_known(id)), "unbekannte Investition in %s" % entry.name)
	await _start()
	check(_flow.phase == 2 and _flow.next_phase().phase == 3 and &"personal" in _flow.next_phase().ids, "nächste Phase: %s" % _flow.next_phase())
	_flow.tick(0.3)
	var ids: Array = _flow.stations().map(func(entry: Dictionary) -> StringName: return entry.id)
	check(ids == [Flow.ANNAHME, Flow.BEREIT, Flow.RESERVE, Flow.GREIFPLATZ, Flow.PACKEN, Flow.ABGABE], "Stationen in Phase 2: %s" % [ids])
	# Die Phase geht nie zurück und übersteht den Spielstand. Alte Spielstände ordnen sich nach ihrem Besitz ein.
	_flow.phase = 4
	_flow.from_save(_flow.to_save())
	check(_flow.phase == 4, "Phase nicht gespeichert")
	_flow.phase = 1
	_flow.from_save({})
	check(_flow.phase == 2, "alter Spielstand landet in Phase %d" % _flow.phase)


func test_areas_are_free() -> void:
	await _start({}, false)
	for id: StringName in Flow.areas:
		var area: Rect2 = Flow.areas[id]
		check(Flow.room(id) >= 6, "%s hat nur %d Plätze" % [id, Flow.room(id)])
		for store: Store in get_tree().get_nodes_in_group("stores"):
			check(not Planner.area_of(store).intersects(area), "%s liegt auf einem Lagerplatz" % id)
		check(not area.intersects(Hall.INBOUND_AREA), "%s liegt in der Warenannahme" % id)
		for lane in Hall.outbound_gates().size():
			check(not area.intersects(Hall.outbound_lane(lane)), "%s liegt auf einer Ladebahn" % id)
		check(not area.grow(0.6).has_point(Vector2(Hall.EMPTY_STACK.x, Hall.EMPTY_STACK.z)), "%s liegt auf den Leerpaletten" % id)
		check(Flow.station_at(Flow.slot(id, Flow.room(id) - 1)) == id, "Plätze von %s liegen nicht in der Fläche" % id)


## Jede leere Palette bringt erst mit der Pappresse Geld, und das Rolltor macht nur den BT schneller.
func test_press_and_gate_do_something() -> void:
	await _start()
	var money := _game.money
	_flow.clear_away(_in_rack(0, 0))
	check(_game.money == money, "Pappe bringt ohne Presse Geld")
	_game.progress.owned[&"presse"] = 1
	_flow.clear_away(_in_rack(1, 0))
	check(_game.money > money, "Die Pappresse bringt nichts")
	var before := {}
	for task: StringName in Balance.FLOW_HANDLING:
		before[task] = _flow._time(_work_of(task))
	_game.progress.owned[&"rolltor"] = 1
	for task: StringName in Balance.FLOW_HANDLING:
		var now := _flow._time(_work_of(task))
		check(now < before[task] if Flow.TASKS[task].role == &"bt" else now == before[task], "%s: %.1f statt %.1f s" % [task, now, before[task]])


func _work_of(task: StringName) -> Flow.Work:
	var work := Flow.Work.new()
	work.task = task
	work.from = Vector3.ZERO
	work.to = Vector3(20, 0, 0)
	return work


## Mit dem Leitstand holt der Stapler Reserve, bevor unten etwas fehlt.
func test_control_desk_refills_ahead() -> void:
	await _start()
	_in_rack(0, 5)
	_in_rack(3, Goods.per_pallet(GOOD))
	var refills := func() -> bool:
		_flow.scan()
		return _flow._works.any(func(work: Flow.Work) -> bool: return work.task == Flow.NACHSTELLEN)
	check(not refills.call(), "Ohne Leitstand wird nachgefüllt, obwohl es unten reicht")
	_game.progress.owned[&"leitstand"] = 1
	check(refills.call(), "Mit Leitstand wird nicht früher nachgefüllt")


## Nach vielen Vorgängen und nach dem Laden zeigt die Kette nur auf Fächer, die wirklich frei sind,
## jedes höchstens einmal und immer auf das nächste.
func test_free_slots_stay_true() -> void:
	await _start({&"gang": 3})
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var goods := Goods.listed()
	for step in 240:
		var stores := get_tree().get_nodes_in_group("stores")
		var store: Store = stores[rng.randi() % stores.size()]
		var index := rng.randi() % store.slots.size()
		if store.slots[index]:
			_remove(store.slots[index])
		else:
			var pallet := Pallet.create(goods[rng.randi() % goods.size()], 1 + rng.randi() % 8)
			_game.add_child(pallet)
			pallet.global_transform = store.slot_transform(index)
			store.put(pallet, index)
		if step % 12 == 0:
			var fresh := Pallet.create(goods[rng.randi() % goods.size()], 8)
			fresh.fresh = true
			_game.add_child(fresh)
			fresh.global_position = Hall.inbound_slot(rng.randi() % 6)
			_check_free_slots("Schritt %d" % step)
			_remove(fresh)
	var save := _game.to_save()
	_game.free()
	var again: Game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	again._saved = save
	add_child(again)
	_game = again
	_flow = again.flow
	await physics_frames(5)
	_check_free_slots("Nach dem Laden")


func _check_free_slots(when: String) -> void:
	_flow.scan()
	var given := []
	for work in _flow._works:
		if work.store == null:
			continue
		check(work.store.slots[work.slot] == null, "%s: Fach %d ist belegt" % [when, work.slot])
		check([work.store, work.slot] not in given, "%s: Fach %d ist doppelt vergeben" % [when, work.slot])
		given.append([work.store, work.slot])
	# Gegenprobe: jedes Fach einzeln, wie man es von Hand suchte.
	var free := {}
	for store: Store in get_tree().get_nodes_in_group("stores"):
		free[store] = range(store.slots.size()).filter(func(index: int) -> bool: return store.slots[index] == null)
	for good: StringName in Goods.listed():
		var pallet := Pallet.create(good, 8)
		_game.add_child(pallet)
		pallet.global_position = Hall.inbound_slot(0)
		var least := INF
		for store: Store in free:
			for index: int in free[store] if store.takes(pallet) else []:
				least = minf(least, store.slot_spot(index).distance_to(pallet.global_position)
						- (15.0 if store.amount_of(good) > 0 else 0.0))
		var place := _flow._best(free, pallet)
		var found := INF
		if place:
			found = (place[0] as Store).slot_spot(place[1]).distance_to(pallet.global_position) \
					- (15.0 if (place[0] as Store).amount_of(good) > 0 else 0.0)
		check(is_equal_approx(found, least) or found == least, "%s: %s steht %.1f statt %.1f m weit" % [when, good, found, least])
		_remove(pallet)
