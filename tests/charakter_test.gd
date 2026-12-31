extends TestCase
## Der Weg zum neuen Teil: goldener Auftrag, Münze, Fundkiste, Spind. Und dass alte Spielstände ohne all das weitergehen.

var _game: Game


func _start(level := 1) -> void:
	_game = add_scene("res://scenes/main.tscn")
	_game.weather._left = INF
	_game.orders.clear()
	_game.jobs.list.clear()
	_game._order_timer = INF
	_game._rush_timer = INF
	_game._demand_timer = INF
	_game.golden._pause = INF
	_game.progress.variety.today = &"normal"
	_game.progress.level = level
	for pallet: Pallet in get_tree().get_nodes_in_group("pallets"):
		if pallet.rack == null:
			pallet.free()
	_game.player.global_position = Vector3(0, 0, 9)
	await physics_frames(3)


## Stellt die ausliegende Palette genau richtig in die Bahn.
func _drop(order: Order, spot: int) -> void:
	var area := Hall.outbound_lane(order.lane)
	var crates: Array[StringName] = []
	for good: StringName in order.lines:
		for i in order.lines[good]:
			crates.append(good)
	var at := Vector3(area.position.x + 0.8 + spot % 6 * 1.4, 0, area.end.y - 0.8 - spot / 6 * 1.0)
	_game._on_pallet_dropped(_game._add_pallet(crates, Transform3D(Basis.IDENTITY, at)))


func _next(job: Job) -> Order:
	_game.jobs.refill(job)
	for order in _game.orders:
		if order.job == job:
			return order
	return null


func test_golden_is_bigger_than_usual_and_fits_the_gate() -> void:
	for level: int in [1, 3, 6, 9, 20]:
		var size := Golden.size_at(level)
		check(size > Order.sizes_at(level).keys().max() and size <= Balance.LANE_ROOM, "Stufe %d: %d Paletten" % [level, size])
		check(size < Balance.JOB_BONUS.size(), "Kein Zuschlag für %d Paletten" % size)
	check(Golden.goal_for(4, 100.0) == 660.0, "Zeit für 4 Paletten: %s" % Golden.goal_for(4, 100.0))
	check(Golden.goal_for(4, 5.0) == Golden.goal_for(4, Balance.GOLDEN_PACE.x), "Zu schnelles Tempo zählt voll")
	check(Golden.extra_for(28, 100.0, 28.0) == 0.0 and Golden.extra_for(12, 100.0, 28.0) == 0.0 and Golden.extra_for(28, 100.0, 0.0) == 0.0, "Zeit für eine gewohnte Palette dazu")
	check(Golden.extra_for(50, 100.0, 28.0) == 65.0, "Schwere Palette: %s" % Golden.extra_for(50, 100.0, 28.0))
	check(Golden.goal_for(4, 0.0) > Golden.goal_for(4, 100.0), "Ohne Übung nicht mehr Zeit")


## Wer langsamer packt, bekommt weniger Paletten; wer sehr langsam packt, noch keinen. Tempo je Palette aus tools/curve_model.gd.
func test_golden_fits_the_pace() -> void:
	for level: int in [1, 3, 6, 9, 20]:
		for pace: float in [62.0, 95.0, 150.0, 200.0]:
			var size := Golden.size_for(level, pace, true)
			var goal := Golden.goal_for(size, pace)
			check(size >= Balance.GOLDEN_LEAST and goal <= Balance.GOLDEN_LONGEST, "Stufe %d, %d s: %d Paletten in %d s" % [level, pace, size, goal])
			check(goal > size * pace * 1.2 and goal < size * pace * 2.0, "Stufe %d, %d s: Die Zeit fordert nicht oder reicht nicht" % [level, pace])
	check(Golden.size_for(9, 400.0, true) == 0, "Kommt, obwohl es nicht zu schaffen ist")


