extends TestCase
## Spielablauf in der echten Hauptszene, gesteuert über echte Tasten.

var _game: Game
var _player: Player


func test_forklift_drives_steers_and_brakes() -> void:
	await _start()
	var lift := _vehicle("Gabelstapler")
	_put(lift, Vector3(0, 0, 8), 0.0)
	_player.enter(lift)
	await _hold([KEY_W], 150)
	check(lift.speed > 3.5, "nur %.2f m/s nach 2,5 s" % lift.speed)
	check(absf(lift.global_position.x) < 0.01, "fährt nicht geradeaus")
	await _hold([KEY_W, KEY_A], 40)
	check(lift.global_rotation.y > 0.3, "A lenkt nicht nach links: %.2f" % lift.global_rotation.y)
	await _hold([KEY_SPACE], 60)
	check(is_zero_approx(lift.speed), "Bremse hält nicht an")


func test_fixed_axle_never_slides_sideways() -> void:
	await _start()
	for vehicle: Vehicle in get_tree().get_nodes_in_group("vehicles"):
		_put(vehicle, Vector3(0, 0, 0), 0.0)
		vehicle.set_physics_process(false)
		var worst := 0.0
		for i in 60:
			var before := vehicle.to_global(Vector3(0, 0, vehicle.axle_z))
			vehicle.drive(0.6, 1.0, false, 1.0 / 60.0)
			var moved := vehicle.to_global(Vector3(0, 0, vehicle.axle_z)) - before
			worst = maxf(worst, absf(moved.dot(vehicle.global_basis.x)))
		check(worst < 0.003, "%s rutscht seitlich um %.4f m" % [vehicle.title, worst])
		_put(vehicle, Vector3(20, 0, -5 + 4 * vehicle.get_index() % 12), 0.0)
		await physics_frames(2)


func test_vehicles_stop_at_walls() -> void:
	await _start()
	for vehicle: Vehicle in get_tree().get_nodes_in_group("vehicles"):
		_put(vehicle, Vector3(18, 0, 3), -PI / 2)
		_player.enter(vehicle)
		await _hold([KEY_W], 200)
		check(vehicle.global_position.x < Hall.EAST, "%s fährt durch die Wand" % vehicle.title)
		check(absf(vehicle.speed) < 0.1, "%s hat an der Wand noch %.2f m/s" % [vehicle.title, vehicle.speed])
		await _hold([KEY_S], 60)
		check(vehicle.speed < -0.5, "%s kommt nicht von der Wand weg" % vehicle.title)
		_leave()
		_put(vehicle, Vector3(20, 0, -8), 0.0)
		await physics_frames(2)
		vehicle.position.y = 50.0


func test_camera_moves_without_a_cut() -> void:
	await _start()
	_player.global_position = Vector3(0, 0, 4)
	_player.reset_physics_interpolation()
	await physics_frames(3)
	var camera := get_viewport().get_camera_3d()
	for key: Key in [KEY_V, KEY_TAB, KEY_TAB, KEY_V]:
		_send_keys([key], true)
		_send_keys([key], false)
		var last := camera.global_transform
		for i in 150:
			await get_tree().process_frame
			var now := camera.global_transform
			check(now.origin.distance_to(last.origin) < 3.0, "Kamera springt um %.1f m" % now.origin.distance_to(last.origin))
			check(now.basis.get_rotation_quaternion().angle_to(last.basis.get_rotation_quaternion()) < 0.25, "Kamera dreht ruckartig")
			last = now
		if key == KEY_TAB and _player.rig.is_plan():
			check(camera.global_position.y > 15.0, "Planung nur %.1f m hoch" % camera.global_position.y)
	check(camera.global_position.distance_to(Vector3(0, 1.65, 4)) < 0.1, "nicht zurück im Kopf: %s" % camera.global_position)


## An jeder Wand mit dem Rücken zu ihr hinauf und wieder hinunter, dazu einmal vom Hof aus.
func test_camera_never_flies_through_walls() -> void:
	await _start()
	var camera := get_viewport().get_camera_3d()
	var room: Rect2 = _game.get_node("Warehouse").floor_rect()
	for place: Array in [[Vector3(0, 0, 10.5), 0.0], [Vector3(-22.5, 0, 0.5), -PI / 2], [Vector3(22.5, 0, 0.5), PI / 2],
			[Vector3(5, 0, -16.5), PI], [Vector3(0, 0, -26), 0.0]]:
		_player.global_position = place[0]
		_player.reset_physics_interpolation()
		_player.rig.yaw = place[1]
		await physics_frames(3)
		var inside := room.has_point(Vector2(place[0].x, place[0].z))
		for way in 2:
			_player.rig.toggle_plan()
			var last := camera.global_transform
			for i in 120:
				await get_tree().process_frame
				var now := camera.global_transform
				var at := now.origin
				if at.y < 5.5:
					check(room.has_point(Vector2(at.x, at.z)) == inside, "Kamera fliegt bei %s durch die Wand: %s" % [place[0], at])
				check(at.distance_to(last.origin) < 1.7, "Kamera springt bei %s um %.1f m" % [place[0], at.distance_to(last.origin)])
				check(now.basis.get_rotation_quaternion().angle_to(last.basis.get_rotation_quaternion()) < 0.2, "Kamera dreht bei %s ruckartig" % place[0])
				last = now


