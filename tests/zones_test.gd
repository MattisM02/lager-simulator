extends TestCase
## Bereiche, Rollen und Löhne: alles kaufbar, jede Stelle der Kette ist einmal knapp, Löhne sind nie eine Sackgasse.

var _progress: Progress


func _start(level := 1) -> void:
	Goods.level = level
	_progress = Progress.new()
	_progress.level = level


func clean_up() -> void:
	await super()
	Goods.level = 1


func test_zones_open_one_after_the_other() -> void:
	_start(20)
	check(_progress.is_open(&"gang") and not _progress.is_open(&"obst"), "Obst kommt vor Gang 1")
	_progress.owned[&"gang"] = 1
	check(_progress.is_open(&"obst") and not _progress.is_open(&"kuehle"), "Kühle kommt vor Gang 2")
	_progress.owned[&"gang"] = 2
	check(_progress.is_maxed(&"gang") and _progress.is_open(&"kuehle") and not _progress.is_open(&"rolltor") and not _progress.is_open(&"kuehl_profi"),
			"Reihenfolge stimmt nicht")
	_progress.owned[&"kuehle"] = 1
	check(_progress.is_open(&"rolltor") and _progress.is_open(&"kuehl_profi"), "Zur Kühle gehören Rolltor und Spezialist")
	_progress.level = 1
	_progress.owned.clear()
	check(_progress.price(&"gang") == 400 and Balance.START_MONEY >= 400, "Gang 1 ist nicht gleich zu haben")


func test_zones_ids_are_unique_and_named() -> void:
	for id: StringName in Balance.ZONES:
		check(not Balance.UPGRADES.has(id) and not Balance.ROLES.has(id), "%s gibt es doppelt" % id)
		for before: StringName in Balance.ZONES[id].get("needs", {}):
			check(Progress.is_known(before), "%s braucht %s" % [id, before])
	for role: StringName in Balance.ROLES:
		check(not Balance.UPGRADES.has(role) or role == &"personal", "%s gibt es doppelt" % role)
	for key: String in ["base", "growth", "max", "level"]:
		check(Balance.UPGRADES[&"personal"][key] == Balance.ROLES[&"personal"][key], "personal: %s ist verschieden" % key)


func test_zones_survive_saving_and_old_saves_keep_what_they_had() -> void:
	_start(12)
	_progress.owned = {&"gang": 2, &"kuehle": 1, &"fahrer_bt": 2}
	var other := Progress.new()
	other.from_save(_progress.to_save())
	check(other.owned == _progress.owned, "Geladen: %s" % other.owned)
	var old := _progress.to_save()
	old.erase("zones")
	old.owned = {&"personal": 3}
	other.from_save(old)
	for id: StringName in [&"gang", &"obst", &"ladestation"]:
		check(other.count(id) == 1, "%s fehlt im alten Spielstand" % id)
	check(other.count(&"personal") == 3 and other.count(&"kuehle") == 0, "Personal: %s" % other.owned)


func test_zones_every_link_is_the_bottleneck_once() -> void:
	_start(6)
	_progress.owned = {&"gang": 1, &"personal": 1}
	check(_progress.bottleneck() == &"packen", "Einer allein: %s" % _progress.chain())
	_progress.owned = {&"gang": 1, &"personal": 4, &"auftraege": 10}
	check(_progress.bottleneck() in [&"stapler", &"bt"], "Vier ohne Nachschub: %s" % _progress.chain())
	_progress.owned = {&"gang": 1, &"personal": 8, &"auftraege": 10, &"fahrer_stapler": 3, &"fahrer_bt": 3}
	check(_progress.bottleneck() == &"platz", "Acht in einem Gang: %s" % _progress.chain())
	_progress.owned = {&"gang": 2, &"personal": 8, &"fahrer_stapler": 4, &"fahrer_bt": 4}
	check(_progress.bottleneck() == &"kunden", "Ohne Kunden: %s" % _progress.chain())