func test_golden_in_time_gives_one_coin() -> void:
	await _start(9)
	_game.progress.pallet_time = 70.0
	var job := _game.golden.call_in()
	check(job != null and job.golden and job.size == 7, "Kein goldener Auftrag")
	var order_now := _next(job)
	job.golden = false
	var usual := _game.reward_for(order_now, true)
	job.golden = true
	check(_game.reward_for(order_now, true) > usual * 1.2 and _game.golden.pay_of(job) > usual * job.size, "Lohn %d statt %d" % [_game.reward_for(order_now, true), usual])
	_game.golden.tick(5.0)
	check(job.left == job.goal and not job.begun, "Die Uhr läuft, bevor etwas geschieht")
	for i in job.size:
		var order := _next(job)
		check(order != null and order.quirks.is_empty(), "Palette %d fehlt oder hat Besonderheiten" % (i + 1))
		if order == null:
			return
		order.rare = &""
		_drop(order, i)
		if i == 0:
			_game.golden.tick(5.0)
			check(job.left == job.goal - 5.0, "Die Uhr läuft nicht")
	check(job.staged.size() == 7, "%d stehen, Mängel %s" % [job.staged.size(), job.staged.map(func(order: Order) -> Dictionary: return order.flaws)])
	check(_game.wardrobe.coins == 1, "%d Münzen" % _game.wardrobe.coins)
	check(_game.golden.job() == null and _game.golden.next_day > _game.day.number, "Es bleibt golden")
	check(job not in _game.jobs.list, "Der Auftrag bleibt offen")
	# Mehr als ein Lkw fasst: Er fährt voll ab, der Rest wartet am Tor auf den nächsten.
	for i in 12:
		await physics_frames(60)
	check(_game.truck_at(job.lane).loads == Truck.CAPACITY and _game._waiting[job.lane].size() == 1, "%d im Lkw, %d warten" % [_game.truck_at(job.lane).loads, _game._waiting[job.lane].size()])


func test_golden_clock_rests_over_night() -> void:
	await _start(9)
	var job := _game.golden.call_in()
	job.begun = true
	_game.golden.tick(5.0)
	check(job.left == job.goal - 5.0, "Die Uhr läuft am Tag nicht")
	_game.day.minutes = Balance.DAY_END + 1.0
	_game.golden.tick(5.0)
	check(job.left == job.goal - 5.0, "Die Uhr läuft auf dem Weg zum Ausstempeln")
	_game.player.carried.append(&"aepfel")
	_game.golden.tick(5.0)
	check(job.left == job.goal - 10.0, "Die Uhr ruht, obwohl in Überstunden gepackt wird")
	_game.player.carried.clear()
	_game.golden.tick(5.0)
	_game.day.number += 1
	_game.day.minutes = Balance.DAY_START
	_game.golden.tick(5.0)
	check(job.left == job.goal - 10.0, "Die Uhr läuft morgens vor dem ersten Handgriff")


func test_golden_too_late_is_an_ordinary_order() -> void:
	await _start()
	var job := _game.golden.call_in()
	job.begun = true
	job.left = 1.0
	var ends := []
	_game.golden.ended.connect(func(_job: Job, coins: int) -> void: ends.append(coins))
	_game.golden.tick(2.0)
	check(ends == [0] and not job.golden and job in _game.jobs.list, "Nach der Zeit: %s" % [ends])
	for i in job.size:
		var order := _next(job)
		order.quirks.clear()
		order.rare = &""
		_drop(order, i)
	check(_game.wardrobe.coins == 0 and ends == [0], "Trotzdem eine Münze")
	check(job not in _game.jobs.list, "Der Auftrag bleibt offen")


