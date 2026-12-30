extends TestCase
## Man trägt immer genau eine Verpackungseinheit, legt sie mit einem Druck zurück und wirft sie nur als Ganzes.

var _game: Game
var _player: Player


func _start() -> void:
	_game = add_scene("res://scenes/main.tscn")
	_player = _game.player
	_game.weather._left = INF
	await physics_frames(3)
	for group: String in ["vehicles", "pallets", "stores", "lying"]:
		for node in get_tree().get_nodes_in_group(group):
			node.free()
	_player.global_position = Vector3(4, 0, 9)
	_player.rig.yaw = 0.0
	_player.rig.pitch = 0.0


func _supply(good: StringName, count: int, at: Vector3) -> Pallet:
	var crates: Array[StringName] = []
	crates.resize(count)
	crates.fill(good)
	return _game._add_pallet(crates, Transform3D(Basis.IDENTITY, at))


## Grad nach links und oben: So ungenau darf man schauen, bei voller wie bei fast leerer Palette.
func test_one_press_puts_the_unit_back() -> void:
	await _start()
	for good: StringName in [&"aepfel", &"mehl"]:
		for count: int in [2, 20]:
			var pallet := _supply(good, count, Vector3(4, 0, 6.9))
			await physics_frames(3)
			for look: Vector2 in [Vector2(0, -25), Vector2(0, 30), Vector2(-40, -10), Vector2(40, 0)]:
				_player.carry([good])
				_player.rig.yaw = deg_to_rad(look.x)
				_player.rig.pitch = deg_to_rad(look.y)
				await physics_frames(3)
				check(_player.prompt() == "E  %s zurücklegen" % Goods.title(good), "%s %d, Blick %s: %s" % [good, count, look, _player.prompt()])
				_player.interact()
				check(_player.carried.is_empty() and pallet.crates.size() == count + 1, "%s %d, Blick %s: nicht zurückgelegt" % [good, count, look])
				pallet.crates.pop_back()
				pallet._refresh()
			_player.carry([good])
			_player.rig.yaw = PI
			await physics_frames(3)
			check(_player.find_target() == null, "Legt zurück, obwohl man wegschaut")
			_player.carry([])
			pallet.free()


func test_wrong_goods_stay_in_the_hand() -> void:
	await _start()
	for goods: Array in [[&"aepfel", &"zitronen"], [&"mehl", &"penne"], [&"aepfel", &"mehl"], [&"mehl", &"aepfel"]]:
		var pallet := _supply(goods[0], 20, Vector3(4, 0, 6.9))
		_player.carry([goods[1]])
		_player.rig.yaw = 0.0
		_player.rig.pitch = -0.4
		await physics_frames(3)
		check(_player.prompt().begins_with("Falsche Ware") and _player.unwanted, "Kein Zeichen: %s" % _player.prompt())
		_player.interact()
		check(_player.carried == [goods[1]] and pallet.crates.size() == 20, "%s liegt auf %s" % [goods[1], goods[0]])
		# Steht die richtige gleich daneben, ist die gemeint.
		var home := _supply(goods[1], 5, Vector3(5.0, 0, 6.9))
		_player.rig.yaw = deg_to_rad(-8)
		await physics_frames(3)
		_player.interact()
		check(_player.carried.is_empty() and home.crates.size() == 6, "Die richtige daneben gilt nicht: %s" % _player.prompt())
		pallet.free()
		home.free()


func test_never_more_than_one_unit() -> void:
	await _start()
	_game.progress.owned = {&"tragen": 3, &"griff": 3}
	_game.progress.changed.emit()
	for good: StringName in [&"aepfel", &"mehl"]:
		var pallet := _supply(good, 20, Vector3(4, 0, 6.9))
		_player.carry([])
		_player.rig.pitch = -0.4
		await physics_frames(3)
		_player.interact()
		check(_player.carried.size() == 1 and pallet.crates.size() == 19, "%d in der Hand" % _player.carried.size())
		_player.interact()
		check(_player.carried.is_empty() and pallet.crates.size() == 20, "Der zweite Druck legt nicht zurück")
		# Der Flug auf die Palette muss vorbei sein.
		await physics_frames(60)
		pallet.free()


func test_one_unit_from_a_heap() -> void:
	await _start()
	Fallen.drop(_game, &"mehl", 5, 0, Vector3(4, 0, 7.6))
	await physics_frames(30)
	var heap: Fallen = get_tree().get_nodes_in_group("lying")[0]
	_player._pick_up(heap)
	check(_player.carried.size() == 1 and heap.count == 4, "Vom Haufen: %d" % _player.carried.size())


## Gekauftes aus alten Ständen wirkt weiter: schneller mit Last und ein längerer Arm.
func test_old_upgrades_keep_their_worth() -> void:
	await _start()
	_game.progress.owned = {&"tragen": 2, &"griff": 1}
	_game.progress.changed.emit()
	check(is_equal_approx(_player.laden_factor, 1.0 + 2 * Balance.LADEN_STEP), "Tragegurt: %.2f" % _player.laden_factor)
	check(is_equal_approx(_player.longer_arm, Balance.ARM_STEP), "Flinke Hände: %.2f" % _player.longer_arm)


