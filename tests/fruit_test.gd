extends TestCase
## Obst-Packen: ganze Paletten, Bodenreihen ohne Regal, der Weg hindurch und alte Spielstände.

var _game: Game


func _start() -> void:
	Goods.moved = {}
	Goods.only_fruit = true
	_game = add_scene("res://scenes/main.tscn")
	_game.weather._left = INF
	await physics_frames(5)


func clean_up() -> void:
	Goods.moved = {}
	Goods.only_fruit = false
	await super()


func _group(group: String) -> Array[Node]:
	return get_tree().get_nodes_in_group(group)


## Oberkante über dem Boden aus dem, was wirklich gezeichnet wird, nicht aus der Rechnung.
func _drawn_height(pallet: Pallet) -> float:
	var result := 0.0
	for part: MeshInstance3D in pallet.find_children("*", "MeshInstance3D", true, false):
		if part.is_visible_in_tree() and part.mesh and part.get_parent() != pallet._bonus_tag:
			result = maxf(result, (part.global_transform * part.get_aabb()).end.y)
	return result - pallet.global_position.y


func test_full_pallets_are_as_high_as_a_man() -> void:
	await _start()
	for good: StringName in Goods.CATALOG:
		var pallet := Pallet.create(good, Pallet.MAX_CRATES)
		_game.add_child(pallet)
		check(pallet.height() >= 1.8 and pallet.height() <= 2.0, "%s: %.3f m" % [good, pallet.height()])
		var drawn := _drawn_height(pallet)
		check(drawn >= 1.8 and drawn <= 2.0, "%s ist %.3f m hoch gezeichnet" % [good, drawn])
	check(Game.DELIVERY_CRATES == Pallet.MAX_CRATES, "Es kommen angebrochene Paletten")


## Kein eigenes Fernnetz je Mischung: Das kostete mitten im Spiel bis zu 23 ms.
func test_mixed_pallets_need_no_new_far_meshes() -> void:
	await _start()
	var far := func() -> Array: return Goods._meshes.keys().filter(func(key: Variant) -> bool: return key is Array and key[0] == "fern")
	var before: int = far.call().size()
	var goods := Goods.CATALOG.keys()
	var pallet := Pallet.create()
	_game.add_child(pallet)
	for i in Pallet.MAX_CRATES:
		pallet.add_crate(goods[i * 7 % 3 + i % 2])
		var shown := pallet._far_loads.values().filter(func(node: Node3D) -> bool: return node.visible)
		check(shown.size() in [1, mini(i + 1, 4)], "%d Kisten: %d Netze" % [i + 1, shown.size()])
		if shown.size() == mini(i + 1, 4):
			# Jede offene Kiste zeigt ihre Ware auch aus der Ferne an ihrem Platz.
			for k in shown.size():
				check(shown[k].position.distance_to(pallet._near_loads[k].position) < 0.05, "Ware schwebt neben Kiste %d" % (i - k))
	check(far.call().size() == before, "%d neue Netze beim Packen" % (far.call().size() - before))


func test_every_order_fills_a_whole_pallet() -> void:
	await _start()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	# Hier zählt nur die Verteilung, nicht wer schon ein Abteil hat.
	Goods.homed = false
	for shelves: bool in [false, true]:
		Goods.moved = {&"gurken": &"regal", &"zitronen": &"regal"} if shelves else {}
		var kinds := {}
		for number in range(1, 400):
			var order := Order.random(number, rng)
			var pallet := Pallet.new()
			var many: Array[StringName] = []
			for good: StringName in order.lines:
				check(order.lines[good] > 0 and order.lines[good] % Balance.GRIP_CRATES == 0, "Kein ganzer Griff: %s" % order.lines)
				for i in order.lines[good]:
					many.append(good)
			pallet.crates = many
			check(pallet.height() >= 1.8 and pallet.height() <= 2.0, "Auftrag wird %.2f m hoch" % pallet.height())
			pallet.free()
			# Nie Obst und Regalware auf einer Palette, die ersten Aufträge sind Obst.
			var stores := {}
			for good: StringName in order.lines:
				stores[Goods.store(good)] = true
			check(stores.size() == 1 and stores.has(order.kind()), "Gemischt: %s" % order.lines)
			kinds[order.kind()] = kinds.get(order.kind(), 0) + 1
			if number <= Balance.FRUIT_FIRST:
				check(order.kind() == &"boden", "Auftrag %d ist kein Obst" % number)
			elif number == Balance.FRUIT_FIRST + 1:
				check(order.kind() == (&"regal" if shelves else &"boden"), "Auftrag %d: %s" % [number, order.kind()])
		check(kinds.size() == (2 if shelves else 1), "Arten: %s" % kinds)