func test_golden_and_wardrobe_survive_saving() -> void:
	await _start()
	var job := _game.golden.call_in()
	job.begun = true
	job.left = 77.0
	_game.wardrobe.earn(3)
	var id := _game.wardrobe.pull(_game.rng)
	_game.wardrobe.put_on(id)
	var data := _game.to_save()
	var fresh := Jobs.new(_game)
	fresh.from_save(data.jobs, [] as Array[Pallet])
	check(fresh.list.size() == 1 and fresh.list[0].golden and fresh.list[0].left == 77.0 and fresh.list[0].begun, "Goldener Auftrag nicht gespeichert")
	var wardrobe := Wardrobe.new()
	wardrobe.from_save(data.wardrobe)
	check(wardrobe.coins == 2 and wardrobe.has(id) and wardrobe.is_worn(id), "Spind nicht gespeichert")
	# Ein alter Stand kennt das alles nicht.
	for entry: Array in data.jobs:
		entry.resize(7)
	fresh = Jobs.new(_game)
	fresh.from_save(data.jobs, [] as Array[Pallet])
	check(fresh.list.size() == 1 and not fresh.list[0].golden, "Alter Auftrag geht nicht auf")
	wardrobe.from_save({})
	check(wardrobe.coins == 0 and wardrobe.owned.is_empty() and wardrobe.worn.is_empty(), "Leerer Spind ist nicht leer")
	wardrobe.from_save({"owned": [&"gibt_es_nicht"], "worn": {&"kopf": &"gibt_es_nicht"}, "fresh": [&"gibt_es_nicht"]})
	check(wardrobe.worn.is_empty() and wardrobe.fresh.is_empty() and wardrobe.has(&"gibt_es_nicht"), "Unbekanntes Teil stört")


func test_wardrobe_draws_everything_once() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var wardrobe := Wardrobe.new()
	check(wardrobe.pull(rng) == &"", "Ohne Münze gezogen")
	wardrobe.earn(Wearables.LIST.size() + 1)
	for i in Wearables.LIST.size():
		var sum: float = wardrobe.chances().reduce(func(a: float, b: float) -> float: return a + b)
		check(absf(sum - 1.0) < 0.001, "Chancen ergeben %s" % sum)
		check(wardrobe.pull(rng) != &"", "Zug %d leer" % i)
	check(wardrobe.is_complete() and wardrobe.owned.size() == Wearables.LIST.size(), "Doppelt oder unvollständig")
	check(wardrobe.pull(rng) == &"" and wardrobe.coins == 1, "Die letzte Münze ist weg, obwohl es nichts mehr gibt")


## Was am Automaten steht, muss auch herauskommen.
func test_wardrobe_draws_as_often_as_it_says() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var hits: Array[int] = [0, 0, 0, 0, 0]
	for i in 6000:
		var wardrobe := Wardrobe.new()
		wardrobe.earn(1)
		hits[Wearables.LIST[wardrobe.pull(rng)].tier] += 1
	for tier in 5:
		check(absf(hits[tier] / 6000.0 - Balance.WEAR_CHANCES[tier]) < 0.02, "Stufe %d: %s statt %s" % [tier, hits[tier] / 6000.0, Balance.WEAR_CHANCES[tier]])


func test_wearables_are_complete() -> void:
	for id: StringName in Wearables.LIST:
		var part: Dictionary = Wearables.LIST[id]
		check(Wearables.SLOTS.has(part.slot) and part.tier < Wearables.TIERS.size(), "%s passt nirgends hin" % id)
		check(part.has("gear") or part.has("color"), "%s sieht man nicht" % id)
	for tier in Wearables.TIERS.size():
		check(not Wearables.of_tier(tier).is_empty(), "Stufe %d ist leer" % tier)


