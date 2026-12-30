extends TestCase
## Hand-Ameise: Man geht an der Deichsel mit, zieht, schiebt und lässt jederzeit los.

const FREE := Vector3(0, 0, 8)

var _game: Game
var _player: Player
var _jack: HandJack


func test_handjack_is_what_a_new_game_starts_with() -> void:
	await _start()
	var jacks := get_tree().get_nodes_in_group("vehicles").filter(func(v: Vehicle) -> bool: return v is PalletJack)
	check(jacks == [_jack], "Am Anfang stehen da: %s" % [jacks])
	check(Planner.ITEMS[&"hand"].price < Planner.ITEMS[&"bt"].price, "Die Ameise kostet nicht mehr als die Hand-Ameise")
	var saved: Array = _game.to_save().vehicles.map(func(entry: Array) -> String: return entry[0])
	check("Hand-Ameise" in saved, "Nicht gespeichert: %s" % [saved])


func test_handjack_walks_along_pulls_and_pushes() -> void:
	await _start()
	for way: Array in [["move_forward", 0.0, -1.0, 1], ["move_forward", PI, 1.0, 2]]:
		_place()
		_player.rig.yaw = way[1]
		await physics_frames(60)
		Input.action_press(way[0])
		await physics_frames(90)
		check(signf(_jack.global_position.z - FREE.z) == way[2], "%s fährt falsch herum" % way[0])
		check(absf(_jack.steps_pace - absf(_jack.speed)) < 0.12 and absf(_jack.speed) < 1.7, "Füße %.2f, Fahrt %.2f m/s" % [_jack.steps_pace, _jack.speed])
		check(_player._avatar._player.current_animation == "worker/walk", "Die Füße gehen nicht")
		check(_player.global_position.y < 0.05, "Man steigt auf")
		check(_jack.hands.filter(func(hand: Node3D) -> bool: return hand != null).size() == way[3], "Falsche Zahl Hände an der Deichsel")
		Input.action_release(way[0])
		var from := _jack.global_position
		var walker := _player.global_position
		_player.leave()
		check(_player.vehicle == null and _player.global_position.distance_to(walker) < 0.1, "Beim Loslassen springt man zur Seite")
		await physics_frames(60)
		check(_jack.speed == 0.0 and _jack.global_position.distance_to(from) < 0.4, "Rollt %.2f m weiter" % _jack.global_position.distance_to(from))
		check(_jack._tilt_now == HandJackModel.UPRIGHT, "Die Deichsel richtet sich nicht auf")


func test_handjack_takes_and_sets_down_a_pallet() -> void:
	await _start()
	_place()
	var goods: Array[StringName] = [&"aepfel", &"aepfel"]
	var pallet := _game._add_pallet(goods, Transform3D(Basis.IDENTITY, FREE + Vector3(0, 0, 3.0)))
	_player.rig.yaw = PI
	await physics_frames(40)
	Input.action_press("move_forward", 0.6)
	for i in 400:
		await physics_frames(1)
		if _jack.pallet_in_reach() == pallet and _jack.to_local(pallet.global_position).z < _jack.load_z + 0.06:
			break
	Input.action_release("move_forward")
	await physics_frames(20)
	Input.action_press("fork_up")
	await physics_frames(20)
	Input.action_release("fork_up")
	check(_jack.load_pallet == pallet, "Nicht aufgenommen, Palette bei %s" % _jack.to_local(pallet.global_position))
	Input.action_press("move_back")
	await physics_frames(90)
	Input.action_release("move_back")
	await physics_frames(40)
	Input.action_press("fork_down")
	await physics_frames(40)
	Input.action_release("fork_down")
	check(_jack.load_pallet == null and pallet.global_position.z < FREE.z + 2.0, "Nicht mitgenommen oder abgesetzt")