func test_fruit_stands_on_the_floor_in_rows() -> void:
	await _start()
	check(_group("racks").is_empty(), "Ein Regal im Obstlager")
	var stored := _group("pallets").filter(func(pallet: Pallet) -> bool: return pallet.rack != null)
	check(stored.size() >= 9, "Nur %d Paletten in den Reihen" % stored.size())
	for pallet: Pallet in stored:
		check(pallet.rack is FloorBlock and absf(pallet.global_position.y) < 0.01, "%s steht auf %.2f m" % [pallet.describe(), pallet.global_position.y])
	# Alle Paletten einer Reihe stehen dicht an dicht, zwischen den Reihen passt die Ameise samt Last quer hindurch.
	var rows := {}
	for block: FloorBlock in _group("floors"):
		rows.get_or_add(snappedf(block.global_position.z, 0.1), []).append(block.global_position.x)
	var lines := rows.keys()
	lines.sort()
	check(lines.size() >= 3, "Reihen: %s" % [lines])
	for i in range(1, lines.size()):
		check(lines[i] - lines[i - 1] - FloorBlock.DEPTH >= 3.5, "Gang nur %.2f m" % (lines[i] - lines[i - 1] - FloorBlock.DEPTH))
	# Die Kiste nimmt man im Stehen, ohne Regal und ohne Stapler.
	var player := _game.player
	var source: Pallet = stored.filter(func(pallet: Pallet) -> bool: return pallet.is_full())[0]
	player.global_position = source.global_position + Vector3(0, 0, 1.4)
	player.rig.yaw = 0.0
	await physics_frames(3)
	check(player.find_target() == source, "Von Hand nicht erreichbar")


func test_way_winds_through_the_rows() -> void:
	await _start()
	var blocks := {}
	for block: FloorBlock in _group("floors"):
		blocks[block] = 0
	var plan := Route.plan(blocks.keys())
	# Der Weg geht Gang für Gang, im nächsten in die andere Richtung, der letzte läuft zu den Toren.
	var towards := {}
	for block: FloorBlock in plan:
		towards[plan[block].pass] = plan[block].towards
	var passes := towards.keys()
	passes.sort()
	for i in range(1, passes.size()):
		check(towards[passes[i]] == -towards[passes[i - 1]], "Zwei Gänge in dieselbe Richtung: %s" % towards)
	check(towards[passes[-1]] == 1.0, "Der letzte Gang führt von den Toren weg")
	# Der Zettel folgt dem Weg: Keine Zeile führt zurück an einen Platz, an dem man schon vorbei war.
	_game.orders.clear()
	for i in 6:
		_game._new_order()
	_game._sort_orders()
	for order in _game.orders:
		var last := -INF
		for good: StringName in order.lines:
			var at := Route.first(good, _game.sources_of(good))
			check(at >= last, "%s liegt vor der Ware davor: %s" % [good, order.lines])
			last = at


func test_jack_drives_the_whole_way_with_a_load() -> void:
	await _start()
	var jack: PalletJack = _group("vehicles").filter(func(vehicle: Vehicle) -> bool: return vehicle is PalletJack)[0]
	jack.grab(Pallet.create(&"aepfel", Pallet.MAX_CRATES))
	jack.global_transform = Transform3D(Basis(Vector3.UP, PI / 2), Vector3(-6, 0, 2.5))
	jack.reset_physics_interpolation()
	_game.player.enter(jack)
	# Durch den ersten Gang nach Westen, am Ende um die Reihe, durch den zweiten zurück.
	var way: Array[Vector3] = [Vector3(-14, 0, 2.5), Vector3(-19.2, 0, 2.4), Vector3(-20.8, 0, 0.0), Vector3(-19.2, 0, -2.4), Vector3(-14, 0, -2.5), Vector3(-7, 0, -2.5)]
	var left := way.size()
	for spot in way:
		for i in 900:
			var to := jack.to_local(spot)
			if Vector2(to.x, to.z).length() < 1.1:
				left -= 1
				break
			var turn := atan2(-to.x, -to.z)
			for key: Array in [[KEY_A, turn > 0.08], [KEY_D, turn < -0.08], [KEY_W, jack.speed < 1.8]]:
				_key(key[0], key[1])
			await physics_frames(1)
	for key: Key in [KEY_A, KEY_D, KEY_W]:
		_key(key, false)
	check(left == 0, "Bleibt bei %s stecken, noch %d Punkte" % [jack.global_position, left])
	check(jack.load_pallet != null and jack.load_pallet.is_full(), "Ladung verloren")


