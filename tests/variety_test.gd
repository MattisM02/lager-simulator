extends TestCase
## Abwechslung: Besonderheiten von Aufträgen und Tagen, und die Kurve bis Stunde 15.

const Model := preload("res://tools/curve_model.gd")

var _game: Game


func _start() -> void:
	Goods.moved = {}
	_game = add_scene("res://scenes/main.tscn")
	_game.weather._left = INF
	_game.orders.clear()
	_game._order_timer = INF
	_game._rush_timer = INF
	_game._demand_timer = INF
	await physics_frames(3)


func clean_up() -> void:
	Goods.moved = {}
	Hall.express = false
	Site.current = 0
	Variety.guest = -1
	await super()


func _order(number: int, lines: Dictionary, lane := 0) -> Order:
	var order := Order.new()
	order.number = number
	order.lane = lane
	order.lines = lines
	order.reward = 100
	_game.orders.append(order)
	return order


func _pallet(goods: Array) -> Pallet:
	var pallet := Pallet.create()
	for good: StringName in goods:
		for i in 4:
			pallet.crates.append(good)
	_game.add_child(pallet)
	return pallet


## Verlädt die Palette von Hand und nennt den Lohn.
func _ship(order: Order, pallet: Pallet) -> int:
	var before := _game.money
	_game.progress.streak = 0
	_game._ship(order, pallet)
	return _game.money - before


func test_tables_are_complete() -> void:
	var game := Glyph.new(&"folge")
	game.free()
	var signs := FileAccess.get_file_as_string("res://scripts/ui/glyph.gd")
	for id: StringName in Variety.QUIRKS:
		var row: Dictionary = Variety.QUIRKS[id]
		check(row.steps.size() == row.pay.size(), "%s: nicht je Schwierigkeit ein Lohn" % id)
		check(row.steps.size() <= Balance.QUIRK_GRADES.size() + 1, "%s: unerreichbare Schwierigkeit" % id)
		for i in range(1, row.pay.size()):
			check(row.pay[i] > row.pay[i - 1], "%s zahlt für Schwereres nicht mehr" % id)
		check(signs.contains("&\"%s\":" % row.sign), "%s hat kein Zeichen" % id)
	for id: StringName in Variety.DAYS:
		var day: Dictionary = Variety.DAYS[id]
		check(id == &"normal" or signs.contains("&\"%s\":" % day.sign), "%s hat kein Zeichen" % id)
	for pair in Variety.PAIRS:
		check(pair.ids.all(func(id: StringName) -> bool: return Variety.QUIRKS.has(id)), "%s gibt es nicht" % [pair.ids])


func _dressed(variety: Variety) -> Array:
	var result := []
	for number in range(1, 60):
		var rng := RandomNumberGenerator.new()
		rng.seed = number
		var order := Order.random(number, rng)
		variety.dress(order, 100)
		result.append([order.lane, order.quirks.map(func(quirk: Quirk) -> Array: return quirk.to_save())])
	for number in range(1, 80):
		result.append(variety.offers(number))
	return result


## Der Startwert steht im Spielstand: Nach dem Laden kommt dasselbe wie ohne.
func test_same_seed_brings_the_same() -> void:
	var first := Variety.new()
	first.start(77)
	first.day = 20
	first.seen = {&"folge": true, &"ruhig": true, &"paar": true, &"fenster": true}
	first.done = {&"ruhig": [3, 1]}
	var second := Variety.new()
	second.from_save(bytes_to_var(var_to_bytes(first.to_save())))
	var other := Variety.new()
	other.from_save(first.to_save())
	other.seed_value = 78
	var here := _dressed(first)
	check(here == _dressed(second), "Nach dem Laden kommt anderes")
	check(here != _dressed(other), "Der Startwert ändert nichts")


func test_quirks_come_one_after_the_other() -> void:
	var variety := Variety.new()
	variety.start(5)
	var came: Array[StringName] = []
	variety.appeared.connect(func(id: StringName) -> void: came.append(id))
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for number in range(1, 80):
		var order := Order.random(number, rng)
		variety.dress(order, number - 1)
		if number <= int(Variety.QUIRKS[&"folge"].after):
			check(order.quirks.is_empty(), "Auftrag %d ist schon besonders" % number)
	check(came == [&"folge", &"ruhig", &"paar", &"fenster"], "Reihenfolge: %s" % [came])
	var order := Order.random(90, rng)
	variety.dress(order, 90, Balance.QUIRK_MOST)
	check(order.quirks.is_empty(), "Mehr besondere zugleich als erlaubt")


## Wer etwas oft genug schafft, bekommt es schwerer; leichter wird es nie, verlieren kann man nichts.
func test_success_raises_the_grade() -> void:
	var variety := Variety.new()
	var reached: Array[int] = []
	variety.grade_reached.connect(func(_id: StringName, grade: int) -> void: reached.append(grade))
	for grade in Balance.QUIRK_GRADES.size():
		for i in Balance.QUIRK_GRADES[grade]:
			check(variety.grade(&"ruhig") == grade, "Zu früh auf Stufe %d" % variety.grade(&"ruhig"))
			variety.succeed(&"ruhig", grade)
	check(reached == [1, 2, 3, 4], "Stufen: %s" % [reached])
	for i in 50:
		variety.succeed(&"ruhig", 4)
	check(variety.grade(&"ruhig") == 4, "Es geht über die letzte Stufe hinaus")