func test_plan_mode_moves_camera_not_player() -> void:
	await _start()
	_player.rig.toggle_plan()
	await physics_frames(60)
	var before := _player.global_position
	var focus := _player.rig.plan_focus
	await _hold([KEY_D], 30)
	check(_player.global_position.distance_to(before) < 0.01, "Figur läuft in der Planung mit")
	check(_player.rig.plan_focus.distance_to(focus) > 1.0, "Planung lässt sich nicht verschieben")


func test_forklift_stores_delivery_in_top_level() -> void:
	await _start()
	var lift := _vehicle("Gabelstapler")
	var pallet: Pallet = _pallets().filter(func(p: Pallet) -> bool: return p.rack == null)[0]
	_put(lift, pallet.global_position + Vector3(0, 0, -lift.load_z), 0.0)
	_player.enter(lift)
	await _hold([KEY_R], 30)
	check(lift.load_pallet == pallet, "Palette nicht aufgenommen")
	var rack: Rack = _racks()[0]
	var slot := rack.slot_transform(7).origin
	# Vor das Regal stellen, Gabel hoch, hineinfahren, absetzen.
	_put(lift, Vector3(slot.x, 0, slot.z - lift.load_z + 2.0), 0.0)
	await _hold([KEY_3], 2)
	await physics_frames(400)
	check(lift.fork_height > 4.1, "Gabel nur auf %.2f m" % lift.fork_height)
	_send_keys([KEY_W], true)
	for i in 400:
		await physics_frames(1)
		if lift.global_position.z <= slot.z - lift.load_z + 0.1:
			break
	_send_keys([KEY_W], false)
	await _hold([KEY_SPACE], 40)
	check(_player.prompt().contains("Regalfach"), "kein Regalfach angeboten: '%s' bei %s" % [_player.prompt(), lift.global_position - slot])
	await _hold([KEY_F], 10)
	check(rack.slots[7] == pallet, "Palette steht nicht im Regal")
	check(pallet.global_position.distance_to(slot) < 0.01, "Palette sitzt schief")


func test_whole_order_from_empty_pallet_to_truck() -> void:
	await _start()
	var order := _game.orders[0]
	order.lines = {&"aepfel": 2, &"gurken": 1}
	order.lane = 1
	_game.orders.assign([order])
	var jack := _vehicle("BT")
	_put(jack, Hall.EMPTY_STACK - Vector3(0, 0, jack.load_z), 0.0)
	_player.enter(jack)
	await _hold([KEY_R], 20)
	check(jack.load_pallet != null, "keine leere Palette vom Stapel")
	_put(jack, Vector3(-15, 0, 4.5), 0.0)
	await physics_frames(3)
	_player.interact()
	check(_player.vehicle == null, "Absteigen klappt nicht")
	for good: StringName in [&"aepfel", &"aepfel", &"gurken"]:
		var source: Pallet = _pallets().filter(func(p: Pallet) -> bool:
			return p.rack != null and not p.crates.is_empty() and p.crates[0] == good)[0]
		await _look_at_from(source, Vector3(0, 0, 1.4))
		check(_player.find_target() == source, "%s nicht anvisiert" % good)
		_player.interact()
		check(_player.carried == [good], "Kiste nicht in der Hand")
		await _look_at_from(jack.load_pallet, Vector3(1.3, 0, 0))
		_player.interact()
		check(_player.carried.is_empty(), "Kiste nicht abgestellt")
	check(order.matches(jack.load_pallet), "falscher Inhalt: %s" % jack.load_pallet.describe())
	var money := _game.money
	var lane := Hall.outbound_lane(1).get_center()
	_put(jack, Vector3(lane.x, 0, lane.y - jack.load_z), 0.0)
	_player.enter(jack)
	await _hold([KEY_F], 40)
	var goal: int = Progress.GOALS[0].reward
	check(_game.money == money + order.reward + goal, "Auftrag nicht bezahlt: Gabel %.2f, Last %s, Fahrzeug %s" % [jack.fork_height, jack.load_pallet, jack.global_position])
	check(not _game.orders.has(order), "Auftrag noch offen")
	await physics_frames(150)


func test_whole_streak_raises_the_reward() -> void:
	await _start()
	var order := _game.orders[0]
	check(_game.reward_for(order, true) == order.reward, "Zuschlag ohne Serie")
	for i in 3:
		_game.progress.extend_streak()
	check(_game.reward_for(order, true) == roundi(order.reward * 1.2), "3er-Serie bringt nicht 20 %%")
	check(_game.reward_for(order) == order.reward, "Serie gilt auch für das Personal")
	_game.progress.tick(Progress.STREAK_TIME + 1.0)
	check(_game.progress.streak == 0, "Serie läuft nicht ab")


