extends TestCase
## Regalware stapeln: Regeln, Vorschau, Einsturz, Bruch, Aufräumen, Bewertung, Personal und Spielstand.

var _game: Game
var _player: Player


func _start(wine := true) -> void:
	Goods.moved = {}
	_game = add_scene("res://scenes/main.tscn")
	_player = _game.player
	_game.weather._left = INF
	await physics_frames(5)
	Stack.easy = false
	# Wein gibt es erst später zu kaufen, hier steht er schon im Regal: schwer und zerbrechlich, das braucht fast jeder Test.
	if not wine:
		return
	Goods.kept.assign([&"rotwein"])
	for pallet: Pallet in _group("pallets"):
		if pallet.contents().has(&"reis"):
			var crates: Array[StringName] = []
			crates.resize(Goods.per_pallet(&"rotwein"))
			crates.fill(&"rotwein")
			pallet.fill(crates)


func clean_up() -> void:
	Goods.level = 1
	Goods.kept.clear()
	Stack.easy = false
	Stack.mode = Balance.STACK_MODE
	Breakage.last = []
	await super()


func _group(group: String) -> Array[Node]:
	return get_tree().get_nodes_in_group(group)


func _packs() -> Array[StringName]:
	return Goods.listed().filter(Goods.is_pack)


func _piece(good: StringName, x: float, z: float, count := 0) -> Stack.Piece:
	var piece := Stack.Piece.new(good, count if count else Stack.grip(good))
	piece.turned = Stack.shape(good).turned
	piece.at = Vector3(x, 0, z)
	return piece


## Ein Auftrag aus dem Regal, der als einziger offen ist, und eine leere Palette auf dem abgestellten Ameise.
## Mehr davon laufen mit der Umgebungsvariablen SAATEN.
static var SEEDS := int(OS.get_environment("SAATEN")) if OS.has_environment("SAATEN") else 8


func _shelf_order(lines := {}) -> Pallet:
	# Fest, sonst verlangt der Auftrag manchmal Ware, die gerade nicht da ist.
	_game.rng.seed = 1
	var order := Order.random(Balance.FRUIT_FIRST + 1, _game.rng, &"", _game._packs_there(_game.stock()))
	if lines:
		order.lines = lines
	_game.orders.assign([order])
	var jack: PalletJack = _group("vehicles").filter(func(vehicle: Vehicle) -> bool: return vehicle is PalletJack)[0]
	jack.global_transform = Transform3D(Basis.IDENTITY, Vector3(-4, 0, 7))
	jack.reset_physics_interpolation()
	jack.grab(Pallet.create())
	return jack.load_pallet


func _stand_at(spot: Vector3, look: Vector3) -> void:
	_player.global_position = spot
	_player.velocity = Vector3.ZERO
	var way := look - spot - Vector3.UP * Player.EYE_HEIGHT
	_player.rig.yaw = atan2(-way.x, -way.z)
	_player.rig.pitch = atan2(way.y, Vector2(way.x, way.z).length())