func test_handjack_loads_an_order_and_shows_it() -> void:
	await _start()
	var order := _game.orders[0]
	order.lines = {&"aepfel": 2}
	order.lane = 1
	_game.orders.assign([order])
	_place()
	_player.rig.zoom = 0.0
	_player.rig.zoom_target = 0.0
	await physics_frames(40)
	var cards: OrderCards = (_game.get_node("Hud") as Hud)._orders
	check(cards.cards().size() == 1, "Ohne Klemmbrett steht der Auftrag nirgends")
	_jack.grab(Pallet.create(&"aepfel", 2))
	var lane := Hall.outbound_lane(1).get_center()
	_jack.global_transform = Transform3D(Basis.IDENTITY, Vector3(lane.x, 0, lane.y - _jack.load_z))
	await physics_frames(5)
	check(_player.prompt().contains("Verladen"), "Am Tor: %s" % _player.prompt())
	var money := _game.money
	Input.action_press("fork_down")
	await physics_frames(40)
	Input.action_release("fork_down")
	check(_game.money > money and not _game.orders.has(order), "Nicht verladen und bezahlt")


## Das ganze Vorderteil schwenkt am Gelenk, und nichts davon kommt dem Gabelteil zu nahe.
func test_handjack_front_swings_at_the_joint() -> void:
	await _start()
	var model := _jack.model
	for swing: float in [-_jack.max_steer, 0.0, _jack.max_steer]:
		model.point(swing, HandJackModel.HELD)
		check(is_equal_approx(model._head.rotation.y, swing), "Das Vorderteil schwenkt nicht mit")
		var middle := (model.grips[0].global_position + model.grips[1].global_position) / 2.0
		check(model.to_local(middle).distance_to(HandJackModel.handle(swing, HandJackModel.HELD)) < 0.03, "Griff nicht an seinem Platz")
		for mesh: MeshInstance3D in model._head.find_children("*", "MeshInstance3D", false, false):
			for surface in mesh.mesh.get_surface_count():
				for point: Vector3 in mesh.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
					var at := model.to_local(mesh.global_transform * point)
					check(at.z < -0.06, "Ragt bei %.0f° in den Akkukasten: %s" % [rad_to_deg(swing), at])
					if at.z >= -0.06:
						return


func test_handjack_comes_when_called() -> void:
	await _start()
	_player.leave() if _player.vehicle else null
	_jack.global_transform = Transform3D(Basis.IDENTITY, Vector3(0, 0, 9))
	_jack.grab(Pallet.create(&"aepfel", 6))
	_game.summon.jack = _jack
	_game.progress.owned[&"ruf"] = 2
	_player.global_position = Vector3(0, 0, -2)
	await physics_frames(5)
	var touched := [0]
	_jack.jolted.connect(func(_force: float) -> void: touched[0] += 1)
	var event := InputEventKey.new()
	event.physical_keycode = KEY_T
	event.pressed = true
	Input.parse_input_event(event)
	await physics_frames(3)
	check(_jack.pilot != null, "Kein Aufbruch")
	for i in 1500:
		await physics_frames(1)
		if _game.summon.state == Summon.STANDS:
			break
	var away := _jack.load_point().distance_to(_player.global_position)
	check(away < 2.6 and away > 0.9 and touched[0] == 0, "Hält %.1f m neben einem, %d Stöße" % [away, touched[0]])
	check(_jack._tilt_now == HandJackModel.UPRIGHT and _jack.hands.is_empty(), "Allein unterwegs hält jemand die Deichsel")


func test_handjack_walker_stays_out_of_walls() -> void:
	await _start()
	_place()
	var wall := StaticBody3D.new()
	wall.collision_layer = Layers.WORLD
	Geo.collider(wall, Vector3(0.2, 3, 8), Vector3(-0.75, 1.5, 0))
	_game.add_child(wall)
	wall.global_position = FREE
	await physics_frames(40)
	Input.action_press("move_left")
	for i in 60:
		await physics_frames(1)
		check(_player.global_position.x > FREE.x - 0.5, "Geht in die Wand: %.2f" % _player.global_position.x)
	Input.action_release("move_left")