func test_building_upgrades_cost_more_each_time() -> void:
	await _start()
	var progress := _game.progress
	var first := progress.price(&"schuhe")
	_game.money = first - 1
	check(not _game.buy_upgrade(&"schuhe"), "Ausbau ohne Geld")
	_game.money = first
	check(_game.buy_upgrade(&"schuhe") and _game.money == 0, "Ausbau nicht gekauft")
	check(progress.price(&"schuhe") > first, "nächste Stufe wird nicht teurer")
	check(_player.walk_factor > 1.0, "Schuhe wirken nicht")
	_game.money = 100000
	check(not _game.buy_upgrade(&"personal"), "gesperrter Ausbau gekauft")
	progress.add_xp(progress.xp_needed())
	check(progress.level == 2 and progress.xp == 0, "keine Stufe 2")
	check(_game.buy_upgrade(&"tragen") and _player.max_carried == 3, "Tragegurt wirkt nicht")
	for id: StringName in Progress.UPGRADES:
		check(progress.effect(id, 0) != "" and progress.effect(id, 0) != progress.effect(id, 1), "%s ohne Wirkungstext" % id)


func test_whole_order_done_by_staff() -> void:
	await _start()
	_game.progress.owned[&"personal"] = 1
	var order := _game.orders[0]
	order.lines = {&"aepfel": 3}
	_game.orders.assign([order])
	var apples: int = _game.stock()[&"aepfel"]
	var money := _game.money
	_game._let_staff_work(_game.progress.work_time() * 0.5)
	check(_game.orders.has(order) and order.work > 0.4, "Personal arbeitet nicht sichtbar am Auftrag")
	_game._let_staff_work(_game.progress.work_time() * 0.6)
	check(not _game.orders.has(order) and _game.money == money + order.reward, "Personal hat nicht verladen")
	check(_game.stock()[&"aepfel"] == apples - 3, "Ware nicht entnommen")
	check(_game.progress.streak == 0, "Personal verlängert die Serie")
	var other := Order.new()
	other.lines = {&"gurken": 5000}
	_game.orders.assign([other])
	_game._let_staff_work(1000.0)
	check(_game.orders.has(other), "ohne Ware verladen")


func test_whole_staff_walks_around_racks() -> void:
	await _start()
	_game.progress.owned[&"personal"] = 1
	_game.orders[0].lines = {&"nektarinen": 2, &"aepfel": 2}
	await physics_frames(30)
	var crew: Crew = _game.get_children().filter(func(node: Node) -> bool: return node is Crew)[0]
	var member := crew.members()[0]
	check(member.order == _game.orders[0], "Auftrag nicht begonnen")
	var ramp := Hall.outbound_lane(_game.orders[0].lane)
	var carried := false
	var reached := false
	for i in 200:
		member.order.work = i / 200.0
		member._shown = member.order.work
		member.work(0.001, 1000.0)
		carried = carried or member._hands[1].visible
		reached = reached or ramp.grow(0.6).has_point(Vector2(member.position.x, member.position.z))
		for rack: Rack in _racks():
			var local := rack.to_local(member.position)
			check(absf(local.x) > Rack.LENGTH / 2 or absf(local.z) > 0.55, "läuft bei %.2f durchs Regal" % member.order.work)
	check(carried and reached, "trägt nichts zur Rampe")
	check(member.pallet.crates == ([&"nektarinen", &"nektarinen", &"aepfel", &"aepfel"] as Array[StringName]), "Palette falsch gepackt: %s" % [member.pallet.crates])
	check(not member.pallet.is_in_group("pallets"), "Palette des Personals zählt zum Bestand")


func test_building_survives_saving() -> void:
	await _start()
	check(not _game._keeps_save(), "Test schreibt in den echten Spielstand")
	_game.money = 5000
	_game.buy_upgrade(&"vertraege")
	_game.get_node("Planner").place(&"regal", Vector3(16, 0, 0), 0.0)
	_game.order_goods(&"zitronen")
	_vehicle("BT").grab(Pallet.create(&"gurken", 3))
	_player.carry([&"aepfel"])
	await physics_frames(5)
	var data: Dictionary = bytes_to_var(var_to_bytes(_game.to_save()))
	var stock := _game.stock()
	stock[&"zitronen"] += Game.DELIVERY_CRATES
	var money := _game.money
	var other: Game = load("res://scenes/main.tscn").instantiate()
	_game.free()
	add_child(other)
	await physics_frames(3)
	for group: String in ["racks", "pallets", "vehicles"]:
		for node in get_tree().get_nodes_in_group(group):
			node.free()
	other.orders.clear()
	other.from_save(data)
	await physics_frames(3)
	check(other.money == money and other.progress.count(&"vertraege") == 1, "Geld oder Ausbau verloren")
	check(_racks().size() == 5, "Regale: %d" % _racks().size())
	check(other.stock() == stock, "Bestand %s statt %s" % [other.stock(), stock])
	check(other.orders.size() == data.orders.size(), "Aufträge verloren")
	check(get_tree().get_nodes_in_group("vehicles").size() == 3, "Fahrzeuge verloren")
	check(other.player.carried == [&"aepfel"], "Kiste aus der Hand verloren")
	other.free()


