extends TestCase
## Vierergriff: Mit dem Ausbau nimmt ein Druck bis zu vier Obstkisten, alles andere bleibt bei einer Einheit.

var _game: Game
var _player: Player


## Beim Abstellen sieht man, wohin es geht: vier Obstkisten und eine große Einzelpackung, auf leere, halbvolle und fast volle Paletten.
func test_the_landing_spot_stays_in_view() -> void:
	await _start()
	for case: Array in [[&"aepfel", 4, 0], [&"aepfel", 4, 12], [&"aepfel", 4, 24], [&"toilettenpapier", 1, 0], [&"toilettenpapier", 1, 3], [&"toilettenpapier", 1, 8]]:
		var good: StringName = case[0]
		var pallet := _supply(good, case[2])
		_player.carry(_many(good, case[1]))
		await physics_frames(5)
		var size := Goods.unit_size(good, case[1]) if Goods.is_pack(good) else Vector3(0.8, 0, 0.6)
		var spot := pallet.global_position + Vector3.UP * pallet.height()
		if good == &"aepfel":
			spot = pallet.grip_frame(4, true) * Vector3(0, -Goods.CRATE_SIZE.y / 2, 0)
		_player.global_position = pallet.global_position + Vector3(0, 0, 1.9)
		var way := spot - _player.global_position - Vector3.UP * 1.65
		_player.rig.yaw = atan2(-way.x, -way.z)
		_player.rig.pitch = atan2(way.y, Vector2(way.x, way.z).length())
		await physics_frames(50)
		check(_player._sets(), "%s auf %d: zielt nicht" % [good, case[2]])
		var free := _seen_part(spot, size)
		print("Sicht %s auf %d: %.2f, gesenkt %.2f, seitlich %.2f" % [good, case[2], free, _player.load_room.raise, _player.load_room.aside])
		check(free > 0.6, "%s auf %d: nur %.0f %% vom Ziel zu sehen" % [good, case[2], free * 100.0])
		_player.rig.pitch = 0.3
		_player.rig.yaw += PI
		await physics_frames(60)
		check(absf(_player.load_room.aside) < 0.01, "%s: Last bleibt zur Seite" % good)
		_player.carry([])
		pallet.free()


## Welcher Anteil der Fläche ist nicht von der Ware in den Händen verdeckt?
func _seen_part(at: Vector3, size: Vector3) -> float:
	var room := _player.load_room
	var box := room.bounds()
	box.position.y += room.raise
	var held := Transform3D(Basis(Vector3.UP, _player._avatar.rotation.y), _player.global_position + Vector3.UP * _player.carry_height()).affine_inverse()
	var eye := held * _player.rig.global_position
	var free := 0
	for x in 8:
		for z in 8:
			var point := at + Vector3(((x + 0.5) / 8 - 0.5) * size.x, 0, ((z + 0.5) / 8 - 0.5) * size.z)
			free += int(box.intersects_segment(eye, held * point) == null)
	return free / 64.0


func _start(owned := {&"tragen": 1, &"vierergriff": 1}) -> void:
	_game = add_scene("res://scenes/main.tscn")
	_player = _game.player
	_game.weather._left = INF
	await physics_frames(3)
	for group: String in ["vehicles", "pallets", "stores", "lying"]:
		for node in get_tree().get_nodes_in_group(group):
			node.free()
	_game.orders.clear()
	_game.progress.owned = owned
	_game.progress.changed.emit()
	_player.global_position = Vector3(4, 0, 9)
	_player.rig.yaw = 0.0
	_player.rig.pitch = -0.4


func _many(good: StringName, count: int) -> Array[StringName]:
	var crates: Array[StringName] = []
	crates.resize(count)
	crates.fill(good)
	return crates


func _supply(good: StringName, count: int) -> Pallet:
	return _game._add_pallet(_many(good, count), Transform3D(Basis.IDENTITY, Vector3(4, 0, 6.9)))


func _lying() -> Array:
	return get_tree().get_nodes_in_group("lying").filter(func(node: Node) -> bool: return not node.is_queued_for_deletion())