## Umschalt rennt, solange man zieht, und pumpt nicht nebenbei die Gabel hoch. Schuhe erhöhen später run_factor.
func test_handjack_runs_a_little_faster_than_it_walks() -> void:
	await _start()
	var paces: Array[float] = []
	# Gehen, rennen, rennen mit schnelleren Schuhen.
	for factor: float in [1.0, Balance.HAND_RUN, 1.45]:
		_jack.run_factor = factor
		_place()
		_player.rig.yaw = 0.0
		_player.breath = 1.0
		await physics_frames(60)
		Input.action_press("move_forward")
		if factor > 1.0:
			Input.action_press("sprint")
			Input.action_press("fork_up")
		await physics_frames(100)
		paces.append(_jack.speed)
		for key: String in ["move_forward", "sprint", "fork_up"]:
			Input.action_release(key)
		check(_jack.fork_height < 0.02, "Die Gabel geht beim Rennen hoch: %.2f" % _jack.fork_height)
		await physics_frames(40)
	check(absf(paces[1] / paces[0] - Balance.HAND_RUN) < 0.02, "Rennen: %.2f statt %.2f" % [paces[1] / paces[0], Balance.HAND_RUN])
	check(absf(paces[2] / paces[0] - 1.45) < 0.02, "Mit Schuhen: %.2f statt 1,45" % (paces[2] / paces[0]))
	check(paces[2] < Balance.WALK_SPEED, "So schnell wie ohne Gerät zu Fuß: %.2f" % paces[2])


func test_handjack_wrists_stay_natural() -> void:
	await _start()
	var rig: WorkerRig = _player._avatar._rig
	# Auch neben der Deichsel, wohin man tritt, wenn es klemmt, und auf dem Weg dorthin und zurück.
	for shot: Array in [[0.0, false], [PI, false], [0.0, true], [PI, true]]:
		var yaw: float = shot[0]
		_place()
		_player.rig.yaw = yaw
		await physics_frames(70)
		var most := Vector3.ZERO
		if yaw:
			# Zur Gabel hin schiebt man und lenkt dabei.
			Input.action_press("move_forward")
		for key: String in ["move_left", "move_right"]:
			Input.action_press(key)
			for i in 60:
				if shot[1] and i % 20 == 0:
					# So dicht, wie man beim Ziehen und beim Schieben herankommt
					var joint := _jack.to_global(HandJackModel.JOINT) * Vector3(1, 0, 1)
					_jack._stand = joint + (_jack._stand - joint).normalized() * (Balance.HAND_WALK.reach.x if _jack._pushes else Balance.HAND_WALK.beside)
				await physics_frames(1)
				for side in 2:
					if _jack.hands.size() == 2 and _jack.hands[side]:
						most = most.max(Vector3(absf(rig.strain[side].x), rig.strain[side].y, -rig.strain[side].y))
			Input.action_release(key)
		Input.action_release("move_forward")
		print("    Gelenk Hand-Ameise %.0f %s: beugt %.0f, Kleinfingerseite %.0f, Daumenseite %.0f" % [yaw, "dicht" if shot[1] else "", rad_to_deg(most.x), rad_to_deg(most.y), rad_to_deg(most.z)])
		check(most.x > 0.0 and most.x < Balance.WRIST_BEND and most.y < Balance.WRIST_LITTLE and most.z < Balance.WRIST_THUMB, "Handgelenk knickt: %s" % most)
		_player.leave()


func _place() -> void:
	if _player.vehicle:
		_player.leave()
	_jack.speed = 0.0
	_jack.steer = 0.0
	_jack.global_transform = Transform3D(Basis.IDENTITY, FREE)
	_player.global_position = FREE + Vector3(0.1, 0, -1.7)
	_player.enter(_jack)


func _start() -> void:
	starts_new = true
	_game = add_scene("res://scenes/main.tscn")
	_player = _game.get_node("Player")
	await physics_frames(10)
	_game._order_timer = 1000.0
	_player.crew = null
	_jack = get_tree().get_nodes_in_group("vehicles").filter(func(v: Vehicle) -> bool: return v is HandJack)[0]


## Beim Ziehen, Lenken und Wenden auf der Stelle stehen die Füße, statt über den Boden zu gleiten.
func test_handjack_feet_stay_while_steering() -> void:
	await _start()
	var skeleton: Skeleton3D = _player._avatar.find_children("Skeleton3D", "Skeleton3D", true, false)[0]
	var watch := MotionWatch.new(skeleton)
	watch.legs = _player._avatar._rig.legs
	skeleton.skeleton_updated.connect(watch.measure.bind(1.0 / 60.0))
	for keys: Array in [[&"move_forward"], [&"move_forward", &"move_left"], [&"move_left"], [&"move_back", &"move_right"]]:
		_place()
		await physics_frames(120)
		watch.clear()
		for key: StringName in keys:
			Input.action_press(key)
		await physics_frames(150)
		for key: StringName in keys:
			Input.action_release(key)
		check(watch.slip(0.5) < 10.0, "%s: Füße gleiten mit %.1f cm/s" % [keys, watch.slip(0.5)])