func test_building_a_second_site_keeps_the_stars() -> void:
	await _start()
	var progress := _game.progress
	check(not _game.move_on(), "Umzug am ersten Tag")
	progress.level = Progress.MOVE_LEVEL
	progress.site_earned = 500000
	progress.owned[&"schuhe"] = 3
	progress.goal = 4
	check(_game.move_on(), "Umzug nicht möglich")
	check(progress.stars == 2 and progress.site == 1, "Sterne %d, Standort %d" % [progress.stars, progress.site])
	check(progress.level == 1 and progress.count(&"schuhe") == 0 and progress.goal == 4, "Neuanfang falsch")
	check(is_equal_approx(progress.income_factor(), 1.5), "Sterne erhöhen den Erlös nicht")
	var copy := Progress.new()
	copy.from_save(progress.to_save())
	check(copy.stars == 2 and copy.site == 1, "Sterne nicht gespeichert")


func test_wrong_pallet_is_not_paid() -> void:
	await _start()
	var order := _game.orders[0]
	order.lane = 0
	var money := _game.money
	var pallet := Pallet.create()
	pallet.position = Vector3(12, 0, -14)
	_game.add_child(pallet)
	_game._on_pallet_dropped(pallet)
	check(_game.money == money and _game.orders.has(order), "leere Palette wurde bezahlt")


func test_building_rules() -> void:
	await _start()
	var planner: Planner = _game.get_node("Planner")
	_game.money = 1000
	var count := _racks().size()
	check(planner.place(&"regal", Vector3(16, 0, 0), 0.0), "freier Platz abgelehnt")
	await physics_frames(2)
	check(_game.money == 550 and _racks().size() == count + 1, "Regal nicht gekauft")
	for blocked: Vector3 in [Vector3(16, 0, 0), Vector3(-15, 0, -14), Vector3(12, 0, -14), Vector3(0, 0, 0), Vector3(24, 0, 0)]:
		check(not planner.can_place(&"regal", blocked, 0.0), "Regal bei %s erlaubt" % blocked)
	_game.money = 100
	check(not planner.place(&"regal", Vector3(16, 0, 5), 0.0), "Kauf ohne Geld")
	check(planner.demolish(Vector3(16, 0, 0)), "leeres Regal nicht abgerissen")
	check(not planner.demolish(Vector3(-16, 0, 1)), "volles Regal abgerissen")
	check(_game.money == 325, "Geld nach Abriss: %d" % _game.money)


func test_quality_levels_can_be_cycled() -> void:
	await _start()
	var lamps := get_tree().get_nodes_in_group("lamps")
	check(not lamps.is_empty(), "keine Lampen in der Halle")
	for expected: bool in [true, false, true]:
		await _hold([KEY_F3], 2)
		check(lamps.all(func(lamp: Light3D) -> bool: return lamp.visible == expected), "Lampen passen nicht zur Grafikstufe")


func test_quality_drops_only_when_it_stays_slow() -> void:
	await _start()
	var run := func(delta: float, seconds: float) -> void:
		for i in ceili(seconds / delta):
			_game.watch_speed(delta)
	run.call(1.0 / 60.0, 20.0)
	check(_game._quality == Game.Quality.HIGH, "schaltet bei 60 Bildern herunter")
	for i in 40:
		run.call(1.0 / 60.0, 0.5)
		_game.watch_speed(0.1)
	check(_game._quality == Game.Quality.HIGH, "schaltet wegen einzelner Hänger herunter")
	run.call(1.0 / 25.0, 8.5)
	check(_game._quality > Game.Quality.HIGH, "bleibt bei 25 Bildern auf Hoch")
	run.call(1.0 / 25.0, 12.0)
	check(_game._quality == Game.Quality.LOW and get_viewport().scaling_3d_scale < 1.0, "letzte Stufe rechnet in voller Auflösung")
	await _hold([KEY_F3], 2)
	run.call(1.0 / 25.0, 20.0)
	check(_game._quality == Game.Quality.HIGH, "überstimmt die eigene Wahl")


func test_quality_applies_from_the_start() -> void:
	# Erst verstellen, damit ein früherer Test das Ergebnis nicht vorwegnimmt.
	get_viewport().scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	get_viewport().scaling_3d_scale = 1.0
	await _start()
	check(get_viewport().scaling_3d_mode == Viewport.SCALING_3D_MODE_FSR2, "FSR 2 ist beim Start aus")
	check(get_viewport().scaling_3d_scale < 1.0, "Start rechnet in voller Auflösung")