func test_figure_wears_each_part_and_takes_it_off() -> void:
	await _start()
	var avatar: Avatar = _game.player._avatar
	for id: StringName in Wearables.LIST:
		_game.wardrobe.owned.append(id)
		_game.wardrobe.put_on(id)
		var part: Dictionary = Wearables.LIST[id]
		check(avatar._worn_gear.size() == _game.wardrobe.worn.values().filter(func(each: StringName) -> bool: return Wearables.LIST[each].has("gear")).size(), "%s hängt nicht" % id)
		check(avatar._helmet_look.get_shader_parameter("stowed") == (_game.wardrobe.worn.has(&"kopf") and not Wearables.LIST[_game.wardrobe.worn[&"kopf"]].has("on_helmet")), "Helm und %s" % id)
		if part.slot == &"weste":
			check(avatar._body_look.get_shader_parameter("vest") == part.color, "Weste hat nicht die Farbe")
	for slot: StringName in Wearables.SLOTS:
		_game.wardrobe.take_off(slot)
	check(avatar._worn_gear.is_empty() and not avatar._helmet_look.get_shader_parameter("stowed"), "Nicht alles ist wieder weg")


func test_draw_and_locker_views_work_by_key() -> void:
	await _start()
	var hud: Hud = _game.get_node("Hud")
	await physics_frames(2)
	var press := InputEventAction.new()
	press.action = &"interact"
	press.pressed = true
	var machine: LuckyMachine
	for thing in get_tree().get_nodes_in_group(Usable.GROUP):
		if thing is LuckyMachine:
			machine = thing
	check(machine != null, "Keine Fundkiste in der Kantine")
	_game.wardrobe.earn(1)
	machine.use(_game.player)
	check(hud._draw.is_open and _game.player.in_menu, "Die Fundkiste geht nicht auf")
	hud._draw._waited = 1.0
	hud._draw.take_key(press)
	check(hud._draw.step == DrawView.Step.OPENING and _game.wardrobe.coins == 0 and _game.wardrobe.owned.size() == 1, "Es wird nicht gezogen")
	hud._draw._waited = 1.0
	hud._draw.take_key(press)
	check(hud._draw.step == DrawView.Step.WON, "Überspringen geht nicht")
	check(hud._draw._belt.under_line() == _game.wardrobe.owned[0], "Unter dem Strich liegt etwas anderes als gezogen")
	hud._draw.close()
	check(not _game.player.in_menu, "Man kommt nicht mehr weg")
	_game.day.locker_used.emit()
	hud._wardrobe._waited = 1.0
	hud._wardrobe._pick(Wearables.of_slot(hud._wardrobe.slot).find(_game.wardrobe.owned[0]) + 1)
	hud._wardrobe.take_key(press)
	check(_game.wardrobe.is_worn(_game.wardrobe.owned[0]), "Anziehen geht nicht")
	hud._wardrobe.close()
	check(not _game.player.in_menu and _game.wardrobe.fresh.is_empty(), "Spind bleibt offen")


## Was unter dem Strich liegen bleibt, ist immer das gespeicherte Teil: ganz durchgelaufen, übersprungen und mittendrin geschlossen.
func test_draw_belt_always_stops_at_the_saved_part() -> void:
	await _start()
	var view: DrawView = (_game.get_node("Hud") as Hud)._draw
	var machine: LuckyMachine
	for thing in get_tree().get_nodes_in_group(Usable.GROUP):
		if thing is LuckyMachine:
			machine = thing
	_game.wardrobe.earn(12)
	var last := func() -> StringName: return _game.wardrobe.owned[-1]
	machine.use(_game.player)
	# Ganz durchlaufen lassen
	view._pull()
	var stored := {"wardrobe": _game.wardrobe.to_save()}
	check(StringName(stored.wardrobe.owned[-1]) == view.id, "Das Gezogene steht nicht sofort im Spielstand")
	machine._move.custom_step(60.0)
	check(view.step == DrawView.Step.ROLLING, "Nach der Kiste läuft kein Band")
	view._belt._run.custom_step(Balance.DRAW_TIME * 0.5)
	check(view.step == DrawView.Step.ROLLING and view._belt._shine == 0.0, "Das Band steht zu früh")
	view._belt._run.custom_step(60.0)
	check(view.step == DrawView.Step.WON and view._belt.under_line() == last.call(), "Durchgelaufen: falsches Teil unter dem Strich")
	# Überspringen in jedem Abschnitt, und Schluss mittendrin
	for part: float in [0.0, 0.1, 0.6, 0.98]:
		view._pull()
		if part > 0.0:
			machine._move.custom_step(60.0)
			view._belt._run.custom_step(Balance.DRAW_TIME * part)
		view.skip()
		check(view.step == DrawView.Step.WON and view.id == last.call() and view._belt.under_line() == last.call(), "Übersprungen bei %s: falsches Teil" % part)
	view._pull()
	machine._move.custom_step(60.0)
	var before := _game.wardrobe.owned.size()
	view.close()
	check(not view.is_open and _game.wardrobe.owned.size() == before and view.id == last.call(), "Mittendrin geschlossen: Teil weg oder doppelt")
	check(machine._crate.position.is_equal_approx(LuckyMachine.PLACE), "Die Kiste bleibt in der Luft")


