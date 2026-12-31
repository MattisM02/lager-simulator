extends TestCase
## Aufträge über mehrere Paletten: bereitstellen, zurückholen, unperfekt abgeben, auf einmal bezahlen.

const LINES := {&"aepfel": 8, &"zitronen": 4}

var _game: Game


func _start() -> void:
	_game = add_scene("res://scenes/main.tscn")
	_game.weather._left = INF
	_game.orders.clear()
	_game.jobs.list.clear()
	_game._order_timer = INF
	_game._rush_timer = INF
	_game._demand_timer = INF
	# Neue Paletten sollen im Test alle gleich sein, also ohne Besonderheiten.
	_game.progress.variety.today = &"normal"
	for pallet: Pallet in get_tree().get_nodes_in_group("pallets"):
		if pallet.rack == null:
			pallet.free()
	_game.player.global_position = Vector3(0, 0, 9)
	await physics_frames(3)


func _order(number: int) -> Order:
	var order := Order.new()
	order.number = number
	order.lines = LINES.duplicate()
	order.reward = 100
	_game.orders.append(order)
	return order


func _job(size: int) -> Job:
	_game.jobs.begin(_order(901), size)
	return _game.jobs.list[-1]


## Stellt eine Palette mit dieser Ware in die Bahn, als hätte man sie gerade abgesetzt. spot: der wievielte Platz.
func _drop(goods: Dictionary, spot := 0, lane := 0) -> Pallet:
	var area := Hall.outbound_lane(lane)
	var crates: Array[StringName] = []
	for good: StringName in goods:
		for i in goods[good]:
			crates.append(good)
	var at := Vector3(area.position.x + 0.8 + spot % 2 * 1.4, 0, area.end.y - 0.8 - spot / 2 * 1.0)
	var pallet := _game._add_pallet(crates, Transform3D(Basis.IDENTITY, at))
	_game._on_pallet_dropped(pallet)
	return pallet


func test_job_sizes_grow_and_fit_a_truck() -> void:
	var rng := RandomNumberGenerator.new()
	var before := 0.0
	for level: int in [1, 3, 6, 9]:
		var sizes := Order.sizes_at(level)
		check(sizes.keys().max() <= Truck.CAPACITY, "Stufe %d passt nicht in den Lkw" % level)
		var sum := 0.0
		for i in 400:
			var size := Order.job_size(level, rng)
			check(size in sizes, "Stufe %d würfelt %d" % [level, size])
			sum += size
		check(sum / 400 > before, "Stufe %d wächst nicht" % level)
		before = sum / 400
	check(Order.sizes_at(9).keys().min() == 3 and Order.sizes_at(9).keys().max() == 6, "Später sind es nicht 3 bis 6")
	for i in range(1, Truck.CAPACITY + 1):
		check(Balance.JOB_BONUS[i] >= Balance.JOB_BONUS[i - 1], "Größer zahlt je Palette weniger")
	check(Balance.JOB_BONUS[1] == 0.0 and Balance.JOB_BONUS[2] > 0.0, "Zwei Paletten zahlen nicht mehr als zweimal eine")


func test_job_first_is_single_and_small_ones_stay_on_offer() -> void:
	await _start()
	_game._new_order(false)
	check(_game.orders[0].job == null, "Der allererste Auftrag hat mehrere Paletten")
	_game.progress.stats[&"shipped"] = 20
	_game.progress.level = 9
	for round in 12:
		_game.orders.clear()
		_game.jobs.list.clear()
		for i in 4:
			_game._new_order(false)
		check(_game.jobs.count_open() == 4, "%d Aufträge statt 4" % _game.jobs.count_open())
		check(_game.orders.any(func(order: Order) -> bool: return order.job == null or order.job.size < 3), "Kein kleiner dabei")
		for lane in Hall.outbound_gates().size():
			check(_game.jobs.booked(lane) <= Balance.LANE_ROOM, "WA %d ist überbucht: %d" % [lane + 1, _game.jobs.booked(lane)])


func test_job_pays_at_once_when_the_last_pallet_stands() -> void:
	await _start()
	var job := _job(3)
	var money := _game.money
	var seen := []
	_game.staged.connect(func(order: Order) -> void: seen.append(order.job.staged.size()))
	var pallets: Array[Pallet] = []
	var due := 0
	for i in 3:
		check(_game.orders.size() == 1 and _game.orders[0].job == job, "Palette %d liegt nicht aus" % (i + 1))
		check(_game.money == money, "Schon vorher Geld")
		var order := _game.orders[0]
		order.quirks.clear()
		order.rare = &""
		pallets.append(_drop(order.lines, i))
		due += order.earned
		if i < 2:
			check(order.earned > roundi(order.reward * _game.reward_factor(true) * 1.1), "Kein Zuschlag für die Größe")
			check(pallets[i].staged == order and pallets[i].collision_layer != 0, "Palette %d steht nicht fest in der Bahn" % (i + 1))
	check(seen == [1, 2, 3], "Bereitgestellt gemeldet: %s" % [seen])
	check(_game.money == money + due, "%d statt %d bezahlt" % [_game.money - money, due])
	check(_game.progress.stat(&"own") == 3, "%d Paletten gezählt" % _game.progress.stat(&"own"))
	check(job not in _game.jobs.list and _game.orders.is_empty(), "Der Auftrag bleibt offen")
	var truck := _game.truck_at(0)
	for i in 100:
		if truck.state != Truck.State.DOCKED:
			break
		await physics_frames(10)
	check(truck.state != Truck.State.DOCKED and truck.freight().size() == 3, "Der Lkw fährt nicht mit allen dreien ab")