func test_film_comes_off_with_the_first_crate() -> void:
	await _start()
	var pallet := Pallet.create(&"aepfel", Pallet.MAX_CRATES)
	_game.add_child(pallet)
	check(pallet._film.visible, "volle Palette ohne Folie")
	check(pallet._slip.visible and pallet._slip.mesh == Pallet.slip_mesh(&"aepfel"), "Palettenschein fehlt oder zeigt falsche Ware")
	pallet.take_crate()
	check(not pallet._film.visible, "Folie bleibt nach dem Anbrechen")
	check(not pallet._slip.visible, "Palettenschein schwebt ohne Folie")


func test_hands_and_feet_stay_on_the_controls() -> void:
	await _start()
	for vehicle: Vehicle in get_tree().get_nodes_in_group("vehicles"):
		_put(vehicle, Vector3(0, 0, 4), 0.0)
		_player.enter(vehicle)
		await _hold([KEY_W, KEY_A], 70)
		var skeleton: Skeleton3D = _player.find_children("*", "Skeleton3D", true, false)[0]
		var worst := [0.0]
		var backs: Array[float] = []
		var measure := func() -> void:
			for i in 2:
				var side := "L" if i == 0 else "R"
				var hand := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("Bip01 %s Hand" % side)).origin
				worst[0] = maxf(worst[0], hand.distance_to(vehicle.hands[i].global_position))
				var index := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("Bip01 %s Finger1" % side)).origin
				var little := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("Bip01 %s Finger4" % side)).origin
				backs.append((index - hand).cross(little - index).normalized().dot(vehicle.global_basis.y) * (1.0 if side == "L" else -1.0))
				if vehicle.feet.size() == 2:
					var foot := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("Bip01 %s Foot" % side)).origin
					worst[0] = maxf(worst[0], foot.distance_to(vehicle.feet[i].global_position) - 0.03)
		skeleton.skeleton_updated.connect(measure, CONNECT_ONE_SHOT)
		await physics_frames(3)
		check(worst[0] > 0.0 and worst[0] < 0.22, "%s: Hand oder Fuß %.2f m daneben" % [vehicle.title, worst[0]])
		check(backs.min() > 0.6, "%s: Handfläche zeigt nicht nach unten: %s" % [vehicle.title, backs])
		_leave()
		_put(vehicle, Vector3(20, 0, -5), 0.0)
		vehicle.position.y = 50.0


## Beim Zurückschauen muss das Auge am Hals vorbei sein, sonst füllt der eigene Kragen das Bild.
func test_vehicle_look_back_passes_the_collar() -> void:
	await _start()
	for vehicle: Vehicle in get_tree().get_nodes_in_group("vehicles"):
		_put(vehicle, Vector3(0, 0, 4), 0.0)
		_player.enter(vehicle)
		_player.rig.zoom = 0.0
		_player.rig.zoom_target = 0.0
		for yaw: float in [2.4, PI, -2.4]:
			_player.rig.yaw = yaw
			await physics_frames(60)
			var skeleton: Skeleton3D = _player.find_children("*", "Skeleton3D", true, false)[0]
			var neck := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("Bip01 Neck")).origin
			var camera := _player.rig.camera
			var ahead := (neck - camera.global_position).dot(-camera.global_basis.z.slide(Vector3.UP).normalized())
			check(ahead < -0.08, "%s: Blick %.1f geht in den Kragen (Hals %.2f m davor)" % [vehicle.title, yaw, ahead])
		_leave()
		_put(vehicle, Vector3(20, 0, -5), 0.0)
		vehicle.position.y = 50.0


func test_pallet_draws_every_crate() -> void:
	await _start()
	var pallet := Pallet.create(&"aepfel", 5)
	_game.add_child(pallet)
	check(pallet.drawn_crates() == 5, "5 Kisten erwartet, %d gezeichnet" % pallet.drawn_crates())
	pallet.add_crate(&"gurken")
	check(pallet.drawn_crates() == 6, "6 Kisten erwartet, %d gezeichnet" % pallet.drawn_crates())
	check(pallet._far_crates.mesh == Pallet.far_stack_mesh(pallet._variant, 6), "6 Kisten in der Ferne erwartet")
	for i in 6:
		pallet.take_crate()
	check(pallet.drawn_crates() == 0, "0 Kisten erwartet, %d gezeichnet" % pallet.drawn_crates())
	check(not pallet._far_crates.visible and not pallet._shadow.visible, "leere Palette: in der Ferne oder im Schatten noch Kisten")