## Die Karten im Band folgen denselben Chancen, auch direkt neben dem Strich: keine absichtlich knapp verfehlten Goldteile.
func test_draw_belt_cards_follow_the_shown_chances() -> void:
	seed(4)
	var wardrobe := Wardrobe.new()
	var chances := wardrobe.chances()
	var could := wardrobe.missing_ids()
	var all: Array[int] = [0, 0, 0, 0, 0]
	var beside: Array[int] = [0, 0, 0, 0, 0]
	var runs := 700
	for i in runs:
		var ids := DrawBelt.mix(could[0], chances, could, 20)
		for at in ids.size():
			if at != 20:
				all[Wearables.LIST[ids[at]].tier] += 1
			if absi(at - 20) == 1:
				beside[Wearables.LIST[ids[at]].tier] += 1
	for tier in 5:
		var share := all[tier] / float(runs * (20 + DrawBelt.BEHIND))
		check(absf(share - chances[tier]) < 0.015, "Stufe %d im Band %.3f statt %.3f" % [tier, share, chances[tier]])
		check(absf(beside[tier] / float(runs * 2) - chances[tier]) < 0.045, "Stufe %d neben dem Strich %.3f" % [tier, beside[tier] / float(runs * 2)])
	check(DrawBelt.way(0.0) == 0.0 and is_equal_approx(DrawBelt.way(1.0), 1.0), "Die Bremskurve endet nicht am Ziel")


func test_looks_keep_only_what_differs() -> void:
	check(Looks.outfit({}).is_empty(), "Ohne Änderung ist es eine andere Figur")
	for id: StringName in Looks.all():
		var changed := Looks.change({}, id, Looks.standard(id) + (1 if Looks.standard(id) < 4 else -1))
		check(changed.size() == 1, "%s ändert nichts" % id)
		check(Looks.change(changed, id, Looks.standard(id)).is_empty(), "%s bleibt nach dem Zurückstellen" % id)
	check(Looks.checked({"unsinn": 3, &"nose": "x", &"head": 99, &"body": 2}) == {&"head": 3, &"body": 2}, "Ungültiges kommt durch: %s" % [Looks.checked({"unsinn": 3, &"nose": "x", &"head": 99, &"body": 2})])
	var rng := RandomNumberGenerator.new()
	for i in 50:
		var look := Looks.random(rng)
		check(Looks.checked(look) == look, "Gewürfeltes ist ungültig: %s" % [look])
	# Rasiert gibt es nur auf Köpfen ohne eigene volle Frisur, auch bei alten Ständen.
	# Alte Stände: Eine Frisur, die nicht mehr passt, weicht der ähnlichsten statt zu verschwinden.
	check(Looks.checked({&"body": 2, &"head": 2, &"hairdo": 2}) == {&"body": 2, &"head": 2, &"hairdo": 3}, "Aus Locken wird kein Bob")
	check(Looks.checked({&"body": 2, &"hairdo": 3}) == {&"body": 2, &"hairdo": 4}, "Aus dem Bob wird kein Zopf")
	check(Looks.checked({&"body": 2, &"hairdo": 2}) == {&"body": 2, &"hairdo": 4}, "Aus Locken wird auf dem blonden Kopf kein Zopf")
	check(Looks.checked({&"head": 2, &"hairdo": 6, &"hair": 3}) == {&"head": 2, &"hair": 3}, "Statt Irokese nicht das eigene Haar in der gewählten Farbe")
	check(Looks.checked({&"head": 2, &"hairdo": 2}) == {&"head": 2}, "Locken auf einem Kopf mit vollem Haar")
	check(Looks.change({&"head": 1, &"hairdo": 1}, &"body", 2) == {&"body": 2}, "Rasiert überlebt den Wechsel auf einen Kopf mit vollem Haar")