## Schwerer als Stufe 3 wird nie verlangt. Darüber ist Kür: spät, freiwillig und ohne Verlust.
func test_the_hardest_steps_are_a_bonus() -> void:
	await _start()
	var variety := Variety.new()
	variety.start(3)
	for id: StringName in Variety.QUIRKS:
		variety.seen[id] = true
		for at in Balance.QUIRK_GRADES.size():
			for i in Balance.QUIRK_GRADES[at]:
				variety.succeed(id, at)
	var bravura := 0
	for number in range(1, 400):
		var early := _order(number, {&"aepfel": 20, &"gurken": 8})
		var late := _order(number, {&"aepfel": 20, &"gurken": 8})
		variety.dress(early, Balance.BRAVURA_AFTER - 1)
		variety.dress(late, Balance.BRAVURA_AFTER)
		for quirk in early.quirks:
			check(quirk.grade <= Balance.QUIRK_MUST and quirk.reach == quirk.grade, "Zu früh Kür: %s %d" % [quirk.id, quirk.reach])
		for quirk in late.quirks:
			check(quirk.grade <= Balance.QUIRK_MUST, "Verlangt Stufe %d" % (quirk.grade + 1))
			bravura += int(quirk.reach == 4)
	check(bravura > 20, "Kür kommt nur %d-mal" % bravura)


func test_bravura_pays_less_step_by_step() -> void:
	await _start()
	var order := _order(1, {&"aepfel": 28})
	for id: StringName in [&"paar", &"fenster"]:
		var quirk := Quirk.new(id, 4)
		quirk.left = quirk.step()
		var full := quirk.pay()
		check(quirk.grade == 2 and is_equal_approx(quirk.time_left(), quirk.step(4)), "%s beginnt nicht mit der Kür" % id)
		quirk.left = quirk.step() - quirk.step(4) - 1.0
		var less := quirk.pay()
		check(quirk.is_met(order, null) and quirk.best() == 3 and less < full, "%s fällt nicht auf Stufe 4" % id)
		quirk.left = 0.5
		check(quirk.is_met(order, null) and is_equal_approx(quirk.pay(), Quirk.new(id, 2).pay()), "%s: Ohne Kür gibt es nicht den normalen Zuschlag" % id)
		quirk.left = 0.0
		check(not quirk.is_met(order, null), "%s gilt nach der Frist" % id)
	var smooth := Quirk.new(&"ruhig", 4)
	var pallet := Pallet.new()
	pallet.strain = smooth.step(4)
	check(smooth.best(pallet) == 4, "Ganz ruhig ist keine Kür")
	pallet.strain = smooth.step()
	check(smooth.best(pallet) == 2 and smooth.is_met(order, pallet), "Ruhig genug reicht nicht")
	pallet.free()
	var again := Quirk.from_save(smooth.to_save())
	check(again.reach == 4 and again.grade == 2, "Kür fehlt nach dem Laden")
	check(Quirk.from_save([&"fenster", 4, [], 0, 0.0, 12.0]).grade == 2, "Alter Stand verlangt noch Stufe 5")


func test_stacking_in_order_pays_more() -> void:
	await _start()
	var order := _order(50, {&"aepfel": 16, &"gurken": 12})
	var quirk := Quirk.new(&"folge", 0)
	quirk.goods.assign([&"gurken"])
	order.quirks = [quirk]
	order.sort_lines({&"aepfel": 1.0, &"gurken": 2.0})
	check(order.lines.keys()[0] == &"gurken", "Was nach unten gehört, steht nicht zuerst")
	check(order.is_early(&"aepfel", {&"gurken": 8}) and not order.is_early(&"aepfel", {&"gurken": 12}) and not order.is_early(&"gurken", {}), "Falsche Ware gilt als dran")
	var right := _pallet([&"gurken", &"gurken", &"gurken", &"aepfel", &"aepfel", &"aepfel", &"aepfel"])
	var wrong := _pallet([&"aepfel", &"gurken", &"gurken", &"gurken", &"aepfel", &"aepfel", &"aepfel"])
	check(is_equal_approx(QuirkWatch.factor(order, right), quirk.pay()), "Richtig gestapelt zahlt nicht mehr")
	check(QuirkWatch.factor(order, wrong) == 1.0 and quirk.is_lost(order, wrong), "Falsch gestapelt zahlt mehr")
	check(order.matches(wrong), "Falsch gestapelt wird nicht mehr angenommen")
	var pay := _ship(order, right)
	check(pay == roundi(100 * quirk.pay()), "Lohn %d" % pay)
	check(_game.progress.variety.total() == 1, "Der Erfolg zählt nicht")


## Der Wegweiser führt zuerst zu dem, was unten liegen muss, auch wenn anderes näher am Anfang des Wegs steht.
func test_guide_follows_the_stack() -> void:
	await _start()
	var jack: PalletJack = get_tree().get_nodes_in_group("vehicles").filter(func(vehicle: Vehicle) -> bool: return vehicle is PalletJack)[0]
	jack.grab(Pallet.create())
	var order := _order(50, {&"zitronen": 12, &"nektarinen": 16})
	var ways := _game.ways()
	var goods := order.lines.keys()
	goods.sort_custom(func(a: StringName, b: StringName) -> bool: return ways[a] < ways[b])
	check(Guide.next_step(_game).good == goods[0], "Ohne Vorgabe kommt nicht das Erste am Weg")
	var quirk := Quirk.new(&"folge", 0)
	quirk.goods.assign([goods[1]])
	order.quirks = [quirk]
	_game._sort_orders()
	check(Guide.next_step(_game).good == goods[1], "Der Wegweiser führt nicht zur untersten Ware")
	# Zu früh gegriffen: Hinweis und Wegweiser sagen dasselbe, nämlich zurückstellen.
	_game.player.carry([goods[0], goods[0]])
	var step := Guide.next_step(_game)
	check(_game.is_spare(goods[0]) and step.get("wrong", false) and step.sign == &"abstellen", "Zu früh Gegriffenes soll nicht zurück: %s" % [step])
	check(_game.crate_hint(jack.load_pallet, true).tone < 0, "Auf der Palette leuchtet es trotzdem grün")
	_game.player.carry([goods[1], goods[1]])
	check(not _game.is_spare(goods[1]) and _game.crate_hint(jack.load_pallet, true).tone > 0, "Das Richtige gilt als zu früh")
	# Ist die Folge verspielt, wird normal weitergepackt.
	jack.load_pallet.crates.assign([goods[0], goods[0], goods[0], goods[0]])
	_game.player.carry([goods[0]])
	check(not _game.is_spare(goods[0]), "Nach dem Fehler darf man nicht weiterpacken")