## Mitten im Schritt von vorwärts auf rückwärts: Kein Knie schlägt um, und die Beine laufen durch.
func test_handjack_knees_stay_calm_when_changing_direction() -> void:
	await _start()
	var skeleton: Skeleton3D = _player._avatar.find_children("Skeleton3D", "Skeleton3D", true, false)[0]
	var watch := MotionWatch.new(skeleton)
	watch.legs = _player._avatar._rig.legs
	skeleton.skeleton_updated.connect(watch.measure.bind(1.0 / 60.0))
	for keys: Array in [[&"move_left", &"move_right"], [&"move_forward", &"move_back"], [&"move_back", &"move_forward"]]:
		_place()
		await physics_frames(120)
		watch.clear()
		for key: StringName in keys:
			Input.action_press(key)
			await physics_frames(90)
			Input.action_release(key)
		check(watch.jerk.legs < 28.0, "%s: %s springt um %.0f°" % [keys, watch.jerk_at.legs, watch.jerk.legs])
		check(watch.slip(0.5) < 12.0, "%s: Füße gleiten mit %.1f cm/s" % [keys, watch.slip(0.5)])


## Wer eine Ameise gekauft hat, wird zu ihr geschickt, auch wenn die Hand-Ameise näher steht.
func test_handjack_steps_back_once_there_is_a_better_one() -> void:
	await _start()
	_player.global_position = _jack.global_position + Vector3(1.5, 0, 0)
	check(Guide.next_step(_game).at.distance_to(_jack.global_position) < 0.1, "Ohne Ameise geht es nicht zur Hand-Ameise")
	var bought := _game.add_vehicle(PalletJack.new(), _jack.global_position + Vector3(8, 0, 0), 0.0)
	await physics_frames(5)
	check(Guide.next_step(_game).at.distance_to(bought.global_position) < 0.1, "Die gekaufte Ameise bleibt stehen: %s" % Guide.next_step(_game))


## Am Rand der Bahn abgesetzt und dabei noch ein Stück gerollt: Der Auftrag zählt trotzdem, weiter weg nicht.
func test_handjack_order_counts_at_the_edge_of_the_lane() -> void:
	await _start()
	var order := _game.orders[0]
	order.lines = {&"aepfel": 2}
	order.lane = 1
	order.job = null
	_game.orders.assign([order])
	var goods: Array[StringName] = [&"aepfel", &"aepfel"]
	var lane := Hall.outbound_lane(1)
	var money := _game.money
	for past: float in [Game.LANE_SLACK + 0.3, 0.25]:
		var pallet := _game._add_pallet(goods, Transform3D(Basis.IDENTITY, Vector3(lane.end.x + past, 0, lane.get_center().y)))
		_game._on_pallet_dropped(pallet)
		check((_game.money > money) == (past < Game.LANE_SLACK), "%.2f m neben der Bahn: %d statt %d €" % [past, _game.money, money])


## Beim Vorbeifahren vom Platz geschobene Ware ist keine angefangene Palette: Der Wegweiser bleibt bei der leeren.
func test_handjack_pushed_stock_is_no_started_order() -> void:
	await _start()
	var order := _game.orders[0]
	order.lines = {&"aepfel": 8}
	_game.orders.assign([order])
	var goods: Array[StringName] = [&"aepfel", &"aepfel", &"aepfel", &"aepfel"]
	var pallet := _game._add_pallet(goods, Transform3D(Basis.IDENTITY, _jack.global_position + Vector3(4, 0, 0)))
	pallet.shoved_off = true
	_player.enter(_jack)
	await physics_frames(5)
	check(Guide.next_step(_game).text == "Leere Palette aufnehmen", "Schickt zu verschobener Ware: %s" % Guide.next_step(_game))
	pallet.begun = 1.0
	check(Guide.next_step(_game).text == "Angefangene Palette aufnehmen", "Angefangene Palette vergessen: %s" % Guide.next_step(_game))