func test_vehicle_display_follows_the_order() -> void:
	await _start()
	var jack: PalletJack = _game.find_children("*", "PalletJack", true, false)[0]
	var first := Order.new()
	first.number = 7
	first.lines = {&"nektarinen": 3}
	var second := Order.new()
	second.number = 8
	second.lane = 1
	second.lines = {&"zitronen": 1, &"gurken": 1}
	var orders: Array[Order] = [first, second]
	jack.show_orders(orders)
	check("AUFTRAG 7" in jack._list.text and "3 × Nektarinen" in jack._list.text, "Zettel: %s" % jack._list.text)
	var pallet := Pallet.create(&"zitronen", 1)
	_game.add_child(pallet)
	jack.load_pallet = pallet
	jack.show_orders(orders)
	check("AUFTRAG 8" in jack._display.text and "+1 Gurken" in jack._display.text, "Display: %s" % jack._display.text)
	second.lines = {&"zitronen": 1}
	jack.show_orders(orders)
	check("WA 2" in jack._display.text, "fertige Palette: %s" % jack._display.text)
	jack.load_pallet = null
	jack.show_orders([] as Array[Order])
	check("verladen" in jack._display.text, "ohne Aufträge: %s" % jack._display.text)
	var lift: Forklift = _game.find_children("*", "Forklift", true, false)[0]
	lift.load_pallet = pallet
	lift.show_orders(orders)
	check("1 × Zitronen" in lift._display.text and "WA 2" in lift._display.text, "Stapler: %s" % lift._display.text)
	lift.load_pallet = null
	lift.show_orders(orders)
	check("leer" in lift._display.text, "Stapler ohne Palette: %s" % lift._display.text)
	lift._display.text = "20 × Nektarinen"
	check(lift._display.get_aabb().size.x < 0.165, "Text breiter als das Display: %.3f" % lift._display.get_aabb().size.x)
	for label: Label3D in [jack._list, jack._display]:
		label.text = "Kein Auftrag\n12 × Nektarinen" if label == jack._list else "AUFTRAG 123\n+5 Nektarinen"
		check(label.get_aabb().size.x < (0.23 if label == jack._list else 0.092), "Text breiter als das Blatt: %.3f" % label.get_aabb().size.x)


func test_vehicle_mirrors_only_run_for_the_driver() -> void:
	await _start()
	var lift: Forklift = _game.find_children("*", "Forklift", true, false)[0]
	await physics_frames(3)
	check(not lift._mirrors_on, "Spiegelbild ohne Fahrer")
	lift.prepare_mirrors()
	check(not await _mirrors_draw(lift), "Spiegel zeichnen ohne Fahrer")
	_player.enter(lift)
	check(await _mirrors_draw(lift), "kein Spiegelbild für den Fahrer")
	_player.rig.toggle_plan()
	await physics_frames(60)
	check(not await _mirrors_draw(lift), "Spiegel zeichnen in der Planung weiter")
	check(not lift._mirrors_on, "Spiegelbild bleibt in der Planung stehen")


## Fordert der Stapler in den nächsten Bildern ein neues Spiegelbild an?
func _mirrors_draw(lift: Forklift) -> bool:
	lift._rear_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	await physics_frames(10)
	return lift._rear_view.render_target_update_mode != SubViewport.UPDATE_DISABLED


func test_plan_preview_shows_the_real_thing() -> void:
	await _start()
	var planner: Planner = _game.get_node("Planner")
	var vehicles := _game.find_children("*", "Vehicle", true, false).size()
	_player.rig.toggle_plan()
	for item: StringName in Planner.ITEMS:
		planner.select(item)
		await physics_frames(2)
		var bounds := AABB()
		for part: Node in planner._ghost.get_children():
			if part != planner._floor:
				bounds = bounds.merge((part as MeshInstance3D).transform * (part as MeshInstance3D).mesh.get_aabb())
		check(planner._ghost.visible, "keine Vorschau für %s" % item)
		check(bounds.size.y > 1.0 and bounds.size.length() < 9.0, "Vorschau für %s ist %s groß" % [item, bounds.size])
	check(_game.find_children("*", "Vehicle", true, false).size() == vehicles, "Vorschau lässt Fahrzeuge zurück")
	var rack: Rack = get_tree().get_first_node_in_group("racks")
	planner._mark_doomed(rack)
	var part: MeshInstance3D = rack.find_children("*", "MeshInstance3D", true, false)[0]
	check(part.material_overlay != null, "Regal zum Abreißen nicht markiert")
	planner._mark_doomed(null)
	check(part.material_overlay == null, "Regal bleibt markiert")


func test_hall_skips_the_outside_only_when_no_gate_shows() -> void:
	await _start()
	var camera := Camera3D.new()
	add_child(camera)
	var hall: Hall = _game.hall
	await _hold([], 40)
	for view: Array in [
		[Vector3(0, 1.7, 0), PI, false, "mitten in der Halle nach Süden"],
		[Vector3(0, 1.7, 0), 0.0, true, "zum Fahrtor"],
		[Vector3(-18, 1.7, -8), 0.0, true, "in den Lkw"],
		[Vector3(0, 1.7, 0), 1.0, true, "schräg zu den linken Toren"],
		[Vector3(0, 1.7, -30), PI, true, "vom Hof"],
		[Vector3(0, 9.0, 0), PI, true, "über dem Dach"],
	]:
		camera.global_position = view[0]
		camera.rotation.y = view[1]
		check(hall.sees_outside(camera) == view[2], "Außenwelt falsch beim Blick %s" % view[3])
	camera.position = Vector3(0, 1.7, 0)
	hall.set_open(0.3)
	check(hall.sees_outside(camera), "Außenwelt fehlt, während das Dach ausblendet")
	hall.set_open(0.0)
	camera.queue_free()