## Hart bremsen drückt auf die Ladung, ausrollen nicht.
func test_gentle_driving_is_measured() -> void:
	await _start()
	var jack: PalletJack = get_tree().get_nodes_in_group("vehicles").filter(func(vehicle: Vehicle) -> bool: return vehicle is PalletJack)[0]
	var strains := []
	for hard: bool in [false, true]:
		jack.global_transform = Transform3D(Basis.IDENTITY, Vector3(5.5, 0, 9))
		jack.speed = 0.0
		var pallet := _pallet([&"aepfel", &"aepfel"])
		jack.grab(pallet)
		_game.player.enter(jack)
		await physics_frames(3)
		_game.quirk_watch.strain = 0.0
		pallet.strain = 0.0

		Input.action_press("move_forward")
		await physics_frames(70)
		Input.action_release("move_forward")
		check(pallet.strain < 0.5, "Anfahren zählt: %.2f" % pallet.strain)
		if hard:
			Input.action_press("move_back")
		await physics_frames(30)
		Input.action_release("move_back")
		strains.append(pallet.strain)
		jack.load_pallet = null
		pallet.queue_free()
		await physics_frames(2)
	var steps: Array = Variety.QUIRKS[&"ruhig"].steps
	check(strains[0] < steps[-1], "Ausrollen zählt %.2f" % strains[0])
	check(strains[1] > steps[0], "Hart bremsen zählt nur %.2f" % strains[1])


func test_fragile_load_forgives_nothing_but_the_bonus() -> void:
	await _start()
	var order := _order(50, {&"aepfel": 28})
	order.quirks = [Quirk.new(&"ruhig", 1)]
	var pallet := _pallet([&"aepfel", &"aepfel", &"aepfel", &"aepfel", &"aepfel", &"aepfel", &"aepfel"])
	pallet.strain = order.quirks[0].step()
	check(is_equal_approx(QuirkWatch.factor(order, pallet), order.quirks[0].pay()), "Ruhig gefahren zahlt nicht mehr")
	pallet.jolted = true
	check(QuirkWatch.factor(order, pallet) == 1.0, "Angestoßen zahlt mehr")
	pallet.jolted = false
	pallet.strain += 0.1
	check(_ship(order, pallet) == 100, "Zu ruppig: nicht der normale Lohn")
	check(_game.progress.variety.total() == 0, "Zu ruppig zählt als geschafft")


func test_double_load_pays_with_the_second_pallet() -> void:
	await _start()
	var first := _order(50, {&"aepfel": 28}, 0)
	var second := _order(51, {&"gurken": 28}, 1)
	first.quirks = [Quirk.new(&"paar", 0)]
	_game.progress.variety.join(first, second)
	check(first.lane == second.lane, "Verschiedene Tore")
	check(first.quirk(&"paar").twin == 51 and second.quirk(&"paar").twin == 50, "Sie kennen sich nicht")
	check(_ship(first, _pallet([&"aepfel", &"aepfel", &"aepfel", &"aepfel", &"aepfel", &"aepfel", &"aepfel"])) == 100, "Schon die erste zahlt mehr")
	check(second.quirk(&"paar").left > 0.0, "Die Frist läuft nicht")
	var pay := roundi(100 * second.quirk(&"paar").pay())
	check(_ship(second, _pallet([&"gurken", &"gurken", &"gurken", &"gurken", &"gurken", &"gurken", &"gurken"])) == pay, "Die zweite zahlt nicht %d" % pay)
	# Zu spät: Die Besonderheit verschwindet, der Auftrag bleibt.
	first = _order(52, {&"aepfel": 28})
	second = _order(53, {&"aepfel": 28})
	first.quirks = [Quirk.new(&"paar", 0)]
	_game.progress.variety.join(first, second)
	_ship(first, _pallet([&"aepfel", &"aepfel", &"aepfel", &"aepfel", &"aepfel", &"aepfel", &"aepfel"]))
	_game.quirk_watch.run_clocks(second.quirks[0].step() + 0.1)
	check(second.quirks.is_empty() and second in _game.orders, "Nach der Frist: %s" % [second.quirks])


func test_express_twin_keeps_its_price() -> void:
	await _start()
	Hall.express = true
	var first := _order(50, {&"aepfel": 28}, Hall.EXPRESS_LANE)
	first.reward = 150
	var second := _order(51, {&"gurken": 28}, 1)
	first.quirks = [Quirk.new(&"paar", 0)]
	_game.progress.variety.join(first, second)
	check(first.lane == 1 and second.lane == 1 and first.reward == 100 and second.reward == 100, "Tor %d, Löhne %d und %d" % [first.lane, first.reward, second.reward])


