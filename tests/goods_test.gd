extends TestCase
## Freischalten der Ware: jede genau einmal, Schwieriges später und besser bezahlt, alte Spielstände verlieren nichts.

var _game: Game


func _start(level := 1) -> void:
	_game = add_scene("res://scenes/main.tscn")
	_game.orders.clear()
	_game.jobs.list.clear()
	_game._order_timer = INF
	_game._rush_timer = INF
	_game.progress.level = level
	Goods.level = level
	await physics_frames(2)


func clean_up() -> void:
	super()
	Goods.level = 1
	Goods.cool = 0
	Goods.kept.clear()
	Goods.unsold.clear()


func test_goods_table_is_complete() -> void:
	var seen := {}
	for row: Array in Balance.GOODS_LEVELS:
		for good: StringName in row:
			check(Packs.CATALOG.has(good), "%s gibt es nicht" % good)
			check(not seen.has(good), "%s steht zweimal da" % good)
			seen[good] = true
	for good in Goods.cool_goods(9):
		check(Packs.CATALOG.has(good) and not seen.has(good), "%s steht zweimal da oder fehlt" % good)
		seen[good] = true
	check(seen.size() == Packs.CATALOG.size(), "%d von %d Waren haben eine Stufe" % [seen.size(), Packs.CATALOG.size()])
	for id: StringName in Balance.GOOD_TRAITS:
		check(Game.TRAIT_NAMES.has(id), "%s hat keinen Namen" % id)
		for good: StringName in Balance.GOOD_TRAITS[id].goods:
			check(Goods.level_of(good) > 1, "%s ist schwierig, aber von Anfang an da" % good)
			var part := float(Pallet.MAX_CRATES) / Goods.per_pallet(good)
			check(Goods.sell(good) > Packs.CATALOG[good].sell * part * 1.1, "%s bringt nicht mehr" % good)
			match id:
				&"zerbrechlich": check(Breakage.is_glass(good), "%s zerbricht nicht" % good)
				&"schwer": check(Goods.kilo(good) >= 14.0, "%s ist nicht schwer" % good)
				&"empfindlich": check(Packs.CATALOG[good].bears <= 15.0, "%s ist nicht empfindlich" % good)


## Neben Schwierigem kommt immer etwas Einfaches, und jede Stufe hat Mischungen, die aufgehen.
func test_goods_every_level_can_be_packed() -> void:
	var rng := RandomNumberGenerator.new()
	for level in range(1, Balance.GOODS_LEVELS.size() + 1):
		var listed := Goods.packs_at(level)
		if level < Balance.GOODS_LEVELS.size() - 1:
			check(Balance.GOODS_LEVELS[level - 1].any(func(good: StringName) -> bool: return Goods.trait_of(good) == &""), "Stufe %d bringt nur Schwieriges" % level)
		for good: StringName in Balance.GOODS_LEVELS[level - 1]:
			var found := false
			for chance in 12:
				rng.seed = chance
				var lines := Order.mix(20, rng, good, listed, listed)
				check(not lines.is_empty(), "Stufe %d ohne Mischung" % level)
				found = lines.has(good)
				if found:
					break
			check(found, "Stufe %d: %s kommt in keiner Mischung vor" % [level, good])


func test_goods_orders_want_only_what_is_unlocked() -> void:
	await _start(3)
	_game.progress.stats[&"shipped"] = 40
	for i in 12:
		_game._new_order(false, 1)
	for order in _game.orders:
		for good: StringName in order.lines:
			check(Goods.level_of(good) <= 3, "%s wird vor Stufe %d verlangt" % [good, Goods.level_of(good)])
	check(&"rotwein" in Goods.locked() and &"rotwein" not in Goods.listed(), "Wein ist schon frei")
	var money := _game.money
	_game.money = 100000
	check(not _game.order_goods(&"rotwein") and _game.money == 100000, "Gesperrtes lässt sich bestellen")
	_game.money = money
	Goods.level = Goods.level_of(&"rotwein")
	check(&"rotwein" in Goods.listed() and &"rotwein" not in Goods.locked(), "Wein bleibt gesperrt")


## Was schon im Regal steht, bleibt zu haben, auch wenn es heute später käme.
func test_goods_from_older_saves_stay_available() -> void:
	await _start()
	_game._add_pallet([&"rotwein", &"rotwein"] as Array[StringName], Transform3D(Basis.IDENTITY, Vector3(0, 0, 6)))
	_game._keep_goods()
	check(&"rotwein" in Goods.listed() and &"rotwein" not in Goods.locked(), "Wein im Regal lässt sich nicht nachbestellen")
	check(&"sekt" in Goods.locked(), "Sekt ist auch frei")


func test_goods_new_ones_start_small() -> void:
	await _start(8)
	_game._note_unsold()
	check(&"rotwein" in Goods.unsold and &"mehl" not in Goods.unsold, "Falsches gilt als neu: %s" % [Goods.unsold])
	var listed := Goods.packs_at(8)
	var rng := RandomNumberGenerator.new()
	var news := Goods.unsold.duplicate()
	var sums := [0.0, 0.0]
	for known in 2:
		if known:
			Goods.unsold.clear()
		for i in 20:
			rng.seed = i
			var lines := Order.mix(20, rng, &"rotwein", listed, listed)
			var most := 0.0
			for good: StringName in news:
				most = maxf(most, float(lines.get(good, 0)) / Goods.grip(good))
			sums[known] += most
	check(sums[0] < sums[1], "Neues kommt nicht in kleineren Mengen: %s" % [sums])
	_game.progress.sell(&"rotwein", 4)
	_game._note_unsold()
	check(&"rotwein" not in Goods.unsold, "Verkauftes gilt weiter als neu")


## Kühlware gibt es erst mit der Kühle, sie steht allein auf der Palette und bringt mehr.
func test_goods_cool_ones_need_the_cold_store() -> void:
	await _start(12)
	check(not Goods.listed().any(Goods.is_cool), "Kühlware ohne Kühle")
	_game.money = 1000000
	_game.progress.owned[&"gang"] = 2
	check(_game.buy_upgrade(&"kuehle"), "Kühle lässt sich nicht kaufen")
	await physics_frames(2)
	var rng := RandomNumberGenerator.new()
	for stage in range(1, Balance.COOL_GOODS.size() + 1):
		Goods.cool = stage
		var listed: Array[StringName] = Goods.listed().filter(Goods.is_pack)
		check(listed.filter(Goods.is_cool) == Goods.cool_goods(stage), "Stufe %d: %s" % [stage, listed.filter(Goods.is_cool)])
		var cold := 0
		for i in 20:
			rng.seed = i
			var lines := Order.mix(20, rng, &"", listed, listed)
			var chilled := lines.keys().filter(Goods.is_cool).size()
			check(not lines.is_empty() and chilled in [0, lines.size()], "Gemischt: %s" % lines)
			cold += int(chilled > 0)
		check(cold > 0 and cold < 15, "Stufe %d: %d von 20 sind Kühlaufträge" % [stage, cold])
	check(is_equal_approx(Goods.sell(&"butter"), Packs.CATALOG[&"butter"].sell * Pallet.MAX_CRATES / Goods.per_pallet(&"butter") * Balance.COOL_PAY), "Butter bringt nicht mehr")