## Egal wie das Erste auf die leere Palette kommt: Es ist die eigene, auch abgesetzt und mit nur einer Sorte.
func test_handjack_every_way_to_begin_a_pallet_counts() -> void:
	for way: String in ["einzeln", "mehrere", "Umkarton", "geworfen", "vom Steuer"]:
		await _start()
		var good := &"penne" if way == "Umkarton" else &"aepfel"
		var order := _game.orders[0]
		order.quirks.clear()
		order.lines = {good: 24}
		_game.orders.assign([order])
		var pallet := _empty_pallet()
		var stock: Array[StringName] = []
		stock.resize(48)
		stock.fill(good)
		_game._add_pallet(stock, Transform3D(Basis.IDENTITY, _jack.global_position + Vector3(-6, 0, 0)))
		await physics_frames(2)
		match way:
			"einzeln", "mehrere":
				_hold(good, 1 if way == "einzeln" else 3)
				_player._move_crate(pallet, true)
			"Umkarton":
				pallet.put_piece(Stack.new().place(good, Goods.unit(good)))
				_player.packed.emit(pallet)
			"geworfen":
				_game.settle(LooseCrate.drop(_game, good, pallet.next_place()))
			"vom Steuer":
				_jack.grab(pallet)
				_player.enter(_jack)
				_player._pick_up(LooseCrate.drop(_game, good, Transform3D(Basis.IDENTITY, FREE), Vector3.ZERO, 2))
				_jack._drop(Transform3D(Basis.IDENTITY, _jack.global_position + Vector3(4, 0, 0)), {})
		check(pallet.crates.size() > 0 and pallet.begun >= 0.0, "%s: nicht angefangen, %d darauf" % [way, pallet.crates.size()])
		if _player.vehicle == null:
			_player.enter(_jack)
		await physics_frames(5)
		check(Guide.next_step(_game).text == "Angefangene Palette aufnehmen", "%s: %s" % [way, Guide.next_step(_game)])
		_game.free()


## Auf Lagerware zurückgelegt fängt nichts an, auch nicht mehrere auf einmal.
func test_handjack_goods_put_back_begin_nothing() -> void:
	await _start()
	for many: int in [1, 3]:
		var stock := _game._add_pallet([&"aepfel", &"aepfel", &"aepfel", &"aepfel"], Transform3D(Basis.IDENTITY, _jack.global_position + Vector3(4, 0, many)))
		_hold(&"aepfel", many)
		_player._move_crate(stock, true)
		check(stock.crates.size() == 4 + many and stock.begun < 0.0, "%d zurück: %d darauf, angefangen %s" % [many, stock.crates.size(), stock.begun])


func _empty_pallet() -> Pallet:
	return _game._add_pallet([] as Array[StringName], Transform3D(Basis.IDENTITY, _jack.global_position + Vector3(4, 0, 0)))


func _hold(good: StringName, many: int) -> void:
	_player.carried.clear()
	for i in many:
		_player.carried.append(good)
	_player._show_carried()


## Was das Personal gepackt oder angefangen hat, ist nie die eigene angefangene Palette. Legt man selbst etwas darauf, schon.
func test_handjack_pallet_of_the_staff_is_no_started_order() -> void:
	await _start()
	var order := _mixed_order()
	var pallet := _game._add_pallet([&"aepfel", &"gurken"], Transform3D(Basis.IDENTITY, _jack.global_position + Vector3(4, 0, 0)))
	pallet.by_crew = true
	_player.enter(_jack)
	await physics_frames(5)
	check(Guide.left_work(_game).is_empty(), "Sperrt dem Personal den Auftrag")
	check(Guide.next_step(_game).text == "Leere Palette aufnehmen", "Schickt zur Palette des Personals: %s" % Guide.next_step(_game))
	pallet.add_crate(&"aepfel")
	_player.packed.emit(pallet)
	check(Guide.left_work(_game).get("order") == order, "Selbst weitergepackt gilt nicht als eigene")
	check(Guide.next_step(_game).text == "Angefangene Palette aufnehmen", "Eigene Palette vergessen: %s" % Guide.next_step(_game))