func test_pickup_window_opens_and_closes() -> void:
	await _start()
	var order := _order(50, {&"aepfel": 28})
	var quirk := Quirk.new(&"fenster", 0)
	quirk.wait = 10.0
	quirk.left = quirk.step()
	order.quirks = [quirk]
	var pallet := _pallet([&"aepfel", &"aepfel", &"aepfel", &"aepfel", &"aepfel", &"aepfel", &"aepfel"])
	check(QuirkWatch.factor(order, pallet) == 1.0, "Vor der Zeit zahlt es mehr")
	_game.quirk_watch.run_clocks(10.0)
	check(is_equal_approx(QuirkWatch.factor(order, pallet), quirk.pay()), "Im Fenster zahlt es nicht mehr")
	_game.quirk_watch.run_clocks(quirk.step())
	check(QuirkWatch.factor(order, pallet) == 1.0 and order in _game.orders, "Danach zahlt es noch mehr")


func test_staff_leaves_special_orders_for_a_while() -> void:
	await _start()
	_game.progress.owned[&"personal"] = 1
	var order := _order(50, {&"aepfel": 4})
	order.quirks = [Quirk.new(&"ruhig", 0)]
	_game._let_staff_work(0.1)
	check(order.helper < 0, "Das Personal nimmt ihn sofort")
	order.held = Balance.QUIRK_HOLD
	_game.quirk_watch.run_clocks(0.1)
	_game._let_staff_work(0.1)
	check(order.quirks.is_empty() and order.helper == 0, "Er bleibt für immer liegen")


func test_days_change_the_rules() -> void:
	await _start()
	var variety := _game.progress.variety
	variety.begin_day(3, &"ernte")
	check(not variety.clocked, "Von außen begonnen läuft die eigene Uhr weiter")
	variety.tick(Balance.VARIETY_DAY * 2.0)
	check(variety.day == 3, "Der Tag endet trotzdem von selbst")
	var pay := _game.storing_pay()
	var price := _game.delivery_price(&"aepfel")
	variety.begin_day(4, &"normal")
	check(pay == _game.storing_pay() * 2, "Erntetag: Einlagern bringt %d statt %d" % [pay, _game.storing_pay() * 2])
	check(price < _game.delivery_price(&"aepfel"), "Erntetag: Ware ist nicht billiger")
	var order := _order(50, {&"aepfel": 28})
	var usual := _game.reward_for(order, true)
	variety.begin_day(5, &"chefsache")
	check(_game.reward_for(order, true) == roundi(usual * 1.3) and _game.reward_for(order) == 100, "Chefsache: %d und %d" % [_game.reward_for(order, true), _game.reward_for(order)])
	variety.begin_day(20, &"grosskunde")
	var rng := RandomNumberGenerator.new()
	var lanes := {}
	for number in range(100, 130):
		var next := Order.random(number, rng)
		variety.dress(next, 0)
		lanes[next.lane] = true
	check(lanes.size() == 1, "Großkunde an %d Toren" % lanes.size())


## Schnittstelle für die Besprechung am Morgen: lauter Verschiedenes, und Neues ist an seinem ersten Tag dabei.
func test_day_offers() -> void:
	var variety := Variety.new()
	variety.start(9)
	for number in range(1, 100):
		var offers := variety.offers(number, 3)
		var known := Variety.DAYS.keys().filter(func(id: StringName) -> bool: return number >= int(Variety.DAYS[id].after))
		check(offers.size() == mini(known.size(), 3), "Tag %d bietet %d" % [number, offers.size()])
		for id in offers:
			check(id in known and offers.count(id) == 1, "Tag %d bietet %s" % [number, offers])
		for id: StringName in known:
			check(int(Variety.DAYS[id].after) != number or offers[0] == id, "Tag %d: %s fehlt" % [number, id])


func test_quirks_survive_saving() -> void:
	await _start()
	var order := _order(50, {&"aepfel": 16, &"gurken": 12})
	var stack := Quirk.new(&"folge", 0)
	stack.goods.assign([&"gurken"])
	var window := Quirk.new(&"fenster", 2)
	window.wait = 12.0
	window.left = 40.0
	order.quirks = [stack, window]
	order.held = 7.0
	_game.progress.variety.done = {&"ruhig": [3, 2]}
	var data: Dictionary = bytes_to_var(var_to_bytes(_game.to_save()))
	var seed_value := _game.progress.variety.seed_value
	_game.orders.clear()
	_game.progress.variety.done = {}
	_game.from_save(data)
	var loaded: Order = _game.orders[0]
	check(loaded.quirks.size() == 2 and loaded.fixed_goods() == [&"gurken"], "Geladen: %s" % [loaded.quirks])
	check(loaded.quirks[1].grade == 2 and is_equal_approx(loaded.quirks[1].wait, 12.0) and is_equal_approx(loaded.held, 7.0), "Frist und Stufe fehlen")
	check(_game.progress.variety.grade(&"ruhig") == 1 and _game.progress.variety.seed_value == seed_value, "Können oder Startwert fehlen")


func test_older_saves_start_with_variety() -> void:
	var progress := Progress.new()
	var data := progress.to_save()
	data.erase("variety")
	var loaded := Progress.new()
	loaded.from_save(data)
	check(loaded.variety.seed_value != 0 and loaded.variety.today == &"normal" and loaded.variety.done.is_empty(), "Alter Stand: %s" % [loaded.variety.to_save()])