func test_needs_the_harness_first() -> void:
	await _start({})
	var progress := _game.progress
	check(_player.fruit_grip == 1 and not progress.missing(&"vierergriff").is_empty(), "Ohne Tragegurt zu haben")
	progress.owned = {&"tragen": 1}
	check(progress.missing(&"vierergriff").is_empty(), "Mit Tragegurt nicht zu haben")
	check(Balance.UPGRADES[&"vierergriff"].max == 1, "Mehr als eine Stufe")


func test_takes_and_puts_back_up_to_four() -> void:
	await _start()
	for count: int in [20, 3, 1]:
		var pallet := _supply(&"aepfel", count)
		var many := mini(count, 4)
		await physics_frames(3)
		check(_player.prompt().begins_with("E  4× Äpfel nehmen") == (many == 4), _player.prompt())
		_player.interact()
		check(_player.carried == _many(&"aepfel", many) and _player._carry_nodes.size() == many, "Von %d: %s" % [count, _player.carried])
		if is_instance_valid(pallet) and not pallet.is_queued_for_deletion():
			check(pallet.crates.size() == count - many, "Auf der Palette: %d" % pallet.crates.size())
			await physics_frames(20)
			var before := "Hinweis '%s', Ziel %s, zur Hand %s, Helfer %s, steht %s, Blick %.2f/%.2f" % [_player.prompt(), _player.find_target(),
					_game.day._at_hand() if _game.day else [], _player.helper_in_reach(), _player.global_position, _player.rig.yaw, _player.rig.pitch]
			_player.interact()
			check(_player.carried.is_empty() and pallet.crates.size() == count, "Von %d: nicht alles zurück, trägt %s, Palette %s mit %d; davor %s"
					% [count, _player.carried, pallet, pallet.crates.size(), before])
			await physics_frames(60)
			pallet.free()
		_player.carry([])


func test_other_goods_stay_one_unit() -> void:
	await _start()
	var pallet := _supply(&"mehl", 20)
	await physics_frames(3)
	_player.interact()
	check(_player.carried == _many(&"mehl", Goods.unit(&"mehl")), "%s" % [_player.carried])
	check(pallet.crates.size() == 20 - Goods.unit(&"mehl"), "Auf der Palette: %d" % pallet.crates.size())


func test_fills_the_layer_and_keeps_the_rest() -> void:
	await _start()
	var pallet := _supply(&"aepfel", 6)
	await physics_frames(3)
	_player.carry(_many(&"aepfel", 4))
	_player.interact()
	check(pallet.crates.size() == 8 and _player.carried.size() == 2 and _player._carry_nodes.size() == 2, "Lage: %d, Hand: %d" % [pallet.crates.size(), _player.carried.size()])
	await physics_frames(30)
	_player.interact()
	check(pallet.crates.size() == 10 and _player.carried.is_empty(), "Rest nicht abgesetzt")


func test_full_pallet_takes_only_what_fits() -> void:
	await _start()
	var pallet := _supply(&"aepfel", Pallet.MAX_CRATES - 1)
	await physics_frames(3)
	_player.carry(_many(&"aepfel", 4))
	_player.interact()
	check(pallet.is_full() and _player.carried.size() == 3, "Voll: %d, Hand: %d" % [pallet.crates.size(), _player.carried.size()])
	await physics_frames(30)
	_player.interact()
	check(pallet.crates.size() == Pallet.MAX_CRATES and _player.carried.size() == 3, "Auf eine volle Palette")


func test_wrong_kind_stays_in_the_hand() -> void:
	await _start()
	var pallet := _supply(&"aepfel", 8)
	await physics_frames(3)
	_player.carry(_many(&"zitronen", 4))
	await physics_frames(3)
	_player.interact()
	check(_player.carried == _many(&"zitronen", 4) and pallet.crates.size() == 8, "Zitronen auf Äpfeln")