func test_figure_changes_face_and_body_and_back() -> void:
	await _start()
	var avatar: Avatar = _game.player._avatar
	_game.wardrobe.owned.append(&"kopfhoerer")
	_game.wardrobe.put_on(&"kopfhoerer")
	for body in 3:
		var look := Looks.change({}, &"body", body)
		for head in Looks.count(&"head", look):
			_game.wardrobe.restyle(Looks.change(Looks.change(Looks.change(look, &"head", head), &"nose", 8), &"jaw", 0))
			await physics_frames(2)
			check(avatar.outfit.head == Looks.HEADS[body == 2][head] and avatar._worn_gear.size() == 1, "Kopf %d auf Körper %d" % [head, body])
	_game.wardrobe.restyle({})
	await physics_frames(2)
	check(avatar.outfit.is_empty() and avatar._worn_gear.size() == 1, "Zurück geht nicht")


## Am Spind bleibt die alte Frisur, bis die neue nebenher fertig ist. Wer weiterblättert, sieht nur die letzte.
func test_figure_keeps_its_hair_until_the_new_one_is_ready() -> void:
	await _start()
	var avatar: Avatar = _game.player._avatar
	var with := func(style: StringName) -> Dictionary: return {"look": Looks.change({}, &"hairdo", HairStyles.LIST.find(style))}
	avatar.wear(with.call(&"zopf"))
	avatar.keeps_hair = true
	Avatar._hair.clear()
	avatar.wear(with.call(&"bob"))
	check(avatar.outfit.hairdo == &"zopf" and avatar._hair_gear.size() > 0, "Die alte Frisur ist sofort weg")
	avatar.wear(with.call(&"locken"))
	for i in 600:
		if avatar.outfit.hairdo != &"zopf":
			break
		OS.delay_msec(5)
		await physics_frames(1)
	check(avatar.outfit.hairdo == &"locken", "Nach dem Blättern: %s" % avatar.outfit.hairdo)
	for holder in avatar._hair_gear:
		check((holder.get_node("Gear") as MeshInstance3D).mesh != null, "Die neue Frisur hat kein Netz")


const BALD := {"look": {&"head": 1, &"hairdo": 1, &"jaw": 9, &"nose": 9}}
const CREST := {"look": {&"head": 3, &"hairdo": 6, &"jaw": 1, &"ears": 9}}


## Hat jedes Stück der Figur ein Netz? So sähe eine halbfertige nicht aus.
func _is_whole(avatar: Avatar) -> bool:
	var parts := avatar.find_children("*", "MeshInstance3D", true, false)
	return parts.size() >= 3 and parts.all(func(part: MeshInstance3D) -> bool:
		return part.mesh != null and part.mesh.get_surface_count() > 0)