## Zeichen und Stand passen in die Karte, auch bei zwei Besonderheiten.
func test_card_shows_what_is_special() -> void:
	await _start()
	var order := _order(150, {&"aepfel": 8, &"gurken": 8, &"nektarinen": 8, &"zitronen": 4})
	var stack := Quirk.new(&"folge", 2)
	stack.goods.assign([&"gurken", &"nektarinen", &"zitronen"])
	order.quirks = [stack, Quirk.new(&"ruhig", 0), Quirk.new(&"fenster", 0)]
	order.quirks[2].wait = 100.0
	var cards: OrderCards = _game.find_children("*", "OrderCards", true, false)[0]
	for i in 20:
		await get_tree().process_frame
	cards.refresh()
	var card := cards.cards()[0]
	check(card._quirks.filter(func(row: QuirkRow) -> bool: return row.visible).size() == 3, "Nicht jede Besonderheit hat eine Zeile")
	check(card.get_combined_minimum_size().x <= OrderCards.WIDTH, "Karte ist %.0f breit" % card.get_combined_minimum_size().x)


## So viele Minuten dürfen bis Stunde 15 höchstens vergehen, ohne dass etwas Neues oder Schwereres kommt.
const LONGEST_PAUSE := 55.0
## Und danach bis Stunde 50.
const LATE_PAUSE := 60.0


## Ausgerechnet mit den echten Preisen und Löhnen, siehe tools/curve_model.gd. Zählt nur, was sich anders spielt
## oder zum ersten Mal da ist, keine weitere Stufe von Bekanntem und nichts, was erst geplant ist.
func _check_curve(type: StringName, start: int) -> void:
	var model := Model.new(type, start)
	model.run(15.0)
	var gap := model.longest_gap([&"gross", &"koennen"], 15.0)
	check(gap.minutes <= LONGEST_PAUSE, "%s, Startwert %d: %.0f Minuten nichts Neues ab Stunde %.1f" % [type, start, gap.minutes, gap.from])
	var first := model.news.filter(func(entry: Dictionary) -> bool: return entry.id == "standort " + Site.LIST[1].name)
	check(first.size() == 1 and first[0].time > 1800.0 and first[0].time < 3.0 * 3600.0, "%s: zweiter Standort zur falschen Zeit, %s" % [type, first])
	check(model.money > 0.0, "%s ist pleite" % type)
	if start > 1:
		return
	# Dasselbe Spiel läuft weiter.
	model.run(50.0)
	var late := model.longest_gap([&"gross", &"koennen"], 50.0, 15.0)
	check(late.minutes <= LATE_PAUSE, "%s: %.0f Minuten nichts Neues ab Stunde %.1f" % [type, late.minutes, late.from])


func test_curve_has_no_dead_stretch_when_calm() -> void:
	_check_curve(&"ruhig", 1)


func test_curve_again_when_calm() -> void:
	_check_curve(&"ruhig", 2)


func test_curve_has_no_dead_stretch_for_most() -> void:
	_check_curve(&"normal", 1)


func test_curve_again_for_most() -> void:
	_check_curve(&"normal", 2)


func test_curve_has_no_dead_stretch_when_skilled() -> void:
	_check_curve(&"geuebt", 1)


func test_curve_again_when_skilled() -> void:
	_check_curve(&"geuebt", 2)


## Wer vor der neuen Rechnung Sterne gesammelt hat, behält sie, und der nächste bleibt erreichbar.
func test_older_stars_keep_their_worth() -> void:
	var old := Progress.new()
	old.stars = 10
	old.level = Balance.MOVE_LEVEL
	var data := old.to_save()
	data.erase("star_earned")
	var progress := Progress.new()
	progress.from_save(data)
	check(progress.stars == 10 and progress.stars_ahead() == 0, "%d Sterne, %d dazu" % [progress.stars, progress.stars_ahead()])
	check(progress.star_left() > 0 and progress.star_left() <= Balance.STAR_PRICE * 27.0, "Bis zum nächsten fehlen %d" % progress.star_left())
	data.site_earned = 21 * roundi(Balance.OLD_STAR_PRICE)
	var ready := Progress.new()
	ready.from_save(data)
	check(ready.stars_ahead() == 1, "Ein schon verdienter Stern ist weg")
	progress.site_earned = progress.star_left()
	check(progress.stars_ahead() == 1 and progress.can_move(), "Umsatz reicht nicht für den nächsten Stern")
	progress.move()
	check(progress.stars == 11 and progress.stars_ahead() == 0 and is_equal_approx(progress.star_part(), 0.0), "Nach dem Umzug: %d Sterne, %.2f" % [progress.stars, progress.star_part()])


## Jeder Standort ändert, was man tut, nicht nur, was es bringt.
func test_places_have_their_own_rules() -> void:
	check(Variety.PLACES.size() == Site.LIST.size(), "Tabelle und Standorte passen nicht zusammen")
	Goods.moved = {&"gurken": &"regal", &"zitronen": &"regal"}
	var share := func(site: int) -> float:
		Site.current = site
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		return range(400).filter(func(i: int) -> bool: return Order.random(i + 10, rng).kind() == &"regal").size() / 400.0
	var shelf: Array = range(5).map(share)
	check(shelf[1] < 0.2 and shelf[0] > 0.25 and shelf[0] < 0.45 and shelf[4] > 0.65, "Anteil Regalware: %s" % [shelf])


func test_harbour_orders_have_more_goods() -> void:
	var sorts := func(site: int) -> int:
		Site.current = site
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		return range(100).reduce(func(sum: int, i: int) -> int: return sum + Order.random(i + 10, rng).lines.size(), 0)
	check(sorts.call(1) > sorts.call(0) + 30, "Paletten am Hafen: %d statt %d Sorten" % [sorts.call(1), sorts.call(0)])