## Die erste von mehreren bleibt stehen, bis die übrigen da sind: Das sagt das Spiel, auf Deutsch und Englisch.
func test_job_says_that_a_pallet_waits_for_the_rest() -> void:
	for language: String in ["de", "en"]:
		await _start()
		TranslationServer.set_locale(language)
		var said: Array[String] = []
		_game.message.connect(func(text: String) -> void: said.append(text))
		var job := _job(2)
		for i in 2:
			var order := _game.orders[0]
			order.quirks.clear()
			order.rare = &""
			said.clear()
			var pallet := _drop(order.lines, i)
			var waits := "Palette 1 von 2 steht bereit" if language == "de" else "Pallet 1 of 2 is ready"
			var last := "Palette 2 von 2 steht bereit" if language == "de" else "Pallet 2 of 2 is ready"
			if i == 0:
				check(said == [waits], "%s, erste von zwei: %s" % [language, said])
				# Wird nur neu gezählt, was schon dasteht, kommt die Meldung nicht noch einmal.
				pallet.crates.append(&"aepfel")
				await physics_frames(40)
				check(pallet.staged == order and said == [waits], "%s, nachgelegt: %s" % [language, said])
				pallet.crates.pop_back()
				await physics_frames(40)
			else:
				check(job not in _game.jobs.list and not said.has(last), "%s, letzte: %s" % [language, said])
		TranslationServer.set_locale("de")
		await clean_up()
	# Ein Auftrag aus einer einzigen Palette geht sofort weg und meldet nichts davon.
	await _start()
	var alone: Array[String] = []
	_game.message.connect(func(text: String) -> void: alone.append(text))
	var single := _order(902)
	_drop(single.lines)
	check(not alone.any(func(text: String) -> bool: return "steht bereit" in text), "Einzelne Palette meldet: %s" % [alone])


func test_job_pallet_can_be_taken_back() -> void:
	await _start()
	var job := _job(2)
	var order := _game.orders[0]
	var pallet := _drop(LINES)
	check(order in job.staged, "Nicht bereitgestellt")
	pallet.set_carried(true)
	await physics_frames(20)
	check(order not in job.staged and _game.orders[0] == order and pallet.staged == null, "Zurückgeholt, zählt aber weiter")
	pallet.set_carried(false)
	_game._on_pallet_dropped(pallet)
	check(order in job.staged and _game.progress.streak == 1, "Zweimal abgestellt gibt %d in Serie" % _game.progress.streak)


func test_job_flawed_pallet_pays_less_but_never_below_zero() -> void:
	await _start()
	var order := _order(1)
	var full := _game.reward_for(order, true)
	var pay := func(goods: Dictionary) -> float:
		var pallet := Pallet.new()
		for good: StringName in goods:
			for i in goods[good]:
				pallet.crates.append(good)
		order.check(pallet)
		pallet.free()
		return order.share
	check(pay.call(LINES) == 1.0 and order.flaws.is_empty(), "Vollständig ist nicht voll bezahlt")
	check(pay.call({&"aepfel": 8, &"zitronen": 4, &"tomaten": 3}) == 1.0 and order.flaws == {"wrong": 3}, "Überzähliges ändert den Lohn")
	# Wer weniger packt, bekommt nie mehr je Arbeit als für die volle Palette.
	var before := 1.0
	for apples in range(8, -1, -1):
		for bananas in range(4, -1, -1):
			var share: float = pay.call({&"aepfel": apples, &"zitronen": bananas})
			var work := (Goods.in_crates(&"aepfel", apples) + Goods.in_crates(&"zitronen", bananas)) / (Goods.in_crates(&"aepfel", 8) + Goods.in_crates(&"zitronen", 4))
			check(share >= 0.0 and share <= work + 0.001, "%d/%d zahlt %.2f für %.2f Arbeit" % [apples, bananas, share, work])
	for apples in range(7, -1, -1):
		var share: float = pay.call({&"aepfel": apples, &"zitronen": 4})
		check(share < before or share == 0.0, "Eine fehlende Kiste mehr kostet nichts")
		before = share
	check(full > 0, "Kein Lohn")