func test_a_bald_figure_is_never_seen_half_done() -> void:
	await _start()
	var avatar: Avatar = _game.player._avatar
	avatar.wear({"look": {&"head": 4}})
	avatar.keeps_hair = true
	Avatar._formed.clear()
	Avatar._held.clear()
	Avatar._hair.clear()
	for look: Dictionary in [BALD, CREST]:
		var before := avatar.outfit
		avatar.wear(look)
		check(avatar.outfit == before, "Die Figur wechselt, bevor alles fertig ist")
		for i in 900:
			check(_is_whole(avatar), "Halbfertige Figur nach %d Bildern" % i)
			if avatar.outfit != before:
				break
			OS.delay_msec(5)
			await get_tree().process_frame
		check(avatar.outfit == Looks.outfit(look.look), "Die neue Figur kommt nie")
		check(not avatar._combing, "Der Aufbau gilt noch als offen")


func test_a_figure_may_vanish_while_it_is_being_built() -> void:
	await _start()
	Avatar._formed.clear()
	Avatar._held.clear()
	Avatar._hair.clear()
	for wait: int in [0, 1, 3, 8, 15]:
		var avatar := Avatar.new()
		_game.add_child(avatar)
		avatar.keeps_hair = true
		avatar.wear(CREST if wait % 2 else BALD)
		for i in wait:
			await get_tree().process_frame
		avatar.free()
	# Was noch rechnet, kommt an, ohne jemanden anzuziehen.
	for i in 900:
		if Avatar._formed.has(Avatar._head_key(Looks.outfit(CREST.look))) and Avatar._formed.has(Avatar._head_key(Looks.outfit(BALD.look))):
			break
		OS.delay_msec(5)
		await get_tree().process_frame
	check(Avatar._formed.has(Avatar._head_key(Looks.outfit(CREST.look))), "Der Kopf wird nie fertig")
	for i in 30:
		OS.delay_msec(5)
		await get_tree().process_frame