func _key(key: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = pressed
		Input.parse_input_event(event)
	Input.flush_buffered_events()


func _pad(button: JoyButton) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = pressed
		Input.parse_input_event(event)
	Input.flush_buffered_events()


## So viele heile Packungen gibt es noch: auf allen Paletten, am Boden, in den Händen, unterwegs.
func _whole(good: StringName) -> int:
	var result: int = _game.stock().get(good, 0) + _game.crates_coming(good) + _player.carried.count(good)
	for heap: Node3D in _group("lying"):
		if heap is Fallen and heap.good == good and not heap.broken:
			result += heap.count
	return result


# --- Regeln ---

func test_automatic_packer_fills_every_order_to_height() -> void:
	var rng := RandomNumberGenerator.new()
	for level: int in [1, 4, 20]:
		Goods.level = level
		for number in range(1, 24):
			rng.seed = number * 31 + level
			var pool: Array[StringName] = _packs()
			var order := Order.random(Balance.FRUIT_FIRST + number, rng, pool[number % pool.size()], pool)
			check(order.is_stacked(), "Kein Regalauftrag: %s, Stufe %d, mit %s" % [order.lines, level, pool[number % pool.size()]])
			check(order.lines.size() in range(2, Order.MOST_KINDS + 1), "%d Sorten" % order.lines.size())
			check(Stack.grips_of(order.lines).size() <= Balance.MOST_GRIPS, "%d Griffe" % Stack.grips_of(order.lines).size())
			var stack := Stack.pack(order.lines)
			var packed := {}
			for piece in stack.pieces:
				packed[piece.good] = packed.get(piece.good, 0) + piece.count
			check(packed == order.lines, "Es passt nicht alles darauf: %s statt %s" % [packed, order.lines])
			var high := stack.height() + Pallet.SIZE.y
			check(high >= 1.8 and high <= 2.0, "%.2f m hoch: %s" % [high, order.lines])
			check(stack.risk() < 0.5, "Wackelt mit %.2f: %s" % [stack.risk(), order.lines])
			check(stack.density() >= Balance.NEAT_DENSITY, "Dichte nur %.2f: %s" % [stack.density(), order.lines])
			# Wer immer die tiefste Lücke füllt, kommt nie in eine Falle.
			check(Stack.new().takes_rest(order.lines), "Geht von Hand nicht auf: %s" % order.lines)


func test_every_delivery_is_as_high_as_a_man() -> void:
	await _start()
	for good: StringName in Packs.CATALOG:
		var pallet := Pallet.create(good, Goods.per_pallet(good))
		_game.add_child(pallet)
		check(pallet.height() >= 1.8 and pallet.height() <= 2.0, "%s: %.3f m" % [good, pallet.height()])
		var top := Pallet.SIZE.y + pallet._packs.top()
		check(absf(top - pallet.height()) < 0.03, "%s ist %.2f m gezeichnet statt %.2f" % [good, top, pallet.height()])
		check(pallet.is_full(), "%s kommt angebrochen" % good)
		pallet.free()


func test_support_overhang_and_height_forbid_a_place() -> void:
	var stack := Stack.new()
	check(stack.check(_piece(&"mehl", 0.2, 0.3)).state == Stack.GOOD, "Auf dem Holz geht es nicht")
	check(stack.check(_piece(&"mehl", 0.5, 0.3)).why == &"rand", "Ragt weit über und darf doch")
	stack.add(_piece(&"mehl", 0.2, 0.3))
	var half := _piece(&"mehl", -0.12, 0.3)
	check(stack.check(half).state == Stack.BAD and half.at.y > 0.0, "Steht fast in der Luft")
	for i in 12:
		var next := _piece(&"mehl", 0.2, 0.3)
		if stack.check(next).state == Stack.BAD:
			check(stack.check(next).why == &"hoch", "Zu hoch, gemeldet wird %s" % stack.check(next).why)
			return
		stack.add(next)
	check(false, "Es geht endlos in die Höhe")


func test_heavy_on_weak_wobbles_and_light_on_strong_holds() -> void:
	var goods := Packs.CATALOG.keys()
	goods.sort_custom(func(a: StringName, b: StringName) -> bool: return Stack.bears(a) < Stack.bears(b))
	var weak: StringName = goods.filter(func(good: StringName) -> bool: return Stack.shape(good).tile == Stack.shape(&"mehl").tile)[0]
	var stack := Stack.new()
	stack.add(_piece(weak, 0.2, 0.3))
	var risk := 0.0
	for i in 5:
		var next := _piece(&"mehl", 0.2, 0.3)
		if stack.check(next).state != Stack.BAD:
			stack.add(next)
		risk = maxf(risk, stack.pieces[0].risk)
	check(risk >= 0.5 and stack.pieces[0].why == &"last", "%s trägt %.0f kg ohne Murren (%.2f)" % [weak, stack.pieces[0].load, risk])
	stack = Stack.new()
	stack.add(_piece(&"mehl", 0.2, 0.3))
	stack.add(_piece(weak, 0.2, 0.3))
	check(stack.risk() < 0.5 or stack.tilt() >= stack.pieces[0].risk, "Leichtes auf Schwerem wackelt: %.2f" % stack.risk())


func test_tall_and_one_sided_tips_over() -> void:
	Stack.easy = false
	var stack := Stack.new()
	for i in 6:
		for z: float in [-0.3, 0.3]:
			var next := _piece(&"mehl", 0.2, z)
			if stack.check(next).state != Stack.BAD:
				stack.add(next)
	check(stack.tilt() >= 0.5, "Einseitig %.2f m hoch und nur %.2f" % [stack.height(), stack.tilt()])
	var low := stack.pieces[0]
	check(low.risk < stack.tilt(), "Nicht der Schwerpunkt ist schuld")
	for i in 6:
		for z: float in [-0.3, 0.3]:
			var next := _piece(&"mehl", -0.2, z)
			if stack.check(next).state != Stack.BAD:
				stack.add(next)
	check(stack.tilt() < 0.1, "Ausgeglichen und kippt doch: %.2f" % stack.tilt())


func test_easy_rules_forgive_more() -> void:
	var hard: Dictionary = Balance.STACK_RULES[&"normal"]
	var easy: Dictionary = Balance.STACK_RULES[&"leicht"]
	for name: String in ["snap", "overhang", "level_gap", "bears", "load_warning", "delay", "topple"]:
		check(easy[name] >= hard[name], "%s ist leicht strenger" % name)
	check(easy.least_support <= hard.least_support and easy.ride <= hard.ride, "Leicht ist strenger")


# --- Hand anlegen ---

func test_preview_tells_good_from_bad_by_colour_and_shape() -> void:
	await _start()
	var pallet := _shelf_order()
	var stacker := _player.stacker
	_player.carry(["mehl"].map(func(good: String) -> StringName: return StringName(good)))
	var seen := {}
	var show := func(x: float, height: float) -> void:
		var at := pallet.global_transform * Vector3(x, Pallet.SIZE.y + height, 0.3)
		var eye := pallet.global_transform * Vector3(1.3, 1.65, 0.3)
		stacker.aim(pallet, &"mehl", Stack.grip(&"mehl"), eye, (at - eye).normalized())
		seen[stacker.verdict.state] = [stacker._look.albedo_color, stacker._cross.visible, stacker._frame.visible]
	show.call(0.2, 0.0)
	check(stacker.verdict.state == Stack.GOOD and stacker.can_put(), "Auf dem leeren Holz: %s" % stacker.verdict)
	pallet.put_piece(_piece(&"mehl", 0.2, 0.3))
	var piece := _piece(&"mehl", -0.12, 0.3)
	stacker.piece = piece
	stacker.verdict = pallet.stack.check(piece)
	stacker._draw()
	seen[stacker.verdict.state] = [stacker._look.albedo_color, stacker._cross.visible, stacker._frame.visible]
	check(seen.has(Stack.BAD) and not stacker.can_put(), "Kein schlechter Platz gefunden")
	check(seen[Stack.GOOD][0] != seen[Stack.BAD][0], "Gut und schlecht haben dieselbe Farbe")
	check(seen[Stack.GOOD].slice(1) == [false, true] and seen[Stack.BAD].slice(1) == [true, false], "Die Form unterscheidet sich nicht: %s" % seen)
	# Wackeliges schwankt, Gutes steht still.
	stacker.visible = true
	var moved := func(state: int) -> float:
		stacker.verdict.state = state
		var least := Vector3.INF
		var most := -Vector3.INF
		for i in 30:
			stacker._process(0.05)
			least = least.min(stacker.global_basis.y)
			most = most.max(stacker.global_basis.y)
		return least.distance_to(most)
	check(moved.call(Stack.SHAKY) > 0.05 and moved.call(Stack.GOOD) < 0.001, "Schwanken zeigt nichts an")


func test_snapping_seats_a_grip_flush() -> void:
	var stack := Stack.new()
	for wish: Vector2 in [Vector2(0.17, 0.26), Vector2(0.24, 0.35), Vector2(0.27, 0.33)]:
		var next := _piece(&"mehl", 0, 0)
		next.at = Stacker._snapped(stack, next, wish)
		var seats := Stack.seats(&"mehl")
		check(seats.any(func(seat: Vector2) -> bool: return seat.distance_to(Vector2(next.at.x, next.at.z)) < 0.001), "%s rastet auf %s ein" % [wish, next.at])


func test_whole_grips_are_taken_turned_set_and_taken_back() -> void:
	await _start()
	var pallet := _shelf_order({&"mehl": 36, &"penne": 24})
	var hand: Array[StringName] = []
	hand.resize(1)
	hand.fill(&"mehl")
	_player.carry(hand)
	check(not _player.has_free_hands(), "Mehr als eine Packung passt in die Hände")
	for pad: bool in [false, true]:
		var side := pallet.global_position + Vector3(1.3, 0, 0.3)
		_stand_at(side, pallet.global_position + Vector3(0.2, 0.2, 0.3))
		await physics_frames(3)
		check(_player.stacker.visible and _player.stacker.pallet == pallet, "Keine Vorschau (Pad %s)" % pad)
		var turned := _player.stacker.piece.turned if _player.stacker.piece else false
		if pad:
			_pad(JOY_BUTTON_DPAD_LEFT)
		else:
			_key(KEY_R)
		await physics_frames(2)
		check(_player.stacker.piece != null and _player.stacker.piece.turned != turned, "R dreht nicht (Pad %s)" % pad)
		_player.turn_pack()
		await physics_frames(2)
		if pad:
			_pad(JOY_BUTTON_X)
		else:
			_key(KEY_E)
		await physics_frames(2)
		check(pallet.crates.size() == 1 and _player.carried.is_empty(), "%d darauf, %d in der Hand (Pad %s)" % [pallet.crates.size(), _player.carried.size(), pad])
		# Mit leeren Händen wieder herunter.
		_player.carry([])
		await physics_frames(2)
		if pad:
			_pad(JOY_BUTTON_DPAD_LEFT)
		else:
			_key(KEY_Q)
		await physics_frames(2)
		check(pallet.crates.is_empty() and _player.carried.size() == 1, "Nicht wieder genommen: %d" % pallet.crates.size())
		_player.carry(hand)


## Zielen mit Mauswegen in Bildpunkten: erst daneben, dann auf die Palette, dann absetzen.
## Ohne Bildschirm lässt sich die Maus nicht fangen, deshalb gehen die Wege gleich an look().
func test_a_case_is_aimed_with_the_mouse_and_set_down() -> void:
	await _start()
	var pallet := _shelf_order({&"mehl": 36})
	_player.carry([&"mehl"] as Array[StringName])
	var side := pallet.global_position + Vector3(1.3, 0, 0.3)
	_stand_at(side, pallet.global_position + Vector3(0.2, 0.2, 0.3))
	var goal := _player.get_look_angles()
	_stand_at(side, side + Vector3(4, 1.6, 0))
	await physics_frames(3)
	check(not _player.stacker.visible, "Vorschau, obwohl man wegschaut")
	for i in 60:
		var off := _player.get_look_angles() - goal
		_player.look((Vector2(wrapf(off.y, -PI, PI), off.x) / Player.MOUSE_SENSITIVITY).limit_length(120.0))
		await physics_frames(1)
	check(_player.get_look_angles().distance_to(goal) < 0.02, "Blick kommt nicht an: %s statt %s" % [_player.get_look_angles(), goal])
	check(_player.stacker.visible and _player.stacker.pallet == pallet, "Keine Vorschau auf der Palette")
	_key(KEY_E)
	await physics_frames(2)
	check(pallet.crates.size() == 1 and _player.carried.is_empty(), "%d darauf, %d in der Hand" % [pallet.crates.size(), _player.carried.size()])


func test_packs_can_be_put_on_the_floor_and_picked_up() -> void:
	await _start()
	_shelf_order({&"mehl": 36, &"penne": 24})
	var hand: Array[StringName] = []
	hand.resize(Goods.unit(&"mehl"))
	hand.fill(&"mehl")
	_player.carry(hand)
	_player.hurt[&"mehl"] = 1
	_stand_at(Vector3(4, 0, 9), Vector3(4, 0, 7.8))
	await physics_frames(3)
	_key(KEY_F)
	await physics_frames(3)
	var heaps := _group("lying").filter(func(node: Node) -> bool: return node is Fallen)
	check(heaps.size() == 1 and heaps[0].count == hand.size() and heaps[0].neat and _player.carried.is_empty(), "F stellt den Umkarton nicht ab: %s" % [heaps])
	check(heaps[0].hurt + _player.hurt.get(&"mehl", 0) == 1, "Die eingedrückte Packung ist weg oder doppelt")
	await physics_frames(40)
	_stand_at(_player.global_position, heaps[0].global_position)
	await physics_frames(3)
	check(_player.find_target() == heaps[0], "Haufen nicht im Griff: %s" % _player.find_target())
	_key(KEY_E)
	await physics_frames(3)
	check(_player.carried == hand and _player.hurt[&"mehl"] == 1, "Nicht aufgehoben: %d" % _player.carried.size())


# --- Wackeln und Stürzen ---

func test_only_the_failing_part_falls() -> void:
	await _start()
	var pallet := _shelf_order({&"mehl": 36, &"penne": 24})
	for x: float in [-0.2, 0.2]:
		for z: float in [-0.3, 0.3]:
			pallet.put_piece(_piece(&"mehl", x, z))
	var top := _piece(&"mehl", 0.2, 0.3)
	pallet.put_piece(top)
	var before := _whole(&"mehl")
	pallet.collapse(top)
	await physics_frames(3)
	check(pallet.stack != null and pallet.stack.pieces.size() == 4, "Es stehen noch %d Blöcke" % (pallet.stack.pieces.size() if pallet.stack else 0))
	var heaps := _group("lying").filter(func(node: Node) -> bool: return node is Fallen)
	check(heaps.reduce(func(sum: int, heap: Fallen) -> int: return sum + heap.count, 0) == Stack.grip(&"mehl"), "Am Boden liegt nicht, was gefallen ist")
	var broken: int = heaps.reduce(func(sum: int, heap: Fallen) -> int: return sum + (heap.count if heap.broken else 0), 0)
	check(_whole(&"mehl") == before - broken, "Ware ist verschwunden oder doppelt: %d statt %d" % [_whole(&"mehl"), before - broken])
	await physics_frames(50)
	for heap: Fallen in heaps:
		check(not heap.is_processing() and heap.global_position.distance_to(pallet.global_position) < 4.0, "Liegt nicht still neben der Palette")
	# Kippt alles, bleibt nur das Holz.
	pallet.collapse(null)
	await physics_frames(3)
	check(pallet.crates.is_empty() and pallet.stack == null, "Nach dem Umfallen steht noch etwas")


func test_a_failing_stack_warns_before_it_falls() -> void:
	await _start()
	var pallet := _shelf_order({&"mehl": 36, &"penne": 24})
	var goods := Packs.CATALOG.keys().filter(func(good: StringName) -> bool: return Stack.shape(good).tile == Stack.shape(&"mehl").tile)
	goods.sort_custom(func(a: StringName, b: StringName) -> bool: return Stack.bears(a) < Stack.bears(b))
	pallet.put_piece(_piece(goods[0], 0.2, 0.3))
	while pallet.stack.check(_piece(&"mehl", 0.2, 0.3)).state != Stack.BAD:
		pallet.put_piece(_piece(&"mehl", 0.2, 0.3))
	check(pallet.stack.risk() >= 1.0, "Der Turm hält: %.2f" % pallet.stack.risk())
	await physics_frames(20)
	check(pallet.is_warning() and pallet.stack != null, "Keine Warnung vor dem Sturz")
	var wait: float = Stack.rules().delay
	check(wait >= 2.0, "Nur %.1f s Zeit" % wait)
	await physics_frames(int(wait * 60) + 60)
	check(pallet.stack == null or pallet.stack.risk() < 1.0, "Er steht immer noch")
	check(_group("lying").size() > 0, "Nichts liegt am Boden")


func test_rough_driving_topples_only_a_bad_stack() -> void:
	await _start()
	var order_lines := Stack.invent(_packs(), Balance.SHELF_STAGES[0], _game.rng)
	var good := Pallet.create()
	_game.add_child(good)
	good.global_position = Vector3(6, 0, 9)
	for piece in Stack.pack(order_lines).pieces:
		good.put_piece(piece)
	var bad := Pallet.create()
	_game.add_child(bad)
	bad.global_position = Vector3(9, 0, 9)
	for i in 3:
		for z: float in [-0.3, 0.3]:
			bad.put_piece(_piece(&"mehl", 0.2, z))
	check(bad.stack.risk() >= 0.5 and bad.stack.risk() < 1.0, "Soll nur wackeln: %.2f" % bad.stack.risk())
	var many := good.crates.size()
	await physics_frames(60)
	check(bad.crates.size() == Stack.grip(&"mehl") * 6, "Wackeliges fällt schon im Stehen")
	for i in 12:
		good.shake(0.4)
		bad.shake(0.4)
		await physics_frames(10)
	check(good.crates.size() == many, "Der gute Stapel verliert Ware")
	check(bad.crates.size() < Stack.grip(&"mehl") * 6, "Der schlechte Stapel übersteht jeden Rempler")


func test_broken_bottles_pour_and_go_into_the_bin() -> void:
	await _start()
	var pallet := _shelf_order({&"rotwein": 10, &"mehl": 24})
	for z: float in [-0.3, 0.3]:
		pallet.put_piece(_piece(&"rotwein", 0.2, z))
	Breakage.last = []
	_game.rng.seed = 3
	pallet.collapse(null)
	await physics_frames(3)
	var broken := _group("lying").filter(func(node: Node) -> bool: return node is Fallen and node.broken)
	check(broken.size() > 0 and Breakage.last.size() == 4 and Breakage.last[2] > 0.0, "Nichts bricht oder läuft aus: %s" % [Breakage.last])
	var player := _player
	var heap: Fallen = broken[0]
	await physics_frames(40)
	_stand_at(heap.global_position + Vector3(0, 0, 1.0), heap.global_position)
	await physics_frames(2)
	player._pick_up(heap)
	check(player.tidy.scraps.size() > 0 and player.carried.is_empty(), "Bruch lässt sich nicht aufheben")
	check(player.has_free_hands(), "Der Sack blockiert die Hände")
	var bin: Node3D = _group("bins")[0]
	_stand_at(bin.global_position + Vector3(1.4, 0, 0), bin.global_position)
	await physics_frames(3)
	check("Wegwerfen" in player.prompt(), "Hinweis am Müllbehälter: %s" % player.prompt())
	_key(KEY_E)
	await physics_frames(3)
	check(player.tidy.scraps.is_empty(), "Der Bruch ist noch in den Händen")


## Nach jedem Sturz muss der Auftrag zu schaffen sein, auch ohne Geld und ohne weiteren Vorrat.
func test_no_collapse_is_a_dead_end() -> void:
	await _start()
	for round in 12:
		for heap in _group("lying"):
			heap.free()
		var pallet := _shelf_order()
		var order := _game.orders[0]
		_game.money = 0
		# Im Lager liegt nichts mehr: Alles, was der Auftrag braucht, steht schon auf der Palette.
		for other: Pallet in _group("pallets"):
			if other != pallet and other.crates and Goods.is_pack(other.crates[0]):
				other.crates.clear()
				other._refresh()
		_game._coming.clear()
		_game._reserved.clear()
		for piece in Stack.pack(order.lines).pieces:
			pallet.put_piece(piece)
		if round % 2:
			pallet.collapse(null)
		else:
			pallet.collapse(pallet.stack.pieces[round % pallet.stack.pieces.size()])
		await physics_frames(3)
		for good: StringName in order.lines:
			var there := _whole(good)
			check(there >= order.lines[good], "Runde %d: von %s gibt es nur %d, gebraucht %d" % [round, good, there, order.lines[good]])
		check((pallet.stack if pallet.stack else Stack.new()).takes_rest(order.lines), "Runde %d: Der Rest passt nicht mehr" % round)
		(pallet.get_parent().get_parent() as Vehicle).load_pallet = null
		pallet.free()


## Falsch gebaut: Der Wegweiser schickt zum Umstapeln, bis der Rest wieder passt.
func test_guide_leads_out_of_a_bad_stack() -> void:
	await _start()
	var pallet := _shelf_order()
	var lines := _game.orders[0].lines
	# Irgendwohin, wo es gut steht, aber ohne an den Rest zu denken.
	for n in 60:
		var stack := Stack.new()
		_game.rng.seed = n
		for each: Array in Stack.grips_of(lines):
			var spots := Stack.seats(each[0])
			var next := _piece(each[0], 0, 0, each[1])
			var spot := spots[_game.rng.randi_range(0, spots.size() - 1)]
			next.at = Vector3(spot.x, 0, spot.y)
			if stack.check(next).state == Stack.GOOD:
				stack.add(next)
			if not stack.takes_rest(lines):
				break
		if not stack.takes_rest(lines):
			for piece in stack.pieces:
				pallet.put_piece(piece)
			break
	if pallet.stack.takes_rest(lines):
		check(false, "Der Aufbau dieses Tests lässt den Rest noch zu")
		return
	_stand_at(pallet.global_position + Vector3(1.3, 0, 0), pallet.global_position + Vector3.UP)
	await physics_frames(2)
	var step := Guide.next_step(_game)
	check(step.get("key", "") == "interact", "Kein Hinweis zum Umstapeln: %s" % step)
	while pallet.stack and not pallet.stack.takes_rest(lines):
		pallet.take_piece(pallet.stack.pieces.back())
	check(Guide.next_step(_game).get("key", "") != "interact", "Der Hinweis bleibt stehen")


# --- Wieder herunternehmen ---

## E nimmt genau das Angesehene, oben wie unten, zu Fuß vor der Ameise. Unten gezogen, rutscht der Rest nach, nichts geht
## verloren, und an Auftrag und Lohn ändert hin und her nichts.
func test_e_takes_what_you_look_at() -> void:
	await _start()
	var pallet := _shelf_order({&"mehl": 36, &"rotwein": 10})
	for y in 2:
		for z: float in [-0.3, 0.3]:
			pallet.put_piece(_piece(&"mehl", 0.2, z))
			pallet.put_piece(_piece(&"mehl", -0.2, z))
	var side := pallet.global_position + Vector3(1.3, 0, 0.3)
	var goods := pallet.contents()
	var order := _game.orders[0]
	order.rate(pallet)
	var wage := [order.neat, order.bond, order.damage, order.matches(pallet), _game.money]
	for high: float in [0.75, 0.25]:
		_stand_at(side, pallet.global_position + Vector3(0.4, Pallet.SIZE.y + high, 0.3))
		await physics_frames(3)
		var wanted := Stacker.seen(pallet, _player.eye(), _player._gaze())
		check(wanted != null and (wanted.at.y > 0.1) == (high > 0.5) and wanted.at.x > 0.0, "Falscher Griff angesehen bei %.2f" % high)
		check(_player.find_target() == pallet, "E steigt auf, statt zu nehmen: %s" % _player.find_target())
		check("wieder nehmen" in _player.prompt(), "Kein Hinweis: %s" % _player.prompt())
		_key(KEY_E)
		await physics_frames(3)
		check(_player.vehicle == null and _player.carried.size() == 9 and _player.carried.count(wanted.good) == 9, "Nicht genommen: %s" % [_player.carried])
		check(pallet.crates.size() + _player.carried.size() == 72, "Ware verschwindet oder entsteht: %d" % (pallet.crates.size() + _player.carried.size()))
		await physics_frames(60)
		check(_floating(pallet.stack) == 0, "Etwas schwebt danach")
		# Wieder darauf, an dieselbe Stelle.
		_player.carry([] as Array[StringName])
		check(pallet.stack.pieces.size() == 7 and pallet.stack.pieces.all(func(each: Stack.Piece) -> bool: return each.count == 9), "Es fehlt nicht genau ein Umkarton")
		pallet.put_piece(_piece(&"mehl", 0.2, 0.3))
		check(pallet.contents() == goods, "Danach fehlt etwas: %s" % pallet.contents())
		order.rate(pallet)
		check([order.neat, order.bond, order.damage, order.matches(pallet), _game.money] == wage, "Auftrag oder Geld ändern sich")


## Auch beim Obst zählt die angesehene Kiste, nicht die letzte. Darüber rutscht es nach, und sie passt wieder darauf.
func test_e_takes_the_fruit_crate_you_look_at() -> void:
	await _start()
	var pallet := _shelf_order({&"gurken": 8, &"aepfel": 8})
	for good: StringName in [&"gurken", &"gurken", &"aepfel", &"aepfel"]:
		pallet.add_crates(good, 4)
	var goods := pallet.contents()
	var money := _game.money
	# So viele richtige sind schon belohnt; wer sie abnimmt und wieder auflegt, verdient nichts dazu.
	_game.orders[0].gripped = 16
	for i: int in [15, 7, 1]:
		var at := (pallet.global_transform * pallet._place_of(i)).origin + Vector3.UP * 0.12
		_stand_at(Vector3(pallet.global_position.x + (1.4 if at.x > pallet.global_position.x else -1.4), 0, at.z), at)
		await physics_frames(3)
		var seen := pallet.crate_seen(_player.eye(), _player._gaze(), Player.REACH)
		check(seen >= 0 and seen % 4 == i % 4, "Kiste %d statt %d angesehen" % [seen, i])
		var good := pallet.crates[seen]
		check("zurücknehmen" in _player.prompt(), "Kein Hinweis: %s" % _player.prompt())
		_key(KEY_E)
		await physics_frames(3)
		check(_player.vehicle == null and _player.carried == ([good] as Array[StringName]) and pallet.crates.size() == 15, "%s in der Hand, %d darauf" % [_player.carried, pallet.crates.size()])
		await physics_frames(20)
		_key(KEY_E)
		await physics_frames(3)
		check(_player.carried.is_empty() and pallet.contents() == goods and _game.money == money, "Wieder darauf: %s, in der Hand %s" % [pallet.contents(), _player.carried])


## Trägt der Rest nicht mehr, kippt er: Unter einem hohen, schmalen Turm zieht man nichts ungestraft heraus.
func test_pulling_out_the_foot_of_a_wide_layer_brings_it_down() -> void:
	await _start()
	var pallet := _shelf_order({&"mehl": 18, &"rotwein": 10})
	pallet.put_piece(_piece(&"mehl", 0.2, -0.3))
	pallet.put_piece(_piece(&"mehl", -0.2, -0.3))
	pallet.put_piece(_piece(&"rotwein", 0.0, -0.3))
	pallet.take_piece(pallet.stack.pieces[0])
	check(_floating(pallet.stack) == 5 or pallet.stack.pieces.any(func(piece: Stack.Piece) -> bool: return piece.loose), "Der Wein müsste lose sein")
	await physics_frames(60)
	check(not pallet.crates.has(&"rotwein") and _floating(pallet.stack) == 0, "Der Wein schwebt über der Lücke")


# --- Lohn ---

## Ein Ergebnis für Abgabe und Lohn, auch wenn die Palette nicht fertig oder unordentlich ist. Packen darf man trotzdem alles.
func test_any_pallet_gets_a_clear_result() -> void:
	await _start()
	var pallet := _shelf_order({&"mehl": 18, &"rotwein": 10})
	var order := _game.orders[0]
	var bare := PalletCheck.of(order, pallet)
	check(not bare.complete and bare.ordered == 28 and bare.right == 0 and bare.missing == {&"mehl": 18, &"rotwein": 10}, "Leer: %s" % bare)
	for x: float in [-0.2, 0.2]:
		for z: float in [-0.3, 0.3]:
			pallet.put_piece(_piece(&"mehl", x, z))
	pallet.put_piece(_piece(&"rotwein", 0.0, -0.3))
	pallet.put_piece(_piece(&"wasser", 0.2, 0.3))
	pallet.stack.pieces[0].hurt = 2
	var got := PalletCheck.of(order, pallet)
	check(not got.complete and got.right == 23 and got.missing == {&"rotwein": 5} and got.extra == {&"mehl": 18} and got.wrong == {&"wasser": 4} and got.broken == 2, "Gemischt: %s" % got)
	check(bytes_to_var(var_to_bytes(got)) == got, "Kein einfacher Wert")
	order.lines = pallet.contents()
	check(PalletCheck.of(order, pallet).complete and order.matches(pallet), "Vollständig gilt nicht als vollständig")

func test_neat_stacks_pay_more_and_crushed_goods_less() -> void:
	await _start()
	var pallet := _shelf_order()
	var order := _game.orders[0]
	for piece in Stack.pack(order.lines).pieces:
		pallet.put_piece(piece)
	order.rate(pallet)
	check(order.neat == Balance.NEAT_FACTOR and order.damage == 0.0, "Keine Prämie für einen guten Stapel")
	pallet.stack.pieces[0].hurt = 2
	order.rate(pallet)
	check(order.neat == 1.0 and order.damage > 0.0 and order.damage <= Balance.CRUSH_MOST, "Eingedrücktes kostet %.2f" % order.damage)
	for piece in pallet.stack.pieces:
		piece.hurt = piece.count
	order.rate(pallet)
	check(order.damage == Balance.CRUSH_MOST, "Abzug ohne Grenze: %.2f" % order.damage)


func test_full_level_layer_is_rewarded_once() -> void:
	await _start()
	var pallet := _shelf_order({&"mehl": 48, &"penne": 24})
	var before := _game.money
	var texts := []
	for x: float in [-0.2, 0.2]:
		for z: float in [-0.3, 0.3]:
			pallet.put_piece(_piece(&"mehl", x, z))
			_game._show_packed(pallet)
			texts.append(_game._packed_text.text)
	check(texts.slice(0, 3).all(func(text: String) -> bool: return "Lage voll" not in text) and "Lage voll" in texts[3], "Lob zur falschen Zeit: %s" % [texts])
	check(_game.money > before, "Die volle Lage bringt nichts")
	_game._show_packed(pallet)
	check("Lage voll" not in _game._packed_text.text, "Dieselbe Lage zählt zweimal")


# --- Aufträge und Sortiment ---

func test_orders_alternate_and_grow_with_the_warehouse() -> void:
	await _start()
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	var shelf := 0
	for number in range(1, 301):
		var order := Order.random(number, rng, &"", _game._packs_there(_game.stock()))
		var kinds := {}
		for good: StringName in order.lines:
			kinds[Goods.is_pack(good)] = true
		check(kinds.size() == 1, "Obst und Regalware auf einer Palette: %s" % order.lines)
		check(number > Balance.FRUIT_FIRST or not order.is_stacked(), "Der erste Auftrag ist kein Obst")
		check(number != Balance.FRUIT_FIRST + 1 or order.is_stacked(), "Regalware kommt nicht früh")
		shelf += int(order.is_stacked())
	check(absf(shelf / 300.0 - Balance.SHELF_SHARE) < 0.08, "%.2f statt %.2f aus dem Regal" % [shelf / 300.0, Balance.SHELF_SHARE])
	var last := 0
	Goods.kept.clear()
	for level: int in [1, 2, 5, 14, 40]:
		Goods.level = level
		var many := _packs().size()
		check(many == Goods.packs_at(level).size() and many >= last, "Stufe %d: %d Sorten" % [level, many])
		last = many
	check(last == Packs.CATALOG.size() - Goods.cool_goods(9).size(), "Nicht alles wird je verkauft")
	Goods.level = 1


func test_packs_lie_in_racks_and_fruit_on_the_floor() -> void:
	await _start()
	var seen := {}
	for pallet: Pallet in _group("pallets"):
		if pallet.rack and pallet.crates:
			check(Goods.is_pack(pallet.crates[0]) == (pallet.rack is Rack), "%s in %s" % [pallet.crates[0], pallet.rack.kind()])
			seen[Goods.is_pack(pallet.crates[0])] = true
	check(seen.size() == 2, "Am Anfang fehlt eine der beiden Arten")


func test_first_stacks_use_the_easy_rules() -> void:
	await _start()
	for number in Stack.strict().first + 1:
		check(_game.progress.stat(&"stacked") == number, "%d Stapel gezählt" % _game.progress.stat(&"stacked"))
		Stack.easy = number < Stack.strict().first
		_shelf_order()
		var order := _game.orders[0]
		_game._settle_order(order, Vector3.ZERO, true)
		check(Stack.easy == (number + 1 < Stack.strict().first), "Nach %d Stapeln leicht: %s" % [number + 1, Stack.easy])


# --- Personal, Spielstand ---

func test_staff_stacks_properly() -> void:
	await _start()
	var order := Order.random(Balance.FRUIT_FIRST + 1, _game.rng, &"", _game._packs_there(_game.stock()))
	var whole := Stack.pack(order.lines)
	var pallet := Pallet.create()
	_game.add_child(pallet)
	var last := 0
	for count in range(0, order.crates() + 1, 6):
		pallet.show_part(whole, count)
		check(pallet.crates.size() <= count and pallet.crates.size() >= last, "Schritt %d zeigt %d" % [count, pallet.crates.size()])
		last = pallet.crates.size()
	pallet.show_part(whole, order.crates())
	check(order.matches(pallet) and pallet.stack.risk() < 0.5, "Das Personal liefert Pfusch")


func test_stacks_and_mess_survive_saving() -> void:
	await _start()
	var pallet := _shelf_order({&"rotwein": 20, &"mehl": 24})
	for z: float in [-0.3, 0.3]:
		pallet.put_piece(_piece(&"mehl", 0.2, z))
		pallet.put_piece(_piece(&"mehl", -0.2, z))
	for z: float in [-0.3, 0.3]:
		pallet.put_piece(_piece(&"rotwein", 0.0, z))
	pallet.stack.pieces[1].hurt = 2
	Fallen.drop(_game, &"penne", 5, 1, Vector3(5, 0, 9))
	Fallen.drop(_game, &"rotwein", 2, 2, Vector3(6, 0, 9), [], true)
	Fallen.drop(_game, &"mehl", 4, 0, Vector3(7, 0, 9), [], false, true)
	LooseCrate.drop(_game, &"aepfel", Transform3D(Basis.IDENTITY, Vector3(8, 0, 9)))
	_player.carry([&"mehl"])
	_player.hurt = {&"mehl": 1}
	await physics_frames(2)
	var stack: Array = pallet.stack.pieces.map(func(piece: Stack.Piece) -> Array: return piece.to_data())
	var data: Dictionary = bytes_to_var(var_to_bytes(_game.to_save()))
	_game.free()
	_game = add_scene("res://scenes/main.tscn")
	for group: String in ["stores", "pallets", "vehicles", "lying"]:
		for node in _group(group):
			node.free()
	_game.from_save(data)
	await physics_frames(5)
	var jack: Vehicle = _group("vehicles").filter(func(vehicle: Vehicle) -> bool: return vehicle.load_pallet != null)[0]
	check(jack.load_pallet.stack.pieces.map(func(piece: Stack.Piece) -> Array: return piece.to_data()) == stack, "Der Stapel steht anders da")
	var heaps := _group("lying").filter(func(node: Node) -> bool: return node is Fallen)
	check(heaps.map(func(heap: Fallen) -> Array: return [heap.good, heap.count, heap.hurt, heap.broken, heap.neat])
			== [[&"penne", 5, 1, false, false], [&"rotwein", 2, 2, true, false], [&"mehl", 4, 0, false, true]], "Am Boden: %s" % [heaps])
	check(_group("lying").size() == 4, "Die lose Kiste fehlt oder ist doppelt")
	check(_game.player.carried.size() == 1 and _game.player.hurt.get(&"mehl", 0) == 1, "In den Händen: %s" % _game.player.hurt)


## Wer vor der Regalware gespielt hat, bekommt eine erste Ladung geschenkt und verliert nichts.
func test_older_saves_get_a_first_load_of_packs() -> void:
	await _start()
	Goods.only_fruit = true
	var data: Dictionary = bytes_to_var(var_to_bytes(_game.to_save()))
	Goods.only_fruit = false
	for key: String in ["fallen", "hurt", "scraps"]:
		data.erase(key)
	# Damals gab es nur Obst.
	data.racks.clear()
	data.pallets = data.pallets.filter(func(entry: Array) -> bool: return entry[1].is_empty() or entry[1][0] is StringName and not Goods.is_pack(entry[1][0]))
	data.orders = data.orders.filter(func(entry: Array) -> bool: return not Goods.is_pack(entry[3].keys()[0]))
	var fruit := 0
	for good: StringName in Goods.CATALOG:
		fruit += _game.stock().get(good, 0)
	_game.free()
	_game = add_scene("res://scenes/main.tscn")
	for group: String in ["stores", "pallets", "vehicles", "lying"]:
		for node in _group(group):
			node.free()
	_game.from_save(data)
	await physics_frames(20)
	var stock := _game.stock()
	var packs := stock.keys().filter(Goods.is_pack)
	check(packs.size() >= Balance.SHELF_STAGES[0].kinds.x, "Nur %d Sorten Regalware" % packs.size())
	check(_game.money == data.money, "Das Geschenk kostet Geld")
	var after := 0
	for good: StringName in Goods.CATALOG:
		after += stock.get(good, 0)
	check(after == fruit, "%d Obstkisten statt %d" % [after, fruit])
	var places := _group("pallets").map(func(pallet: Pallet) -> Vector3: return pallet.global_position.snapped(Vector3.ONE * 0.01))
	for i in places.size():
		check(places.find(places[i]) == i or places[i].x > 100.0, "Zwei Paletten stehen ineinander bei %s" % places[i])


# --- Anzeige ---

## Kein Text läuft über seinen Rahmen, nichts ragt aus dem Bild.
func _check_fits(part: Control, what: String) -> void:
	var screen := part.get_viewport_rect().grow(1)
	for control: Control in part.find_children("*", "Control", true, false):
		if not control.is_visible_in_tree() or control.size.x < 1.0:
			continue
		check(screen.encloses(control.get_global_rect()), "%s: %s ragt aus dem Bild: %s" % [what, control.name, control.get_global_rect()])
		if control is Label and (control as Label).autowrap_mode == TextServer.AUTOWRAP_OFF and control.text:
			var label := control as Label
			var wide := label.get_theme_font("font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x
			check(wide <= label.size.x + 1.0, "%s: „%s“ ist %.0f breit, Platz ist %.0f" % [what, label.text, wide, label.size.x])


## Fünf Sorten mit langen Namen, groß und als schmale Zeile, bei jeder Lagerstufe.
func test_shelf_orders_fit_their_cards() -> void:
	await _start()
	var cards: OrderCards = _game.find_children("*", "OrderCards", true, false)[0]
	Goods.level = 20
	var long := _packs()
	long.sort_custom(func(a: StringName, b: StringName) -> bool: return Goods.title(a).length() > Goods.title(b).length())
	for many: int in [1, 2, 4, 9]:
		_game.orders.clear()
		for i in many:
			var order := Order.random(20 + i, _game.rng, &"", _packs())
			order.lines = {}
			for k in Order.MOST_KINDS:
				order.lines[long[(i * 3 + k) % long.size()]] = 88
			order.reward = 4820
			_game.orders.append(order)
		await physics_frames(40)
		_check_fits(cards, "%d Aufträge" % many)
	for part: Label in cards.find_children("*", "Label", true, false):
		check("&" not in part.text, "Rohname auf der Karte: %s" % part.text)


func _open_sheet() -> GoodsSheet:
	_player.rig.toggle_plan()
	await physics_frames(60)
	var hud: Hud = _game.get_node("Hud")
	hud._sheet.build_time = 1000000
	hud._open_sheet()
	await physics_frames(10)
	return hud._sheet


## Die Leiste zeigt nur das Dringendste, die Bestellansicht alles. Kacheln entstehen dort erst, wenn man sie sieht.
func test_every_good_can_be_ordered() -> void:
	await _start()
	Goods.level = 20
	_game.progress.changed.emit()
	var sheet := await _open_sheet()
	var bar := sheet._bar
	check(bar.get_viewport_rect().encloses(bar.get_global_rect()), "Leiste ragt aus dem Bild: %s" % bar.get_global_rect())
	check(bar._goods.size() < PlanBar.MOST * PlanBar.Shelf.ROWS, "In der Leiste stehen %d Waren" % bar._goods.size())
	check(sheet._heads.size() > 3, "Viele Waren stehen ohne Abteilungen da")
	if sheet._spots.has(GoodsSheet.FOLD):
		sheet._unfold()
	check(sheet._spots.size() == Goods.listed().size() + Goods.locked().size(), "Nur %d Waren in der Ansicht" % sheet._spots.size())
	var window := sheet._scroll.get_global_rect()
	check(sheet.get_viewport_rect().encloses(sheet._window.get_global_rect()), "Fenster ragt hinaus: %s" % sheet._window.get_global_rect())
	for good in Goods.listed():
		sheet._glide.jump(sheet._spots[good].y)
		await physics_frames(2)
		check(window.grow(1.0).encloses(sheet._tiles[good].get_global_rect()), "%s lässt sich nicht herbeirollen" % good)
	sheet.cancel()
	check(not sheet.is_open and not _player.in_menu, "Esc schließt sie nicht")


## Wer sucht, findet deutsch, englisch und mit Tippfehler; Enter bestellt den ersten Treffer.
func test_goods_can_be_searched() -> void:
	await _start()
	Goods.level = 20
	_game.progress.changed.emit()
	var sheet := await _open_sheet()
	for asked: String in ["gurk", "cucum", "gurkem"]:
		check(Goods.search(asked, Goods.listed())[0] == &"gurken", "„%s“ findet %s" % [asked, Goods.search(asked, Goods.listed())])
	check(Goods.search("xqxqxq", Goods.listed()).is_empty(), "Findet Unsinn")
	for letter in "gurk":
		var event := InputEventKey.new()
		event.pressed = true
		event.unicode = letter.unicode_at(0)
		event.keycode = OS.find_keycode_from_string(letter.to_upper())
		sheet.get_viewport().push_input(event)
	await physics_frames(5)
	check(sheet.field.text == "gurk" and sheet._chosen == &"gurken", "Im Feld steht „%s“, gewählt ist %s" % [sheet.field.text, sheet._chosen])
	_game.money = 5000
	var before := _game.crates_coming(&"gurken")
	var press := InputEventKey.new()
	press.pressed = true
	press.keycode = KEY_ENTER
	sheet.get_viewport().push_input(press)
	check(_game.crates_coming(&"gurken") > before, "Enter bestellt nicht")
	sheet.cancel()
	check(sheet.is_open and sheet.field.text == "", "Esc leert nicht zuerst die Suche")


## Zeigen allein blättert nie. Ein Klick, eine Raste und Halten gehen gleich weit, egal wie schnell das Bild läuft.
func test_goods_sheet_rolls_at_a_calm_pace() -> void:
	await _start()
	Goods.level = 20
	_game.progress.changed.emit()
	var sheet := await _open_sheet()
	# Wenige Waren füllen das Bild nicht; hier geht es nur ums Rollen.
	sheet._board.custom_minimum_size.y = 3000.0
	var glide := sheet._glide
	var step := glide.step
	var zoom := _player.rig.zoom_target
	glide.jump(0)
	await physics_frames(2)
	# Früher sprang die Leiste bei jeder Mausbewegung am Rand eine Kachel weiter.
	var edge := sheet._scroll.get_global_rect()
	for i in 30:
		var event := InputEventMouseMotion.new()
		event.position = Vector2(edge.get_center().x, edge.end.y - 6 - i % 2)
		event.global_position = event.position
		sheet.get_viewport().push_input(event, true)
		await get_tree().process_frame
	check(glide.at() == 0.0, "Zeigen blättert um %d" % glide.at())
	_wheel(sheet._scroll, 1.0)
	await get_tree().create_timer(0.6).timeout
	check(is_equal_approx(glide.at(), step), "Eine Raste geht %.0f statt %.0f" % [glide.at(), step])
	for i in 10:
		_wheel(sheet._scroll, 0.1)
	await get_tree().create_timer(0.6).timeout
	check(is_equal_approx(glide.at(), 2 * step), "Zehn Zehntelrasten gehen bis %.1f Spalten" % (glide.at() / step))
	for i in 60:
		_wheel(sheet._scroll, 1.0)
	await get_tree().create_timer(0.8).timeout
	check(is_equal_approx(glide.at(), roundf(glide.far())), "Das Rad kommt nicht ans Ende: %.0f von %.0f" % [glide.at(), glide.far()])
	check(_player.rig.zoom_target == zoom, "Das Rad zoomt hinter der Leiste")
	# Dieselbe Zeit mit wenigen und mit vielen Bildern.
	var ways := []
	for frames: int in [12, 180]:
		glide.jump(0)
		glide.set_process(false)
		glide.press(1, 2)
		for i in frames:
			glide._process(1.2 / frames)
		glide.release()
		for i in frames:
			glide._process(1.0 / frames)
		ways.append(glide.at() / step)
		glide.set_process(true)
	check(absf(ways[0] - ways[1]) <= 1.0 and ways.all(func(way: float) -> bool: return way == roundf(way) and way >= 5.0 and way <= 8.0), "1,2 s gehalten: %s Spalten" % [ways])


## Was einem Auftrag fehlt, liegt vorn.
func test_plan_bar_puts_needed_goods_first() -> void:
	await _start()
	Goods.level = 20
	_game.progress.changed.emit()
	await physics_frames(5)
	var last: StringName = Goods.listed().back()
	_game.orders[0].lines = {last: 5000}
	_player.rig.toggle_plan()
	await physics_frames(90)
	var bar: PlanBar = _game.find_children("*", "PlanBar", true, false)[0]
	check(bar._supply.get_children().find(bar._goods[last]) < 2, "%s liegt auf Platz %d" % [last, bar._supply.get_children().find(bar._goods[last])])
	# Fehlt plötzlich etwas anderes, kommt es dazu, ohne dass die übrigen wandern.
	var rank := bar.ranks()
	var hidden: StringName = Goods.listed().filter(func(good: StringName) -> bool: return not bar._goods.has(good) and good != _game.demand).front()
	var before := bar._goods.duplicate()
	var places := before.keys().map(func(good: StringName) -> int: return bar._goods[good].get_index())
	_game.orders[0].lines[hidden] = 5000
	bar.refresh()
	check(bar._goods.has(hidden) and bar._goods.size() == before.size(), "%s fehlt in der Leiste, Rang %d" % [hidden, rank[hidden]])
	var moved := 0
	for i in places.size():
		if bar._goods.has(before.keys()[i]):
			moved += int(bar._goods[before.keys()[i]].get_index() != places[i])
	check(moved == 0, "%d Kacheln sind gewandert" % moved)


## Wagen und Zahl der Paletten; ein Klick holt alles davon, der Knopf alles für alle, und bei wenig Geld so viel wie geht.
func test_plan_bar_orders_what_is_missing() -> void:
	await _start(false)
	_player.rig.toggle_plan()
	await physics_frames(90)
	var bar: PlanBar = _game.find_children("*", "PlanBar", true, false)[0]
	var there := _game.stock()
	var full := Goods.per_pallet(&"aepfel")
	_game.orders.resize(1)
	# Auch die späteren Paletten eines großen Auftrags zählen mit; hier geht es nur um diese eine.
	for job in _game.jobs.list:
		job.ahead.clear()
	_game.orders[0].lines = {&"aepfel": there.get(&"aepfel", 0) + full + 1, &"gurken": there.get(&"gurken", 0) + 1}
	_game.money = 5000
	bar.refresh()
	var tile: PlanBar.Tile = bar._goods[&"aepfel"]
	check(tile._badge.text == "2" and tile._mark.id == &"einkaeufer", "Äpfel: %s" % tile._badge.text)
	check(Supply.basket(_game, Supply.of(_game)).want == 3, "Der Korb zählt %s" % Supply.basket(_game, Supply.of(_game)))
	tile.pressed.emit()
	check(_game.crates_coming(&"aepfel") == 2 * full, "Ein Klick bestellt %d Kisten" % _game.crates_coming(&"aepfel"))
	check(tile._mark.id == &"unterwegs" and not tile._needs, "Bestelltes warnt noch")
	bar.order_missing()
	check(_game.crates_coming(&"gurken") == Goods.per_pallet(&"gurken") and Supply.basket(_game, Supply.of(_game)).want == 0, "Es fehlt noch etwas")
	while _game.take_back(&"aepfel") or _game.take_back(&"gurken"):
		pass
	_game.money = _game.delivery_price(&"aepfel") + 1
	var basket := Supply.basket(_game, Supply.of(_game))
	check(basket.goods.size() == 1 and basket.want == 3, "Wenig Geld: %s" % basket)
	bar.order_missing()
	check(_game.money >= 0 and _game.crates_coming(&"aepfel") == full, "Kauft nicht, was geht")


## Kein Name endet in der Leiste mit Punkten, in keiner Sprache und bei jeder Größe; große Schrift vergrößert die ganze Leiste.
func test_plan_bar_never_cuts_a_name() -> void:
	var language: int = Settings.value(&"sprache")
	var room := PlanBar.TILE.x - 41.0
	for at in 2:
		Settings.change(&"sprache", at)
		for good: StringName in Goods.all():
			var wide := Ui.width(Goods.title(good), Ui.SMALL, Ui.font(Ui.BOLD))
			check(wide <= room, "„%s“ ist %.0f breit, hat aber nur %.0f" % [Goods.title(good), wide, room])
		for item: StringName in Planner.ITEMS:
			var title := Words.of(Planner.ITEMS[item].name)
			check(Ui.width(title, Ui.SMALL, Ui.font(Ui.BOLD)) <= room, "„%s“ ist zu breit" % title)
	Settings.change(&"sprache", language)


## Gesperrte Ware steht am Ende, nennt ihre Stufe und lässt sich nicht bestellen; mit der Stufe wird sie normal.
## Von den gesperrten Waren stehen nur die der nächsten Stufen da, eine Kachel klappt den Rest auf. Die Suche findet alle.
func test_goods_sheet_folds_far_locked_goods() -> void:
	await _start(false)
	var sheet := await _open_sheet()
	var last: StringName = Goods.locked()[-1]
	check(sheet._spots.size() <= Goods.listed().size() + GoodsSheet.SOON_LINES * sheet._columns and sheet._spots.has(GoodsSheet.FOLD)
			and not sheet._spots.has(last), "Eine Wand aus Gesperrtem: %d" % sheet._spots.size())
	var large := sheet._zoom()
	check(large > 1.2 and sheet._board.custom_minimum_size.y <= sheet._scroll.custom_minimum_size.y, "Wenige Waren füllen die Ansicht nicht: %.2f" % large)
	sheet.field.ask(Goods.title(last))
	check(sheet._spots.has(last) and is_equal_approx(sheet._zoom(), large), "Die Suche findet %s nicht" % last)
	sheet.field.ask("")
	sheet._glide.jump(sheet._spots[GoodsSheet.FOLD].y)
	await physics_frames(3)
	(sheet._tiles[GoodsSheet.FOLD] as PlanBar.Tile).pressed.emit()
	check(sheet._spots.size() == Goods.listed().size() + Goods.locked().size(), "Aufgeklappt fehlen Waren: %d" % sheet._spots.size())
	check(sheet._zoom() >= 0.99 and sheet._zoom() < minf(large, 1.2), "Viele Waren stehen zu groß da: %.2f" % sheet._zoom())


func test_goods_sheet_shows_locked_goods_last() -> void:
	await _start(false)
	var sheet := await _open_sheet()
	var good: StringName = Goods.locked()[0]
	check(Goods.level_of(good) == Goods.level + 1 and not good in Goods.listed(), "%s ab Stufe %d" % [good, Goods.level_of(good)])
	check(Goods.listed().all(func(one: StringName) -> bool: return Goods.level_of(one) <= Goods.level), "Gelistetes gilt als gesperrt")
	sheet._glide.jump(sheet._spots[good].y)
	await physics_frames(3)
	var tile: PlanBar.Tile = sheet._tiles[good]
	check(tile.disabled and tile._sub.text == tr("ab Stufe %d") % Goods.level_of(good) and tile._lock.visible, "Kachel: %s" % tile._sub.text)
	check(Goods.listed().all(func(one: StringName) -> bool: return sheet._spots[one].y < sheet._spots[good].y), "Gesperrtes steht zwischen dem Übrigen")
	Goods.level += 1
	_game.progress.changed.emit()
	await physics_frames(30)
	sheet._glide.jump(sheet._spots[good].y)
	await physics_frames(3)
	check(not sheet._tiles[good].disabled, "%s bleibt gesperrt" % good)


func _wheel(over: Control, factor: float) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_WHEEL_DOWN
		event.pressed = pressed
		event.factor = factor
		event.position = over.get_global_rect().get_center()
		event.global_position = event.position
		over.get_viewport().push_input(event, true)


## Mit dem Steuerkreuz kommt man durch die Leiste und zurück, und in der Bestellansicht an jede Ware.
func test_the_pad_reaches_every_good_in_the_plan() -> void:
	await _start()
	Goods.level = 20
	_game.progress.changed.emit()
	_player.rig.toggle_plan()
	await physics_frames(60)
	var bar: PlanBar = _game.find_children("*", "PlanBar", true, false)[0]
	var pad: Pad = _game.find_children("*", "Pad", true, false)[0]
	var row := bar.in_order().filter(func(tile: Control) -> bool: return tile.is_visible_in_tree())
	var window := bar.get_global_rect()
	pad._to_tiles(0)
	for i in range(1, row.size()):
		pad._to_tiles(1)
		await physics_frames(2)
		check(pad._tile == row[i], "Schritt %d landet woanders" % i)
		if pad._tile in bar._goods.values():
			check(window.grow(1.0).encloses(pad._tile.get_global_rect()), "Ware %d liegt außerhalb" % i)
			check(window.has_point(pad._pointer), "Zeiger neben der Ware %d" % i)
	for i in row.size():
		pad._to_tiles(-1)
		await physics_frames(2)
	check(pad._tile == row[0] and pad._tile.get_global_rect().has_point(pad._pointer), "Kommt nicht zurück")
	var hud: Hud = _game.get_node("Hud")
	hud._sheet.build_time = 1000000
	hud._open_sheet()
	await physics_frames(5)
	var sheet := hud._sheet
	var seen := {sheet._chosen: true}
	for i in Goods.listed().size():
		sheet.step(Vector2i.RIGHT)
		seen[sheet._chosen] = true
	check(seen.has_all(Goods.listed()), "Nach rechts kommt man nur an %d Waren" % seen.size())
	for i in Goods.listed().size():
		sheet.step(Vector2i.UP)
	check(sheet._spots[sheet._chosen].y == sheet._spots[sheet._first()].y, "Hoch führt nicht nach oben")
	await physics_frames(3)
	check(sheet._scroll.get_global_rect().grow(1.0).encloses(sheet._tiles[sheet._chosen].get_global_rect()), "Gewähltes liegt außerhalb")


## Die Hände liegen an dem, was man trägt, ob schmal oder breit, auch wenn es zum Setzen tiefer hängt.
func test_hands_stay_on_what_they_hold() -> void:
	await _start()
	for good: StringName in [&"toilettenpapier", &"mehl", &"nudelsosse", &"rotwein", &"toastbrot"]:
		if not Packs.CATALOG.has(good):
			continue
		_player.carry(range(Goods.grip(good)).map(func(_i: int) -> StringName: return good))
		await physics_frames(60)
		var held := _player._held_box
		for hand: Node3D in _player._avatar._carry_hands:
			var at := hand.position - Vector3.UP * _player.carry_height() - _player._heft - _player.load_room.offset(0)
			check(held.grow(0.02).has_point(at) and not held.grow(-0.02).has_point(at), "%s: Hand %s, Ware %s" % [good, at, held])


## Steht vorn alles bis oben, kommt man trotzdem an die Lücke dahinter, ohne um die Palette zu gehen.
func test_a_full_column_does_not_hide_the_gap_behind_it() -> void:
	var stack := Stack.new()
	for z: float in [-0.3, 0.3]:
		while true:
			var next := _piece(&"mehl", -0.2, z)
			if stack.check(next).state == Stack.BAD:
				break
			stack.add(next)
	var piece := _piece(&"mehl", -0.2, 0.3)
	check(stack.check(piece).why == &"hoch", "Die Säule ist nicht voll: %s" % stack.check(piece))
	var stacker := Stacker.new()
	stacker._assist(stack, piece, {})
	check(piece.at.x > 0.0 and stack.check(piece).state != Stack.BAD, "Findet die Lücke nicht: %s" % piece.at)
	stacker.free()


## Leicht verzeiht mehr als normal, normal mehr als schwer, und auch schwer geht jeder Auftrag auf.
func test_three_levels_of_difficulty() -> void:
	var rows: Array = [&"leicht", &"normal", &"schwer"].map(func(name: StringName) -> Dictionary: return Balance.STACK_RULES[name])
	for i in 2:
		for name: String in ["snap", "overhang", "level_gap", "bears", "load_warning", "delay", "topple", "assist", "behind", "rescue", "first"]:
			check(rows[i][name] >= rows[i + 1][name], "%s: Zeile %d ist strenger als die nächste" % [name, i])
		for name: String in ["least_support", "ride", "level"]:
			check(rows[i][name] <= rows[i + 1][name], "%s: Zeile %d ist strenger als die nächste" % [name, i])
	var rng := RandomNumberGenerator.new()
	Goods.level = 12
	for mode: StringName in [&"leicht", &"schwer"]:
		Stack.mode = mode
		for chance in 4:
			rng.seed = chance
			# Auch was während der leichten ersten Paletten entsteht, muss danach noch aufgehen.
			Stack.easy = true
			var lines := Order.mix(20, rng, &"", _packs(), _packs())
			Stack.easy = false
			check(not lines.is_empty() and Stack.new().takes_rest(lines), "%s %d: geht nicht auf: %s" % [mode, chance, lines])


## Fehlt einem Auftrag etwas, wird es zuerst bestellt: Es kommt, während man das Übrige holt.
func test_the_guide_orders_what_is_short_first() -> void:
	await _start()
	_shelf_order({&"rotwein": 1, &"penne": 24})
	for pallet: Pallet in _group("pallets"):
		if pallet.contents().has(&"penne"):
			pallet.fill([])
	await physics_frames(20)
	var step := Guide.next_step(_game)
	check(step.good == &"penne" and step.get("key", "") == "Tab", "Bestellt nicht zuerst: %s" % step)
	_game.order_goods(&"penne")
	await physics_frames(20)
	step = Guide.next_step(_game)
	check(step.good == &"rotwein", "Danach nicht zum Schweren: %s" % step)


## Liegt noch viel weit weg von der Ameise, holt man ihn erst nach; für einen Gang nicht.
func test_the_guide_sends_for_the_jack_when_it_saves_the_walk() -> void:
	await _start()
	var pallet := _shelf_order({&"rotwein": 30})
	var jack: Vehicle = _game.get_tree().get_nodes_in_group("vehicles").filter(func(each: Vehicle) -> bool: return each.load_pallet == pallet)[0]
	var source := _group("pallets").filter(func(each: Pallet) -> bool: return each.rack and each.contents().has(&"rotwein"))[0] as Pallet
	jack.global_position = Vector3(source.global_position.x, 0, source.global_position.z - 25.0)
	await physics_frames(20)
	check(Guide.next_step(_game).sign == &"bt", "Schickt zu Fuß: %s" % Guide.next_step(_game))
	_game.orders[0].lines = {&"rotwein": 1}
	check(Guide.next_step(_game).good == &"rotwein", "Holt für einen Gang das Fahrzeug: %s" % Guide.next_step(_game))


## Viele Startwerte: Wer erst ungeschickt packt und dann dem Wegweiser folgt, wird fertig. Denselben Stand sieht
## man höchstens dreimal: Bei jedem Mal wird tiefer abgeräumt. Sonst schickte er im Kreis, etwa „abstellen“ und gleich wieder „herunternehmen“.
func test_the_guide_never_goes_in_circles() -> void:
	await _start()
	_game.set_process(false)
	_player.set_physics_process(false)
	for chance in range(int(OS.get_environment("SAAT")), int(OS.get_environment("SAAT")) + SEEDS):
		_game.rng.seed = 500 + chance
		for heap in _group("lying"):
			heap.free()
		_player.carried.clear()
		_player.hurt.clear()
		var pallet := _shelf_order()
		# Von allem genug gleich nebenan: Hier geht es ums Stapeln, nicht um Wege und Lieferungen.
		var near: Array[Pallet] = []
		for good: StringName in _game.orders[0].lines:
			var source := Pallet.create(good, _game.orders[0].lines[good] * 2)
			_game.add_child(source)
			source.global_position = Vector3(-8.0 + 1.6 * near.size(), 0, 10)
			near.append(source)
		var trouble := _follow(pallet, chance)
		check(trouble == "", "Startwert %d: %s" % [chance, trouble])
		for source in near:
			source.free()


## Folgt dem Wegweiser bis zum fertigen Auftrag. Gibt zurück, woran es hängt.
func _follow(pallet: Pallet, chance: int) -> String:
	var rng := RandomNumberGenerator.new()
	rng.seed = chance
	var order := _game.orders[0]
	var been := {}
	var path := []
	for turn in 400:
		var clumsy := turn < 25
		_player.global_position = _player.global_position if path else pallet.global_position + Vector3(1.3, 0, 0)
		var step := Guide.next_step(_game)
		if order.matches(pallet):
			return ""
		if step.is_empty():
			return "kein Schritt nach %s" % [path.slice(-6)]
		path.append(step.text)
		if not clumsy:
			var lying := _group("lying").map(func(heap: Node3D) -> Array: return [heap.good, heap.count])
			lying.sort()
			var state := [pallet.stack.mark() if pallet.stack else 0, _player.carried.duplicate(), lying, step.text].hash()
			been[state] = been.get(state, 0) + 1
			if been[state] > 3:
				return "im Kreis: %s, Auftrag %s" % [path.slice(-6), order.lines]
		_player.global_position = step.at + Vector3(1.3, 0, 0)
		var stack := pallet.stack if pallet.stack else Stack.new()
		if step.get("wrong") and step.sign == &"abstellen":
			# Zurück ins Regal.
			_player.carry([])
		elif step.get("key", "") == "put_down":
			_player.put_down()
		elif step.get("key", "") == "interact":
			var piece: Stack.Piece = stack.pieces.filter(stack.is_free).back()
			pallet.take_from(piece)
			_player._receive(piece.good, piece.count, piece.hurt, Transform3D.IDENTITY)
		elif step.sign == &"abstellen":
			_set_grip(pallet, stack, order.lines, rng if clumsy else null)
		elif "aufheben" in step.text:
			_player._pick_up_heap(_group("lying").filter(func(heap: Node3D) -> bool: return heap.good == step.good and heap.global_position.is_equal_approx(step.at))[0])
		elif order.lines.has(step.good) or step.sign == &"bt":
			# Die Ameise nachzuholen spart nur Weg: Hier wird stattdessen gleich geholt.
			var good: StringName = step.good if step.good else Stack.in_order(order.lines).filter(func(each: StringName) -> bool:
					return pallet.contents().get(each, 0) < order.lines[each])[0]
			if clumsy and rng.randf() < 0.3:
				good = order.lines.keys()[rng.randi_range(0, order.lines.size() - 1)]
			var open: int = order.lines[good] - pallet.contents().get(good, 0) - _player.carried.count(good)
			if open > 0 and _player.has_free_hands():
				_player._receive(good, mini(open, Goods.unit(good)), 0, Transform3D.IDENTITY)
		else:
			return "unerwartet: %s" % step
	return "nicht fertig: %s, Auftrag %s" % [path.slice(-6), order.lines]


## Stellt den obersten Griff ab: mit Zufall irgendwohin, wo er gut steht, sonst dorthin, wo danach der Rest noch passt.
func _set_grip(pallet: Pallet, stack: Stack, lines: Dictionary, rng: RandomNumberGenerator) -> void:
	var good: StringName = _player.carried.back()
	var count := mini(_player.carried.count(good), Stack.grip(good))
	var piece: Stack.Piece = null
	if rng:
		var tries := stack.tries_for(good, count).filter(func(each: Stack.Piece) -> bool: return stack.check(each).state == Stack.GOOD)
		piece = tries[rng.randi_range(0, tries.size() - 1)] if tries else null
	for each in stack.pieces:
		if piece == null and each.good == good and each.count + count <= Stack.grip(good) and stack.is_free(each):
			each.count += count
			var fits := stack.takes_rest(lines)
			each.count -= count
			if not fits:
				continue
			pallet.take_piece(each)
			piece = Stack.Piece.from_data(each.to_data())
			piece.count += count
	if piece == null:
		piece = stack.copy().place(good, count, 0, lines)
	if piece:
		_player.carried.resize(_player.carried.size() - count)
		pallet.put_piece(piece)


## Voller Wareneingang, und dem angefangenen Auftrag fehlt etwas: Von jedem Stand aus gibt es einen Schritt, den man wirklich
## tun kann, und am Ende lässt sich das Fehlende bestellen, mit der angefangenen Palette wieder auf der Gabel.
func test_a_full_goods_in_always_has_a_next_step() -> void:
	for chance in range(int(OS.get_environment("SAAT")), int(OS.get_environment("SAAT")) + mini(SEEDS, 4)):
		await _start()
		_game.set_process(false)
		_player.set_physics_process(false)
		var trouble := await _make_way(chance)
		check(trouble == "", "Startwert %d: %s" % [chance, trouble])
		_player.vehicle = null
		_game.free()


func _make_way(chance: int) -> String:
	var rng := RandomNumberGenerator.new()
	rng.seed = 900 + chance
	var fruit := rng.randf() < 0.4
	var short := &"nektarinen" if fruit else &"penne"
	var begun: Array = [&"aepfel", 8] if fruit else [&"rotwein", 5]
	for pallet: Pallet in _group("pallets"):
		if short in pallet.crates:
			if pallet.rack:
				pallet.rack.slots[pallet.rack.slots.find(pallet)] = null
			pallet.free()
	var pallet := _shelf_order({begun[0]: begun[1], short: 8})
	if fruit:
		for i: int in begun[1]:
			pallet.add_crate(begun[0])
	else:
		pallet.put_piece(Stack.new().place(begun[0], begun[1]))
	# Von Hand begonnen, auch wenn erst eine Sorte darauf liegt.
	pallet.begun = 0.0
	# Mal steht noch ein Stapler bereit, mal nicht, mal ist jedes Fach belegt, mal fehlt das Geld zum Bauen.
	var jack: Vehicle = _group("vehicles").filter(func(each: Vehicle) -> bool: return each.load_pallet == pallet)[0]
	if rng.randf() < 0.6:
		for vehicle: Vehicle in _group("vehicles"):
			if vehicle.has_fork and vehicle != jack:
				vehicle.free()
	var packed := rng.randf() < 0.5
	if packed:
		for store: Store in _group("stores"):
			for index in store.slots.size():
				if store.slots[index] == null:
					var full := Pallet.create(&"aepfel" if store.kind() == &"boden" else &"mehl", 9)
					_game.add_child(full)
					store.put(full, index)
	_game.money = 5000 if rng.randf() < 0.5 else 60
	var tired := rng.randf() < 0.25
	for slot in _game.free_inbound_slots():
		var goods: Array[StringName] = []
		goods.resize(4)
		goods.fill([&"aepfel", &"mehl", &"wasser"][rng.randi_range(0, 2)])
		_game._add_pallet(goods, Hall.inbound_place(slot)).fresh = not tired
	if rng.randf() < 0.5:
		_player.enter(jack)
	elif rng.randf() < 0.3:
		_player.carried.assign([begun[0]])
		_game.orders[0].lines[begun[0]] += 1
	await physics_frames(2)
	var path := []
	for turn in 80:
		var step := Guide.next_step(_game)
		if step.is_empty():
			return "kein Schritt nach %s" % [path]
		path.append(step.text)
		if "bestellen" in step.text and _game.free_inbound_slots().is_empty():
			return "bestellen bei vollem Wareneingang: %s" % [path]
		if ("bestellen" in step.text or "unterwegs" in step.text) and _group("vehicles").any(func(each: Vehicle) -> bool:
				return each.load_pallet != null and each.load_pallet.contents() == {begun[0]: _game.orders[0].lines[begun[0]]}):
			return ""
		# Auf dem Stapler geht es weiter mit Einlagern, bis alle zwölf weg sind.
		if path.count(step.text) > Report.INBOUND_SLOTS + 1:
			return "im Kreis: %s" % [path]
		if step.get("key", "") == "Tab" and "bauen" in step.text:
			var shelf := &"boden" if "Bodenreihe" in step.text else &"regal"
			if _game.money < Planner.ITEMS[shelf].price:
				return "zu wenig Geld: %s" % [path]
			var spot := _free_floor(shelf)
			(_game.get_node("Planner") as Planner).place(shelf, spot, 0.0)
		elif step.get("key", "") == "Tab" and "bestellen" in step.text:
			# Es ist wieder Platz: Jetzt die abgesetzte Palette holen, bestellt ist gleich.
			_game.order_goods(short)
		elif step.get("key", "") == "put_down":
			if _player.vehicle == null or _player.vehicle.load_pallet == null:
				return "nichts zum Absetzen: %s" % [path]
			var spot: Vector3 = step.at if "Seite" in step.text else _player.vehicle.load_point() * Vector3(1, 0, 1)
			_player.vehicle.global_position += spot - _player.vehicle.load_point() * Vector3(1, 0, 1)
			_player.vehicle._drop(Transform3D(Basis.IDENTITY, spot), {})
		elif step.sign == &"fach":
			var slot := {}
			for store: Store in _group("stores"):
				for index in store.slots.size():
					if store.slots[index] == null and store.slot_transform(index).origin.is_equal_approx(step.at) and store.takes(_player.vehicle.load_pallet):
						slot = {"rack": store, "index": index}
			if slot.is_empty():
				return "Fach passt nicht: %s" % [path]
			_player.vehicle._drop(slot.rack.slot_transform(slot.index), slot)
		elif step.sign == &"palette":
			if _player.vehicle == null or not _player.vehicle.has_fork or _player.vehicle.load_pallet:
				return "Gabel nicht frei: %s" % [path]
			var there := _group("pallets").filter(func(each: Pallet) -> bool: return each.rack == null and each.global_position.distance_to(step.at) < 0.1)
			if there.is_empty():
				return "keine Palette dort: %s" % [path]
			_player.vehicle.grab(there[0])
		elif "× " in step.text and "holen" in step.text:
			var carrier: Array = _group("vehicles").filter(func(each: Vehicle) -> bool: return each.load_pallet != null)
			if _player.vehicle:
				_player.leave()
			if not carrier[0].load_pallet.add_crates(step.good, step.text.to_int()):
				return "passt nicht darauf: %s" % [path]
		elif step.sign == &"abstellen":
			if _player.carried.is_empty():
				return "nichts in der Hand: %s" % [path]
			_player.carried.clear()
		elif step.sign in [&"bt", &"stapler", &"langer_bt"]:
			if _player.carried:
				return "mit vollen Händen aufsteigen: %s" % [path]
			if _player.vehicle:
				_player.leave()
			var ride: Array = _group("vehicles").filter(func(each: Vehicle) -> bool: return each.global_position.distance_to(step.at) < 0.1)
			if ride.is_empty():
				return "kein Fahrzeug dort: %s" % [path]
			_player.enter(ride[0])
		else:
			return "unerwartet: %s" % step
		await physics_frames(20)
	return "nicht fertig: %s" % [path]


func _free_floor(shelf: StringName) -> Vector3:
	var planner: Planner = _game.get_node("Planner")
	for x in range(-20, 30):
		for z in range(-10, 20):
			if planner.problem(shelf, Vector3(x, 0, z), 0.0) == "":
				return Vector3(x, 0, z)
	return Vector3.INF


## Sechs Griffe Mehl als Säule auf der halben Palette, drei hoch.
func _half_tower() -> Stack:
	var stack := Stack.new()
	for i in 6:
		stack.add(_piece(&"mehl", -0.2, -0.3 if i % 2 else 0.3))
	return stack


## Umkartons, die in der Luft hängen: nachgemessen an jedem einzelnen, so wie sie gezeichnet wird, nicht mit Stack selbst.
func _floating(stack: Stack) -> int:
	var boxes: Array[AABB] = []
	var owners: Array[Stack.Piece] = []
	for piece in stack.pieces:
		var size := Stack.block(piece.good, piece.count)
		boxes.append(PackView.spot(piece) * AABB(Vector3(-size.x / 2, 0, -size.z / 2), size))
		owners.append(piece)
	var result := 0
	for i in boxes.size():
		var box := boxes[i]
		if box.position.y < 0.01 or box.position.y > owners[i].at.y + 0.01:
			continue
		var held := 0.0
		for j in boxes.size():
			var other := boxes[j]
			if owners[j] != owners[i] and absf(other.end.y - box.position.y) < 0.045:
				held += Rect2(other.position.x, other.position.z, other.size.x, other.size.z).intersection(Rect2(box.position.x, box.position.z, box.size.x, box.size.z)).get_area()
		if held < box.size.x * box.size.z * 0.35:
			result += 1
	return result


## Gemeldet mit Bild: 54 Mehl auf einer Palettenhälfte, darauf quer Wein, der über der leeren Hälfte in der Luft hing.
func test_wine_across_a_half_tower_does_not_float() -> void:
	for mode: StringName in Balance.STACK_RULES:
		Stack.mode = mode
		var stack := _half_tower()
		check(stack.flat().size() == 54, "%d Mehl" % stack.flat().size())
		check(stack.tilt() >= 0.5, "%s: Der Turm auf einer Hälfte gilt als sicher" % mode)
		for x: float in [0.0, -0.05, -0.12, 0.03]:
			for turned: bool in [false, true]:
				var wine := _piece(&"rotwein", x, -0.3)
				wine.turned = turned
				var found := stack.check(wine)
				if found.state == Stack.BAD:
					continue
				var after := stack.copy()
				after.add(wine)
				check(_floating(after) == 0, "%s: Wein bei %.2f hängt in der Luft (%s)" % [mode, x, found])
		check(stack.check(_piece(&"rotwein", 0.0, -0.3)).state == Stack.BAD, "%s: Wein quer liegt halb frei" % mode)
	Stack.mode = Balance.STACK_MODE


## Viele zufällige Stapel, bauen und unten wieder herausziehen: Was in der Luft hinge, geht nicht oder fällt sofort.
func test_nothing_ever_floats() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	Goods.level = 30
	var goods := _packs()
	var placed := 0
	var fell := 0
	for mode: StringName in Balance.STACK_RULES:
		Stack.mode = mode
		for round in 100:
			var stack := Stack.new()
			for i in 40:
				var good: StringName = goods[rng.randi_range(0, goods.size() - 1)]
				var piece := _piece(good, rng.randf_range(-0.4, 0.4), rng.randf_range(-0.6, 0.6), rng.randi_range(1, Stack.grip(good)))
				piece.turned = rng.randf() < 0.5
				if stack.check(piece).state != Stack.BAD:
					stack.add(piece)
					placed += 1
				if stack.pieces.size() > 3 and rng.randf() < 0.15:
					stack.remove(stack.pieces[rng.randi_range(0, stack.pieces.size() - 1)])
				while stack.pieces.any(func(each: Stack.Piece) -> bool: return each.loose):
					# So wie Wobble: Der lose Griff fällt mit allem, was darauf steht.
					var loose: Stack.Piece = stack.pieces.filter(func(each: Stack.Piece) -> bool: return each.loose)[0]
					for each in stack.above(loose) + ([loose] as Array[Stack.Piece]):
						stack.pieces.erase(each)
					stack.settle()
					fell += 1
				check(_floating(stack) == 0, "%s, Runde %d: %d Packungen hängen in der Luft" % [mode, round, _floating(stack)])
				if _floating(stack):
					return
	check(placed > 700 and fell > 20, "Zu wenig geprüft: %d gestellt, %d gefallen" % [placed, fell])


## Wird es unter einem Griff leer, fällt er sofort und sichtbar. Ein alter Spielstand, in dem etwas schwebte, wird beim Laden
## umgestellt und verliert nichts.
func test_floating_goods_fall_and_old_saves_are_mended() -> void:
	await _start()
	var pallet := _shelf_order({&"mehl": 54, &"rotwein": 10})
	var stack := _half_tower()
	var wine := _piece(&"rotwein", 0.0, -0.3)
	wine.at.y = stack.height()
	stack.pieces.append(wine)
	var saved := stack.pieces.map(func(piece: Stack.Piece) -> Array: return piece.to_data())
	pallet.fill(saved)
	check(_floating(pallet.stack) == 0 and pallet.crates.count(&"mehl") == 54 and pallet.crates.count(&"rotwein") == 5, "Nach dem Laden: %d schweben, %s" % [_floating(pallet.stack), pallet.contents()])
	pallet.stack = stack
	stack.weigh()
	pallet._refresh()
	await physics_frames(50)
	check(pallet.stack != null and not pallet.crates.has(&"rotwein") and pallet.crates.count(&"mehl") == 54, "Der Wein schwebt noch: %s" % pallet.contents())


## Grenzt Verschiedenes aneinander, schließen die Kanten mit der Palette ab, in jeder Lage.
func test_seats_are_flush_with_the_pallet() -> void:
	for good: StringName in [&"wasser", &"mehl", &"rotwein", &"milch", &"marmelade"]:
		for seat in Stack.seats(good):
			var piece := _piece(good, seat.x, seat.y)
			piece.turned = Stack.shape(good).turned
			var area := piece.rect()
			var deck := Rect2(-Stack.DECK / 2, Stack.DECK)
			check(deck.grow(0.001).encloses(area), "%s ragt über" % good)
			if absf(seat.x) > 0.01:
				check(minf(area.position.x - deck.position.x, deck.end.x - area.end.x) < 0.002, "%s sitzt nicht bündig: %s" % [good, area])


## Sieht man auf die volle Säule, schlägt die Vorschau zuerst den freien Platz daneben vor.
func test_the_preview_fills_the_layer_before_it_builds_a_tower() -> void:
	await _start()
	for easy: bool in [true, false]:
		Stack.easy = easy
		var pallet := _shelf_order({&"mehl": 54})
		for i in 4:
			pallet.put_piece(_piece(&"mehl", -0.2, -0.3 if i % 2 else 0.3))
		var stacker := _player.stacker
		var goal := pallet.global_transform * Vector3(-0.2, Pallet.SIZE.y + pallet.stack.height(), 0.3)
		var eye := goal + Vector3(-0.5, 0.7, 0.5)
		for i in 60:
			stacker.aim(pallet, &"mehl", 9, eye, (goal - eye).normalized(), {&"mehl": 54})
		check(stacker.piece.at.y < 0.1 and stacker.verdict.state == Stack.GOOD, "leicht %s: Vorschlag auf %.2f m Höhe, %s" % [easy, stacker.piece.at.y, stacker.verdict])
		_game.orders.clear()


## Mit dem Gamepad zieht ein passender Platz die Vorschau an, aber nur der, auf den man blickt. Ohne Zielhilfe nicht.
func test_a_good_gap_pulls_softly_with_the_pad() -> void:
	await _start()
	var pallet := _shelf_order({&"rotwein": 30})
	var stacker := _player.stacker
	var eye := pallet.global_position + Vector3(1.2, 1.6, 0)
	for soft: bool in [true, false]:
		stacker.soft = soft
		var places := {}
		for seat in Stack.seats(&"rotwein"):
			stacker.fade()
			var off := Vector2(0.06, 0.11)
			var at := pallet.global_transform * Vector3(seat.x + off.x, Pallet.SIZE.y, seat.y + off.y)
			stacker.aim(pallet, &"rotwein", 5, eye, (at - eye).normalized())
			var got := Vector2(stacker.piece.at.x, stacker.piece.at.z)
			places[got.snapped(Vector2.ONE * 0.01)] = true
			if soft:
				check(got.distance_to(seat + off) < Stack.rules().snap * Assist.PAD_SNAP + 0.03 and stacker.verdict.state == Stack.GOOD, "Springt zu weit: %s statt %s" % [got, seat])
				check(Stack.seats(&"rotwein").any(func(each: Vector2) -> bool: return each.distance_to(got) < 0.01), "Nicht im Raster: %s" % got)
		check(places.size() > 2, "Der Blick entscheidet nicht mehr: %s" % [places.keys()])
	Settings.change(&"zielhilfe", 0)
	check(not Assist.aims(), "Zielhilfe bleibt an")
	Settings.change(&"zielhilfe", 1)


## Zittert der Blick wie am Stick, sitzt der Griff mit dem Sog öfter gut, und die Vorschau springt seltener hin und her.
func test_the_soft_pull_steadies_a_shaky_aim() -> void:
	await _start()
	var pallet := _shelf_order({&"rotwein": 30, &"mehl": 20})
	# Eine angefangene Lage, sonst passt es fast überall.
	for i in 3:
		var set_down := _piece(&"rotwein", -0.2 + 0.4 * (i % 2), -0.45 + 0.3 * (i / 2))
		pallet.put_piece(set_down)
	var stacker := _player.stacker
	var eye := pallet.global_position + Vector3(1.2, 1.6, 0)
	var good := {true: 0, false: 0}
	var jumps := {true: 0, false: 0}
	for soft: bool in [true, false]:
		stacker.soft = soft
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		for id: StringName in [&"rotwein", &"mehl"]:
			for seat in Stack.seats(id):
				stacker.fade()
				var before := Vector3.INF
				for i in 12:
					var off := Vector2(rng.randfn(0.0, 0.07), rng.randfn(0.0, 0.07))
					var at := pallet.global_transform * Vector3(seat.x + off.x, Pallet.SIZE.y, seat.y + off.y)
					stacker.aim(pallet, id, 2, eye, (at - eye).normalized())
					good[soft] += int(stacker.verdict.state == Stack.GOOD)
					jumps[soft] += int(before.is_finite() and stacker.verdict.state == Stack.GOOD and before.distance_to(stacker.piece.at) > 0.01)
					# Wo nichts passt, zieht auch nichts.
					before = stacker.piece.at if stacker.verdict.state == Stack.GOOD else Vector3.INF
	check(good[true] >= good[false], "Mit Sog seltener gut: %s" % good)
	check(jumps[true] < jumps[false], "Vorschau springt mit Sog zu oft: %s" % jumps)


## Wird ein anderer Auftrag eilig, während man den ersten Griff trägt, gehört der noch zu seinem Auftrag.
func test_a_rush_does_not_orphan_the_first_grip() -> void:
	var mine := Order.new()
	mine.lines = {&"tomaten": 24}
	var other := Order.new()
	other.lines = {&"zitronen": 12}
	other.rush = 60.0
	var orders: Array[Order] = [mine, other]
	check(Order.best_for(orders, null, [&"tomaten", &"tomaten"]) == mine, "Der eilige nimmt einem den Griff aus der Hand")
	check(Order.best_for(orders, null) == other, "Mit leeren Händen geht der eilige vor")


## Der durchscheinende Griff schreibt Tiefe, sonst leuchten alle Lagen übereinander, und die Bodenschrift liegt nicht darüber.
func test_the_see_through_grip_hides_what_is_behind_it() -> void:
	await _start()
	var pallet := _shelf_order({&"toilettenpapier": 4})
	_player.carried.assign([&"toilettenpapier", &"toilettenpapier"])
	_player._show_carried()
	var eye := pallet.global_position + Vector3(1.2, 1.6, 0)
	_player.stacker.aim(pallet, &"toilettenpapier", 1, eye, (pallet.global_position - eye).normalized())
	_player._through = 0.0
	_player._see_through(1.0)
	var veiled := 0
	for node in _player._carry_nodes:
		for part: GeometryInstance3D in node.find_children("*", "GeometryInstance3D", true, false) + ([node] if node is GeometryInstance3D else []):
			veiled += int(part.material_overlay == Player._veil() and part.transparency > 0.0)
	check(veiled > 0, "Griff ohne Schleier: %s" % _player._through)
	for label: Label3D in _game.hall.find_children("*", "Label3D", true, false):
		if is_equal_approx(label.rotation_degrees.x, -90.0):
			check(label.render_priority > Player._veil().render_priority, "Bodenschrift %s liegt über dem Griff" % label.text)
	_player.stacker.fade()
	_player._see_through(1.0)
	for node in _player._carry_nodes:
		for part: GeometryInstance3D in node.find_children("*", "GeometryInstance3D", true, false) + ([node] if node is GeometryInstance3D else []):
			check(part.material_overlay == null and part.transparency == 0.0, "Schleier bleibt hängen")


## Ein Sturz macht eine Lache, keinen See.
func test_a_collapse_spills_a_bounded_amount() -> void:
	await _start()
	var pallet := _shelf_order({&"rotwein": Stack.grip(&"rotwein") * 6})
	for i in 6:
		pallet.put_piece((pallet.stack.copy() if pallet.stack else Stack.new()).place(&"rotwein", Stack.grip(&"rotwein")))
	var liters := [0.0]
	Spills._here.spilled.connect(func(_at: Vector3, _kind: StringName, much: float) -> void: liters[0] += much)
	pallet.collapse(null)
	await physics_frames(5)
	check(liters[0] <= Balance.SPILL_FALL + 0.01, "%.1f l ausgelaufen" % liters[0])


## Der ganze Ablauf mit echten Tasten: Weinkartons stürzen, Heiles aufheben, Bruch und Scherben weg, Lache aufsaugen,
## neu stapeln, fertig. Nur die Wege dazwischen sind abgekürzt.
func test_breakage_is_cleaned_up_and_the_order_finished() -> void:
	await _start()
	var pallet := _shelf_order({&"rotwein": Stack.grip(&"rotwein") * 2})
	var order := _game.orders[0]
	for z: float in [-0.3, 0.3]:
		pallet.put_piece(_piece(&"rotwein", 0.2, z))
	_game.rng.seed = 3
	pallet.collapse(null)
	await physics_frames(90)
	check(Spills.total() > 0.0 and _group("shards").size() > 0, "Keine Lache oder keine Scherben")
	check(_game.message.get_connections().size() > 0, "Niemand sagt, was los ist")
	# Bruch in den Müllbehälter.
	for i in 12:
		var broken := _group("lying").filter(func(node: Node) -> bool: return node is Fallen and node.broken)
		if broken.is_empty() and _player.tidy.scraps.is_empty():
			break
		if broken and _player.tidy.scraps.is_empty():
			_stand_at(broken[0].global_position + Vector3(0, 0, 0.8), broken[0].global_position)
		else:
			_stand_at(_group("bins")[0].global_position + Vector3(1.4, 0, 0), _group("bins")[0].global_position + Vector3.UP * 0.6)
		await physics_frames(3)
		_key(KEY_E)
		await physics_frames(4)
	check(_player.tidy.scraps.is_empty() and not _group("lying").any(func(node: Node) -> bool: return node is Fallen and node.broken), "Bruch liegt noch herum")
	# Heiles zur Seite, damit die Scherben frei liegen, dann die Scherben.
	for i in 12:
		if _group("shards").is_empty():
			break
		var shards: Node3D = _group("shards")[0]
		_stand_at(shards.global_position + Vector3(0, 0, 0.8), shards.global_position)
		await physics_frames(3)
		var target := _player.find_target()
		for step in 6:
			# Mehrere Packungen können übereinander davor liegen.
			if target is Fallen:
				_player.carry([])
				(target as Fallen).global_position.x += 3.0
				await physics_frames(2)
				target = _player.find_target()
		check(_player.find_target() is Shards, "Vor den Scherben: %s" % _player.find_target())
		_key(KEY_E)
		await physics_frames(3)
	check(_group("shards").is_empty(), "Scherben liegen noch")
	# Aufsitzen, Bürsten senken, bahnenweise darüber.
	var scrubber: Scrubber = _group("vehicles").filter(func(vehicle: Vehicle) -> bool: return vehicle is Scrubber)[0]
	_stand_at(scrubber.global_position + scrubber.global_basis.x * 1.2, scrubber.global_position + Vector3.UP * 0.6)
	await physics_frames(3)
	_key(KEY_E)
	await physics_frames(3)
	check(_player.vehicle == scrubber, "Nicht aufgestiegen: %s" % _player.vehicle)
	_key(KEY_R)
	await physics_frames(3)
	check(scrubber.working, "Bürsten bleiben oben")
	pallet.get_parent().get_parent().global_position = Vector3(8, 0, 12)
	for round in 14:
		var wet := Spills.wet_places(0.3)
		if wet.is_empty():
			break
		scrubber.speed = 0.0
		scrubber.global_transform = Transform3D(Basis.IDENTITY, wet[0] * Vector3(1, 0, 1) + Vector3(0, 0, 1.8))
		scrubber.reset_physics_interpolation()
		Input.action_press("move_forward")
		await physics_frames(200)
		Input.action_release("move_forward")
		await physics_frames(30)
	check(Spills.wet_places(0.3).is_empty(), "Noch %d nasse Stellen, %.2f l" % [Spills.wet_places(0.3).size(), Spills.total()])
	scrubber.speed = 0.0
	await physics_frames(3)
	_player.leave()
	await physics_frames(3)
	# Ersatz kommt aus dem Regal: Der Vorrat reicht, der Auftrag wird fertig.
	check(_whole(&"rotwein") >= order.lines[&"rotwein"], "Es gibt nicht mehr genug Wein")
	for z: float in [-0.3, 0.3]:
		pallet.put_piece(_piece(&"rotwein", 0.2, z))
	check(order.matches(pallet), "Der Auftrag wird nicht fertig")


func test_estimated_profit_matches_the_wages() -> void:
	var rng := RandomNumberGenerator.new()
	var profit := 0.0
	var work := 0.0
	for n in 120:
		rng.seed = n
		var order := Order.random(6 + n % 25, rng)
		profit += order.reward
		work += float(order.effort()) / Progress.USUAL_CRATES
		for good: StringName in order.lines:
			profit -= Goods.buy(good) * order.lines[good]
	check(absf(profit / work / Progress.USUAL_PROFIT - 1.0) < 0.12, "Wirklich %.0f € je Palette, geschätzt %.0f €" % [profit / work, Progress.USUAL_PROFIT])


# --- Lose und geworfene Packungen ---

func test_one_rule_breaks_every_loose_pack() -> void:
	check(Breakage.chance(&"rotwein", Balance.BREAK_GLASS.x) == 0.0 and Breakage.chance(&"rotwein", Balance.BREAK_GLASS.y) == 1.0, "Glas hält sich nicht an seine Grenzen")
	check(Breakage.chance(&"rotwein", 5.0) > Breakage.chance(&"milch", 5.0), "Glas hält mehr aus als Karton")
	check(Breakage.chance(&"mehl", 50.0) == 0.0, "Mehl zerbricht wie Glas")
	await _start()
	var wine := LooseCrate.drop(_game, &"rotwein", Transform3D(Basis.IDENTITY, Vector3(6, 0.1, 9)))
	_game.land(wine, Vector3(0, -Balance.BREAK_GLASS.x, 0))
	check(_group("lying").has(wine), "Bricht schon bei sanftem Aufsetzen")
	_game.land(wine, Vector3(3, -Balance.BREAK_GLASS.y, 0))
	await physics_frames(3)
	check(_group("lying").size() == 1 and _group("lying")[0] is Fallen and _group("lying")[0].broken and Spills.total() > 0.0, "Harter Aufprall lässt die Flaschen heil")


func test_a_pack_that_lands_well_counts_as_packed() -> void:
	await _start()
	var pallet := _shelf_order({&"mehl": 36})
	LooseCrate.drop(_game, &"mehl", pallet.global_transform * Transform3D(Basis.IDENTITY, Vector3(0.2, 0.75, 0.3)))
	await physics_frames(60)
	check(pallet.contents().get(&"mehl", 0) == 1 and _group("lying").is_empty(), "Sauber gelandet zählt nicht: %s, %d liegen" % [pallet.contents(), _group("lying").size()])
	# Daneben bleibt daneben.
	LooseCrate.drop(_game, &"mehl", pallet.global_transform * Transform3D(Basis.IDENTITY, Vector3(1.6, 0.75, 0.3)))
	await physics_frames(60)
	check(pallet.crates.size() == 1 and _group("lying").size() == 1, "Neben der Palette zählt auch")


func test_a_hard_throw_topples_the_stack() -> void:
	await _start()
	var pallet := _shelf_order({&"mehl": 36})
	for z: float in [-0.3, 0.3]:
		pallet.put_piece(_piece(&"mehl", 0.2, z))
	var high := pallet.stack.height() + Pallet.SIZE.y
	var thrown := LooseCrate.drop(_game, &"mehl", pallet.global_transform * Transform3D(Basis.IDENTITY, Vector3(0.2, high, 0.3)))
	_game.land(thrown, Vector3(0, -1, 0))
	check(pallet.stack != null, "Sanft gelandet und doch umgefallen")
	thrown = LooseCrate.drop(_game, &"mehl", pallet.global_transform * Transform3D(Basis.IDENTITY, Vector3(0.2, high + 0.1, 0.3)))
	_game.land(thrown, Vector3(Balance.HIT_STACK.y, -1, 0))
	await physics_frames(3)
	check(pallet.stack == null, "Harter Treffer wirft nichts um")


func test_a_fallen_case_is_one_part_and_one_press_takes_it() -> void:
	await _start()
	var pallet := _shelf_order({&"mehl": 36})
	for z: float in [-0.3, 0.3]:
		pallet.put_piece(_piece(&"mehl", 0.2, z))
	pallet.collapse(null)
	await physics_frames(60)
	check(_group("lying").size() == 2, "%d Teile statt eines je Griff" % _group("lying").size())
	var heap: Fallen = _group("lying")[0]
	_stand_at(heap.global_position + Vector3(0, 0, 1.0), heap.global_position)
	await physics_frames(3)
	_key(KEY_E)
	await physics_frames(3)
	check(_group("lying").size() == 1 and _player.carried.size() == Stack.grip(&"mehl") and _player._carry_nodes.size() == 1, "Ein Druck nimmt %d Packungen, %d Teile liegen noch" % [_player.carried.size(), _group("lying").size()])


func test_signs_show_height_and_what_comes_next() -> void:
	await _start()
	var signs: StackSigns = (_game.get_node("Hud") as Hud)._signs
	var pallet := _shelf_order({&"mehl": 36, &"rotwein": 10})
	pallet.put_piece(_piece(&"mehl", 0.2, 0.3))
	_stand_at(pallet.global_position + pallet.global_basis.x * 1.3, pallet.global_position + Vector3.UP * 0.6)
	await physics_frames(5)
	await get_tree().process_frame
	check(signs.visible and absf(signs._height._height - pallet.stack.height() - Pallet.SIZE.y) < 0.02, "Höhe fehlt oder stimmt nicht: %.2f" % signs._height._height)
	check(StackSigns.state_of(pallet) == Stack.GOOD and signs._next.visible, "Nächste Packungen fehlen")
	var room := get_viewport().get_visible_rect()
	check(room.encloses(signs.get_global_rect()), "Anzeige ragt aus dem Bild: %s" % signs.get_global_rect())
	_player.enter(_group("vehicles")[0])
	await physics_frames(3)
	await get_tree().process_frame
	check(not signs.visible, "Anzeige bleibt beim Fahren stehen")


# --- Knifflige Aufträge ---

func test_orders_mix_shapes_and_grow_harder() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var kept := 0
	var all := 0
	for stage: Dictionary in Balance.SHELF_STAGES:
		var listed: Array[StringName] = []
		listed.assign(Goods.packs_at(stage.level))
		check(Order.stage_for(listed.size()) == stage, "Lagerstufe %d bekommt eine andere Schwierigkeit" % stage.level)
		for i in 8:
			var lines := Order.mix(20, rng, &"", listed, listed)
			var shapes := {}
			var same := 0
			for good: StringName in lines:
				shapes[Stack.shape(good).tile] = 1
				same = maxi(same, ceili(float(lines[good]) / Stack.grip(good)))
			check(lines.size() >= 2 and lines.size() <= Order.MOST_KINDS, "%d Sorten" % lines.size())
			all += 1
			kept += int(shapes.size() >= stage.shapes and same <= stage.same)
			check(Stack.new().takes_rest(lines), "Auftrag geht nicht auf: %s" % lines)
	check(kept >= all * 0.9, "Nur %d von %d Aufträgen halten Formen und Wiederholungen ein" % [kept, all])
	check(Balance.SHELF_STAGES[-1].shapes > Balance.SHELF_STAGES[0].shapes and Balance.SHELF_STAGES[-1].same < Balance.SHELF_STAGES[0].same, "Es wird nicht kniffliger")


func test_next_mix_is_thought_out_in_the_background() -> void:
	var ahead := MixAhead.new()
	var goods := _packs()
	for i in MixAhead.AHEAD:
		check(ahead.wants_more(), "Hört nach %d auf" % i)
		ahead.start(5, goods, goods, i)
		ahead.finish()
	check(not ahead.wants_more() and ahead.wants_more(&"gibtesnicht"), "Denkt immer weiter oder vergisst die gefragte Ware")
	var lines := ahead.take(goods)
	check(lines.size() >= 2 and Stack.new().takes_rest(lines), "Keine brauchbare Mischung: %s" % lines)
	check(ahead.take(goods, &"gibtesnicht").is_empty(), "Mischung ohne die gefragte Ware")
	ahead.start(5, goods, goods, 9, goods[2])
	ahead.finish()
	check(ahead.take(goods, goods[2]).has(goods[2]), "Die gefragte Ware fehlt")


func test_orders_never_wait_for_the_mix() -> void:
	await _start()
	_game.mixes_ahead = true
	_game.orders.clear()
	_game._order_timer = 0.0
	for i in 600:
		await physics_frames(1)
		if _game.orders:
			break
	check(_game.orders.size() == 1, "Kein Auftrag gekommen")
	_game.mixes_ahead = false


func test_a_bonded_stack_is_recognised() -> void:
	var loose := Stack.new()
	var bonded := Stack.new()
	for stack: Stack in [loose, bonded]:
		for x: float in [-0.2, 0.2]:
			for z: float in [-0.3, 0.3]:
				stack.add(_piece(&"mehl", x, z))
	loose.add(_piece(&"mehl", 0.2, 0.3))
	bonded.add(_piece(&"rotwein", 0.0, 0.15))
	check(loose.bond() == 0.0 and bonded.bond() == 1.0, "Verband falsch erkannt: %.1f und %.1f" % [loose.bond(), bonded.bond()])


# --- Faires Kippen ---

func test_relieving_the_marked_block_saves_the_stack() -> void:
	await _start()
	var pallet := _shelf_order({&"mehl": 36, &"penne": 24})
	var goods := Packs.CATALOG.keys().filter(func(good: StringName) -> bool: return Stack.shape(good).tile == Stack.shape(&"mehl").tile)
	goods.sort_custom(func(a: StringName, b: StringName) -> bool: return Stack.bears(a) < Stack.bears(b))
	pallet.put_piece(_piece(goods[0], 0.2, 0.3))
	while pallet.stack.risk() < 1.0:
		pallet.put_piece(_piece(&"mehl", 0.2, 0.3))
	await physics_frames(60)
	check(pallet._wobble._mark.visible, "Die Stelle ist nicht markiert")
	while pallet.stack.risk() >= 1.0:
		pallet.take_piece(pallet.stack.pieces[-1])
	var left := pallet.crates.size()
	await physics_frames(300)
	check(pallet.crates.size() == left and _group("lying").is_empty() and not pallet.is_warning(), "Entlastet und trotzdem gefallen")
	check(not pallet._wobble._mark.visible, "Die Markierung bleibt stehen")


func test_a_swinging_load_can_be_saved_by_calming_down() -> void:
	await _start()
	for calm: bool in [true, false]:
		var pallet := _shelf_order({&"mehl": 36, &"penne": 24})
		pallet.put_piece(_piece(&"mehl", 0.2, 0.3))
		pallet.put_piece(_piece(&"mehl", 0.2, 0.3))
		while pallet.stack.risk() < 0.5 and pallet.stack.tilt() < 0.5:
			pallet.put_piece(_piece(&"mehl", 0.2, 0.3))
		check(pallet.stack.risk() < 1.0 and pallet.stack.tilt() < 1.0, "Kippt schon im Stehen")
		var there := pallet.crates.size()
		pallet.shake(50.0)
		await physics_frames(30)
		check(pallet.crates.size() == there and pallet.is_warning(), "Fällt ohne Vorwarnung")
		for i in 150:
			if not calm:
				pallet.shake(0.1)
			await physics_frames(1)
		check((pallet.crates.size() == there) == calm, "Ruhig %s: %d von %d" % [calm, pallet.crates.size(), there])


# --- Es gibt immer einen Weg ---

## Auch wer schlecht anfängt, wird fertig, wenn er dem Wegweiser folgt: herunternehmen, bis der Rest wieder passt, dann
## das Schwerste zuerst.
func test_a_clumsy_start_never_ends_in_a_loop() -> void:
	var rng := RandomNumberGenerator.new()
	for chance in 16:
		rng.seed = chance
		var lines := Order.mix(12, rng, &"", _packs(), _packs())
		var stack := Stack.new()
		# Ein paar Griffe irgendwohin, in beliebiger Reihenfolge und auch angebrochen.
		for i in rng.randi_range(2, 7):
			var good: StringName = lines.keys()[rng.randi_range(0, lines.size() - 1)]
			var there: int = stack.pieces.reduce(func(sum: int, piece: Stack.Piece) -> int: return sum + (piece.count if piece.good == good else 0), 0)
			var count := mini(rng.randi_range(1, Stack.grip(good)), lines[good] - there)
			var ways := stack.tries_for(good, maxi(count, 1)).filter(func(piece: Stack.Piece) -> bool: return stack.check(piece).state != Stack.BAD)
			if count > 0 and ways:
				stack.add(ways[rng.randi_range(0, ways.size() - 1)])
		var steps := 0
		while steps < 120:
			steps += 1
			if not stack.takes_rest(lines):
				stack.pieces.erase(stack.pieces.filter(stack.is_free).back())
				stack.settle()
				continue
			var next := &""
			var missing := 0
			for good in Stack.in_order(lines):
				var there: int = stack.pieces.reduce(func(sum: int, piece: Stack.Piece) -> int: return sum + (piece.count if piece.good == good else 0), 0)
				if next == &"" and there < lines[good]:
					next = good
					missing = lines[good] - there
			if next == &"":
				break
			var open := stack.pieces.filter(func(piece: Stack.Piece) -> bool: return piece.good == next and piece.count < Stack.grip(next) and stack.is_free(piece))
			if open:
				open[0].count += mini(missing, Stack.grip(next) - open[0].count)
				stack.settle()
			elif stack.place(next, mini(missing, Stack.grip(next)), 0, lines) == null:
				break
		check(steps < 60 and stack.takes_rest(lines) and stack.pieces.reduce(func(sum: int, piece: Stack.Piece) -> int: return sum + piece.count, 0) == lines.values().reduce(func(sum: int, count: int) -> int: return sum + count, 0),
				"Startwert %d: nach %d Schritten nicht fertig, %s" % [chance, steps, lines])


## Fehlt das Schwerste im Lager, schickt der Wegweiser nicht zum Leichteren: Darauf passte es später nicht mehr.
func test_the_guide_waits_for_the_heaviest() -> void:
	await _start()
	_shelf_order({&"rotwein": 25, &"penne": 24})
	_player.carry([])
	for pallet: Pallet in _group("pallets"):
		if pallet.contents().has(&"rotwein"):
			pallet.fill([])
	await physics_frames(3)
	var step := Guide.next_step(_game)
	check(step.good != &"penne", "Schickt zum Leichten: %s" % step)



## Sonst entstehen alle eingedrückten und aufgerissenen Packungen auf einmal, wenn der Stapel fällt.
func test_damage_is_modelled_before_anything_falls() -> void:
	await _start()
	Packs._prepared.clear()
	Packs._waiting.clear()
	PackModels._meshes.clear()
	var pallet := _shelf_order({&"mehl": 36, &"penne": 24})
	pallet.put_piece(_piece(&"mehl", 0.2, 0.3))
	check(Packs._waiting.size() >= 2, "Nichts vorgemerkt")
	await physics_frames(60)
	var size := Stack.block(&"mehl", Stack.grip(&"mehl"))
	for stage: PackModels.Damage in [PackModels.Damage.DENTED, PackModels.Damage.BURST]:
		check(PackModels._meshes.has([&"mehl#", size, "s%d" % stage]), "Stufe %d entsteht erst beim Einsturz" % stage)


func test_a_damaged_pack_leaves_the_whole_one_alone() -> void:
	var size: Vector3 = Packs.CATALOG[&"mehl"].size
	var before: PackedVector3Array = Geo.parts(Packs.mesh(&"mehl"))[0][Mesh.ARRAY_VERTEX].duplicate()
	var broken: ArrayMesh = PackModels.break_up(&"mehl", size, PackModels.Damage.BURST).call()
	check(Geo.parts(Packs.mesh(&"mehl"))[0][Mesh.ARRAY_VERTEX] == before, "Das heile Modell ist mit verbeult")
	check(Geo.parts(broken)[0][Mesh.ARRAY_VERTEX] != before, "Nichts verbeult")


## Im Fenster rechnet der Rest des Auftrags im Hintergrund. Die Vorschau muss am Ende dort liegen, wo sie auch sofort läge.
func test_the_preview_ends_up_in_the_same_place_when_it_takes_its_time() -> void:
	Stack.easy = true
	var pallet := Pallet.new()
	pallet.stack = Stack.new()
	add_child(pallet)
	var lines := {&"mehl": Stack.grip(&"mehl") * 3, &"rotwein": Stack.grip(&"rotwein") * 3}
	pallet.stack.place(&"rotwein", Stack.grip(&"rotwein"))
	var ends := []
	for at_once: bool in [true, false]:
		var stacker := Stacker.new()
		stacker._at_once = at_once
		add_child(stacker)
		var eye := pallet.global_position + Vector3(0.7, 1.7, 0.4)
		var gaze := (pallet.global_position + Vector3(-0.1, 0.14, 0.1) - eye).normalized()
		for i in 200:
			stacker.aim(pallet, &"rotwein", Stack.grip(&"rotwein"), eye, gaze, lines)
			if stacker._key:
				break
			await physics_frames(1)
		check(stacker._key != [], "Die Vorschau wird nie fertig")
		ends.append(stacker.piece.at)
	check(ends[0].is_equal_approx(ends[1]), "Verschiedene Plätze: %s" % [ends])
	Stack.easy = false
## Wer mit angefangener Palette kurz auf den Stapler umsteigt, behält seinen Auftrag: Das Personal packt ihn nicht weg.
func test_begun_order_stays_own_on_the_forklift() -> void:
	await _start()
	var order := _game.orders[0]
	_game.orders.assign([order])
	_game._order_timer = INF
	order.rush = 0.0
	order.quirks.clear()
	order.helper = -1
	order.lines = {&"aepfel": 2, &"gurken": 1}
	var jack: Vehicle = _group("vehicles").filter(func(each: Vehicle) -> bool: return each is PalletJack)[0]
	if jack.load_pallet:
		jack.load_pallet.free()
	var pallet := Pallet.create(&"aepfel", 1)
	pallet.fresh = false
	jack.grab(pallet)
	_game.lend_forklift()
	_game.lend_forklift()
	var fork: Forklift = _group("vehicles").filter(func(each: Vehicle) -> bool: return each is Forklift)[0]
	_player.enter(fork)
	await physics_frames(2)
	check(Guide.own_work(_game).is_empty() and Guide.left_work(_game).get("order") == order, "Der angefangene Auftrag gilt nicht als eigener")
	_player.stored_in_row = Balance.STORE_IN_ROW
	fork.global_position = jack.global_position + Vector3(20, 0, 0)
	_player.global_position = fork.global_position
	check(Guide.next_step(_game).sign == &"bt" and not Guide.next_step(_game).has("key"), "Zurück zur Ameise: %s" % Guide.next_step(_game))
	fork.global_position = jack.global_position + Vector3(3, 0, 0)
	_player.global_position = fork.global_position
	check(Guide.next_step(_game).get("key") == "E", "Vor der Ameise steht nicht, dass man absteigt")
	_game.progress.owned[&"personal"] = 2
	_game._let_staff_work(0.1)
	check(order.helper < 0, "Das Personal nimmt den angefangenen Auftrag weg")


## Liegt das Überzählige unter anderem, führt der Wegweiser hinunter statt im Kreis.
func test_guide_digs_out_what_is_too_much() -> void:
	await _start()
	var pallet := _shelf_order({&"mehl": 8, &"wasser": 8})
	var order := _game.orders[0]
	var stack := Stack.new()
	pallet.put_piece(stack.place(&"mehl", Stack.grip(&"mehl")))
	pallet.put_piece(pallet.stack.copy().place(&"wasser", Stack.grip(&"wasser")))
	order.lines = {&"wasser": 8}
	await physics_frames(2)
	var step := Guide.next_step(_game)
	check(step.get("key") == "interact" and "zu viel" in str(step.text), "Erst herunternehmen: %s" % step)
	_player.carry([&"wasser"])
	step = Guide.next_step(_game)
	check(step.get("key") == "put_down" and "zu viel" in str(step.text), "Dann daneben: %s" % step)


## Das Schwerste fehlt ganz, der Wareneingang ist voll, das Leichtere steht schon unten bereit: Zu Fuß hieß es
## „Gabelstapler holen und einlagern“, auf dem Stapler „absteigen und Mehl holen“, immer im Kreis (Startwert 2, Tag 3).
func test_full_inbound_sends_the_forklift_to_store_not_back_to_the_floor() -> void:
	await _start()
	var order := _game.orders[0]
	_game.orders.assign([order])
	_game._order_timer = INF
	order.rush = 0.0
	order.quirks.clear()
	order.helper = -1
	order.lines = {&"wasser": 4, &"mehl": 10, &"chips": 2}
	var heavy: StringName = Stack.in_order(order.lines)[0]
	var light: StringName = Stack.in_order(order.lines)[1]
	for pallet: Pallet in _group("pallets"):
		if heavy in pallet.crates:
			pallet.free()
	var jack: Vehicle = _group("vehicles").filter(func(each: Vehicle) -> bool: return each is PalletJack)[0]
	if jack.load_pallet:
		jack.load_pallet.free()
	var begun := Pallet.create(&"chips", 1)
	begun.fresh = false
	jack.grab(begun)
	_game.lend_forklift()
	var fork: Forklift = _group("vehicles").filter(func(each: Vehicle) -> bool: return each is Forklift)[0]
	for slot in _game.free_inbound_slots():
		_game._add_pallet([&"aepfel", &"aepfel", &"aepfel", &"aepfel"], Hall.inbound_place(slot)).fresh = true
	var loose := Pallet.create(light, 30)
	loose.fresh = false
	_game.add_child(loose)
	loose.global_position = _free_floor(&"boden")
	_player.global_position = jack.global_position + Vector3(1.5, 0, 0)
	await physics_frames(3)
	var step := Guide.next_step(_game)
	check(step.text.begins_with("Wareneingang voll"), "Zu Fuß: %s" % step)
	_player.enter(fork)
	await physics_frames(3)
	step = Guide.next_step(_game)
	check(step.text == "Palette aufnehmen" and Guide._blocks_inbound(_game.get_tree().get_nodes_in_group("pallets").filter(
			func(pallet: Pallet) -> bool: return pallet.global_position == step.at)[0]), "Auf dem Stapler: %s" % step)
	loose.get_parent().remove_child(loose)
	fork.grab(loose)
	await physics_frames(3)
	step = Guide.next_step(_game)
	check(step.sign in [&"fach", &"abstellen"] and step.good == &"", "Mit Angebrochenem auf der Gabel: %s" % step)