## Jeder Standort hat seine eigene Besonderheit: Sie ist dort die häufigste und kommt auch von selbst.
func test_places_have_their_own_quirk() -> void:
	for site in range(1, Variety.PLACES.size()):
		Site.current = site
		var local: StringName = Variety.PLACES[site].quirk
		check(Variety.PLACES[site].motto != "" and Variety.QUIRKS.has(local), "Standort %d ohne Eigenheit" % site)
		var variety := Variety.new()
		variety.start(3)
		var rng := RandomNumberGenerator.new()
		var kinds := {}
		for i in range(10, 210):
			var order := Order.random(i, rng)
			variety.dress(order, 200)
			for quirk in order.quirks:
				kinds[quirk.id] = kinds.get(quirk.id, 0) + 1
		check(kinds.values().max() == kinds[local] and kinds.size() == 4, "Am Standort %d kommt %s" % [site, kinds])
		var early := Variety.new()
		early.start(3)
		check(range(10, 60).any(func(i: int) -> bool:
				var order := Order.random(i, rng)
				early.dress(order, 0)
				return order.quirk(local) != null), "%s kommt am Standort %d nicht von selbst" % [local, site])
	Site.current = 7
	check(Variety.place(&"wave", 1) == 3, "Nach dem letzten Standort geht es nicht von vorn los")


## Dreierpack: Alles kommt zusammen und geht zum selben Tor, aber nie mehr, als Platz hat.
func test_waves_share_a_gate() -> void:
	await _start()
	Site.current = 2
	_game.progress.owned[&"auftraege"] = 3
	for attempt in 6:
		_game.orders.clear()
		_game._new_wave(3)
		check(_game.orders.size() >= 3 and _game.orders.all(func(order: Order) -> bool: return order.lane == _game.orders[0].lane),
				"Nicht zum selben Tor: %s" % [_game.orders.map(func(order: Order) -> int: return order.lane)])
	_game.progress.owned.clear()
	_game.orders.resize(_game.progress.max_orders() - 1)
	_game._new_wave(3)
	check(_game.orders.size() <= _game.progress.max_orders() + 1, "Zu viele Aufträge: %d" % _game.orders.size())


## Was drängt, schlägt der Wegweiser zuerst vor. Eine angefangene Palette bleibt trotzdem beim eigenen Auftrag.
func test_urgent_orders_come_first() -> void:
	await _start()
	var plain := _order(1, {&"aepfel": 28})
	var hurried := _order(2, {&"gurken": 28})
	hurried.rush = 60.0
	var window := _order(3, {&"tomaten": 28})
	window.quirks = [Quirk.new(&"fenster")]
	window.quirks[0].wait = Balance.WINDOW_LEAD + 20.0
	window.quirks[0].left = 60.0
	check(Order.best_for(_game.orders, null) == hurried, "Der Eilauftrag kommt nicht zuerst")
	window.quirks[0].wait = Balance.WINDOW_LEAD - 1.0
	check(Order.best_for(_game.orders, null) == window, "Für den Abholer fährt niemand los")
	var second := _order(4, {&"zitronen": 28})
	second.quirks = [Quirk.new(&"paar")]
	check(Order.best_for(_game.orders, null) == window, "Eine Doppelfuhre drängt schon vor der ersten Palette")
	second.quirks[0].left = 40.0
	check(Order.best_for(_game.orders, null) == second, "Die zweite Palette kommt nicht gleich nach der ersten")
	check(Order.best_for(_game.orders, _pallet([&"aepfel"])) == plain, "Angefangenes wird umgedeutet")


## Anfangs für die meisten zu schaffen, am Ende nur mit Vorpacken: gemessen an den angenommenen Zeiten je Auftrag.
func test_deadlines_fit_the_players() -> void:
	for id: StringName in [&"paar", &"fenster"]:
		var steps: Array = Variety.QUIRKS[id].steps
		for i in range(1, steps.size()):
			check(steps[i] < steps[i - 1], "%s wird nicht schwerer" % id)
	var pair: Array = Variety.QUIRKS[&"paar"].steps
	check(pair[0] >= Model.PLAYERS[&"normal"].order * Balance.DEADLINE_EASY, "Doppelfuhre beginnt zu knapp: %s" % [pair])
	check(pair[-1] <= Model.PLAYERS[&"geuebt"].order * Balance.DEADLINE_HARD, "Doppelfuhre bleibt zu leicht: %s" % [pair])
	var window: Array = Variety.QUIRKS[&"fenster"].steps
	check(window[0] >= Model.PLAYERS[&"normal"].order * Balance.DEADLINE_EASY, "Abholfenster beginnt zu knapp: %s" % [window])
	check(window[-1] <= Model.PLAYERS[&"geuebt"].order * Balance.DEADLINE_HARD, "Abholfenster bleibt zu leicht: %s" % [window])


## Ein Arbeitstag von außen gibt den Takt vor: Die eigene Uhr bleibt auch nach dem Laden aus, gezählt wird weiter.
func test_outer_days_keep_the_count() -> void:
	var variety := Variety.new()
	variety.start(4)
	variety.begin_day(40, &"", true)
	var choice: StringName = variety.offers(41)[1]
	variety.next_day(choice)
	check(variety.day == 41 and variety.today == choice, "Tag %d, %s" % [variety.day, variety.today])
	var copy := Variety.new()
	copy.from_save(variety.to_save())
	copy.tick(Balance.VARIETY_DAY * 3.0)
	check(copy.day == 41 and copy.today == choice, "Nach dem Laden läuft die eigene Uhr wieder")
	var old := variety.to_save()
	old.erase("clocked")
	copy.from_save(old)
	copy.tick(Balance.VARIETY_DAY + 1.0)
	check(copy.day == 42, "Ohne Arbeitstag vergeht kein Tag")