## Auch die fertige am Versandplatz nicht, und beides steht im Spielstand.
func test_handjack_saving_keeps_whose_pallet_it_is() -> void:
	await _start()
	var order := _mixed_order()
	var theirs := _game.flow.pack(order)
	order.packed = false
	var mine := _empty_pallet()
	mine.add_crate(&"aepfel")
	_player.packed.emit(mine)
	check(theirs.by_crew and Guide.left_work(_game).get("pallet") == mine, "Vor dem Speichern falsch")
	var data: Dictionary = bytes_to_var(var_to_bytes(_game.to_save()))
	_game.free()
	_game = load("res://scenes/main.tscn").instantiate()
	_game._saved = data
	add_child(_game)
	await physics_frames(5)
	var found := {}
	for pallet: Pallet in get_tree().get_nodes_in_group("pallets"):
		if pallet.by_crew or pallet.begun >= 0.0:
			found[pallet.contents().size()] = [pallet.by_crew, pallet.begun >= 0.0]
	check(found == {1: [false, true], 2: [true, false]}, "Nach dem Laden: %s" % found)
	_game.free()


## Ältere Spielstände sagen nicht, wer gepackt hat: Ohne Personal war es der Spieler, sonst weiß man es nicht.
func test_handjack_old_save_guesses_who_packed() -> void:
	await _start()
	_mixed_order()
	for post: StringName in Staffing.PICKERS:
		_game.progress.owned.erase(post)
	var mine := _game._add_pallet([&"aepfel"], Transform3D(Basis.IDENTITY, _jack.global_position + Vector3(4, 0, 0)))
	var spot := mine.global_position
	var data: Dictionary = bytes_to_var(var_to_bytes(_game.to_save()))
	data.pallets = data.pallets.map(func(entry: Array) -> Array: return entry.slice(0, 3))
	for hired: int in [0, 1]:
		var save: Dictionary = data.duplicate(true)
		save.progress.owned[&"personal"] = hired
		# Laden, sichern und das Gesicherte noch einmal laden.
		for turn in ["alt", "neu"]:
			_game.free()
			_game = load("res://scenes/main.tscn").instantiate()
			_game._saved = save
			add_child(_game)
			await physics_frames(5)
			check(_game.may_save, "%d Packer, %s: Nach dem Laden wird nicht mehr gespeichert" % [hired, turn])
			var again := get_tree().get_nodes_in_group("pallets").filter(func(pallet: Pallet) -> bool: return pallet.global_position.distance_to(spot) < 0.3)
			check(again.size() == 1 and (again[0].begun >= 0.0) == (hired == 0) and not again[0].by_crew,
					"%d Packer, %s: %s" % [hired, turn, again.map(func(pallet: Pallet) -> Array: return [pallet.begun, pallet.by_crew])])
			const PATH := "user://test_schutz.dat"
			_game._write_save(_game.to_save(), PATH)
			save = FileAccess.open(PATH, FileAccess.READ).get_var()
			DirAccess.remove_absolute(PATH)
	_game.free()


func _mixed_order() -> Order:
	var order := _game.orders[0]
	order.quirks.clear()
	order.lines = {&"aepfel": 4, &"gurken": 1}
	_game.orders.assign([order])
	return order


## Dasselbe bei zwei Paletten je Auftrag: Die erste bleibt bereitgestellt, statt gleich wieder als angefangen zu gelten.
func test_handjack_first_of_two_stays_at_the_edge_of_the_lane() -> void:
	await _start()
	var order := _game.orders[0]
	order.lines = {&"aepfel": 2}
	order.lane = 1
	_game.orders.assign([order])
	_game.jobs._open(order, 2)
	var goods: Array[StringName] = [&"aepfel", &"aepfel"]
	var lane := Hall.outbound_lane(1)
	var pallet := _game._add_pallet(goods, Transform3D(Basis.IDENTITY, Vector3(lane.end.x + 0.25, 0, lane.get_center().y)))
	pallet.begun = 1.0
	_game._on_pallet_dropped(pallet)
	await physics_frames(90)
	check(pallet.staged == order, "Nicht mehr bereitgestellt")
	# Die Gabel nimmt sie beim Wegfahren etwas mit: Sie steht weiter bereit, erst weit weg nicht mehr.
	pallet.global_position.x = lane.end.x + Game.STAGED_SLACK - 0.1
	await physics_frames(90)
	check(pallet.staged == order, "Beim Wegfahren wieder verloren")
	pallet.global_position.x = lane.end.x + Game.STAGED_SLACK + 0.3
	await physics_frames(90)
	check(pallet.staged == null, "Steht weit neben der Bahn und gilt noch")


