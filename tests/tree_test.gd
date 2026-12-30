extends TestCase
## Der Ausbaubaum: Bereiche, Vorgänger, Entweder-oder, alte Spielstände und ob jeder Knoten zu spüren ist.

var _game: Game


func _start() -> void:
	_game = add_scene("res://scenes/main.tscn")
	_game.orders.clear()
	_game._order_timer = INF
	_game._rush_timer = INF
	_game._demand_timer = INF
	await physics_frames(3)


func test_tree_is_well_formed() -> void:
	var sizes := {}
	for id: StringName in Balance.UPGRADES:
		var data: Dictionary = Balance.UPGRADES[id]
		check(Balance.AREAS.has(data.area), "%s: Bereich %s gibt es nicht" % [id, data.area])
		check(String(data.name).length() <= 18, "%s: Name zu lang" % id)
		check(String(data.get("words", "")).split(" ").size() >= 3, "%s: kaum Suchwörter" % id)
		sizes[data.area] = sizes.get(data.area, 0) + 1
		var needs: Dictionary = data.get("needs", {})
		if needs:
			check(Balance.UPGRADES[needs.keys()[0]].area == data.area, "%s hängt an einem anderen Bereich" % id)
		for before: StringName in needs:
			check(Balance.UPGRADES.has(before) and int(needs[before]) <= int(Balance.UPGRADES[before].max), "%s braucht Unmögliches: %s" % [id, before])
			check(int(Balance.UPGRADES[before].level) <= int(data.level), "%s kommt vor %s" % [id, before])
		if data.has("rival"):
			var rival: Dictionary = Balance.UPGRADES[data.rival]
			check(rival.get("rival", &"") == id and rival.area == data.area and rival.level == data.level, "%s: Entweder-oder ist einseitig" % id)
	for area: StringName in Balance.AREAS:
		check(sizes.get(area, 0) >= 4, "%s ist fast leer: %d" % [area, sizes.get(area, 0)])


func test_every_node_can_be_reached() -> void:
	# Je Paar einmal das eine und einmal das andere.
	for turn in 2:
		var progress := Progress.new()
		progress.level = 60
		var skipped := {}
		var again := true
		while again:
			again = false
			var ids: Array = Balance.UPGRADES.keys()
			if turn:
				ids.reverse()
			for id: StringName in ids:
				if progress.is_open(id):
					progress.owned[id] = progress.count(id) + 1
					again = true
		for id: StringName in Balance.UPGRADES:
			if not progress.is_maxed(id):
				skipped[id] = true
				check(progress.blocked_by(id) != &"", "%s ist nie zu haben, es fehlt %s" % [id, progress.missing(id)])
		check(skipped.size() == 4, "%d statt 4 bleiben beim Entweder-oder liegen" % skipped.size())


func test_needs_and_rivals_are_kept() -> void:
	var progress := Progress.new()
	progress.level = 30
	check(&"ameise_tempo" in progress.missing(&"ameise_antritt") and not progress.is_unlocked(&"ameise_antritt"), "Vorgänger zählt nicht")
	progress.owned[&"ameise_tempo"] = 1
	check(not progress.is_unlocked(&"ameise_antritt"), "Eine von zwei Stufen reicht schon")
	progress.owned[&"ameise_tempo"] = 2
	check(progress.is_open(&"ameise_antritt") and progress.is_open(&"ameise_kurve"), "Trotz Vorgänger gesperrt")
	progress.add(&"ameise_kurve")
	check(progress.blocked_by(&"ameise_antritt") == &"ameise_kurve" and not progress.is_unlocked(&"ameise_antritt"), "Beides zugleich zu haben")
	check(progress.is_open(&"ameise_kurve") and progress.blocked_by(&"ameise_kurve") == &"", "Das Gewählte lässt sich nicht weiter ausbauen")
	progress.move()
	check(progress.blocked_by(&"ameise_antritt") == &"", "Am neuen Standort ist die Wahl nicht wieder frei")


## Wer die Bahn vor dem Einlagerer hatte, darf sie ohne ihn weiter ausbauen; neu verlangt sie ihn.
func test_what_you_own_never_locks() -> void:
	var progress := Progress.new()
	progress.level = 30
	progress.owned = {&"tor": 1}
	check(&"einkaeufer" in progress.missing(&"bahn") and not progress.is_open(&"bahn"), "Neue Bahn ohne Einkäufer")
	progress.owned[&"bahn"] = 3
	check(progress.missing(&"bahn").is_empty() and progress.is_open(&"bahn"), "Alte Bahn lässt sich nicht weiter ausbauen")