## Wer umzieht, erfährt vorher und bei der Ankunft, was dort anders ist.
func test_moving_tells_the_place() -> void:
	await _start()
	var hud: Hud = _game.get_node("Hud")
	_game.progress.site = 2
	hud._notices.show_arrival(_game.progress)
	await physics_frames(30)
	var said := hud._notices.banner().find_children("*", "Label", true, false).map(func(label: Label) -> String: return label.text)
	check(Variety.PLACES[2].motto in said and Site.title(2) in said, "Ankunft sagt: %s" % [said])
	hud._shop.confirm().show_move(_game.progress)
	check(hud._shop.confirm()._motto.text == Variety.PLACES[3].motto, "Umzug sagt: %s" % hud._shop.confirm()._motto.text)


## Zu Gast: An diesem Tag gilt die Eigenheit eines anderen Standorts, danach wieder die eigene.
func test_a_guest_day_borrows_the_rules() -> void:
	var variety := Variety.new()
	var guests := Variety.DAYS.keys().filter(func(id: StringName) -> bool: return Variety.DAYS[id].has("guest"))
	check(guests.size() == Variety.PLACES.size() - 1, "Nicht jeder Standort hat einen Gasttag")
	for id: StringName in guests:
		var from: int = Variety.DAYS[id].guest
		variety.begin_day(200, id)
		check(Variety.place(&"quirk", &"") == Variety.PLACES[from].quirk, "%s bringt nichts mit" % id)
		check(Variety.place(&"motto", "", 0) == "", "Der Gast ändert, was über andere Standorte steht")
		var loaded := Variety.new()
		var kept := variety.to_save()
		variety.begin_day(201, &"normal")
		check(Variety.place(&"quirk", &"") == &"", "Die Regeln bleiben nach dem Tag")
		loaded.from_save(kept)
		check(Variety.guest == from, "Nach dem Laden ist niemand zu Gast")
		Site.current = from
		for number in range(100, 160):
			check(id not in loaded.offers(number), "Bei sich selbst zu Gast: %s" % id)
		Site.current = 0


## Der Bot blieb hier stehen: Zu viel auf der Palette, aber beide Hände voll.
func test_guide_never_asks_full_hands_to_take_back() -> void:
	await _start()
	var jack: PalletJack = get_tree().get_nodes_in_group("vehicles").filter(func(vehicle: Vehicle) -> bool: return vehicle is PalletJack)[0]
	jack.grab(Pallet.create())
	_order(50, {&"aepfel": 24, &"gurken": 4})
	for i in 6:
		jack.load_pallet.crates.append(&"gurken")
	check(Guide.next_step(_game).get("wrong", false), "Zu viel Ware bleibt unbemerkt")
	_game.player.carry([&"aepfel", &"aepfel", &"aepfel", &"aepfel"])
	check(Guide.next_step(_game).sign == &"abstellen", "Mit vollen Händen: %s" % [Guide.next_step(_game)])
	# Dasselbe, wenn vom Rest nichts mehr da ist: erst abstellen, dann bestellen.
	jack.load_pallet.crates.clear()
	for pallet: Pallet in get_tree().get_nodes_in_group("pallets"):
		if pallet != jack.load_pallet and &"gurken" in pallet.crates:
			pallet.crates.assign(pallet.crates.filter(func(good: StringName) -> bool: return good != &"gurken"))
	_game.orders[0].lines = {&"aepfel": 1, &"gurken": 27}
	_game.player.carry([&"aepfel"])
	check(Guide.next_step(_game).sign == &"abstellen", "Ausverkauft mit einer Kiste in der Hand: %s" % [Guide.next_step(_game)])
	_game.player.carry([])
	jack.load_pallet.crates.append(&"aepfel")
	check(Guide.next_step(_game).get("key", "") == "Tab", "Niemand sagt, dass Ware fehlt")


## Gefunden vom Bot im langen Lauf: Ein Kommissionierer übernahm den Auftrag, dessen Palette man schon halb voll hatte.
func test_staff_leaves_your_own_order_alone() -> void:
	await _start()
	var jack: PalletJack = get_tree().get_nodes_in_group("vehicles").filter(func(vehicle: Vehicle) -> bool: return vehicle is PalletJack)[0]
	jack.grab(Pallet.create())
	for i in 4:
		jack.load_pallet.crates.append(&"aepfel")
	var mine := _order(50, {&"aepfel": 28})
	var other := Order.new()
	other.number = 51
	other.lines = {&"zitronen": 28}
	_game.orders.append(other)
	_game.progress.add(&"personal")
	_game.progress.add(&"personal")
	_game.player.vehicle = null
	await physics_frames(20)
	check(mine.helper < 0 and mine in _game.orders, "Das Personal nimmt den angefangenen Auftrag")
	check(other.helper >= 0, "Das Personal steht herum")
	jack.load_pallet.crates.clear()
	await physics_frames(20)
	check(mine.helper >= 0, "Nicht Angefangenes nimmt niemand")