func test_takes_only_what_the_order_needs() -> void:
	await _start()
	var pallet := _supply(&"aepfel", 20)
	_player.crate_hint = func(_pallet: Pallet, _puts: bool, _seen := &"") -> Dictionary: return {"text": "", "tone": 1, "back": false, "left": 2}
	await physics_frames(3)
	_player.interact()
	check(_player.carried.size() == 2 and pallet.crates.size() == 18, "Gebraucht zwei, genommen %d" % _player.carried.size())


## Von einer gemischten Palette kommt nur die gemeinte Sorte, das andere bleibt vollzählig.
func test_takes_one_kind_from_a_mixed_pallet() -> void:
	await _start()
	var pallet := _supply(&"aepfel", 3)
	pallet.crates.append_array([&"zitronen", &"aepfel", &"zitronen"])
	pallet._refresh()
	for seen: int in [-1, 0]:
		_player._take_fruit(pallet, &"aepfel", 3, seen)
		check(_player.carried == _many(&"aepfel", 3) and pallet.crates.count(&"aepfel") == 1 and pallet.crates.count(&"zitronen") == 2, "%s bleibt" % [pallet.crates])
		_player.carry([])
		pallet.crates.append_array(_many(&"aepfel", 3))
		pallet._refresh()


func test_put_down_and_pick_up_together() -> void:
	await _start()
	for many: int in [1, 2, 3, 4]:
		_player.carry(_many(&"aepfel", many))
		await physics_frames(20)
		_player.put_down()
		check(_player.carried.is_empty() and _lying().size() == many, "%d abgestellt: %d" % [many, _lying().size()])
		await physics_frames(120)
		for crate: LooseCrate in _lying():
			check(crate.frame().basis.y.angle_to(Vector3.UP) < 0.2, "%d: umgekippt" % many)
		if _lying().is_empty():
			continue
		_player._pick_up(_lying()[0])
		check(_player.carried.size() == many and _lying().is_empty(), "%d aufgehoben, %d liegen" % [_player.carried.size(), _lying().size()])
		await physics_frames(2)


func test_leaves_other_kinds_and_broken_on_the_floor() -> void:
	await _start()
	for i in 3:
		LooseCrate.drop(_game, [&"aepfel", &"zitronen", &"aepfel"][i], Transform3D(Basis.IDENTITY, Vector3(3.4 + i * 0.6, 0, 7.6)))
	(_lying()[2] as LooseCrate).broken = true
	_player._pick_up(_lying()[0])
	check(_player.carried == _many(&"aepfel", 1) and _lying().size() == 2, "%s" % [_player.carried])


func test_throws_every_crate() -> void:
	await _start()
	_player.carry(_many(&"aepfel", 4))
	await physics_frames(20)
	_player.throw_crate(0.5)
	check(_player.carried.is_empty() and _lying().size() == 4, "Es fliegen %d" % _lying().size())
	check(_lying().all(func(crate: LooseCrate) -> bool: return crate.flying and crate.count == 1), "Nicht geworfen")
	await physics_frames(200)
	check(_lying().size() == 4, "Verloren: %d" % _lying().size())


func test_crate_weight_counts() -> void:
	await _start()
	check(Throwing.speed(1.0, Goods.unit_kilo(&"aepfel", 4)) < Throwing.speed(1.0, Goods.unit_kilo(&"aepfel", 1)), "Vier fliegen so weit wie eine")


## Vier in der Hand überstehen Speichern und Laden. Ein alter Stand ohne den Ausbau behält eine, der Rest ist nicht weg.
func test_saves_keep_every_crate() -> void:
	for owned: Dictionary in [{&"tragen": 1, &"vierergriff": 1}, {&"tragen": 1}]:
		await _start(owned)
		_supply(&"aepfel", 5)
		_player.carry(_many(&"aepfel", 4))
		var data: Dictionary = bytes_to_var(var_to_bytes(_game.to_save()))
		for node in get_tree().get_nodes_in_group("pallets"):
			node.free()
		_game.from_save(data)
		await physics_frames(3)
		var held := 4 if owned.has(&"vierergriff") else 1
		var stored := 0
		for pallet: Pallet in get_tree().get_nodes_in_group("pallets"):
			stored += pallet.crates.count(&"aepfel")
		check(_player.carried == _many(&"aepfel", held) and stored + held + _lying().size() == 9, "Hand %d, Palette %d" % [_player.carried.size(), stored])
		_game.free()