## Wer ausgelastet ist, verdient mehr, als er kostet, auch der teuerste. Wer steht, kostet.
func test_wages_pay_off_when_busy_and_never_trap() -> void:
	_start(12)
	for role: StringName in Balance.ROLES:
		check(_progress.wage(role) > 0, "%s arbeitet umsonst" % role)
		var pace: float = Balance.ROLES[role].pace
		if pace > 0.0:
			check(Balance.ROLES[role].share < pace * 0.5, "%s lohnt sich nicht" % role)
	var cheap := _progress.wage(&"personal")
	_progress.owned[&"vertraege"] = 10
	check(_progress.wage(&"personal") > cheap, "Löhne wachsen nicht mit")
	_progress.owned[&"personal"] = 8
	_progress.owned[&"kommi_doppel"] = 6
	check(_progress.wages() == 8 * _progress.wage(&"personal") + 6 * _progress.wage(&"kommi_doppel"), "Summe stimmt nicht")
	check(_progress.wages_due(0) == 0 and _progress.wages_due(-5) == 0, "Lohn macht Schulden")
	check(_progress.wages_due(100) <= 30 and _progress.wages_due(100000000) == _progress.wages(), "Lohn nimmt die ganze Kasse")
	check(absi(_progress.wages_due(100000000, 0.5) * 2 - _progress.wages()) <= 1, "Halber Tag, halber Lohn")


## Phase 1 nur mit der Hand-Ameise, der Stapler kommt mit Gang 1 und nie doppelt.
func test_zones_first_aisle_brings_the_forklift() -> void:
	var game: Game = add_scene("res://scenes/main.tscn")
	await physics_frames(3)
	var lifts := func() -> int: return get_tree().get_nodes_in_group("vehicles").filter(func(vehicle: Vehicle) -> bool: return vehicle is Forklift and game.is_ancestor_of(vehicle)).size()
	check(lifts.call() == 0 and game.progress.owned.is_empty(), "Neues Spiel beginnt mit Stapler oder Bereichen: %s" % game.progress.owned)
	var money := game.money
	check(game.buy_upgrade(&"gang") and game.money == money - 400, "Gang 1 lässt sich nicht kaufen")
	check(lifts.call() == 1, "Kein Stapler zu Gang 1")
	game.lend_forklift()
	check(lifts.call() == 1, "Zweiter Stapler")


## Erst billig einstellen und dann umteilen ist nie günstiger, als gleich die richtige Kraft zu nehmen.
func test_switching_roles_is_no_shortcut() -> void:
	var progress := Progress.new()
	for role: StringName in Balance.ROLES:
		for from: StringName in Balance.ROLES:
			for count in 3:
				progress.owned[role] = count
				var worth := progress.price(from)
				check(worth + progress.switch_price(role, worth) >= progress.price(role), "%s über %s ist billiger" % [role, from])
				check(progress.switch_price(from, maxi(worth, progress.price(role))) == 0, "Zurück zu %s kostet" % from)
				progress.owned.erase(role)


## „Ladung sichern“ wirkt auf jedes Gerät, und in jeder Stufe bleibt der Stapel auf glatter Fahrt nicht unverwüstlich.
func test_securing_the_load_helps_on_every_device() -> void:
	var game: Game = add_scene("res://scenes/main.tscn")
	await physics_frames(3)
	var vehicle: Vehicle = get_tree().get_nodes_in_group("vehicles")[0]
	game._tune(vehicle)
	check(vehicle.load_hold == 1.0, "Ohne Ausbau schon %.2f" % vehicle.load_hold)
	game.progress.owned[&"sichern"] = Balance.UPGRADES[&"sichern"].max
	game._tune(vehicle)
	check(is_equal_approx(vehicle.load_hold, 1.36), "Mit allen Stufen %.2f" % vehicle.load_hold)