## Ein alter Stand hatte mehrere Einheiten in der Hand: Eine bleibt, der Rest kommt zu seiner Ware oder auf den Boden.
func test_old_save_with_full_hands_loses_nothing() -> void:
	await _start()
	_supply(&"mehl", 5, Vector3(4, 0, 6.9))
	var data: Dictionary = _game.to_save()
	data.carried = [&"mehl", &"mehl", &"mehl", &"penne", &"mehl"] as Array[StringName]
	data.hurt = {&"mehl": 2}
	data = bytes_to_var(var_to_bytes(data))
	for node in get_tree().get_nodes_in_group("pallets"):
		node.free()
	_game.from_save(data)
	await physics_frames(3)
	check(_player.carried == [&"mehl"], "In der Hand: %s" % [_player.carried])
	var pallets := get_tree().get_nodes_in_group("pallets").filter(func(pallet: Pallet) -> bool: return &"mehl" in pallet.crates)
	check(pallets.size() == 1 and pallets[0].crates.size() == 8, "Auf der Palette: %s" % [pallets.map(func(pallet: Pallet) -> int: return pallet.crates.size())])
	var heaps := get_tree().get_nodes_in_group("lying").filter(func(node: Node) -> bool: return node is Fallen and node.good == &"penne")
	check(heaps.size() == 1 and heaps[0].count == 1, "Die Penne sind weg")


## Geworfen wird die ganze Einheit. Was beim Aufprall kaputtgeht, ist Abfall und lässt sich nicht noch einmal werfen.
func test_throws_the_whole_unit() -> void:
	await _start()
	for good: StringName in [&"aepfel", &"rotwein"]:
		_player.carry([good])
		await physics_frames(3)
		_player.throw_crate(1.0)
		var flying := get_tree().get_nodes_in_group("lying")
		check(_player.carried.is_empty() and flying.size() == 1 and flying[0].good == good, "%s fliegt nicht als eine Einheit" % good)
		flying[0].free()
	Fallen.drop(_game, &"rotwein", 2, 2, Vector3(4, 0, 7.6), [], true)
	await physics_frames(10)
	_player._pick_up(get_tree().get_nodes_in_group("lying")[0])
	check(_player.carried.is_empty(), "Bruch liegt wurfbereit in der Hand")
	_player.throw_crate(1.0)
	check(get_tree().get_nodes_in_group("lying").filter(func(node: Node) -> bool: return node is LooseCrate).is_empty(), "Bruch fliegt")


## Das Personal packt Regalware Stück für Stück: Auch ein erst angefangener Block liegt auf der Palette und zählt.
func test_staff_pallet_keeps_a_begun_block() -> void:
	var plan := Stack.pack({&"mais": 24, &"tomaten": 24})
	var pallet := Pallet.create()
	add_child(pallet)
	for i in range(1, 49):
		pallet.show_part(plan, pallet.crates.size() + 1)
		check(pallet.crates.size() == i, "Nach %d Packungen liegen %d darauf" % [i, pallet.crates.size()])
		if pallet.crates.size() != i:
			break
	check(plan.flat().size() == 48, "Der Plan selbst hat sich verändert")
	pallet.free()


## Auch der Spieler packt Stück für Stück: Jede Packung bleibt liegen und zählt, auch nach Speichern und Laden mitten im Block.
func test_player_pallet_keeps_every_single_pack() -> void:
	await _start()
	var order := _game.orders[0]
	order.quirks.clear()
	order.lines = {&"mehl": 5, &"mais": 3}
	_game.orders.assign([order])
	var pallet := _supply(&"", 0, Vector3(4, 0, 6.9))
	_player.rig.pitch = deg_to_rad(-25)
	var goods: Array[StringName] = [&"mehl", &"mehl", &"mehl", &"mehl", &"mehl", &"mais", &"mais", &"mais"]
	for i in goods.size():
		_player.carry([goods[i]])
		await physics_frames(20)
		_player.interact()
		await physics_frames(20)
		check(_player.carried.is_empty() and pallet.crates.size() == i + 1, "Nach %d× %s liegen %d darauf, in der Hand %s, Hinweis %s" % [i + 1, goods[i], pallet.crates.size(), _player.carried, _player.prompt()])
		if i in [2, 6]:
			var data: Dictionary = bytes_to_var(var_to_bytes(_game.to_save()))
			pallet.free()
			_game.from_save(data)
			await physics_frames(5)
			var there := get_tree().get_nodes_in_group("pallets").filter(func(each: Pallet) -> bool: return not each.crates.is_empty())
			check(there.size() == 1, "Nach dem Laden %d Paletten" % there.size())
			pallet = there[0]
			check(pallet.crates.size() == i + 1 and pallet.crates.count(&"mehl") == mini(i + 1, 5), "Nach dem Laden liegt darauf: %s" % [pallet.crates])
			_player.global_position = Vector3(4, 0, 9)
			_player.rig.yaw = 0.0
			_player.rig.pitch = deg_to_rad(-25)
	check(pallet.crates.count(&"mehl") == 5 and pallet.crates.count(&"mais") == 3, "Am Ende: %s" % [pallet.crates])