func test_old_saves_lose_nothing() -> void:
	for steps in 7:
		var before := Progress.new()
		var data := before.to_save()
		data.level = 12
		data.owned = {&"antrieb": steps, &"hydraulik": steps, &"schuhe": 2, &"ruf": 1, &"bahn": 2}
		data.stats[&"bought"] = 2 * steps + 5
		var after := Progress.new()
		after.from_save(data)
		# Früher: 6 % Tempo und 20 % Hub je Stufe, für alle Fahrzeuge.
		for kind: StringName in [&"ameise", &"stapler", &"bt", &"rad"]:
			check(after.drive_factor(kind) >= 1.0 + 0.06 * steps - 0.001, "%s fährt nach Stufe %d langsamer: %.2f" % [kind, steps, after.drive_factor(kind)])
			if kind != &"rad":
				check(after.fork_factor(kind) >= 1.0 + 0.2 * steps - 0.001, "%s hebt nach Stufe %d langsamer" % [kind, steps])
		check(after.count(&"schuhe") == 2 and after.count(&"ruf") == 1 and after.count(&"bahn") == 2, "Gekauftes fehlt")
		check(after.is_open(&"ruf") and after.is_open(&"bahn"), "Gekauftes ist gesperrt")
		check(after.stat(&"bought") == 2 * steps + 5, "Käufe doppelt gezählt")
		# Noch einmal gesichert und geladen ändert sich nichts mehr.
		var again := Progress.new()
		again.from_save(after.to_save())
		check(again.owned == after.owned and not again.owned.has(&"antrieb"), "Zweites Laden ändert etwas: %s" % again.owned)


func test_every_step_says_something_new() -> void:
	var progress := Progress.new()
	for id: StringName in Balance.UPGRADES:
		var last := progress.effect(id, 0)
		for at in range(1, mini(int(Balance.UPGRADES[id].max), 4) + 1):
			var now := progress.effect(id, at)
			check(now != "" and now != last, "%s Stufe %d: %s" % [id, at, now])
			last = now


## Jeder Fahrzeugknoten ist beim Fahren zu messen, und zwar nur an seinem Fahrzeug.
func test_vehicle_nodes_change_the_ride() -> void:
	await _start()
	var jack := PalletJack.new()
	var lift := Forklift.new()
	var rider := LongJack.new()
	for vehicle: Vehicle in [jack, lift, rider]:
		_game.add_vehicle(vehicle, Vector3(0, 0, 40), 0.0)
	var look := func(vehicle: Vehicle) -> Array:
		return [vehicle.drive_factor, vehicle.fork_factor, vehicle.start_factor, vehicle.brake_factor, vehicle.grip_factor, vehicle.curve_loss, vehicle.load_share]
	var all: Array[Vehicle] = [jack, lift, rider]
	for entry: Array in [[jack, &"ameise"], [lift, &"stapler"], [rider, &"bt"]]:
		for id: StringName in Balance.UPGRADES:
			if Balance.UPGRADES[id].area != entry[1] or id == &"ruf" or Balance.UPGRADES[id].has("by_hand"):
				continue
			_game.progress.owned = {}
			_game.progress.changed.emit()
			var before := all.map(look)
			_game.progress.owned = {id: 1}
			_game.progress.changed.emit()
			var after := all.map(look)
			for i in 3:
				check((before[i] != after[i]) == (all[i] == entry[0]), "%s wirkt falsch auf %s" % [id, all[i].title])


func test_foot_and_team_nodes_reach_the_game() -> void:
	await _start()
	var progress := _game.progress
	progress.owned = {&"sprint": 2, &"griff": 3, &"serie": 1, &"ansporn": 1, &"personal": 1}
	progress.changed.emit()
	await physics_frames(5)
	var player := _game.player
	check(is_equal_approx(player.sprint_factor, Balance.SPRINT + 2 * Balance.SPRINT_STEP) and is_equal_approx(player.longer_arm, 3 * Balance.ARM_STEP), "Rennen oder Reichweite unverändert")
	check(_game.crew._members[0].boost_time == Balance.BOOST + Balance.BOOST_STEP, "Ansporn hält nicht länger")
	progress.owned = {&"ausdauer": 1, &"rutschen": 1}
	progress.changed.emit()
	check(is_equal_approx(player.breath_time, Balance.BREATH * (1.0 + Balance.BREATH_STEP)), "Atem unverändert")
	check(is_equal_approx(player.slide_factor, 1.0 + Balance.SLIDE_STEP), "Rutschweite unverändert")


## Die Ausbauten für die Ameise gibt es erst zu sehen und zu kaufen, wenn eine da ist. Die Hand-Ameise zählt nicht.
func test_jack_upgrades_wait_for_the_jack() -> void:
	starts_new = true
	var game: Game = add_scene("res://scenes/main.tscn")
	await physics_frames(3)
	game.money = 100000
	game.progress.level = 10
	var shop: Shop = (game.get_node("Hud") as Hud)._shop
	shop.open()
	check(not shop.skills().tree.nodes.has(&"ameise_tempo") and shop.skills().tree.nodes.has(&"schuhe"), "Ohne Ameise steht ihr Ausbau im Baum")
	check(not game.buy_upgrade(&"ameise_tempo") and game.money == 100000, "Ohne Ameise ist ihr Ausbau zu haben")
	shop.close()
	game.add_vehicle(PalletJack.new(), Vector3(0, 0, 9), 0.0)
	shop.open()
	check(shop.skills().tree.nodes.size() == Progress.UPGRADES.size(), "Mit Ameise fehlt etwas im Baum")
	check(game.buy_upgrade(&"ameise_tempo"), "Mit Ameise ist ihr Ausbau nicht zu haben")
	shop.close()