func test_job_flawed_single_waits_before_it_leaves() -> void:
	await _start()
	var order := _order(1)
	var full := _game.reward_for(order, true)
	var money := _game.money
	var pallet := _drop({&"aepfel": 6, &"zitronen": 4})
	check(_game.money == money and order.job != null and order.job.closing > 0.0, "Unvollständig ist sofort weg")
	check(order.earned > 0 and order.earned < full, "%d statt weniger als %d" % [order.earned, full])
	check(_game.progress.streak == 0 and order.haste == 1.0, "Unvollständig zählt für Serie oder Bestzeit")
	# Zurückgeholt und nachgebessert gibt es den vollen Lohn.
	pallet.set_carried(true)
	await physics_frames(20)
	pallet.crates.append_array([&"aepfel", &"aepfel"] as Array[StringName])
	pallet.set_carried(false)
	_game._on_pallet_dropped(pallet)
	check(_game.money >= money + full, "Nachgebessert zahlt %d statt %d" % [_game.money - money, full])
	var paid := []
	_game.paid.connect(func(amount: int, _at: Vector3, _by_hand: bool) -> void: paid.append(amount))
	order = _order(2)
	_drop({&"aepfel": 6, &"zitronen": 4}, 2)
	await physics_frames(ceili((Balance.JOB_GRACE + 0.5) * 60))
	# Eine neue Lagerstufe legt noch etwas dazu, darum zählt die Buchung und nicht der Kontostand.
	check(paid == [order.earned] and order.earned > 0, "Nach der Frist %s statt %d" % [paid, order.earned])


func test_job_empty_and_stock_pallets_do_not_count() -> void:
	await _start()
	_order(1)
	for goods: Dictionary in [{}, {&"tomaten": 6}, {&"aepfel": 40}]:
		var pallet := _drop(goods)
		check(_game.orders.size() == 1 and pallet.staged == null, "%s gilt als abgegeben" % goods)
		pallet.free()


func test_job_staff_leaves_yours_alone_and_counts_in_its_own() -> void:
	await _start()
	_game.progress.owned[&"personal"] = 1
	var job := _job(2)
	_drop(LINES)
	var next := _game.orders[0]
	next.quirks.clear()
	next.lines = {&"aepfel": 1}
	_game._add_pallet([&"aepfel", &"aepfel", &"aepfel"] as Array[StringName], Transform3D(Basis.IDENTITY, Vector3(0, 0, 4)))
	_game._let_staff_work(0.01)
	check(next.helper < 0, "Das Personal nimmt einem den Auftrag weg")
	job.own = false
	_game._let_staff_work(0.01)
	check(next.helper == 0, "Das Personal arbeitet nicht mit")
	var money := _game.money
	var there := next.lines.duplicate()
	_game._let_staff_work(2.0 * _game.progress.work_time())
	check(job.staged.size() == 2 and _game.money > money, "Die Palette des Personals zählt nicht (%s)" % there)


func test_job_goods_on_staged_pallets_are_not_stock() -> void:
	await _start()
	var before := _game.stock()
	_job(2)
	var pallet := _drop(LINES)
	check(_game.stock() == before, "Bereitgestelltes gilt als Vorrat")
	check(pallet not in _game._open_pallets(), "Das Personal bedient sich daran")


func test_job_knows_its_next_pallets_early() -> void:
	await _start()
	var job := _job(3)
	await physics_frames(600)
	check(job.ahead.size() == 2 and job.ahead.all(func(order: Order) -> bool: return not order.lines.is_empty()), "%d von 2 bekannt" % job.ahead.size())
	var next: Order = job.ahead[0]
	_drop(LINES)
	check(_game.orders.size() == 1 and _game.orders[0] == next and job.ahead.size() == 1, "Es kommt nicht die angekündigte")


func test_job_survives_saving() -> void:
	await _start()
	var job := _job(3)
	var first := _game.orders[0]
	_drop(LINES)
	var data := _game.to_save()
	var saved: Array = data.jobs[0]
	check(saved[1] == 3 and (saved[5] as Array).size() == 1, "Falsch gespeichert: %s" % [saved])
	_game.orders.clear()
	_game.jobs.list.clear()
	for entry: Array in data.orders:
		_game.orders.append(Order.from_save(entry))
	var pallets: Array[Pallet] = []
	for entry: Array in data.pallets:
		pallets.append(_game._add_pallet(entry[1], entry[0]))
	_game.jobs.from_save(data.jobs, pallets)
	var again := _game.jobs.list[0]
	check(again != job and again.size == 3 and again.staged.size() == 1 and again.staged[0].earned == first.earned, "Bereitgestelltes geht verloren")
	check(again.staged[0].place.staged == again.staged[0], "Die Palette weiß nichts mehr davon")
	check(_game.orders.size() == 1 and _game.orders[0].job == again, "Die nächste Palette gehört nicht mehr dazu")
	# Ältere Spielstände: Jeder Auftrag ist eine Palette.
	var old := Order.from_save([7, 0, 100, {&"aepfel": 4}, 0.0, [], 0.0, &"", 0])
	check(old.job == null and old.job_number == -1 and old.size_factor() == 1.0, "Alte Aufträge ändern sich")


func test_job_rush_is_always_one_pallet() -> void:
	await _start()
	_game.progress.stats[&"shipped"] = 5
	_job(3)
	for i in 6:
		var order := _game._rushable()
		check(order == null or order.job == null, "Eilig über mehrere Paletten")
	check(_game.orders.size() <= 7, "Verworfene bleiben liegen")