func test_hall_fades_without_popping() -> void:
	await _start()
	var rig := WorkerRig.new()
	check(rig.hide_head,
			"Kopf ist in der Ich-Ansicht zu sehen")
	rig.free()
	var hall: Hall = _game.get_node("Warehouse")
	for node: GeometryInstance3D in hall._fading:
		if node is MeshInstance3D:
			var mesh := (node as MeshInstance3D).mesh
			for i in mesh.get_surface_count():
				var mat := mesh.surface_get_material(i) as BaseMaterial3D
				check(mat == null or mat.depth_draw_mode == BaseMaterial3D.DEPTH_DRAW_ALWAYS,
						"%s verdeckt sich beim Ausblenden selbst" % node.name)


func test_hall_grows() -> void:
	await _start()
	_game.money = 3000
	check(_game.extend_hall(), "Erweiterung abgelehnt")
	await physics_frames(3)
	_player.global_position = Vector3(4, 0, 11)
	_player.rig.yaw = PI
	await _hold([KEY_W], 90)
	check(_player.global_position.z > 14.0, "alte Südwand steht noch: %s" % _player.global_position)
	check(not _game.extend_hall(), "Erweiterung ohne Geld")
	check(not _game.has_node("Lawn"), "auf dem neuen Hallenboden liegt noch Rasen")


func test_delivery_arrives() -> void:
	await _start()
	var before := _pallets().size()
	var money := _game.money
	check(_game.order_goods(&"zitronen"), "Bestellung abgelehnt")
	check(_game.money == money - 140, "falscher Preis")
	await physics_frames(330)
	check(_pallets().size() == before + 1, "Lieferung fehlt")
	var fresh: Pallet = _pallets()[-1]
	check(fresh.global_position.z < Hall.NORTH, "Lieferung kommt nicht aus dem Lkw")
	await physics_frames(330)
	var slots := range(12).map(func(slot: int) -> Vector3: return Hall.inbound_slot(slot))
	check(slots.any(func(at: Vector3) -> bool: return at.distance_to(fresh.global_position) < 0.01), "Lieferung steht nicht auf ihrem Platz")
	check(fresh.collision_layer == Layers.GOODS, "Lieferung lässt sich nicht aufnehmen")


## Beim Hereinrollen stößt eine Lieferung an keine, die schon steht.
func test_delivery_rolls_between_full_slots() -> void:
	await _start()
	for slot in 12:
		if slot not in [4, 7, 9]:
			_game._spawn_inbound(&"gurken", slot)
	for slot: int in [4, 7, 9]:
		var fresh := _game._spawn_inbound(&"zitronen", slot)
		var others := _pallets().filter(func(each: Pallet) -> bool: return each != fresh)
		_game._roll_in(fresh, slot)
		while fresh.collision_layer == 0:
			await physics_frames(1)
			for other: Pallet in others:
				var away := (other.global_position - fresh.global_position).abs()
				if away.x < 0.8 and away.z < 1.2 and away.y < 1.0:
					check(false, "Lieferung auf Platz %d rollt durch eine Palette" % slot)
					return


func _start() -> void:
	_game = add_scene("res://scenes/main.tscn")
	_player = _game.get_node("Player")
	await physics_frames(5)


func _vehicle(title: String) -> Vehicle:
	return get_tree().get_nodes_in_group("vehicles").filter(func(v: Vehicle) -> bool: return v.title == title)[0]


func _pallets() -> Array:
	return get_tree().get_nodes_in_group("pallets")


func _racks() -> Array:
	return get_tree().get_nodes_in_group("racks")


func _put(vehicle: Vehicle, at: Vector3, yaw: float) -> void:
	vehicle.speed = 0.0
	vehicle.steer = 0.0
	vehicle.global_transform = Transform3D(Basis(Vector3.UP, yaw), at)
	vehicle.reset_physics_interpolation()


func _leave() -> void:
	_player.vehicle.speed = 0.0
	_player.leave()
	check(_player.vehicle == null, "Absteigen klappt nicht")


func test_vehicle_and_worker_touch_the_floor() -> void:
	await _start()
	await _hold([], 4)
	var under: Node3D = _player.find_children("FootShade", "MeshInstance3D", true, false)[0]
	check(under.visible, "kein Schatten unter den Füßen")
	for vehicle: Vehicle in get_tree().get_nodes_in_group("vehicles"):
		check(vehicle.has_node("Shade"), "%s ohne Kontaktschatten" % vehicle.name)
	_player.enter(get_tree().get_first_node_in_group("vehicles"))
	await _hold([], 4)
	check(not under.visible, "Fußschatten schwebt auf dem Fahrzeug")
	_player.leave()


