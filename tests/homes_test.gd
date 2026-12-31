extends TestCase
## Jede Ware hat ihr Abteil, siehe Homes.

var _game: Game


func _start() -> void:
	_game = add_scene("res://scenes/main.tscn")
	_game.weather._left = INF
	_game._order_timer = INF
	_game.fit_out_aisle()
	await physics_frames(3)
	_game.homes.settle()


func _racks() -> Array:
	return get_tree().get_nodes_in_group("racks")


func _full(good: StringName) -> Array[StringName]:
	var result: Array[StringName] = []
	result.resize(Goods.per_pallet(good))
	result.fill(good)
	return result


func test_every_compartment_has_its_own_good() -> void:
	await _start()
	var there := _racks().map(func(rack: Rack) -> StringName: return rack.ware())
	check(there.size() >= Game.FIRST_RACKS and &"" not in there, "Leere Abteile: %s" % [there])
	for good: StringName in there:
		check(there.count(good) == 1, "%s wohnt %d-mal" % [good, there.count(good)])
	check(Homes.waiting().size() == Goods.of(&"regal").size() - there.size(), "Der Rest wartet nicht")


func test_customers_only_ask_for_goods_with_a_compartment() -> void:
	await _start()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 40:
		for good: StringName in Order.random(20 + i, rng).lines:
			check(Goods.store(good) == &"boden" or Goods.homes.has(good), "%s hat kein Abteil" % good)


func test_a_new_compartment_takes_the_next_good() -> void:
	await _start()
	var next := Homes.waiting()[0]
	var rack := _game.add_rack(Vector3(-30, 0, 45), 0.0)
	_game.homes.settle()
	check(rack.ware() == next and Goods.homes[next] == rack, "Bekommt %s statt %s" % [rack.ware(), next])


func test_two_goods_swap() -> void:
	await _start()
	var one: Rack = _racks()[0]
	var other: Rack = _racks()[1]
	var first := one.ware()
	var second := other.ware()
	_game.homes.give(one, second)
	check(one.ware() == second and other.ware() == first, "Nicht getauscht: %s, %s" % [one.ware(), other.ware()])
	check(Goods.homes[first] == other and Goods.homes[second] == one, "Das Verzeichnis stimmt nicht")


func test_a_wrong_pallet_changes_nothing() -> void:
	await _start()
	var one: Rack = _racks()[0]
	var good := one.ware()
	var wrong: StringName = (_racks()[1] as Rack).ware()
	one.slots[1] = null
	_game._store(one, 1, wrong, 5)
	_game.homes.settle()
	check(one.ware() == good, "Gehört jetzt %s" % one.ware())
	check(Homes.rank(one, 2, wrong, true) == -1 and Homes.rank(one, 2, good, true) == 0, "Falsche Ware darf unten hinein")


func test_mixed_racks_of_old_saves_are_sorted_out() -> void:
	await _start()
	var goods := Goods.of(&"regal")
	for rack: Rack in _racks():
		rack.free()
	Goods.homes = {}
	var one := _game.add_rack(Vector3(-30, 0, 45), 0.0)
	var other := _game.add_rack(Vector3(-20, 0, 45), 0.0)
	_game._fill_store(one, [_full(goods[8]), _full(goods[9]), null, _full(goods[8])], [goods[8], goods[9], &""])
	_game._fill_store(other, [], [&"", &"", &""])
	_game.homes.settle()
	check(one.ware() == goods[8] and other.ware() == goods[9], "Zugeteilt: %s, %s" % [one.ware(), other.ware()])
	check(one.amount_of(goods[8]) == Goods.per_pallet(goods[8]) * 2 and one.amount_of(goods[9]) == Goods.per_pallet(goods[9]), "Ware ging verloren")