## Wo „Bereitstellen“ steht, gilt es auch, mit jedem Gerät: Rollt man beim Absetzen ein Stück weiter, zählt die Palette.
## Rollt man ganz davon, sagt es einem das Spiel.
func test_handjack_and_all_others_keep_what_the_hint_promises() -> void:
	await _start()
	var said: Array[String] = []
	_game.message.connect(func(text: String) -> void: said.append(text))
	var goods: Array[StringName] = [&"aepfel", &"aepfel"]
	var lane := Hall.outbound_lane(1)
	var order := _game.orders[0]
	var counted := 0
	for vehicle: Vehicle in [_jack, _game.add_vehicle(PalletJack.new(), FREE, 0.0), _game.add_vehicle(LongJack.new(), FREE, 0.0),
			_game.add_vehicle(Forklift.new(), FREE, 0.0)]:
		for pace: float in [0.6, 1.6, 4.0]:
			var what := "%s mit %.1f m/s" % [vehicle.title, pace]
			order.lines = {&"aepfel": 2}
			order.lane = 1
			order.job = null
			_game.orders.assign([order])
			_game.jobs._open(order, 2)
			if _player.vehicle:
				_player.leave()
			vehicle.global_transform = Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(lane.end.x - 0.1 + vehicle.load_z, 0, lane.get_center().y))
			vehicle.reset_physics_interpolation()
			_player.global_position = vehicle.global_position + Vector3(1.7, 0, 0)
			_player.enter(vehicle)
			var pallet := Pallet.create()
			pallet.crates.assign(goods)
			vehicle.grab(pallet)
			vehicle.fork_height = 0.12
			vehicle.speed = 0.0
			await physics_frames(5)
			check("Bereitstellen" in _player.prompt(), "%s: Hinweis %s" % [what, _player.prompt()])
			said.clear()
			vehicle.speed = pace
			Input.action_press("fork_down")
			for i in 90:
				_player.prompt()
				await physics_frames(1)
				if vehicle.load_pallet == null:
					break
			Input.action_release("fork_down")
			await physics_frames(60)
			check(vehicle.load_pallet == null, what + ": nicht abgesetzt")
			if pallet.staged == order:
				counted += 1
			else:
				check(said.any(func(text: String) -> bool: return "Ladebahn" in text), "%s: %.2f m neben der Bahn, zählt nicht und niemand sagt es" % [what, pallet.global_position.x - lane.end.x])
			pallet.free()
			vehicle.speed = 0.0
		_player.leave()
		vehicle.global_position = FREE + Vector3(0, 0, 30)
	check(counted >= 8, "Nur %d zählten" % counted)


## Wer mit der Hand-Ameise aufgehört hat, steht nach dem Laden an der Deichsel und fährt gleich weiter.
func test_handjack_goes_on_after_loading() -> void:
	await _start()
	_place()
	await physics_frames(60)
	Input.action_press("move_forward")
	await physics_frames(60)
	Input.action_release("move_forward")
	await physics_frames(30)
	var save: Dictionary = bytes_to_var(var_to_bytes(_game.to_save()))
	var at := _jack.global_position
	_game.free()
	await physics_frames(3)
	var scene: Game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	scene._saved = save
	(scene.get_node("Player") as Player).capture_mouse = false
	get_tree().root.add_child(scene)
	_game = scene
	_player = scene.player
	await physics_frames(30)
	_jack = _player.vehicle as HandJack
	check(_jack != null, "Nach dem Laden führt man die Hand-Ameise nicht mehr")
	if _jack:
		check(_jack.global_position.distance_to(at) < 0.1, "Sie steht woanders: %.2v statt %.2v" % [_jack.global_position, at])
		check(_jack._joined, "Nach einer halben Sekunde noch nicht an der Deichsel, sondern bei %.1v" % _player.global_position)
		Input.action_press("move_forward")
		await physics_frames(60)
		Input.action_release("move_forward")
		check(_jack.global_position.distance_to(at) > 0.5, "Sie fährt nicht los: %.2f m" % _jack.global_position.distance_to(at))
	scene.queue_free()