func _key(key: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	event.pressed = pressed
	Input.parse_input_event(event)


func test_one_word_in_the_catalogue_moves_goods_to_the_shelves() -> void:
	Goods.moved = {&"gurken": &"regal"}
	Goods.only_fruit = true
	_game = add_scene("res://scenes/main.tscn")
	await physics_frames(5)
	check(_group("racks").size() > 0 and _group("floors").size() > 0, "Es fehlt eine der beiden Arten")
	for pallet: Pallet in _group("pallets"):
		if pallet.rack and not pallet.crates.is_empty():
			check((pallet.rack is Rack) == (pallet.crates[0] == &"gurken"), "%s in %s" % [pallet.crates[0], pallet.rack.kind()])
	var planner: Planner = _game.get_node("Planner")
	for rack: Rack in _group("racks"):
		var at := rack.global_position
		for slot: Variant in rack.slots:
			if slot:
				slot.global_position.z += 90.0
		rack.global_position.z += 90.0
		await physics_frames(2)
		check(planner.problem(&"regal", at, 0.0) == "", "Regal steht im Weg: %s" % planner.problem(&"regal", at, 0.0))
	# Jede Art nimmt nur ihre Ware, leere Paletten passen überall.
	var floor_block: FloorBlock = _group("floors")[0]
	var rack: Rack = _group("racks")[0]
	var apples := Pallet.create(&"aepfel", 4)
	var cucumbers := Pallet.create(&"gurken", 4)
	check(floor_block.takes(apples) and not floor_block.takes(cucumbers), "Bodenplatz nimmt das Falsche")
	check(rack.takes(cucumbers) and not rack.takes(apples), "Regal nimmt das Falsche")
	apples.free()
	cucumbers.free()


func test_floor_rows_are_built_and_saved() -> void:
	await _start()
	var planner: Planner = _game.get_node("Planner")
	_game.money = 1000
	var before := _group("floors").size()
	planner.place(&"boden", Vector3(-8.36, 0, 5), 0.0)
	check(_group("floors").size() == before + 1 and _game.money == 1000 - Balance.FLOOR_PRICE, "Reihe nicht gebaut, Geld %d" % _game.money)
	await physics_frames(3)
	planner.place(&"boden", Vector3(-8.36, 0, 5), 0.0)
	check(_group("floors").size() == before + 1, "Zwei Reihen auf demselben Fleck")
	var block: FloorBlock = _group("floors")[-1]
	block.put(_game._add_pallet([&"aepfel", &"aepfel"], block.slot_transform(1)), 1)
	var stock := _game.stock()
	var data: Dictionary = bytes_to_var(var_to_bytes(_game.to_save()))
	_game.free()
	_game = add_scene("res://scenes/main.tscn")
	for group: String in ["stores", "pallets", "vehicles"]:
		for node in _group(group):
			node.free()
	_game.from_save(data)
	await physics_frames(5)
	check(_group("floors").size() == before + 1 and _group("racks").is_empty(), "Nach dem Laden %d Reihen" % _group("floors").size())
	check(_game.stock() == stock, "Bestand %s statt %s" % [_game.stock(), stock])
	var again: FloorBlock = _group("floors").filter(func(one: FloorBlock) -> bool: return one.global_position.distance_to(Vector3(-8.36, 0, 5)) < 0.01)[0]
	check(again.slots[1] != null and (again.slots[1] as Pallet).crates.size() == 2, "Palette steht nicht mehr auf ihrem Platz")


func test_order_card_fits_two_digit_amounts() -> void:
	await _start()
	var order := _game.orders[0]
	order.lines = {&"nektarinen": 12, &"zitronen": 16}
	order.helper = -1
	_game.orders.assign([order])
	var jack: PalletJack = _group("vehicles").filter(func(vehicle: Vehicle) -> bool: return vehicle is PalletJack)[0]
	jack.grab(Pallet.create())
	jack.load_pallet.add_crates(&"nektarinen", 12)
	jack.load_pallet.add_crates(&"zitronen", 16)
	_game.player.enter(jack)
	_game.player.leave()
	await physics_frames(40)
	var cards: OrderCards = _game.find_children("*", "OrderCards", true, false)[0]
	var seen := 0
	for label: Label in cards.find_children("*", "Label", true, false):
		if label.is_visible_in_tree() and "/" in label.text:
			seen += 1
			var wide := label.get_theme_font("font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x
			check(wide <= label.size.x, "„%s“ ist %.0f breit, Platz ist %.0f" % [label.text, wide, label.size.x])
	check(seen == 2, "%d Zeilen auf der Karte" % seen)


## Ein echter Spielstand der Fassung davor: fünf Regale bis unter die Decke, 20 Kisten je Palette.
func test_old_save_keeps_goods_money_and_racks() -> void:
	var file := FileAccess.open("res://tests/old_save.bin", FileAccess.READ)
	var data: Dictionary = file.get_var()
	file.close()
	var before := {}
	var pallets := 0
	for entry: Array in data.racks:
		for crates: Variant in entry[1]:
			if crates != null:
				pallets += 1
				for good: StringName in crates:
					before[good] = before.get(good, 0) + 1
	await _start()
	for group: String in ["stores", "pallets", "vehicles"]:
		for node in _group(group):
			node.free()
	_game.orders.clear()
	var copy := data.duplicate(true)
	_game.from_save(data)
	check(data == copy, "Der alte Stand wird beim Laden verändert")
	await physics_frames(20)
	check(_group("racks").size() == data.racks.size(), "Regale: %d statt %d" % [_group("racks").size(), data.racks.size()])
	check(_game.money >= data.money, "Geld: %d statt %d" % [_game.money, data.money])
	var stock := _game.stock()
	for good: StringName in before:
		check(stock.get(good, 0) >= before[good], "%s: %d statt %d" % [good, stock.get(good, 0), before[good]])
	var stored := _group("pallets").filter(func(pallet: Pallet) -> bool: return pallet.rack != null)
	check(stored.size() == pallets, "Eingelagert sind %d statt %d Paletten" % [stored.size(), pallets])
	var moved := stored.filter(func(pallet: Pallet) -> bool: return pallet.rack is FloorBlock)
	check(moved.size() >= pallets / 2, "Nur %d von %d stehen in Bodenreihen" % [moved.size(), pallets])
	for pallet: Pallet in stored:
		check(pallet.rack.slots[pallet.rack_slot] == pallet, "Platz und Palette passen nicht zusammen")
		check(pallet.global_position.distance_to(pallet.rack.slot_transform(pallet.rack_slot).origin) < 0.02, "Palette schwebt neben ihrem Platz")
	check(_game.orders.size() == data.orders.size(), "Aufträge verloren")
	for i in _game.orders.size():
		check(_game.orders[i].crates() == Pallet.MAX_CRATES and _game.orders[i].reward >= data.orders[i][2], "Auftrag %d: %s" % [i, _game.orders[i].lines])
	# Eine bleibt in der Hand, die übrigen sind zurück bei ihrer Ware oder stehen daneben.
	check(_game.player.carried == data.carried.slice(-1), "In der Hand: %s" % [_game.player.carried])
	check(_game.progress.sold[&"aepfel"] == 4 * data.progress.sold[&"aepfel"] and is_equal_approx(_game.progress.pace, data.progress.pace / 4.0), "Warenkunde oder Bestzeit nicht umgerechnet")
	# Einmal gespeichert ist er neu: Beim nächsten Laden wächst nichts mehr.
	var saved := _game.to_save()
	check(not Repack.is_old(saved) and not Repack.is_old(saved.progress), "Spielstand gilt noch als alt")
	var money := _game.money
	for group: String in ["stores", "pallets", "vehicles"]:
		for node in _group(group):
			node.free()
	_game.orders.clear()
	_game.from_save(saved)
	await physics_frames(5)
	check(_game.stock() == stock and _game.money == money, "Zweites Laden ändert Bestand oder Geld")


func test_staff_and_buyer_keep_the_rows_going() -> void:
	await _start()
	_game.progress.owned[&"personal"] = 1
	_game.orders.resize(1)
	# Kiste für Kiste dauert eine ganze Palette länger, als ein Test laufen soll.
	for good: StringName in _game.orders[0].lines:
		_game.orders[0].lines[good] = 4
	await physics_frames(30)
	var crew: Crew = _game.get_children().filter(func(node: Node) -> bool: return node is Crew)[0]
	var member := crew.members()[0]
	for i in 300:
		if member.pallet:
			break
		await physics_frames(1)
	check(member.order == _game.orders[0], "Auftrag nicht begonnen")
	var wanted := member.order.crates()
	var most := 0
	for i in 60 * 130:
		await physics_frames(1)
		if crew.finished > 0 or member.order == null:
			break
		if member.picking and is_instance_valid(member.picking.pallet):
			most = maxi(most, member.picking.pallet.crates.size())
		for block: FloorBlock in _group("floors"):
			for slot: Variant in block.slots:
				if slot:
					var local: Vector3 = slot.to_local(member.position)
					check(absf(local.x) > 0.4 or absf(local.z) > 0.6, "läuft bei %.2f durch eine Palette" % member.order.work)
	check(most == wanted, "Personal packt die Palette nicht voll: %d" % most)