## Gefunden im langen Lauf: Die erste Ware im Katalog nahm der letzten den letzten freien Platz weg, und alle warteten.
func test_buyer_orders_what_is_missing_most() -> void:
	await _start()
	_game.money = 999999
	_order(60, {&"aepfel": 20, Goods.CATALOG.keys().back(): 400})
	for slot in Report.INBOUND_SLOTS - 1:
		_game._reserved[slot] = &"nichts"
	_game._restock({})
	check(_game._reserved.size() == Report.INBOUND_SLOTS, "Der letzte Platz bleibt leer")
	check(_game._reserved.values().back() == Goods.CATALOG.keys().back(), "Auf dem letzten Platz kommt %s" % [_game._reserved.values().back()])


## Paletten stehen im Lkw zu dritt nebeneinander: achtzehn, bis er neue holt.
func test_inbound_truck_brings_three_pallets_per_row() -> void:
	await _start()
	var truck: Truck = _game.hall.trucks[0]
	truck.loads = 0
	truck._row_left = 0
	for i in Truck.CAPACITY * Truck.PER_ROW:
		check(truck.has_room(), "Nach %d Paletten schon leer" % i)
		truck.unload()
	check(not truck.has_room(), "Er bringt immer weiter Ware")


## Der Eilauftrag steht auf seiner Karte. Eine Feier daneben sagte dasselbe noch einmal.
func test_rush_shows_on_its_card_only() -> void:
	await _start()
	var hud: Hud = _game.get_node("Hud")
	var order := _order(70, {&"aepfel": 8})
	await physics_frames(30)
	var before := [hud._notices._banner, hud._notices._banners.size(), hud._notices._toasts.size()]
	order.rush = 60.0
	_game.rushed.emit(order)
	var after := [hud._notices._banner, hud._notices._banners.size(), hud._notices._toasts.size()]
	check(after == before, "Eilauftrag meldet sich doppelt: %s statt %s" % [after, before])
	await physics_frames(30)
	check(hud._orders.cards()[0]._worker.visible, "Die Karte zeigt den Eilauftrag nicht")


## Gefunden im langen Lauf: Drei Sorten belegten alle Plätze, die vierte fehlte, und das ganze Personal stand still.
func test_no_good_fills_the_whole_inbound() -> void:
	await _start()
	_game.money = 999999
	_order(61, {&"aepfel": 900})
	for i in 20:
		_game._restock({})
	var most := Report.INBOUND_SLOTS / Goods.CATALOG.size()
	check(_game._reserved.values().count(&"aepfel") == most, "%d Plätze für eine Sorte, höchstens %d" % [_game._reserved.values().count(&"aepfel"), most])
	check(_game._reserved.size() < Report.INBOUND_SLOTS, "Kein Platz mehr für anderes")


## Gefunden im langen Lauf: Bei fast dreißig Sorten stand der Wareneingang voll Vorrat, und worauf die Aufträge warteten, kam nicht.
func test_stock_leaves_room_for_what_orders_wait_for() -> void:
	await _start()
	_game.money = 999999
	for slot in Report.INBOUND_SLOTS - Balance.INBOUND_SPARE:
		_game._reserved[slot] = &"nichts"
	_game._restock({})
	check(_game._reserved.size() == Report.INBOUND_SLOTS - Balance.INBOUND_SPARE, "Vorrat nimmt die letzten Plätze: %s" % [_game._reserved])
	_order(62, {&"gurken": 28})
	_game._restock({})
	check(_game._reserved.values().count(&"gurken") == 1 and _game._reserved.size() == Report.INBOUND_SLOTS - Balance.INBOUND_SPARE + 1, "Gurken fehlen: %s" % [_game._reserved])


## Gefunden im langen Lauf: Vier letzte Äpfel im Wareneingang galten als Lieferung, und der Auftrag über acht wartete ewig.
func test_a_few_left_do_not_stop_the_next_delivery() -> void:
	await _start()
	_game.money = 999999
	Goods.level = 13
	var rest: Array = range(4).map(func(_i: int) -> StringName: return &"aepfel")
	_game._add_pallet(rest, Transform3D(Basis.IDENTITY, Hall.inbound_slot(0))).fresh = true
	var there := {}
	for good in Goods.listed():
		there[good] = 0 if good == &"aepfel" else 999
	there[&"aepfel"] = 4
	_order(63, {&"aepfel": 8})
	_game._restock(there)
	check(_game._reserved.values() == [&"aepfel"], "Bestellt: %s" % [_game._reserved])
	Goods.level = 1


## Bestelltes wartet nicht am leeren Tor, solange am anderen ein Lkw mit Ware steht.
func test_goods_come_where_a_truck_stands() -> void:
	await _start()
	var gone: Truck = _game.hall.trucks[Hall.INBOUND_GATES.find(_game._inbound_gate(_game._free_inbound_slot()))]
	gone.loads = Truck.CAPACITY
	gone._leave()
	var there: Truck = _game.hall.trucks[Hall.INBOUND_GATES.find(_game._inbound_gate(_game._free_inbound_slot()))]
	check(there != gone and there.has_room(), "Die Bestellung wartet auf den Lkw, der weg ist")


## Am Betriebsausflug ist das Team weg: Dann braucht auch niemand daraus Hilfe.
func test_nobody_calls_for_help_when_the_team_is_away() -> void:
	await _start()
	var day := _game.day
	day.arrive()
	for id: StringName in [&"allein", &"normal"]:
		day.open_shift(id, &"tempo")
		day.incidents.today = &"hilfe"
		day.incidents.step = -1
		day.minutes = Incidents.starts(day.number) + 1.0
		await physics_frames(3)
		check(day.incidents.is_open() == (id == &"normal"), "%s: Hilferuf %s" % [id, day.incidents.is_open()])