## Vom selben Kopf verschieden geformt: Der eine darf den anderen nicht verbiegen.
func test_faces_do_not_bend_each_other() -> void:
	var one := Looks.outfit(BALD.look)
	var other := Looks.outfit({&"head": 1, &"hairdo": 1, &"jaw": 0, &"ears": 9})
	Avatar._formed.clear()
	var before: PackedVector3Array = (Avatar._shaped(one)[0] as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	Avatar._shaped(other)
	Avatar._formed.clear()
	var after: PackedVector3Array = (Avatar._shaped(one)[0] as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	check(before == after, "Derselbe Kopf sieht beim zweiten Mal anders aus")


## Eingestellt, im selben Augenblick gespeichert und gleich wieder entlassen.
func test_hiring_saving_and_dismissing_at_once() -> void:
	await _start()
	for i in 200:
		if _game.crew.grid().is_usable():
			break
		await physics_frames(1)
	for wait: int in [0, 1, 2]:
		var people := _game.crew.members().size()
		_game.progress.owned[&"personal"] = _game.progress.count(&"personal") + 1
		for i in wait:
			await get_tree().process_frame
		var data: Dictionary = bytes_to_var(var_to_bytes(_game.to_save()))
		check(data.progress.owned[&"personal"] == _game.progress.count(&"personal"), "Wer gerade anfängt, fehlt im Spielstand")
		for member in _game.crew.members():
			check(_is_whole(member._avatar), "Halbfertige Person")
		_game.progress.owned[&"personal"] -= 1
		await physics_frames(5)
		check(_game.crew.members().size() <= people, "Wer entlassen ist, bleibt")


func test_locker_edits_face_by_key() -> void:
	await _start()
	var view: WardrobeView = (_game.get_node("Hud") as Hud)._wardrobe
	_game.day.locker_used.emit()
	view.turn_to(WardrobeView.Page.FORM)
	view.picked = view.rows().find(&"nose")
	view._sideways(1)
	check(_game.wardrobe.look == {&"nose": 5}, "Regler: %s" % [_game.wardrobe.look])
	view.picked = view.rows().size() + 1
	view._press()
	check(_game.wardrobe.look.is_empty(), "Zurücksetzen geht nicht")
	view.close()


func test_ear_bud_fits_every_head_and_gives_way() -> void:
	await _start()
	var avatar := _game.player._avatar
	for id: StringName in [&"einzelhoerer", &"kopfhoerer", &"schiebermuetze"]:
		_game.wardrobe.owned.append(id)
	_game.wardrobe.put_on(&"einzelhoerer")
	for body: int in [0, 2]:
		for head in Looks.HEADS[body == 2].size():
			_game.wardrobe.restyle({&"body": body, &"head": head})
			await physics_frames(2)
			check(WearParts.EARS.has(avatar.outfit.head) and avatar._worn_gear.size() == 1 and avatar._worn_gear[0].visible, "Kein Hörer an %s" % avatar.outfit.head)
	_game.wardrobe.put_on(&"kopfhoerer")
	await physics_frames(2)
	check(not avatar._worn_gear.filter(func(holder: Node) -> bool: return holder.name == &"einzelhoerer")[0].visible, "Hörer steckt im Kopfhörer")
	_game.wardrobe.put_on(&"schiebermuetze")
	await physics_frames(2)
	check(avatar._worn_gear.all(func(holder: Node3D) -> bool: return holder.visible), "Hörer fehlt unter der Mütze")


func test_figure_skin_stops_every_ray() -> void:
	for body: int in [0, 2]:
		for head: String in Looks.HEADS[body == 2]:
			var shape := Avatar._part_mesh(head, "head").generate_triangle_mesh()
			for aside: float in [-0.01, 0.0, 0.01]:
				var tip := Avatar._on_skin(shape, Vector3(aside, 1.645, 0.3), Vector3.FORWARD)
				check(tip.z > 0.04, "Strahl geht durchs Gesicht von %s: %.3f" % [head, tip.z])


func test_figure_eyes_jump_between_work_and_player() -> void:
	await _start()
	var skeleton: Skeleton3D = _game.player._avatar.find_children("*", "Skeleton3D", true, false)[0]
	var face := WorkerFace.new(skeleton)
	var there := 0
	var blinks := 0
	var shut := false
	seed(7)
	for i in 3600:
		face.update(1.0 / 60.0, Vector3(0.0, 1.6, 2.0))
		there += int(face._target == WorkerFace.Target.WATCHER)
		check(absf(face._gaze.x) <= WorkerFace.EYE_LIMIT.x + 0.001 and absf(face._gaze.y) <= WorkerFace.EYE_LIMIT.y + 0.001, "Augen verdreht")
		blinks += int(face._blink_in < 0.0 and not shut)
		shut = face._blink_in < 0.0
	check(there > 360 and there < 3200, "Blick zum Spieler in %d von 3600 Bildern" % there)
	check(blinks > 8 and blinks < 50, "%d Lidschläge in einer Minute" % blinks)


func test_locker_pages_fit_the_screen() -> void:
	await _start()
	var view: WardrobeView = (_game.get_node("Hud") as Hud)._wardrobe
	_game.day.locker_used.emit()
	for page in WardrobeView.PAGES.size():
		view.turn_to(page as WardrobeView.Page)
		await physics_frames(3)
		check(view._panel.get_combined_minimum_size().y <= 700.0, "Seite %d ist %d hoch" % [page, view._panel.get_combined_minimum_size().y])
	view.close()


func test_back_part_stays_off_in_a_seat() -> void:
	await _start()
	_game.wardrobe.owned.append(&"obstkiste")
	_game.wardrobe.put_on(&"obstkiste")
	await physics_frames(3)
	var holder: BoneAttachment3D = _game.player._avatar._worn_gear[0]
	check(holder.visible, "Zu Fuß fehlt die Obstkiste")
	_game.player.enter(_game.add_vehicle(Forklift.new(), Vector3(12, 0, 4), 0.0))
	for i in 5:
		await get_tree().process_frame
	check(not holder.visible, "Die Obstkiste steckt in der Lehne")
	_game.player.leave()
	for i in 5:
		await get_tree().process_frame
	check(holder.visible, "Nach dem Absteigen fehlt sie")