func test_plan_tags_fit_their_rack() -> void:
	await _start()
	var rack: Rack = get_tree().get_first_node_in_group("racks")
	var tag: Label3D = rack.get_node("Tag")
	check(not tag.visible, "Regalschild ist zu Fuß zu sehen")
	for view: Array in [[0.0, Rack.LENGTH], [PI / 2, Rack.DEPTH], [PI, Rack.LENGTH], [-PI / 2, Rack.DEPTH]]:
		rack.show_tag(1.0, rack.global_rotation.y + view[0])
		check(tag.visible and "/9" in tag.text, "Belegung fehlt: %s" % tag.text)
		var font := tag.font if tag.font else ThemeDB.fallback_font
		var size := font.get_multiline_string_size(tag.text, HORIZONTAL_ALIGNMENT_CENTER, -1, tag.font_size).x
		var width := (size + tag.outline_size) * tag.pixel_size
		check(width > 0.1 and width < view[1], "Schild ragt über das Regal: %.2f m" % width)


func test_plan_new_rack_settles_on_the_floor() -> void:
	await _start()
	var planner: Planner = _game.get_node("Planner")
	_game.money = 100000
	var before := get_tree().get_nodes_in_group("racks")
	check(planner.place(&"regal", Vector3(14, 0, 3), 0.0), "Regal lässt sich nicht aufstellen")
	var rack: Rack = get_tree().get_nodes_in_group("racks").filter(func(each: Node) -> bool: return each not in before)[0]
	await _hold([], 60)
	for part: MeshInstance3D in rack.find_children("*", "MeshInstance3D", true, false):
		check(absf(part.position.y) < 0.001, "Regal schwebt nach dem Bauen: %.3f" % part.position.y)
		check(part.material_overlay == null, "Regal leuchtet nach dem Bauen weiter")


func test_hud_stays_inside_the_screen() -> void:
	await _start()
	var hud: Hud = _game.get_node("Hud")
	var screen := hud._help.get_viewport_rect().grow(-8)
	var riders: Array = [null]
	riders.append_array(get_tree().get_nodes_in_group("vehicles"))
	for vehicle: Vehicle in riders:
		if vehicle:
			_player.enter(vehicle)
		hud._show_help(hud._help_lines(vehicle))
		hud._show_prompt("F  Absetzen   ·   12× Nektarinen, 11× Zitronen, 10× Gurken, 10× Äpfel")
		hud._gauge.show_vehicle(vehicle)
		hud.set_process(false)
		await get_tree().process_frame
		await get_tree().process_frame
		var parts: Array[Control] = [hud._help, hud._prompt, hud._gauge]
		for i in parts.size():
			var rect := parts[i].get_global_rect()
			check(screen.encloses(rect), "%s ragt aus dem Bild: %s" % [parts[i], rect])
			for other in parts.slice(i + 1):
				check(not rect.intersects(other.get_global_rect()), "%s überdeckt %s" % [parts[i], other])
		if vehicle:
			_player.leave()


func test_hud_orders_fit_their_panel() -> void:
	await _start()
	var hud: Hud = _game.get_node("Hud")
	while _game.orders.size() < Game.MAX_ORDERS:
		_game.orders.append(Order.random(_game.orders.size() + 1, _game.rng))
	for order: Order in _game.orders:
		for good: StringName in Goods.CATALOG:
			order.lines[good] = 5
	for i in 3:
		await get_tree().process_frame
	var text := hud._orders.get_parsed_text()
	check(text.count("Nektarinen") == _game.orders.size(), "Aufträge unvollständig: %s" % text)
	check(hud._orders.get_content_width() <= hud._orders.size.x, "Aufträge zu breit: %d in %d" % [
			hud._orders.get_content_width(), hud._orders.size.x])
	check(hud._orders.get_line_count() > 0 and hud._orders.get_content_height() < 420,
			"Aufträge zu hoch: %d" % hud._orders.get_content_height())


func _look_at_from(target: Node3D, offset: Vector3) -> void:
	_player.global_position = target.global_position * Vector3(1, 0, 1) + offset
	_player.velocity = Vector3.ZERO
	var to := target.global_position + Vector3.UP * 0.5 - _player.global_position - Vector3.UP * Player.EYE_HEIGHT
	_player.rig.yaw = atan2(-to.x, -to.z)
	_player.rig.pitch = atan2(to.y, Vector2(to.x, to.z).length())
	await physics_frames(3)


func _hold(keys: Array, frames: int) -> void:
	_send_keys(keys, true)
	await physics_frames(frames)
	_send_keys(keys, false)


func _send_keys(keys: Array, pressed: bool) -> void:
	for key: Key in keys:
		var event := InputEventKey.new()
		event.physical_keycode = key
		event.pressed = pressed
		Input.parse_input_event(event)
	Input.flush_buffered_events()