## Das Personal trägt weiter eine Kiste.
func test_crew_still_carries_one() -> void:
	await _start()
	check(Goods.unit(&"aepfel") == 1 and Goods.units(_many(&"aepfel", 4)).size() == 4, "Goods.unit gilt auch für das Personal")


## Von der eigenen Palette kommen mit einem Druck die vier obersten zurück, der Rahmen zeigt sie.
func test_takes_four_back_from_the_own_pallet() -> void:
	await _start()
	var own := _supply(&"aepfel", 8)
	_player.crate_hint = func(_pallet: Pallet, _puts: bool, _seen := &"") -> Dictionary: return {"text": "8/16", "tone": 0, "back": true, "own": true}
	_player.rig.pitch = -0.6
	_player.global_position.x = 4.2
	await physics_frames(3)
	check(_player._crate_seen(own) >= 0 and _player.prompt().begins_with("E  4× Äpfel zurücknehmen"), _player.prompt())
	_player.interact()
	check(_player.carried == _many(&"aepfel", 4) and own.crates.size() == 4, "Zurück: %s" % [_player.carried])


## Derselbe Auftrag über eine volle Palette zahlt mit und ohne Ausbau gleich viel: Griffbonus auf den Euro, auch wenn man
## zwischendurch weiter läuft, und derselbe Lohn bei gleicher Zeit. Sonst kostete der Ausbau Geld.
func test_same_order_pays_the_same_with_the_upgrade() -> void:
	# Sekunden je Kiste. Bei 12 reißt die Folge ohne Ausbau nach jeder Kiste ab.
	for pace: float in [2.0, 8.0, 12.0]:
		var grips: Array[int] = []
		var wages: Array[int] = []
		for owned: Dictionary in [{&"tragen": 1}, {&"tragen": 1, &"vierergriff": 1}]:
			await _start(owned)
			_game.progress.level = 6
			var many := _player.fruit_grip
			var pallet := _supply(&"aepfel", 0)
			var order := Order.new()
			order.lines = {&"aepfel": Pallet.MAX_CRATES}
			order.reward = 124
			var before := _game.money
			var sum := 0
			for i in Pallet.MAX_CRATES / many:
				_game._fade_grips(pace * many)
				pallet.add_crates(&"aepfel", many)
				sum += _game._reward_grip(order, pallet)
			check(_game.money - before == sum, "Gutgeschrieben %d, gezeigt %d" % [_game.money - before, sum])
			grips.append(sum)
			wages.append(_game.reward_for(order, true))
			_game.free()
		check(wages[0] == wages[1] and wages[0] > 0, "Lohn %s" % [wages])
		check(grips[1] == grips[0] if pace < Balance.GRIP_TIME else grips[1] >= grips[0], "%s s je Kiste: Griffbonus %s" % [pace, grips])


## Mit dem Ausbau wird Obst viel schneller. Die Bestzeit für Regalware bleibt davon unberührt, sonst fiele dort der Zuschlag weg.
func test_fast_fruit_does_not_spoil_the_shelf_bonus() -> void:
	var progress := Progress.new()
	progress.note_time(28, 130.0)
	progress.note_time(28, 140.0, true)
	progress.note_time(28, 44.0)
	check(progress.haste(28, 120.0, true).get("factor", 1.0) == 1.5, "Regalware: %s" % [progress.haste(28, 120.0, true)])
	check(progress.haste(28, 120.0).is_empty(), "Obst misst sich nicht an der neuen Bestzeit")
	var copy := Progress.new()
	copy.from_save(progress.to_save())
	check(copy.shelf_pace == progress.shelf_pace and copy.pace == progress.pace, "Bestzeiten nicht gespeichert")
	var old := progress.to_save()
	old.erase("shelf_pace")
	copy = Progress.new()
	copy.from_save(old)
	check(copy.shelf_pace == progress.pace, "Alter Stand verliert seine Bestzeit")
