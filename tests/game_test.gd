extends TestCase
## Spielablauf in der echten Hauptszene, gesteuert über echte Tasten.

## Zwei Minuten Spielzeit: Das Personal läuft eine ganze Runde.
const TEST_SECONDS := {&"test_whole_staff_walks_around_racks": 60.0}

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


func test_whole_solar_roof_follows_the_express_gate() -> void:
	await _start()
	var hud: Hud = _game.get_children().filter(func(node: Node) -> bool: return node is Hud)[0]
	var panels := func() -> int: return _game.hall.find_children("Solar*", "MeshInstance3D", true, false).size()
	_game.progress.level = 10
	_game.money = 1000000
	check(panels.call() == 0 and not _game.buy_upgrade(&"solar"), "Solardach ohne Express-Tor")
	hud.toggle_shop()
	await _frames(30)
	var tree := hud._shop.skills().tree
	var place := hud._shop._window.get_global_rect()
	# Kein Betrag und keine Stufe darf das Fenster breiter machen.
	for amount: int in [0, 7, 88888, 888888, 88800000, 888000000, 1000000]:
		_game.money = amount
		_game.progress.level = 48 if amount else 1
		await _frames(3)
		check(hud._shop._window.get_global_rect().is_equal_approx(place), "Bei %d € wandert das Fenster: %s statt %s" % [amount, hud._shop._window.get_global_rect(), place])
	check(tree.state_of(&"solar") == SkillTree.Knot.State.LOCKED, "Solardach frei, bevor das Tor steht")
	check(_game.buy_upgrade(&"tor"), "Tor abgelehnt")
	await _frames(3)
	check(tree.state_of(&"tor") == SkillTree.Knot.State.MAXED and tree.state_of(&"solar") == SkillTree.Knot.State.OPEN, "Das Tor gibt das Solardach nicht frei")
	check_fits(hud._shop)
	hud.toggle_shop()
	# Auch mitten im Umbau für das neue Tor darf keine Reihe fehlen oder doppelt liegen.
	check(_game.buy_upgrade(&"solar") and _game.buy_upgrade(&"solar"), "Solardach abgelehnt")
	while _game.hall.is_building or _game._opening:
		await physics_frames(1)
	await _frames(3)
	check(panels.call() == 2, "%d Reihen statt 2" % panels.call())
	var before := _game.money
	var rate := _game.progress.passive_income()
	check(rate > 0.0 and _game.progress.wing_income() == 0.0, "Kein Strom")
	await physics_frames(330)
	check(_game.money - before >= roundi(rate * 4.0), "Strom bringt nur %d" % (_game.money - before))
	_game.hall.open_zone(&"gang_2")
	await _frames(3)
	check(panels.call() == 2, "Nach dem Hallenausbau %d Reihen" % panels.call())


func test_whole_crew_shows_its_rank() -> void:
	await _start()
	var crew: Crew = _game.get_children().filter(func(node: Node) -> bool: return node is Crew)[0]
	var said: Array[String] = []
	_game.message.connect(func(text: String) -> void: said.append(text))
	_game.progress.level = 9
	_game.money = 10000000
	_game.buy_upgrade(&"personal")
	await _frames(3)
	var rank := func(i: int) -> int: return crew.members()[i]._avatar._helmet_look.get_shader_parameter("rank")
	check(rank.call(0) == 0, "Schon ungeschult mit Rang")
	for i in 6:
		check(_game.buy_upgrade(&"schulung"), "Schulung abgelehnt")
	_game.buy_upgrade(&"personal")
	await _frames(3)
	check(rank.call(0) == 2 and rank.call(1) == 2, "Rang %d und %d statt 2" % [rank.call(0), rank.call(1)])
	check(said.filter(func(text: String) -> bool: return "Winkel" in text).size() == 2, "Meldungen: %s" % [said])
	for i in 6:
		_game.buy_upgrade(&"schulung")
	await _frames(3)
	check(rank.call(1) == 4 and "goldene" in said[-1], "Kein Gold: %s" % [said])


func test_whole_player_wears_the_upgrades() -> void:
	await _start()
	var avatar: Avatar = _player.get_node("Avatar")
	var worn := func(what: String) -> Variant: return avatar._body_look.get_shader_parameter(what)
	_game.progress.changed.emit()
	check(worn.call("harness") == 0 and worn.call("shoes").a == 0.0, "Schon am Anfang ausgerüstet")
	var said: Array[String] = []
	_game.message.connect(func(text: String) -> void: said.append(text))
	_game.progress.level = 9
	_game.money = 10000000
	var seen := {}
	for i in 8:
		check(_game.buy_upgrade(&"schuhe"), "Schuhe %d nicht gekauft" % i)
		seen[worn.call("shoes")] = true
	check(seen.size() == Avatar.SHOES.size() and worn.call("sole_glow") > 0.0, "Schuhe ändern sich nicht: %s" % seen)
	for i in 3:
		check(_game.buy_upgrade(&"tragen") and worn.call("harness") == i + 1, "Gurt %d fehlt" % (i + 1))
	check(said.size() == 7 and said.all(func(text: String) -> bool: return text.begins_with("Du trägst")), "Meldungen: %s" % [said])
	var helmet := func() -> Color: return avatar._helmet_look.get_shader_parameter("vest")
	check(helmet.call().a == 0.0, "Helm schon golden")
	_game.progress.at_evening = false
	_game.progress.add_xp(_game.progress.xp_needed())
	check(helmet.call().a == 1.0 and "goldenen Helm" in said[-1], "Kein goldener Helm auf Stufe %d" % _game.progress.level)


func test_vehicle_shows_its_upgrades() -> void:
	await _start()
	var lift := _vehicle("Gabelstapler")
	var jack := _vehicle("Ameise")
	var bike: Bicycle = _vehicle("Fahrrad")
	check(lift.extras.is_empty() and jack.extras.is_empty() and bike.extras.is_empty(), "Schon ohne Ausbau verziert")
	var said: Array[String] = []
	_game.message.connect(func(text: String) -> void: said.append(text))
	_game.progress.level = 10
	_game.money = 10000000
	_game.progress.owned[&"schuhe"] = 1
	var bought: Array[StringName] = [&"stapler_tempo", &"stapler_hub", &"ameise_tempo", &"ameise_hub", &"rad_tempo"]
	for i in 3:
		for id in bought:
			check(_game.buy_upgrade(id), "Kauf %s %d abgelehnt" % [id, i])
	# Jede Stufe ist am Fahrzeug zu sehen und sagt, was neu ist.
	var steps := 3 * bought.size()
	check(said.size() == steps, "%d Meldungen statt %d" % [said.size(), steps])
	await _frames(3)
	for vehicle: Vehicle in [lift, jack, bike]:
		check(vehicle.tuned == Vector2i(3, 0 if vehicle == bike else 3) and vehicle.extras.size() >= 3, "%s zeigt nichts" % vehicle.title)
		check(vehicle.find_children("Tuning*", "", true, false).size() <= vehicle.extras.size(), "%s: Alte Teile bleiben hängen" % vehicle.title)
		# Nichts davon schleift am Boden oder steht über das Fahrzeug hinaus.
		for part: GeometryInstance3D in vehicle.extras:
			var box := vehicle.global_transform.affine_inverse() * part.global_transform * part.get_aabb()
			check(box.position.y > 0.01 and box.end.y < 2.0 and absf(box.position.x) < 1.2, "%s: Teil sitzt falsch: %s" % [vehicle.title, box])
	bike.speed = 5.0
	bike._animate(0.016)
	check(bike.display.text == "18", "Tacho zeigt %s" % bike.display.text)
	bike.speed = 0.0
	# Auch ein neu gekauftes Fahrzeug kommt gleich so.
	var fresh := _game.add_vehicle(PalletJack.new(), Vector3(15, 0, 6), 0.0)
	check(fresh.tuned == Vector2i(3, 3), "Neue Ameise kommt ohne Ausbauten")


func test_vehicle_hard_braking_leaves_marks() -> void:
	await _start()
	var marks: SkidMarks = _game.get_node("SkidMarks")
	for title: String in ["Gabelstapler", "Ameise"]:
		var vehicle := _vehicle(title)
		_put(vehicle, Vector3(0, 0, 8), 0.0)
		_player.enter(vehicle)
		var before := marks.laid
		await _hold([KEY_W], 150)
		check(marks.laid == before, "%s: Spuren schon beim Anfahren" % title)
		await _hold([KEY_SPACE], 12)
		check(vehicle.sounds.squeal.playing, "%s quietscht nicht" % title)
		await _hold([KEY_SPACE], 90)
		check(marks.laid > before + 5, "%s: Vollbremsung ohne Spur" % title)
		check(not vehicle.sounds.squeal.playing, "%s quietscht im Stand weiter" % title)
		var after := marks.laid
		await _hold([KEY_W], 20)
		await _hold([], 60)
		check(marks.laid == after, "%s: Ausrollen macht Spuren" % title)
		_player.leave()
		_put(vehicle, Vector3(20, 0, 14), 0.0)
	for i in SkidMarks.MOST + 5:
		marks.lay(Vector3.ZERO, Vector3(0, 0, 0.1), 0.1, 1.0)
	check(marks.multimesh.visible_instance_count == SkidMarks.MOST, "Vorrat läuft über")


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
		# Langsame Fahrzeuge brauchen länger bis zur Wand.
		await _hold([KEY_W], maxi(200, int(520.0 / vehicle.max_forward)))
		check(vehicle.global_position.x < Hall.EAST, "%s fährt durch die Wand" % vehicle.title)
		check(absf(vehicle.speed) < 0.1, "%s hat an der Wand noch %.2f m/s" % [vehicle.title, vehicle.speed])
		await _hold([KEY_S], maxi(60, int(75.0 / vehicle.acceleration)))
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
	var room := Hall.room_rect()
	for place: Array in [[Vector3(0, 0, Hall.MAX_SOUTH - 1.5), 0.0], [Vector3(-38.5, 0, 0.5), -PI / 2], [Vector3(22.5, 0, 0.5), PI / 2],
			[Vector3(5, 0, Hall.NORTH + 1.5), PI], [Vector3(Hall.WEST - 8, 0, 16), PI / 2]]:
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
				# Durch das offene Einfahrtstor darf sie sehen, das ist keine Wand.
				var in_gate := absf(at.z - Areas.DRIVE_GATE) < 1.5 and at.y < 3.0 and absf(at.x - Hall.WEST) < 0.5
				if at.y < 5.5 and not in_gate:
					check(room.has_point(Vector2(at.x, at.z)) == inside, "Kamera fliegt bei %s durch die Wand: %s" % [place[0], at])
				check(at.distance_to(last.origin) < 1.7, "Kamera springt bei %s um %.1f m" % [place[0], at.distance_to(last.origin)])
				check(now.basis.get_rotation_quaternion().angle_to(last.basis.get_rotation_quaternion()) < 0.2, "Kamera dreht bei %s ruckartig" % place[0])
				last = now


func test_plan_signs_dodge_the_panels() -> void:
	await _start()
	_game.progress.owned = {&"tor": 1}
	_game.money = 5000
	_tap(KEY_TAB)
	await _frames(150)
	var hud: Hud = _game.get_node("Hud")
	var camera := _player.rig.camera
	var screen := get_viewport().get_visible_rect()
	var seen := 0
	var messages := 0
	for i in 3:
		hud._notices.show_goal({"text": "Verlade 25 Aufträge", "reward": 1000 + i})
	for at: Vector3 in [_player.rig.plan_focus, Vector3(-32, 0, 2), Vector3(-30, 0, 14), Vector3(-26, 0, 6), Vector3(-30, 0, 24), Vector3(-34, 0, -6)]:
		_player.rig.plan_focus = at
		await _frames(90)
		var boxes: Array[Rect2] = [hud._status.get_global_rect(), hud._orders.get_global_rect(), hud._plan.get_global_rect()]
		check(boxes.all(func(box: Rect2) -> bool: return box.has_area()), "Flächen fehlen: %s" % [boxes])
		var areas := hud._notices.areas()
		messages += areas.size()
		boxes.append_array(areas)
		for sign: Label3D in _game.marks._homes:
			if not sign.visible or not screen.has_point(camera.unproject_position(_game.marks._homes[sign])):
				continue
			seen += 1
			var middle := camera.unproject_position(sign.global_position)
			var scaling := Crew.scale_at(sign.global_position, camera)
			# Die sichtbare Karte: am Tor hängt der Ladebalken unter dem Text.
			var size := _game.marks.card_size(sign) * scaling
			if sign in _game.marks._signs:
				middle.y += PlanMarks.LOAD_BAR / 2 * scaling
			var box := Rect2(middle - size / 2, size).grow(-1.0)
			check(screen.encloses(box), "%s ragt aus dem Bild: %s" % [sign.text, box])
			for other in boxes:
				check(not other.intersects(box), "%s liegt auf %s" % [sign.text, other])
			boxes.append(box)
	check(seen >= 4, "nur %d Schilder geprüft" % seen)
	check(messages > 0, "Keine Meldung war zu sehen")


## WASD läuft auch von oben, D im Bild nach rechts; die Kamera kommt mit, solange man sie nicht verschiebt.
func test_plan_walks_the_player_across_the_picture() -> void:
	await _start()
	_player.rig.toggle_plan()
	await physics_frames(60)
	var before := _player.global_position
	await _hold([KEY_D], 30)
	check(_player.global_position.distance_to(before) > 1.0, "Figur läuft von oben nicht")
	var way := _player.rig.camera.unproject_position(_player.global_position) - _player.rig.camera.unproject_position(before)
	check(way.x > 5.0 and absf(way.y) < absf(way.x) * 0.3, "D läuft im Bild nach %s" % way)


func test_whole_path_hint_shows_where_the_tail_goes() -> void:
	await _start()
	var jack: LongJack = _game.add_vehicle(LongJack.new(), Vector3(14, 0, 2), 0.0)
	jack.grab(Pallet.create())
	_player.enter(jack)
	await physics_frames(20)
	check(not jack.path.visible, "Rückfahrhilfe ohne Rückwärtsfahrt")
	# Vorhersage: Wo steht das Fahrzeug nach einem Meter mit halbem Einschlag?
	jack.steer = 0.5
	var step := PathHint.STEPS / 3
	var axle := Vector3(0, 0, jack.axle_z)
	var expected := jack.global_transform * (axle + jack.path._shift(step))
	var yaw := jack.global_rotation.y + jack.path._turn(step)
	jack.set_physics_process(false)
	var way := 0.0
	while way < 1.0:
		await physics_frames(1)
		jack.steer = 0.5
		jack.speed = -1.0
		jack.drive(0.0, 0.5 / jack.max_steer, false, 1.0 / 60)
		way -= jack.speed / 60
	check(expected.distance_to(jack.to_global(axle)) < 0.06, "Achse landet %.2f m daneben" % expected.distance_to(jack.to_global(axle)))
	check(absf(angle_difference(yaw, jack.global_rotation.y)) < 0.03, "Winkel falsch: %.2f statt %.2f" % [jack.global_rotation.y, yaw])
	jack.set_physics_process(true)
	# Freie Bahn, dann eine Palette zwei Meter hinter der Last.
	_put(jack, Vector3(14, 0, 2), 0.0)
	jack.steer = 0.0
	await _hold([KEY_S], 6)
	check(jack.path.visible and jack.path.blocked > PathHint.STEPS, "Freie Bahn ist rot: %d" % jack.path.blocked)
	check("ZURÜCK" in jack.screen.text() and "frei" in jack.screen.text(), "Bildschirm: %s" % jack.screen.text())
	_put(jack, Vector3(14, 0, 2), 0.0)
	_game._add_pallet([&"aepfel"], Transform3D(Basis.IDENTITY, Vector3(14, 0, 2 + jack.load_z + 1.2 + 2.0)))
	await physics_frames(2)
	await _hold([KEY_S], 6)
	check(absf(jack.path.blocked * PathHint.LENGTH / PathHint.STEPS - 2.0) < 0.5, "Hindernis bei Schritt %d" % jack.path.blocked)
	check(absf(jack.path.space() - 1.75) < 0.3 and " m" in jack.screen.text(), "Platz %.2f m, Bildschirm: %s" % [jack.path.space(), jack.screen.text()])
	# Die dritte Person zeigt dabei das Heck: Der Punkt hinter der Gabel liegt im Bild.
	_put(jack, Vector3(18, 0, -4), 0.0)
	_player.rig.zoom_target = CameraRig.THIRD
	_send_keys([KEY_S], true)
	await _frames(110)
	var view := _player.rig.camera
	var spot := jack.to_global(Vector3(0, 0, jack.path.tail + 0.5))
	check(not view.is_position_behind(spot) and view.get_viewport().get_visible_rect().has_point(view.unproject_position(spot)), "Heck nicht im Bild")
	check(view.global_position.y < CameraRig.BACKING_HEIGHT + 0.3, "Kamera hängt auf %.1f m unter der Decke" % view.global_position.y)
	# Dicht vor der Ostwand bleibt die Kamera in der Halle.
	_put(jack, Vector3(Hall.EAST - jack.path.tail - 0.4, 0, 0), PI / 2)
	await _frames(110)
	check(view.global_position.x < Hall.EAST, "Kamera steht hinter der Wand: %.1f" % view.global_position.x)
	_send_keys([KEY_S], false)
	_player.rig.toggle_plan()
	await physics_frames(3)
	check(not jack.path.visible, "Rückfahrhilfe in der Planung")
	check("LADUNG" in jack.screen.text(), "Bildschirm bleibt beim Rückwärtsfahren stehen: %s" % jack.screen.text())


func test_plan_pad_pointer_shows_what_tiles_bring() -> void:
	await _start()
	_game.progress.goal = 1
	_player.rig.toggle_plan()
	await _frames(90)
	var bar: PlanBar = (_game.get_node("Hud") as Hud)._plan
	Pad.active = true
	var tile: PlanBar.Tile = bar._tools[&"langer_bt"]
	var event := InputEventMouseMotion.new()
	event.position = bar.get_viewport().get_final_transform() * tile.get_global_rect().get_center()
	Input.parse_input_event(event)
	await _frames(4)
	check(bar._pointed == tile and bar._info.visible and not bar._pad_work.visible, "Kachel erklärt sich am Gamepad nicht")
	check("3 Paletten" in bar._info_text.text, "BT: %s" % bar._info_text.text)
	Pad.active = false


func test_delivery_long_jack_carries_three_pallets() -> void:
	await _start(true)
	var jack: LongJack = _game.add_vehicle(LongJack.new(), Vector3(16, 0, 4), 0.0)
	var goods: Array[StringName] = [&"aepfel", &"gurken", &"zitronen"]
	var stood: Array[Pallet] = []
	for i in 3:
		var pallet := _game._add_pallet([goods[i], goods[i]], Transform3D(Basis.IDENTITY, Vector3(16, 0, 4 + jack.load_z + 1.22 * i)))
		pallet.fresh = true
		stood.append(pallet)
	_player.enter(jack)
	for i in 3:
		check(_player.prompt().begins_with("R  Aufnehmen"), "Kein Angebot: %s" % _player.prompt())
		await _hold([KEY_R], 12)
		await physics_frames(20)
		check(jack.loads().size() == i + 1, "Nach %d-mal R liegen %d Paletten auf" % [i + 1, jack.loads().size()])
	check(jack.pallet_in_reach() == null and _player.prompt() == "F  Alle 3 Paletten absetzen", "Voll: %s" % _player.prompt())
	for i in 3:
		check(absf(jack.loads()[i].position.z - jack.load_z - 1.22 * i) < 0.02, "Palette %d liegt falsch" % i)
	# Speichern behält alle drei.
	var saved: Array = _game.to_save().vehicles.filter(func(entry: Array) -> bool: return entry[0] == "Großer BT")[0]
	check(saved[4].size() == 2 and saved[4][0][0].size() == 2 and saved[4][0][1], "Spielstand: %s" % [saved])
	# Zwei gehen einzeln ins Regal, die äußerste zuerst.
	var rack: Rack = _racks()[0]
	for index in 3:
		if rack.slots[index]:
			rack.slots[index].queue_free()
			rack.slots[index] = null
	await _frames(2)
	var free := [0, 1]
	var outer := jack.loads()[2]
	for i in 2:
		var slot := rack.slot_transform(free[i]).origin
		# Die Palette steht über dem Fach, nicht die Gabelspitze.
		_put(jack, Vector3(slot.x, 0, slot.z - jack.loads()[-1].position.z), 0.0)
		await physics_frames(3)
		check(_player.prompt().begins_with("F  Einlagern"), "Am Regal: %s" % _player.prompt())
		await _hold([KEY_F], 10)
		await physics_frames(30)
		check(jack.loads().size() == 2 - i, "Es liegen noch %d auf" % jack.loads().size())
		check(rack.slots[free[i]] and rack.slots[free[i]].global_position.distance_to(slot) < 0.05, "Palette kommt nicht im Fach an")
		check(_player.prompt().begins_with("F"), "Bietet die eingelagerte Palette gleich wieder an: %s" % _player.prompt())
	check(rack.slots[free[0]] == outer and not outer.fresh, "Falsche Palette zuerst oder keine Prämie")
	# Der Rest geht auf den Boden.
	_put(jack, Vector3(16, 0, 4), 0.0)
	await _hold([KEY_F], 60)
	check(jack.loads().is_empty() and jack._load_shape.disabled, "Gabel nicht leer")
	await physics_frames(3)
	await _hold([KEY_R], 12)
	check(jack.loads().size() == 1, "Nimmt nicht wieder auf")


func test_delivery_long_jack_sets_down_all_and_loads_its_save() -> void:
	await _start()
	var jack: LongJack = _game.add_vehicle(LongJack.new(), Vector3(16, 0, 4), 0.0)
	for i in 3:
		jack.grab(Pallet.create())
		jack.load_pallet.add_crate(&"aepfel")
	await physics_frames(20)
	var data := _game.to_save()
	_player.enter(jack)
	await _hold([KEY_F], 60)
	var down := _pallets().filter(func(p: Pallet) -> bool: return p.crates.size() == 1 and p.rack == null and absf(p.global_position.x - 16) < 0.1)
	check(jack.loads().is_empty() and down.size() == 3, "Abgesetzt: %d" % down.size())
	var other: Game = load("res://scenes/main.tscn").instantiate()
	other._saved = data
	add_child(other)
	await physics_frames(5)
	var again := other.find_children("*", "LongJack", true, false)
	check(again.size() == 1 and (again[0] as LongJack).loads().size() == 3, "Nach dem Laden fehlt Ladung")
	other.free()


func test_forklift_stores_delivery_in_top_level() -> void:
	await _start(true)
	var lift := _vehicle("Gabelstapler")
	var pallet: Pallet = _pallets().filter(func(p: Pallet) -> bool: return p.rack == null)[0]
	_put(lift, pallet.global_position + Vector3(-lift.load_z, 0, 0), PI / 2)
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
	check(_player.prompt().contains("Einlagern"), "kein Regalfach angeboten: '%s' bei %s" % [_player.prompt(), lift.global_position - slot])
	await _hold([KEY_F], 10)
	check(rack.slots[7] == pallet, "Palette steht nicht im Regal")
	# Das letzte Stück rutscht sie.
	await physics_frames(25)
	check(pallet.global_position.distance_to(slot) < 0.01, "Palette sitzt schief")


## Karte und Fortschritt zählen Umkartons, der flachere letzte ist einer. Die Packungen stehen klein dahinter.
func test_the_card_counts_cases() -> void:
	await _start()
	check(Goods.unit(&"mehl") == 9 and Goods.unit(&"aepfel") == 1, "Andere Umkartons")
	for case: Array in [[0, 20, "0/3"], [2, 20, "1/3"], [9, 20, "1/3"], [18, 20, "2/3"], [19, 20, "2/3"], [20, 20, "3/3"], [29, 20, "4/3"]]:
		check(Goods.share_text(&"mehl", case[0], case[1]) == case[2], "%d von %d: %s" % [case[0], case[1], Goods.share_text(&"mehl", case[0], case[1])])
	check(Goods.share_text(&"aepfel", 3, 8) == "3/8", "Obst zählt Kisten")
	var order := _game.orders[0]
	order.quirks.clear()
	order.lines = {&"mehl": 20, &"mais": 6}
	_game.orders.assign([order])
	check(order.units() == 4 and order.crates() == 26, "%d Umkartons, %d Packungen" % [order.units(), order.crates()])
	var hud: Hud = _game.get_node("Hud")
	hud._refresh()
	await physics_frames(3)
	var text := texts_of(hud._orders)
	check(("3×" in text or "0/3" in text) and "Mehl" in text and not "Packungen" in text, "Karte: %s" % text)
	# Kommt das Bild einer Ware erst später, zeigt die Karte es trotzdem.
	var pictures: Dictionary = hud._orders._pictures
	var picture := PlaceholderTexture2D.new()
	pictures.erase(&"mehl")
	hud._orders._shown = []
	hud._refresh()
	pictures[&"mehl"] = picture
	hud._refresh()
	check((hud._orders.cards()[0]._lines[0]._picture as TextureRect).texture == picture, "Die Karte bleibt ohne Bild")


## Der Hinweis beim Abstellen sagt, wie viele Umkartons danach darauf stehen, und warnt, wenn der Umkarton zu viel bringt.
func test_the_hint_counts_cases() -> void:
	await _start()
	var order := _game.orders[0]
	order.lines = {&"mehl": 20}
	_game.orders.assign([order])
	var jack := _vehicle("Ameise")
	_put(jack, Hall.EMPTY_STACK - Vector3(jack.load_z, 0, 0), PI / 2)
	_player.enter(jack)
	await _hold([KEY_R], 20)
	_put(jack, Vector3(-5, 0, 4.5), 0.0)
	_player.leave()
	await physics_frames(3)
	var hand: Array[StringName] = []
	hand.resize(Goods.unit(&"mehl"))
	hand.fill(&"mehl")
	_player.carry(hand)
	check(_game.crate_hint(jack.load_pallet, true).text == "1/3", "Hinweis: %s" % _game.crate_hint(jack.load_pallet, true))
	order.lines = {&"mehl": hand.size() - 1}
	check(_game.crate_hint(jack.load_pallet, true).text == "zu viel", "Hinweis: %s" % _game.crate_hint(jack.load_pallet, true))


## Ebene 4 und 5: hinein und wieder heraus, ohne dass Mast, Palette oder Gabelkamera ans Dach stoßen.
func test_forklift_reaches_the_highest_levels() -> void:
	await _start(true)
	var lift := _vehicle("Gabelstapler")
	# Das Regal unter dem Längsträger des Dachs
	var spot: Vector3 = Areas.rack_spots(&"gang_1").filter(func(at: Vector3) -> bool: return absf(at.x - Hall.COLUMNS[-1]) < Store.LENGTH / 2)[0]
	var racks := _racks().filter(func(rack: Rack) -> bool: return rack.global_position.distance_to(spot) < 0.1)
	var rack: Rack = racks[0] if racks else _game.add_rack(spot, 0.0)
	var pallet: Pallet = _pallets().filter(func(p: Pallet) -> bool: return p.rack == null)[0]
	_put(lift, pallet.global_position + Vector3(-lift.load_z, 0, 0), PI / 2)
	_player.enter(lift)
	_player.rig.zoom_target = 0.0
	await _hold([KEY_R], 30)
	check(lift.load_pallet == pallet, "Palette nicht aufgenommen")
	var view: ForkView = _game.find_children("ForkView", "", true, false)[0]
	for level: Array in [[3, KEY_4], [4, KEY_5]]:
		var index: int = level[0] * Store.PER_LEVEL + 1
		var slot := rack.slot_transform(index).origin
		_put(lift, Vector3(slot.x, 0, slot.z - lift.load_z + 2.2), 0.0)
		await _hold([level[1]], 2)
		await physics_frames(900)
		check(lift.fork_height > Rack.LEVELS[level[0]], "Ebene %d: Gabel nur auf %.2f m" % [level[0] + 1, lift.fork_height])
		check(_top_of(lift) < Areas.CLEAR_HEIGHT, "Ebene %d: Stapler ragt bis %.2f m" % [level[0] + 1, _top_of(lift)])
		_send_keys([KEY_W], true)
		for i in 500:
			await physics_frames(1)
			if lift.global_position.z <= slot.z - lift.load_z + 0.1:
				break
		_send_keys([KEY_W], false)
		await _hold([KEY_SPACE], 40)
		check(view.is_shown(), "Ebene %d: keine Gabelkamera" % [level[0] + 1])
		check(view._eye.global_position.y < Areas.CLEAR_HEIGHT - 0.1, "Ebene %d: Gabelkamera steckt im Dach, %.2f m" % [level[0] + 1, view._eye.global_position.y])
		for part: Vector3 in [Vector3(0, 0.1, lift.load_z), Vector3(0, 0.1, lift.load_z + 0.55)]:
			check(view._eye.is_position_in_frustum(lift.fork.to_global(part)), "Ebene %d: Gabel nicht im Bild" % [level[0] + 1])
		check(_player.prompt().contains("Einlagern"), "Ebene %d: '%s' bei %s" % [level[0] + 1, _player.prompt(), lift.global_position - slot])
		await _hold([KEY_F], 10)
		await physics_frames(30)
		check(rack.slots[index] == pallet and pallet.global_position.distance_to(slot) < 0.05, "Ebene %d: Palette steht nicht im Fach" % [level[0] + 1])
		# Leer steht die Gabel auf derselben Taste etwas tiefer, unter der Palette. Dann ganz hineinfahren und anheben.
		await _hold([level[1]], 2)
		await physics_frames(60)
		_send_keys([KEY_W], true)
		for i in 120:
			await physics_frames(1)
			if lift.fork_task().do == &"pick":
				break
		_send_keys([KEY_W], false)
		await _hold([KEY_SPACE], 40)
		await _hold([KEY_R], 10)
		await physics_frames(60)
		check(lift.load_pallet == pallet and rack.slots[index] == null, "Ebene %d: Palette kommt nicht wieder heraus" % [level[0] + 1])
		_send_keys([KEY_S], true)
		await physics_frames(150)
		_send_keys([KEY_S], false)
		await _hold([KEY_SPACE], 40)
		check(lift.global_position.z > slot.z - lift.load_z + 1.0 and lift.load_pallet == pallet, "Ebene %d: Stapler kommt nicht zurück: %s" % [level[0] + 1, lift.global_position - slot])


## Höchster Punkt eines Fahrzeugs samt Ladung (m).
func _top_of(vehicle: Vehicle) -> float:
	var top := 0.0
	for part: MeshInstance3D in vehicle.find_children("*", "MeshInstance3D", true, false):
		if part.mesh and part.is_visible_in_tree():
			top = maxf(top, (part.global_transform * part.get_aabb()).end.y)
	return top


func test_whole_packing_marks_the_crate_that_counts() -> void:
	await _start()
	var order := _game.orders[0]
	order.lines = {&"aepfel": 1, &"gurken": 1}
	_game.orders.assign([order])
	var jack := _vehicle("Ameise")
	_put(jack, Hall.EMPTY_STACK - Vector3(jack.load_z, 0, 0), PI / 2)
	_player.enter(jack)
	await _hold([KEY_R], 20)
	_put(jack, Vector3(-5, 0, 4.5), 0.0)
	_player.leave()
	await physics_frames(3)
	var own := jack.load_pallet
	var number := order.number
	var apples := Pallet.create(&"aepfel", 3)
	var lemons := Pallet.create(&"zitronen", 3)
	check(_game.crate_hint(apples, false) == {"text": "noch 1", "tone": 1, "back": false, "left": 1}, "Äpfel: %s" % _game.crate_hint(apples, false))
	check(_game.crate_hint(lemons, false).tone == -1, "Zitronen gelten als gebraucht")
	_player.carry([&"aepfel"])
	check(_game.crate_hint(own, true).text == "1/1" and _game.crate_hint(own, true).tone == 1, "Abstellen: %s" % _game.crate_hint(own, true))
	check(_game.crate_hint(apples, false).tone == -1, "Kiste in der Hand zählt nicht mit")
	# Vor der eigenen Palette rahmt er den Platz ein, auf dem die Kiste landet.
	_player.global_position = own.global_position + Vector3(0, 0, 1.5)
	_player.rig.yaw = 0.0
	await physics_frames(3)
	await _frames(40)
	check(_player.mark.visible and _player.find_target() == own, "kein Rahmen vor der Palette")
	check(_player.mark.global_position.distance_to(own.next_place().origin + Vector3.UP * Goods.CRATE_SIZE.y / 2) < 0.02, "Rahmen am falschen Platz")
	check(_player.prompt().begins_with("E  Äpfel abstellen"), _player.prompt())
	_player.interact()
	await physics_frames(3)
	await _frames(40)
	check(not _player.mark.visible, "Rahmen um eine Kiste, die richtig steht")
	own.add_crate(&"aepfel")
	check(_game.crate_hint(own, false) == {"text": "zu viel", "tone": 1, "back": true, "own": true, "left": 1}, "Zu viel: %s" % _game.crate_hint(own, false))
	await physics_frames(3)
	_player.rig.toggle_plan()
	await _frames(60)
	check(not _player.mark.visible, "Rahmen in der Planung")
	apples.free()
	lemons.free()


func test_whole_staff_can_be_cheered_on() -> void:
	await _start()
	_game.progress.owned[&"personal"] = 2
	_game.progress.changed.emit()
	var member: CrewMember = null
	for i in 600:
		await _frames(1)
		if _game.crew.members().size() == 2 and _game.crew.members()[0].can_be_cheered():
			member = _game.crew.members()[0]
			break
	check(member != null, "niemand bei der Arbeit")
	if member == null:
		return
	_player.global_position = member.global_position + Vector3(0, 0.05, 1.8)
	_player.rig.yaw = 0.0
	_player.rig.pitch = 0.0
	# Schilder werden nur jedes fünfte Bild erneuert.
	await _frames(6)
	check(member.badge.visible and member.badge.text == "%s  #%d" % [member.nickname, member.order.number], "Namensschild: '%s'" % member.badge.text)
	check(member._bar.visible and is_equal_approx(member._bar.get_instance_shader_parameter("share"), member.order.work), "Balken zeigt nicht den Auftrag")
	check(_player.prompt().begins_with("E  %s anspornen" % member.nickname), "Angebot: '%s'" % _player.prompt())
	_player.interact()
	check(member.boost > 0.0 and _game.crew.pace(0) == CrewMember.BOOST_PACE and _game.crew.pace(1) == 1.0, "nicht angespornt")
	await _frames(3)
	check(member._bar.visible and not member.badge.visible, "Name und Restzeit liegen übereinander")
	# Die andere Person kann zufällig auch in Reichweite stehen.
	check(not "%s anspornen" % member.nickname in _player.prompt(), "bietet es gleich wieder an: %s" % _player.prompt())
	var order := member.order
	var before := order.work
	_game._let_staff_work(1.0)
	check(is_equal_approx(order.work - before, 2.0 / _game.progress.work_time()), "nicht doppelt so schnell: %.4f" % (order.work - before))
	member.boost = 0.0
	check(not member.can_be_cheered() and _game.crew.pace(0) == 1.0, "Ansporn hört nicht auf")
	# In der Planung über dem Kopf anklicken.
	member._boost_rest = 0.0
	_player.rig.toggle_plan()
	await _frames(120)
	var camera := _player.rig.camera
	check(not member._bar.visible and not member.badge.visible, "Namensschild auch in der Planung")
	if member.can_be_cheered():
		check(_game.crew.under(camera.unproject_position(member.global_position + Vector3.UP), camera) == member, "unter der Maus nicht gefunden")
	check(_game.crew.under(Vector2(-999, -999), camera) == null and not member.pointed, "trifft neben der Person")


func test_whole_order_from_empty_pallet_to_truck() -> void:
	await _start()
	var order := _game.orders[0]
	order.lines = {&"aepfel": 2, &"gurken": 1}
	order.lane = 1
	_game.orders.assign([order])
	var jack := _vehicle("Ameise")
	_put(jack, Hall.EMPTY_STACK - Vector3(jack.load_z, 0, 0), PI / 2)
	_player.enter(jack)
	await _hold([KEY_R], 20)
	check(jack.load_pallet != null, "keine leere Palette vom Stapel")
	_put(jack, Vector3(-5, 0, 4.5), 0.0)
	await physics_frames(3)
	_player.interact()
	check(_player.vehicle == null, "Absteigen klappt nicht")
	# Ein Druck, eine Kiste.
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
	_player.enter(jack)
	check(_player.prompt().begins_with("F  Absetzen") and Guide.next_step(_game).text == "Auftrag #%d zu WA 2" % order.number, "unterwegs: %s" % _player.prompt())
	_put(jack, Vector3(lane.x, 0, lane.y - jack.load_z), 0.0)
	await physics_frames(3)
	check(_player.prompt() == "F  Verladen   ·   +%s" % Ui.euro(order.reward), "am Tor: %s" % _player.prompt())
	check(Guide.next_step(_game).ready, "Ring am Tor bleibt gelb")
	await _hold([KEY_F], 40)
	var goal: int = Progress.GOALS[0].reward
	check(_game.money == money + order.reward + goal, "Auftrag nicht bezahlt: Gabel %.2f, Last %s, Fahrzeug %s" % [jack.fork_height, jack.load_pallet, jack.global_position])
	check(not _game.orders.has(order), "Auftrag noch offen")
	await physics_frames(150)


func test_whole_guide_leads_to_storing_when_staff_packs_everything() -> void:
	await _start(true)
	for order in _game.orders:
		order.helper = 0
	for pallet in _pallets():
		pallet.fresh = false
	check(Guide.next_step(_game).is_empty(), "nichts zu tun, trotzdem: %s" % Guide.next_step(_game))
	var fresh := _game._add_pallet([&"aepfel", &"aepfel", &"aepfel", &"aepfel", &"aepfel", &"aepfel"], Transform3D(Basis.IDENTITY, Vector3(4, 0, 12)))
	fresh.fresh = true
	var step := Guide.next_step(_game)
	check(step.text.begins_with("Einlagern: ") and step.text.ends_with(" holen"), "zu Fuß: %s" % step)
	var jack := _vehicle("Ameise")
	_player.enter(jack)
	step = Guide.next_step(_game)
	check(step.text == "Palette aufnehmen" and step.at == fresh.global_position, "auf der Ameise: %s" % step)
	jack.grab(fresh)
	await physics_frames(2)
	step = Guide.next_step(_game)
	check(step.text == "Auf den Platz stellen · +%s" % Ui.euro(_game.storing_pay()) and not step.ready, "mit Last: %s" % step)
	check(absf(step.at.y) < 0.3, "Die Ameise kommt nicht in dieses Fach: %s" % step.at)
	# Beim Vorbeifahren springt das Ziel nicht zwischen den Fächern hin und her.
	_game.add_rack(Vector3(4, 0, 1), 0.0)
	jack.set_physics_process(false)
	var seen: Array[Vector3] = []
	var back := 0
	for n in 200:
		jack.global_position = Vector3(-4.0 + n * 0.14 + sin(n * 0.6) * 1.2, 0, 4.5)
		var at: Vector3 = Guide.next_step(_game).at
		if at in seen and at != seen[-1]:
			back += 1
		elif not at in seen:
			seen.append(at)
	check(seen.size() > 1 and back == 0, "%d Fächer gezeigt, %d-mal zurückgesprungen" % [seen.size(), back])
	jack.set_physics_process(true)
	# Unten alles voll: Die Ameise hat kein Ziel und stellt ab; der Stapler hat eins.
	for rack: Rack in _racks():
		for index in Rack.PER_LEVEL:
			if rack.slots[index] == null:
				rack.put(_game._add_pallet([&"aepfel"], rack.slot_transform(index)), index)
	check(Guide.next_step(_game).get("key", "") == "put_down", "Ameise soll in ein volles Regal: %s" % Guide.next_step(_game))
	check(Guide._free_place(_vehicle("Gabelstapler")).y > 1.0, "Der Stapler findet oben kein Fach")


func test_whole_drop_hint_says_what_happens_at_the_gate() -> void:
	await _start()
	var first := Order.new()
	first.number = 7
	first.lane = 0
	first.lines = {&"aepfel": 1, &"gurken": 2}
	first.reward = 50
	var second := Order.new()
	second.number = 8
	second.lane = 0
	second.lines = {&"zitronen": 1}
	second.reward = 80
	_game.orders.assign([first, second])
	var jack := _vehicle("Ameise")
	var lane := Hall.outbound_lane(0).get_center()
	_put(jack, Vector3(lane.x, 0, lane.y - jack.load_z), 0.0)
	_player.enter(jack)
	jack.grab(Pallet.create(&"aepfel", 1))
	await physics_frames(30)
	# Unfertig darf man abgeben, für weniger Geld: Betrag und Mangel stehen da, bevor man absetzt.
	check("Abgeben" in _player.prompt() and "nur +" in _player.prompt() and "2 fehlen" in _player.prompt(), "unfertig: %s" % _player.prompt())
	var hud: Hud = _game.get_children().filter(func(node: Node) -> bool: return node is Hud)[0]
	hud._show_prompt(_player.prompt())
	check(hud._prompt_text.get_theme_color("font_color") == Ui.TEXT, "unfertig, aber grün")
	jack.load_pallet.free()
	jack.load_pallet = null
	jack.grab(Pallet.create(&"zitronen", 1))
	await physics_frames(30)
	var pay := _game.reward_for(second, true)
	check(_player.prompt() == "F  Verladen   ·   +%s" % Ui.euro(pay), "zweiter Auftrag: %s" % _player.prompt())
	hud._show_prompt(_player.prompt())
	check(hud._prompt_text.get_theme_color("font_color") == Ui.MONEY, "Lohn steht nicht in Grün")
	_game.orders.clear()
	check("kein Auftrag für WA 1" in _player.prompt(), "ohne Auftrag: %s" % _player.prompt())
	# Zwei gleiche Paletten, aber nur ein Auftrag dafür: Eine davon zählt.
	jack.load_pallet.free()
	jack.load_pallet = null
	await _leave()
	_put(jack, Vector3(0, 0, 12), 0.0)
	_game.orders.assign([first, second])
	var big: LongJack = _game.add_vehicle(LongJack.new(), Vector3(lane.x, 0, lane.y - jack.load_z - 1.2), 0.0)
	_player.enter(big)
	for i in 2:
		big.grab(Pallet.create(&"zitronen", 1))
		await physics_frames(25)
	check(_player.prompt() == "F  Alle 2 Paletten absetzen   ·   1 davon verladen", "BT: %s" % _player.prompt())
	var money := _game.money
	await _hold([KEY_F], 40)
	check(_game.orders == [first] and _game.money > money, "Der Hinweis verspricht etwas anderes, als passiert")


func test_whole_streak_raises_the_reward() -> void:
	await _start()
	var order := _game.orders[0]
	check(_game.reward_for(order, true) == order.reward, "Zuschlag ohne Serie")
	for i in 3:
		_game.progress.extend_streak()
	check(_game.reward_for(order, true) == roundi(order.reward * 1.2), "3er-Serie bringt nicht 20 %%")
	check(_game.reward_for(order) == order.reward, "Serie gilt auch für das Personal")
	_game.progress.tick(Balance.STREAK_TIME + 1.0)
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
	progress.at_evening = false
	progress.add_xp(progress.xp_needed())
	check(progress.level == 2 and progress.xp == 0, "keine Stufe 2")
	check(_game.buy_upgrade(&"tragen") and is_equal_approx(_player.laden_factor, 1.0 + Balance.LADEN_STEP), "Tragegurt wirkt nicht")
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
	await _start(true)
	_game.progress.owned[&"personal"] = 1
	_game.orders[0].lines = {&"nektarinen": 2, &"aepfel": 2}
	await physics_frames(30)
	var crew: Crew = _game.get_children().filter(func(node: Node) -> bool: return node is Crew)[0]
	var member := crew.members()[0]
	for i in 300:
		if member.order:
			break
		await physics_frames(1)
	check(member.order == _game.orders[0], "Auftrag nicht begonnen")
	# Seit es den Versandstellplatz gibt, stellt das Personal dort ab und nicht mehr am Tor.
	var ramp: Rect2 = Flow.areas[Flow.VERSAND] if Flow.dispatch else Hall.outbound_lane(_game.orders[0].lane)
	var carried := false
	var reached := false
	var kinds := member.order.lines.keys()
	_player.global_position = Vector3(1.0, 0.05, 14.0)
	var pallet: Pallet = null
	var packed: Array[StringName] = []
	for i in 60 * 150:
		await physics_frames(1)
		if crew.finished > 0 or member.order == null:
			break
		pallet = member.picking.pallet if member.picking and is_instance_valid(member.picking.pallet) else pallet
		carried = carried or not member.grip.goods.is_empty()
		reached = reached or ramp.grow(2.0).has_point(Vector2(member.position.x, member.position.z))
		for rack: Rack in _racks():
			var local := rack.to_local(member.position)
			check(absf(local.x) > Rack.LENGTH / 2 or absf(local.z) > 0.55, "läuft bei %.2f durchs Regal" % member.order.work)
		if pallet:
			packed = pallet.crates.duplicate()
			check(not pallet.is_in_group("pallets"), "Palette des Personals zählt zum Bestand")
	check(carried and reached, "trägt nichts zur Rampe")
	# In der Reihenfolge des Wegs, wie sie auf dem Zettel steht.
	check(packed == ([kinds[0], kinds[0], kinds[1], kinds[1]] as Array[StringName]), "Palette falsch gepackt: %s" % [packed])


func test_building_survives_saving() -> void:
	await _start(true)
	_game.lend_forklift()
	check(not _game._keeps_save(), "Test schreibt in den echten Spielstand")
	_game.money = 5000
	_game.buy_upgrade(&"vertraege")
	_game.get_node("Planner").place(&"regal", Vector3(4, 0, 30), 0.0)
	_game.order_goods(&"zitronen")
	var before := _pallets().filter(func(pallet: Pallet) -> bool: return pallet.fresh).size()
	var held := Pallet.create(&"gurken", 3)
	held.fresh = true
	_vehicle("Ameise").grab(held)
	_game._spawn_inbound(&"aepfel", 3)
	_player.carry([&"aepfel"])
	await physics_frames(5)
	_game.orders[0].rush = 80.0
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
	var hurried := other.rush_order()
	check(hurried != null and hurried.rush > 70.0 and hurried.rush <= 80.0, "Eilauftrag nach dem Laden weg")
	check(_racks().size() == 5, "Regale: %d" % _racks().size())
	check(other.stock() == stock, "Bestand %s statt %s" % [other.stock(), stock])
	check(other.orders.size() == data.orders.size(), "Aufträge verloren")
	check(get_tree().get_nodes_in_group("vehicles").size() == 4, "Fahrzeuge verloren")
	check(other.player.carried == [&"aepfel"], "Kiste aus der Hand verloren")
	# Die bestellte, die gelieferte und die auf der Gabel bringen ihre Prämie noch.
	var fresh := _pallets().filter(func(pallet: Pallet) -> bool: return pallet.fresh)
	check(fresh.size() == before + 3, "Prämie nach dem Laden: %d statt %d Paletten" % [fresh.size(), before + 3])
	# Ein Spielstand von früher hat die Angabe nicht.
	for entry: Array in data.pallets + data.vehicles:
		entry.pop_back()
	other.orders.clear()
	other.from_save(data)
	check(other.money == money, "Alter Spielstand lädt nicht")
	other.free()


func test_building_express_gate_uses_the_waiting_truck() -> void:
	await _start()
	var hall := _game.hall
	var spare := hall._spare
	check(spare != null and not spare.is_inside_tree() and hall.trucks.size() == 4, "Es wartet kein Lkw")
	_game.progress.level = 5
	_game.money = 100000
	var old := hall._content
	check(_game.buy_upgrade(&"tor"), "Tor nicht gekauft")
	await _frames(4)
	check(old.visible and not hall._content.visible, "Während des Umbaus fehlt die alte Halle")
	await _frames(40)
	check(hall.trucks.size() == 5 and hall.trucks[4] == spare and spare.is_inside_tree() and hall._spare == null, "Der wartende Lkw kommt nicht")
	check(not is_instance_valid(old) and hall._content.visible and not hall.is_building, "Die neue Halle steht nicht")


func test_building_a_second_site_keeps_the_stars() -> void:
	await _start()
	var progress := _game.progress
	check(not _game.move_on(), "Umzug am ersten Tag")
	progress.level = Progress.MOVE_LEVEL
	progress.site_earned = roundi(Balance.STAR_PRICE * 8.0)
	progress.owned[&"schuhe"] = 3
	progress.goal = 4
	check(_game.move_on(), "Umzug nicht möglich")
	check(progress.stars == 2 and progress.site == 1, "Sterne %d, Standort %d" % [progress.stars, progress.site])
	check(progress.level == Balance.MOVE_START_LEVEL and progress.count(&"schuhe") == 0 and progress.goal == 4, "Neuanfang falsch")
	# Der Rest gilt ohne das, was die Startstufe schon bringt.
	progress.level = 1
	check(is_equal_approx(progress.income_factor(), 1.5), "Sterne erhöhen den Erlös nicht")
	# Mit zwei Sternen kommen eine Arbeitskraft und das Tor mit, der Einkäufer erst mit dreien.
	check(progress.owned == {&"personal": 1, &"tor": 1}, "Gepäck: %s" % progress.owned)
	check(progress.is_unlocked(&"personal") and not progress.is_unlocked(&"schulung"), "Mitgebrachtes lässt sich nicht ausbauen")
	check(Progress.next_luggage(2) == "Ab 3 Sternen kommt der Einkäufer mit", "Nächstes: %s" % Progress.next_luggage(2))
	check(Progress.luggage(18).size() == 5 and Progress.luggage(18).any(func(item: Dictionary) -> bool: return item.id == &"personal" and item.count == 4),
			"Mit 18 Sternen: %s" % Progress.luggage_text(18))
	check(Progress.next_luggage(18) == "" and Progress.luggage(0).is_empty(), "Gepäck hört nicht auf oder beginnt zu früh")
	# Mit zwei Sternen kostet der nächste mehr: 3³ − 2³ = 19-mal der erste.
	progress.site_earned = roundi(Balance.STAR_PRICE * 19.0) - 1000
	check(progress.stars_ahead() == 0 and progress.star_left() == 1000 and progress.star_part() > 0.99, "dritter Stern: %d fehlen" % progress.star_left())
	progress.site_earned = roundi(Balance.STAR_PRICE * 19.0)
	check(progress.stars_ahead() == 1 and progress.star_left() == roundi(37 * Balance.STAR_PRICE) and progress.star_part() < 0.01, "danach fehlen %d" % progress.star_left())
	progress.site_earned = 0
	var copy := Progress.new()
	copy.from_save(progress.to_save())
	check(copy.stars == 2 and copy.site == 1, "Sterne nicht gespeichert")


func test_building_every_site_has_its_own_view() -> void:
	for site in Site.LIST.size():
		Site.current = site
		var view := Landmarks.new()
		add_child(view)
		check(view.get_child_count() > 0 or site == 0, "%s hat keine Kulisse" % Site.title())
		for mover in view._movers:
			mover.node.position.x = Landmarks.REACH - 0.1
		view._process(0.5)
		if view._noise:
			var mover := view._movers[0]
			view._sound(Vector3(5, 2, Hall.NORTH - 20), 0.1)
			check(view._noise.playing == (mover.pause == 0.0), "%s: Geräusch passt nicht zur Pause" % Site.title())
			mover.wait = 0.0
			view._sound(Vector3(5, 2, Hall.NORTH - 20), 0.1)
			var outside := view._noise.volume_db
			check(view._noise.playing and view._noise.global_position.is_finite(), "%s bleibt stumm" % Site.title())
			view._sound(Vector3(5, 2, 0), 0.1)
			check(view._noise.volume_db < outside - 6.0, "%s ist in der Halle so laut wie draußen" % Site.title())
		elif site == 1:
			view._horn_wait = 0.0
			view._sound(Vector3(5, 2, Hall.NORTH - 20), 0.1)
			check(view._horn.playing and view._horn_wait >= Landmarks.HORN_PAUSE.x, "Schiff tutet nicht")
		for mover in view._movers:
			check(mover.node.position.x == -Landmarks.REACH, "%s: Am Ende der Strecke geht es nicht von vorn los" % Site.title())
		# Nichts darf in die Nachbarhallen oder auf die Straße ragen.
		for shown: MeshInstance3D in view.find_children("*", "MeshInstance3D", true, false):
			var south := (shown.global_transform * shown.get_aabb()).end.z
			check(south < -114.0, "%s ragt bis z = %.1f" % [Site.title(), south])
		view.free()
	Site.current = 0


func test_building_rain_comes_and_goes() -> void:
	await _start()
	var weather := _game.weather
	var sun := _game.sun().light_energy
	var fog := _game.environment().fog_light_color
	var sounds: HallSounds = _game.get_node("HallSounds")
	check(weather.rain == 0.0 and not weather._drops.visible and not sounds._rain.playing and not sounds._rain_roof.playing, "Es regnet schon beim Start")
	weather._left = 0.01
	await _frames(int((Weather.GATHER + Weather.SOAK) * 60) + 60)
	check(weather.rain == 1.0 and weather.wet == 1.0, "Schauer: Regen %.2f, Nässe %.2f" % [weather.rain, weather.wet])
	check(weather._drops.visible and sounds._rain.playing and sounds._rain_roof.playing, "Schauer ohne Tropfen oder ohne Rauschen")
	check(_game.sun().light_energy < sun * 0.2, "Die Sonne scheint durch den Regen: %.2f" % _game.sun().light_energy)
	# Halle und Lkw am Tor halten trocken, der Hof dazwischen nicht.
	var roofs: PackedVector4Array = weather._look.get_shader_parameter("roofs")
	var dry := func(at: Vector3) -> bool:
		for i: int in weather._look.get_shader_parameter("roof_count"):
			if at.x > roofs[i].x and at.x < roofs[i].z and at.z > roofs[i].y and at.z < roofs[i].w:
				return true
		return false
	var truck := _game.truck_at(0)
	check(dry.call(_player.global_position), "Es regnet in die Halle")
	check(dry.call(truck.global_position + Vector3(0, 0, -6)), "Es regnet in den Lkw")
	check(not dry.call(Vector3(Hall.WEST - 6, 0, 16)), "Der Hof bleibt trocken")
	weather._left = 0.01
	await _frames(3)
	# Wie wolkig es danach ist, würfelt das Wetter; hier geht es um das Licht bei klarem Himmel.
	weather.cover = 0.0
	await _frames(int(Weather.GATHER * 60) + 60)
	check(weather.rain == 0.0 and weather.wet > 0.5, "Nach dem Schauer ist der Hof sofort trocken: %.2f" % weather.wet)
	check(is_equal_approx(_game.sun().light_energy, sun) and _game.environment().fog_light_color.is_equal_approx(fog), "Das Licht kommt nicht zurück")
	check(not weather._drops.visible and not sounds._rain.playing and not sounds._rain_roof.playing, "Es regnet weiter")


func test_building_rain_pays_more_and_leaves_tracks() -> void:
	await _start()
	var weather := _game.weather
	var order := _game.orders[0]
	var normal := _game.reward_for(order)
	var cards := (_game.get_node("Hud") as Hud)._orders
	await _frames(10)
	check(not cards._bonus.visible, "Zuschlag steht da, obwohl es trocken ist")
	weather._raining = true
	weather._left = 40.0
	weather.rain = 1.0
	weather.wet = 1.0
	await _frames(60)
	check(absi(_game.reward_for(order) - roundi(normal * Weather.PAY)) <= 1, "Zuschlag: %d statt %d" % [_game.reward_for(order), normal])
	check("+25 % · " in cards._rain_text.text and cards._bonus.visible, "Kopf der Liste: %s" % cards._rain_text.text)
	check_fits(cards)
	var steps := _game.receipt_steps(order, 500)
	check("Regen" in " ".join(steps) and steps[0].begins_with("Lohn"), "Abrechnung: %s" % [steps])
	# Vom nassen Hof in die Halle: Räder und Sohlen ziehen eine Spur, die nach ein paar Metern endet.
	var marks: SkidMarks = _game.get_node("SkidMarks")
	var bike := _vehicle("Fahrrad")
	_put(bike, Vector3(Hall.WEST - 5, 0, 16), -PI / 2)
	_player.enter(bike)
	var before := marks.laid
	await _hold([KEY_W], 60)
	while bike.global_position.x < -14.0 and absf(bike.speed) > 0.1:
		await _hold([KEY_W], 10)
	var laid := marks.laid - before
	check(laid > 20 and laid < Weather.WET_WAY / Weather.WET_STEP + 5, "Nasse Reifen: %d Stücke" % laid)
	await _hold([KEY_SPACE], 90)
	_player.leave()
	check(_player.vehicle == null, "Kommt nicht vom Rad")
	await physics_frames(5)
	before = marks.laid
	_player.global_position = Vector3(Hall.WEST - 2, 0.05, 16)
	await physics_frames(3)
	for i in 100:
		_player.global_position.x += 0.1
		await physics_frames(1)
	check(marks.laid - before in range(8, 16), "Nasse Sohlen: %d Abdrücke" % (marks.laid - before))
	weather._left = 0.01
	await _frames(int(Weather.GATHER * 60) + 60)
	check(_game.reward_for(order) == normal and not cards._bonus.visible, "Zuschlag bleibt nach dem Regen")


func test_building_lights_change_at_night() -> void:
	var energy := {}
	for site: int in [0, 3]:
		var game: Game = load("res://scenes/main.tscn").instantiate()
		game._saved = {"progress": {"site": site}}
		add_child(game)
		await physics_frames(3)
		check(Site.current == site, "Falscher Standort: %d" % Site.current)
		var burning := func(light: Light3D) -> bool: return light.visible and light.light_energy > 0.0
		var beams := game.find_children("Headlights*", "SpotLight3D", true, false).filter(burning)
		check(beams.size() > 5 if site == 3 else beams.is_empty(), "Scheinwerfer am Standort %d: %d" % [site, beams.size()])
		var floods := get_tree().get_nodes_in_group("floods").filter(burning).size()
		var lanterns := get_tree().get_nodes_in_group("lanterns").filter(burning).size()
		check(floods >= 4 and lanterns == 4 if site == 3 else floods + lanterns == 0,
				"Außenlicht am Standort %d: %d Strahler, %d Laternen" % [site, floods, lanterns])
		energy[site] = get_tree().get_nodes_in_group("lamps").map(func(lamp: Light3D) -> float: return lamp.light_energy).max()
		if site == 3:
			var truck: Truck = get_tree().get_first_node_in_group("trucks")
			check(not truck._beam.visible, "Licht an, obwohl der Lkw am Tor steht")
			truck._leave()
			await _frames(2)
			check(truck._beam.visible, "Lkw fährt ohne Licht")
		game.free()
		await _frames(2)
	Site.current = 0
	check(energy[3] < energy[0], "Die Halle ist nachts so hell wie tags")


func test_hud_goal_card_leads_through_the_first_order() -> void:
	await _start()
	var status := (_game.get_node("Hud") as Hud)._status
	var order := _game.orders[0]
	order.lines = {&"nektarinen": 10, &"aepfel": 10}
	_game.orders.assign([order])
	var jack := _vehicle("Ameise")
	var steps := []
	status.stepped.connect(func() -> void: steps.append(int(Guide.first_order(_game).x)))
	var row := status._first
	# Geschafftes grün, genau ein Schritt leuchtet, der Rest wartet.
	var see := func(step: int, part: float) -> void:
		status.refresh(0)
		for i in row.glyphs.size():
			var color := Ui.MONEY if i < step else Ui.ACCENT if i == step else Ui.FAINT
			check(row.glyphs[i].color == color, "Schritt %d, Zeichen %d: %s" % [step, i, row.glyphs[i].color])
		for i in row._bars.size():
			check(is_equal_approx(row._bars[i]._target, 1.0 if i < step else part if i == step else 0.0), "Schritt %d, Balken %d: %s" % [step, i, row._bars[i]._target])
	await _frames(3)
	see.call(0, 0.0)
	check(row.is_visible_in_tree() and not status._goal_text.is_visible_in_tree(), "Ablauf fehlt oder Text steht daneben")
	check_fits(status)
	var shop_at := status._shop.global_position
	_player.enter(jack)
	see.call(1, 0.0)
	jack.grab(Pallet.create())
	see.call(2, 0.0)
	for i in 10:
		jack.load_pallet.add_crate(&"aepfel")
	see.call(2, 0.5)
	for i in 10:
		jack.load_pallet.add_crate(&"nektarinen")
	see.call(3, 0.0)
	check(steps == [1, 2, 3], "Rückmeldungen: %s" % [steps])
	_game.progress.goal = 1
	status.refresh(0)
	check(status._goal_text.text == _game.progress.current_goal().text, "nach dem ersten Auftrag: %s" % status._goal_text.text)
	await _frames(3)
	check(not row.visible and status._goal_text.is_visible_in_tree(), "Ablauf bleibt nach dem ersten Auftrag stehen")
	check(status._shop.global_position == shop_at, "Der Laden rückt, wenn das Ziel wechselt")


func test_hands_leftover_crate_finds_its_way_back() -> void:
	await _start()
	var order := _game.orders[0]
	var other := _game.orders[1]
	_game.orders.assign([order, other])
	order.lines = {&"aepfel": 1}
	other.lines = {&"zitronen": 1, &"aepfel": 1}
	for one in _game.orders:
		one.helper = -1
	var jack := _vehicle("Ameise")
	_put(jack, Vector3(6, 0, 4), 0.0)
	jack.grab(Pallet.create(&"aepfel", 1))
	var home: Pallet = _game._add_pallet([&"zitronen", &"zitronen"], Transform3D(Basis.IDENTITY, Vector3(0, 0, 3)))
	_player.global_position = Vector3(0, 0, 4.5)
	_player.rig.yaw = 0.0
	# Was in der Hand liegt, zählt schon: Es bleibt beim größeren Auftrag.
	_player.carry([&"zitronen"])
	await physics_frames(5)
	check(Guide.own_work(_game).order == other and Guide.next_step(_game).sign == &"abstellen" and Guide.next_step(_game).good == &"", "Mit Zitrone in der Hand: %s" % Guide.next_step(_game))
	check(_player.spare_crate() == &"" and not _player.prompt().contains("abstellen"), "Gebrauchte Kiste soll zurück: %s" % _player.prompt())
	# Braucht sie niemand mehr, führt der Wegweiser zurück zur Ware statt aufs Fahrzeug, das man so nicht besteigen kann.
	_game.orders.erase(other)
	await physics_frames(5)
	var step := Guide.next_step(_game)
	check(step.sign == &"abstellen" and step.good == &"zitronen" and step.at == home.global_position, "Übrige Kiste: %s" % step)
	check(_player.prompt().begins_with("E  Zitronen zurücklegen"), "Hinweis: %s" % _player.prompt())
	_tap(KEY_E)
	await physics_frames(5)
	check(_player.carried.is_empty() and home.crates.size() == 3, "Kiste geht nicht zurück")
	check(Guide.next_step(_game).sign == &"bt", "Danach geht es aufs Fahrzeug: %s" % Guide.next_step(_game))


func test_whole_first_crate_picks_the_right_order() -> void:
	await _start()
	var big := _game.orders[0]
	var small := _game.orders[1]
	big.lines = {&"gurken": 3, &"zitronen": 3}
	small.lines = {&"nektarinen": 1}
	_game.orders.assign([big, small])
	var pallet := Pallet.create()
	add_child(pallet)
	check(Order.best_for(_game.orders, pallet) == big, "Leere Palette: nicht der älteste Auftrag")
	pallet.add_crate(&"gurken")
	check(Order.best_for(_game.orders, pallet) == big, "Die erste Gurkenkiste zählt für den Nektarinen-Auftrag")
	# Mit einer falschen Kiste dazu bleibt es der große.
	pallet.add_crate(&"gurken")
	pallet.add_crate(&"nektarinen")
	check(Order.best_for(_game.orders, pallet) == big, "Eine falsche Kiste wirft den Auftrag um")
	pallet.remove_crate(&"gurken")
	pallet.remove_crate(&"gurken")
	check(Order.best_for(_game.orders, pallet) == small, "Der kleine Auftrag wird nicht erkannt")
	pallet.queue_free()


## Voller Wareneingang: „bestellen“ ginge nicht, also erst Platz schaffen und danach zurück zur angefangenen Palette.
func test_whole_guide_makes_room_when_nothing_can_be_delivered() -> void:
	await _start(true)
	_game.lend_forklift()
	var order := _game.orders[0]
	order.lines = {&"nektarinen": 3}
	_game.orders.assign([order])
	for pallet: Pallet in _pallets():
		pallet.fresh = false
		if &"nektarinen" in pallet.crates:
			pallet.queue_free()
	var jack := _vehicle("Ameise")
	jack.grab(Pallet.create())
	await physics_frames(3)
	check(Guide.next_step(_game).get("key") == "Tab", "Ohne Ware wird bestellt: %s" % Guide.next_step(_game))
	_player.rig.toggle_plan()
	await _frames(90)
	var bar := (_game.get_node("Hud") as Hud)._plan
	check(bar.get_global_rect().encloses((bar._goods[&"nektarinen"] as Control).get_global_rect()), "Die Kachel der fehlenden Ware ist nicht zu sehen")
	_player.rig.toggle_plan()
	await _frames(60)
	for slot in _game.free_inbound_slots():
		_game._add_pallet([&"aepfel", &"aepfel", &"aepfel", &"aepfel"], Hall.inbound_place(slot)).fresh = true
	await physics_frames(3)
	var step := Guide.next_step(_game)
	check(step.text == "Wareneingang voll: Gabelstapler holen und einlagern", "Voll: %s" % step)
	var truck := _vehicle("Gabelstapler")
	_player.enter(truck)
	step = Guide.next_step(_game)
	check(step.text == "Palette aufnehmen", "Auf dem Stapler: %s" % step)
	truck.global_position = Vector3(-15, 0, -17.5)
	truck.reset_physics_interpolation()
	await physics_frames(2)
	check(Guide.next_step(_game).at.z > -13.5, "Führt zu einer Palette in der hinteren Reihe, vor der eine andere steht: %s" % Guide.next_step(_game))
	for pallet: Pallet in _pallets():
		pallet.fresh = false
		if Guide._blocks_inbound(pallet):
			pallet.free()
	check(Guide.next_step(_game).text == "Ameise holen", "Danach geht es an der angefangenen Palette weiter: %s" % Guide.next_step(_game))


## Dasselbe, aber die angefangene Palette liegt selbst auf dem einzigen Stapler: erst aufsteigen, dann absetzen, dann zum Fach.
func test_whole_guide_frees_the_only_forklift_for_goods_from_above() -> void:
	await _start(true)
	var order := _game.orders[0]
	order.lines = {&"aepfel": 1, &"nektarinen": 3}
	order.quirks.clear()
	_game.orders.assign([order])
	for pallet: Pallet in _pallets():
		pallet.fresh = false
		if &"nektarinen" in pallet.crates:
			pallet.free()
	var rack: Rack = _racks()[0]
	for index in range(Rack.PER_LEVEL, rack.slots.size()):
		if rack.slots[index] == null:
			var above := _game._add_pallet([&"nektarinen", &"nektarinen", &"nektarinen", &"nektarinen"], rack.slot_transform(index))
			rack.put(above, index)
			above.fresh = false
			break
	var lift := _vehicle("Gabelstapler")
	var begun := Pallet.create(&"aepfel", 1)
	begun.fresh = false
	begun.begun = 0.0
	lift.grab(begun)
	_player.global_position = lift.global_position + Vector3(1.5, 0, 0)
	await physics_frames(3)
	var step := Guide.next_step(_game)
	check(step.sign == &"stapler" and step.at.distance_to(lift.global_position) < 0.1, "Zu Fuß geht es auf den Stapler: %s" % step)
	_player.enter(lift)
	await physics_frames(3)
	step = Guide.next_step(_game)
	check(step.text == "Angefangene Palette hier absetzen" and step.at.y < 0.1, "Der Stapler muss leer werden: %s" % step)
	lift._drop(Transform3D(Basis.IDENTITY, step.at), {})
	await physics_frames(3)
	step = Guide.next_step(_game)
	check(step.text == "Nektarinen herunterholen" and step.at.y > 1.0, "Dann zum Fach: %s" % step)


## Die angefangene Palette wartet auf der Ameise, der einzige Stapler trägt eine leere: die leere absetzen, nicht neu anfangen.
func test_whole_guide_gets_rid_of_an_empty_pallet_on_the_forklift() -> void:
	await _start(true)
	var order := _game.orders[0]
	order.lines = {&"aepfel": 1, &"nektarinen": 3}
	order.quirks.clear()
	_game.orders.assign([order])
	for pallet: Pallet in _pallets():
		pallet.fresh = false
		if &"nektarinen" in pallet.crates:
			pallet.free()
	var rack: Rack = _racks()[0]
	for index in range(Rack.PER_LEVEL, rack.slots.size()):
		if rack.slots[index] == null:
			var above := _game._add_pallet([&"nektarinen", &"nektarinen", &"nektarinen", &"nektarinen"], rack.slot_transform(index))
			rack.put(above, index)
			above.fresh = false
			break
	var begun := Pallet.create(&"aepfel", 1)
	begun.fresh = false
	(get_tree().get_nodes_in_group("vehicles").filter(func(vehicle: Vehicle) -> bool: return vehicle is PalletJack)[0] as Vehicle).grab(begun)
	var lift := _vehicle("Gabelstapler")
	lift.grab(Pallet.create(&"aepfel", 0))
	_player.global_position = lift.global_position + Vector3(1.5, 0, 0)
	await physics_frames(3)
	var step := Guide.next_step(_game)
	check(step.sign == &"stapler", "Zu Fuß geht es auf den Stapler: %s" % step)
	_player.enter(lift)
	await physics_frames(3)
	step = Guide.next_step(_game)
	check(step.text == "Leere Palette hier absetzen" and step.at.y < 0.1, "Der Stapler muss leer werden: %s" % step)
	lift._drop(Transform3D(Basis.IDENTITY, step.at), {})
	await physics_frames(3)
	step = Guide.next_step(_game)
	check(step.text == "Nektarinen herunterholen" and step.at.y > 1.0, "Dann zum Fach: %s" % step)


## Fehlende Ware steht nur oben im Regal: erst zum Stapler, dann zum Fach, am Boden abstellen, zurück zur Ameise.
func test_whole_guide_fetches_goods_from_above_with_the_forklift() -> void:
	await _start(true)
	var order := _game.orders[0]
	order.lines = {&"nektarinen": 3}
	_game.orders.assign([order])
	for pallet: Pallet in _pallets():
		pallet.fresh = false
		if &"nektarinen" in pallet.crates:
			pallet.free()
	var rack: Rack = _racks()[0]
	for index in range(Rack.PER_LEVEL, rack.slots.size()):
		if rack.slots[index] == null:
			var above := _game._add_pallet([&"nektarinen", &"nektarinen", &"nektarinen", &"nektarinen"], rack.slot_transform(index))
			rack.put(above, index)
			above.fresh = false
			break
	var jack := _vehicle("Ameise")
	jack.grab(Pallet.create())
	var lift := _vehicle("Gabelstapler")
	await physics_frames(3)
	var step := Guide.next_step(_game)
	check(step.sign == &"stapler" and step.at.distance_to(lift.global_position) < 0.1, "Zuerst zum Stapler: %s" % step)
	# Auch mit frischer Ware im Wareneingang bleibt er beim Gesuchten (Testversion 4, Startwert 8).
	for slot in _game.free_inbound_slots().slice(0, 4):
		_game._add_pallet([&"aepfel", &"aepfel", &"aepfel", &"aepfel"], Hall.inbound_place(slot)).fresh = true
	await physics_frames(3)
	check(Guide.next_step(_game).good == &"nektarinen", "Lässt sich vom Wareneingang ablenken: %s" % Guide.next_step(_game))
	_player.enter(lift)
	await physics_frames(3)
	step = Guide.next_step(_game)
	check(step.text == "Nektarinen herunterholen" and step.at.y > 1.0, "Dann zum Fach: %s" % step)
	var goods := _game.sources_of(&"nektarinen")[0]
	lift.grab(goods)
	await physics_frames(3)
	step = Guide.next_step(_game)
	check(step.text == "Nektarinen hier abstellen" and step.at.y < 0.1, "Unten abstellen, nicht wieder einlagern: %s" % step)
	_put(lift, step.at + Vector3(0, 0, -lift.load_z), 0.0)
	await physics_frames(3)
	step = Guide.next_step(_game)
	check(step.get("key", "") == "put_down", "Am Platz fehlt die Taste: %s" % step)
	_put(lift, rack.slot_transform(Rack.PER_LEVEL).origin * Vector3(1, 0, 1) + Vector3(0, 0, -lift.load_z), 0.0)
	lift.fork_height = 2.4
	await physics_frames(3)
	check(Guide.next_step(_game).get("key", "") == "" or lift.slot_in_reach().is_empty(), "Am Fach steht die Taste zum Absetzen: %s" % Guide.next_step(_game))
	step = Guide.next_step(_game)
	lift._drop(Transform3D(Basis.IDENTITY, step.at), {})
	await physics_frames(3)
	step = Guide.next_step(_game)
	check(step.good == &"nektarinen" and step.at.y < 0.6, "Verliert die Ware aus den Augen: %s" % step)
	_player.leave()
	await physics_frames(3)
	step = Guide.next_step(_game)
	check(step.good == &"nektarinen" and step.note == "3×" and step.at.y < 0.6, "Danach packen: %s" % step)


## Alle Regale voll und Ware auf der Gabel: Der Wegweiser sagt absetzen, statt zu schweigen.
func test_whole_guide_speaks_up_when_all_racks_are_full() -> void:
	await _start(true)
	for rack: Store in get_tree().get_nodes_in_group("stores"):
		for index in rack.slots.size():
			if rack.slots[index] == null:
				rack.put(_game._add_pallet([&"aepfel", &"aepfel"], rack.slot_transform(index)), index)
	var jack := _vehicle("Ameise")
	_player.enter(jack)
	var fresh := Pallet.create(&"gurken", 28)
	jack.grab(fresh)
	fresh.fresh = true
	await physics_frames(3)
	var step := Guide.next_step(_game)
	check(step.get("key", "") == "put_down" and step.text == "Kein Fach frei: hier zur Seite stellen", "Voll beladen, voll belegt: %s" % step)
	var down := jack.global_transform
	down.origin += Vector3(0, 0, -2)
	jack._drop(down, {})
	await physics_frames(3)
	check(fresh.brings_bonus() and Guide.next_step(_game).get("text", "") != "Palette aufnehmen", "Abgesetzt, gleich wieder aufnehmen: %s" % Guide.next_step(_game))


## Zu enge Gasse: ein Hinweis in der Planung, gebaut werden darf trotzdem. Eine freie Längsseite reicht.
func test_plan_warns_of_tight_aisles() -> void:
	await _start(true)
	_game.money = 100000
	var planner: Planner = _game.get_node("Planner")
	for rack: Rack in _racks():
		rack.free()
	await physics_frames(2)
	var first := Vector3(-8, 0, 1)
	check(planner.place(&"regal", first, 0.0), "Erstes Regal geht nicht")
	check(planner.tight_for(&"regal", first + Vector3(0, 0, 1.2), 0.0) == &"", "Rücken an Rücken ist nicht eng")
	check(planner.place(&"regal", first + Vector3(0, 0, 1.2), 0.0), "Zweites Regal geht nicht")
	# Zwischen zwei Regalreihen passen vier Ameisen nebeneinander.
	check(is_equal_approx(Areas.AISLE_GAP, 4.8), "Gang ist %.2f m breit" % Areas.AISLE_GAP)
	check(planner.tight_for(&"regal", first + Vector3(0, 0, 1.2 + 1.1 + Areas.AISLE_GAP + 0.1), 0.0) == &"", "Vier Ameisen breit ist breit genug")
	var close := first + Vector3(0, 0, 1.2 + 1.1 + 3.6)
	check(planner.tight_for(&"regal", close, 0.0) == &"regal", "3,6 m sind zu eng für den Nachbarn")
	check(planner.tight_for(&"boden", first + Vector3(6, 0, 0), 0.0) == &"", "Daneben stört nichts")
	# Am Zeiger stehen höchstens zwei Zeilen, die Warnung oben.
	planner._advise("+9 Plätze", &"regal", close, 0.0)
	check(planner._note.text == "Zu eng für den Gabelstapler\n+9 Plätze", "Warnung: %s" % planner._note.text)
	planner._advise("+9 Plätze", &"regal", first + Vector3(6, 0, 0), 0.0)
	check(planner._note.text == "+9 Plätze\nZiehen baut eine Reihe", "Erster Bau: %s" % planner._note.text)
	_game.progress.learned[&"reihe"] = 0.0
	planner._advise("+9 Plätze", &"regal", first + Vector3(6, 0, 0), 0.0)
	check(planner._note.text == "+9 Plätze", "Ein Regal allein ist keine Reihe: %s" % planner._note.text)
	planner._advise("+9 Plätze", &"regal", first + Vector3(Planner.ROW_STEP, 0, 0), 0.0)
	check(planner._note.text == "+9 Plätze\nReihe 2 von 4", "Zweites Regal: %s" % planner._note.text)
	check(planner.place(&"regal", close, 0.0), "Bauen muss erlaubt bleiben")


## Voller Wareneingang: Nach ein paar Paletten am Stück geht es zurück zum eigenen Auftrag, nach dem Packen darf wieder eingelagert werden.
func test_whole_guide_returns_to_the_order_after_storing() -> void:
	await _start(true)
	for slot in _game.free_inbound_slots():
		_game._add_pallet([&"aepfel", &"aepfel", &"aepfel", &"aepfel"], Hall.inbound_place(slot)).fresh = true
	_player.enter(_vehicle("Ameise"))
	await physics_frames(3)
	check(Guide.next_step(_game).text == "Palette aufnehmen", "Zuerst wird eingelagert: %s" % Guide.next_step(_game))
	for i in Balance.STORE_ON_JACK:
		var stored := Pallet.create(&"gurken", 4)
		_game.add_child(stored)
		_game._reward_storing(stored)
		stored.free()
	check(Guide.next_step(_game).text == "Leere Palette aufnehmen", "Zurück zum Auftrag: %s" % Guide.next_step(_game))
	var packing := Pallet.create()
	_game.add_child(packing)
	_player.packed.emit(packing)
	check(Guide.next_step(_game).text == "Palette aufnehmen", "Danach geht es wieder ans Einlagern: %s" % Guide.next_step(_game))


## Räumt das Personal unterwegs einen Platz frei oder kommt ein Lkw, bleibt es bei dem, wohin man schon fährt.
func test_whole_guide_keeps_its_mind_on_the_way() -> void:
	await _start(true)
	var there: Array[Pallet] = []
	for slot in _game.free_inbound_slots():
		var pallet := _game._add_pallet([&"aepfel", &"aepfel", &"aepfel", &"aepfel"], Hall.inbound_place(slot))
		pallet.fresh = true
		there.append(pallet)
	_player.enter(_vehicle("Ameise"))
	await physics_frames(3)
	check(Guide.next_step(_game).text == "Palette aufnehmen", "Zuerst wird eingelagert: %s" % Guide.next_step(_game))
	var last := there[-1].global_position
	there[-1].global_position += Vector3(0, 0, 30)
	await physics_frames(2)
	check(not _game.free_inbound_slots().is_empty(), "Kein Platz frei geworden")
	check(Guide.next_step(_game).text == "Palette aufnehmen", "Umentschieden, weil ein Platz frei wurde: %s" % Guide.next_step(_game))
	# Neu aufgestiegen, neue Fahrt: Jetzt ist Platz, also erst packen. Eine Lieferung ändert daran nichts.
	_player.leave()
	Guide.next_step(_game)
	_player.enter(_vehicle("Ameise"))
	check(Guide.next_step(_game).text == "Leere Palette aufnehmen", "Platz ist da, trotzdem: %s" % Guide.next_step(_game))
	there[-1].global_position = last
	await physics_frames(2)
	check(Guide.next_step(_game).text == "Leere Palette aufnehmen", "Umentschieden, weil ein Lkw kam: %s" % Guide.next_step(_game))


## Sind die Fächer voll, kauft der Einkäufer nur noch, was ein Auftrag braucht.
func test_whole_restock_fits_the_free_shelves() -> void:
	await _start(true)
	_game.money = 1000000
	_game.orders.clear()
	for rack: Store in get_tree().get_nodes_in_group("stores"):
		for index in rack.slots.size():
			if rack.slots[index] == null:
				rack.put(_game._add_pallet([&"aepfel"], rack.slot_transform(index)), index)
	await physics_frames(2)
	check(_game.shelf_room(&"regal") <= 0, "Noch %d Fächer frei" % _game.shelf_room(&"regal"))
	_game._restock({})
	check(_game._reserved.is_empty(), "Kauft Vorrat ohne freies Fach: %s" % [_game._reserved.values()])
	var order := Order.new()
	order.lines = {&"gurken": 8}
	_game.orders.append(order)
	_game._restock({})
	check(&"gurken" in _game._reserved.values(), "Kauft nicht, was ein Auftrag braucht")


## Der Nachschub nimmt sich nie den letzten Platz: Bestellen von Hand muss immer gehen.
func test_whole_restock_leaves_room_for_orders_by_hand() -> void:
	await _start(true)
	_game.money = 1000000
	_game.orders.clear()
	for i in 12:
		_game._restock({})
	check(_game.free_inbound_slots().size() >= Balance.INBOUND_SPARE, "Nur noch %d Plätze frei" % _game.free_inbound_slots().size())
	check(_game.order_goods(&"aepfel"), "Von Hand geht keine Bestellung mehr")


func test_whole_guide_leads_through_an_order() -> void:
	await _start()
	var order := _game.orders[0]
	order.lines = {&"aepfel": 3}
	_game.orders.assign([order])
	var jack := _vehicle("Ameise")
	check(Guide.next_step(_game).text == "Ameise holen", "Anfang: %s" % Guide.next_step(_game))
	_player.enter(jack)
	check(Guide.next_step(_game).at == Hall.EMPTY_STACK, "führt nicht zu den leeren Paletten")
	jack.grab(Pallet.create())
	check(Guide.next_step(_game).text == "3× Äpfel holen", "Ware: %s" % Guide.next_step(_game))
	var waypoint: Waypoint = (_game.get_node("Hud") as Hud)._waypoint
	waypoint.show_step(Guide.next_step(_game))
	check(waypoint.color == Goods.mark(&"aepfel") and waypoint._picture.visible and waypoint._text.text == "3×", "Wegweiser zeigt die Ware nicht: %s" % waypoint._text.text)
	waypoint.show_step(Guide.next_step(_game), true)
	check(waypoint._text.text == "3× Äpfel holen", "F1 nennt den Schritt nicht")
	_put(jack, Guide.next_step(_game).at + Vector3(0, 0, Guide.GET_OFF - 1.0), 0.0)
	await physics_frames(2)
	check(Guide.next_step(_game).get("key") == "E", "Vor der Ware fehlt die Taste zum Absteigen")
	_put(jack, Guide.next_step(_game).at + Vector3(0, 0, Guide.GET_OFF + 2.0), 0.0)
	await physics_frames(2)
	check(not Guide.next_step(_game).has("key"), "Absteigen schon weit vor der Ware")
	waypoint.show_step(Guide._step("Zum Tor", Vector3.ZERO, 1.0))
	check(waypoint.color == Ui.ACCENT and not waypoint._picture.visible and waypoint._text.text == "Zum Tor", "Wegweiser behält die Ware")
	_player.leave()
	_player.carry([&"aepfel", &"aepfel", &"aepfel"])
	check(Guide.next_step(_game).text == "Kisten auf die Ameise stellen", "Hände voll: %s" % Guide.next_step(_game))
	_player.carry([])
	for i in 3:
		jack.load_pallet.add_crate(&"aepfel")
	check(Guide.next_step(_game).text.begins_with("Fertig gepackt"), "Fertig: %s" % Guide.next_step(_game))
	_player.enter(jack)
	check(Guide.next_step(_game).text == "Auftrag #%d zu WA %d" % [order.number, order.lane + 1], "Tor: %s" % Guide.next_step(_game))
	order.helper = 0
	check(Guide.next_step(_game).is_empty(), "führt zu einem Auftrag des Personals")


func test_hud_idle_drop_steps_back() -> void:
	await _start()
	var hud: Hud = _game.get_node("Hud")
	var order := _game.orders[0]
	order.lines = {&"aepfel": 3}
	_game.orders.assign([order])
	var jack := _vehicle("Ameise")
	_put(jack, Vector3(0, 0, 4), 0.0)
	_player.enter(jack)
	jack.grab(Pallet.create())
	await physics_frames(30)
	check(_player.prompt() == Player.IDLE_DROP and hud._prompt.visible, "Absetzen fehlt im Stand: %s" % _player.prompt())
	check(not hud._prompt_key.strong, "Absetzen drängt sich auf")
	_send_keys([KEY_W], true)
	await physics_frames(60)
	check(absf(jack.speed) > Hud.STANDING and not hud._prompt.visible, "Absetzen steht beim Fahren im Bild")
	_send_keys([KEY_W], false)
	hud._show_prompt("F  Verladen   ·   +5 €")
	check(hud._prompt_key.strong, "Verladen leuchtet nicht")
	# Vor der Ware ist Absteigen dran, nicht Absetzen.
	jack.speed = 0.0
	var ware: Vector3 = Guide.next_step(_game).at
	_put(jack, ware + Vector3(0, 0, Guide.GET_OFF - 1.0), 0.0)
	await physics_frames(30)
	check(hud._waypoint._key.is_visible_in_tree() and not hud._prompt.visible, "Zwei Tasten auf einmal: %s" % _player.prompt())


func test_hud_waypoint_covers_nothing() -> void:
	await _start()
	var hud: Hud = _game.get_node("Hud")
	var way := hud._waypoint
	var met := 0
	for title: String in ["Ameise", "Fahrrad", "Gabelstapler"]:
		var vehicle := _vehicle(title)
		_put(vehicle, Vector3(0, 0, 4), 0.0)
		_player.enter(vehicle)
		_player.rig.zoom_target = 0.0
		await physics_frames(60)
		for turn in 48:
			_player.rig.yaw = turn % 24 * TAU / 24.0
			_player.rig.pitch = -0.5 if turn < 24 else 0.0
			await physics_frames(3)
			var camera := get_viewport().get_camera_3d()
			# Alle paar Blicke liegt das Ziel genau hinter einem Zettel.
			var panel: Node3D = vehicle.panels.keys()[turn % vehicle.panels.size()]
			way.show_step(Guide._step("Leere Palette aufnehmen", camera.global_position + (panel.global_position - camera.global_position) * 12.0 - Vector3.UP * Waypoint.LIFT, 1.0))
			way.tick(1.0, _player, true, [hud._status, hud._orders, hud._gauge])
			var spot := way._sign.get_rect()
			check(way.get_rect().encloses(spot), "Wegweiser ragt bei %d aus dem Bild: %s" % [turn, spot])
			for other: Control in [hud._status, hud._orders, hud._gauge]:
				check(not other.visible or not other.get_rect().intersects(spot), "Wegweiser überdeckt %s bei %d" % [other, turn])
			for box in vehicle.panel_rects(camera):
				met += int(way.get_rect().intersects(box))
				check(not box.grow(-6).intersects(spot), "%s: Wegweiser überdeckt Zettel oder Bildschirm bei %d" % [title, turn])
		_leave()
		_put(vehicle, Vector3(20, 0, -5), 0.0)
		vehicle.position.y = 50.0
	check(met > 20, "Zettel kaum im Bild: %d" % met)


func test_hall_roof_shows_its_name() -> void:
	await _start()
	var hall := _game.hall
	var names := hall.find_children("RoofName*", "Label3D", true, false)
	check(names.size() == 2, "Schriftzug auf dem Dach: %d Teile" % names.size())
	for label: Label3D in names:
		var size := label.get_aabb().size
		check(absf(label.position.x) + size.x / 2 < Hall.HALF - 0.5 and absf(label.position.x) - size.x / 2 > 0.6, "%s ragt über Rand oder Laufsteg: %.1f" % [label.text, size.x])
	var fields := hall._solar_fields()
	check(fields.size() >= Hall.SOLAR_STEPS, "Zu wenig Platz für Solar: %d" % fields.size())
	for at in fields:
		check(absf(at.z - Hall.ROOF_NAME_Z) > 3.5, "Solarmodul auf dem Namen bei %s" % at)


func test_hall_rack_plates_stay_below_the_pallets() -> void:
	await _start(true)
	var rack: Rack = _racks()[0]
	check(Rack.PLATE_Y + 0.11 < Rack.LEVELS[1], "Das Nummernschild steht hinter den Paletten")
	var plates := rack.get_children().filter(func(node: Node) -> bool: return node is Label3D and node.text.begins_with("09-"))
	check(plates.size() == 2, "Schilder: %d" % plates.size())
	for plate: Label3D in plates:
		plate.text = "09-888"
		# Zwischen dem gelben Streifen und dem Strichcode ist ein halber Meter frei.
		check(plate.get_aabb().size.x < 0.5, "Nummer ist %.2f m breit" % plate.get_aabb().size.x)


func test_hall_floor_is_coated_where_goods_stand() -> void:
	await _start()
	var look := Hall._floor_look
	var fields: Array = look.get_shader_parameter("outbound")
	check(fields.size() == 3 and fields[2] == Vector4.ZERO, "Vor dem Express-Tor liegt Farbe, obwohl es fehlt: %s" % [fields])
	check(is_equal_approx(fields[0].y, Areas.OUTBOUND_GATES[0]) and is_equal_approx(fields[1].y, Areas.OUTBOUND_GATES[1]), "Farbe neben den Toren: %s" % [fields])
	_game.progress.owned[&"tor"] = 1
	_game.progress.changed.emit()
	for i in 600:
		await _frames(1)
		fields = look.get_shader_parameter("outbound")
		if fields[2] != Vector4.ZERO:
			break
	check(is_equal_approx(fields[2].y, Areas.EXPRESS_GATE), "Das gekaufte Express-Tor bekommt keine Farbe")


func test_hall_lamps_stop_glaring_without_the_roof() -> void:
	await _start()
	# Direkt nach dem Start ist das Dach zum Vorwärmen kurz halb durchsichtig.
	await _frames(60)
	var lamps := _game.hall._lamps
	check(not lamps.is_empty() and is_equal_approx(lamps[0].light_specular, 1.0), "Zu Fuß spiegeln die Leuchten nicht")
	_player.rig.toggle_plan()
	await _frames(120)
	check(lamps.all(func(lamp: Light3D) -> bool: return lamp.light_specular < 0.2), "Von oben blenden die Leuchten")
	# Nach einem Ausbau in der Planung sind die neuen Leuchten genauso ruhig.
	_game.hall.open_zone(&"gang_2")
	await _game.hall.rebuild()
	await _frames(5)
	check(_game.hall._lamps.all(func(lamp: Light3D) -> bool: return lamp.light_specular < 0.2), "Neue Leuchten blenden von oben")
	_player.rig.toggle_plan()
	await _frames(120)
	check(is_equal_approx(_game.hall._lamps[0].light_specular, 1.0), "Zurück im Lager fehlt der Glanz")


func test_hall_office_fits_beside_the_gates() -> void:
	await _start()
	var hall := _game.hall
	var desk := (hall.find_child("Office", true, false) as MeshInstance3D).get_aabb()
	check(desk.end.x < -Hall.DRIVE_GATE_WIDTH / 2 - 0.3, "Leitstand steht im Fahrtor: x bis %.1f" % desk.end.x)
	check(desk.position.x > Hall.INBOUND_GATES[1] + 1.8, "Leitstand steht vor dem Wareneingang: x ab %.1f" % desk.position.x)


func test_hall_desk_screens_show_the_real_figures() -> void:
	await _start()
	var screens := _game.find_child("DeskScreens", true, false) as DeskScreens
	while _game.orders.size() < 3:
		_game._new_order()
	_game.report.note(1234)
	_game.orders[0].helper = 0
	_game.orders[0].work = 0.5
	_game.orders[2].rush = 30.0
	screens.refresh()
	var texts: Array = screens.find_children("*", "Label3D", true, false).map(func(label: Label3D) -> String: return label.text)
	check(Ui.euro(_game.report.per_minute()) in texts, "Verdienst fehlt: %s" % [texts])
	check(str(_game.orders.size()) in texts, "Zahl der Aufträge fehlt: %s" % [texts])
	var listed := DeskScreens.listed(_game.orders, _game.orders[1])
	check(listed.size() == _game.orders.size() and listed[0] == _game.orders[2] and listed[1] == _game.orders[1],
			"Reihenfolge: %s" % [listed.map(func(order: Order) -> int: return order.number)])
	check(listed[-1] == _game.orders[0], "Auftrag des Personals steht nicht hinten")
	check(is_equal_approx(DeskScreens.done_part(_game.orders[0], {}), 0.5), "Personal: %.2f" % DeskScreens.done_part(_game.orders[0], {}))
	check(is_equal_approx(DeskScreens.done_part(_game.orders[1], _game.orders[1].lines), 1.0), "gepackter Auftrag ist nicht voll")
	check(DeskScreens.done_part(_game.orders[1], {}) == 0.0, "leerer Auftrag ist nicht leer")
	# Auch große Beträge bleiben auf dem Bildschirm und neben dem Balken.
	for order in _game.orders:
		order.number = 9999
		order.reward = 987654321
	_game.report.note(2000000000)
	screens.refresh()
	for label: Label3D in screens.find_children("*", "Label3D", true, false):
		if not label.is_visible_in_tree() or label.text.is_empty():
			continue
		var box := label.get_aabb()
		var from := label.position.x + box.position.x
		check(from > -0.38 and from + box.size.x < 0.38, "'%s' ragt über den Bildschirm: %.2f bis %.2f" % [label.text, from, from + box.size.x])
	for row in screens._rows:
		var pay: Label3D = row.pay
		if (row.node as Node3D).visible:
			check(pay.position.x + pay.get_aabb().position.x > -0.09 + DeskScreens.TRACK, "Betrag '%s' liegt auf dem Balken" % pay.text)
			var number: Label3D = row.number
			check(number.position.x + number.get_aabb().end.x < (row.lane as Label3D).position.x, "Nummer stößt an das Tor")


func test_hall_desk_call_brings_a_better_order() -> void:
	await _start()
	var before := _game.orders.size()
	_player.global_position = Hall.from_docks(Vector3(Hall.OFFICE_X - 0.7, 0.05, Hall.FRONT + 1.6))
	_player.rig.yaw = PI / 2
	_player.rig.pitch = -0.2
	await physics_frames(3)
	check(_player.at_desk(), "Am Tisch wird der Leitstand nicht erkannt")
	_game.progress.stats[&"shipped"] = 0
	await _tap(KEY_E)
	check(_game.orders.size() == before, "Anruf geht schon vor dem ersten Verladen")
	check(not _player.prompt().begins_with("E "), "Hinweis verspricht einen Anruf: %s" % _player.prompt())
	_game.progress.stats[&"shipped"] = 5
	check(_player.prompt().begins_with("E  Kunden anrufen"), "Hinweis: %s" % _player.prompt())
	await _tap(KEY_E)
	check(_game.orders.size() == before + 1, "Kein neuer Auftrag: %d" % _game.orders.size())
	var order: Order = _game.orders[-1]
	var plain := Balance.ORDER_FEE + Balance.KIND_FEE * order.lines.size() + Balance.FEE_GROWTH * mini(order.number - 1, Balance.GROWTH_ORDERS)
	for good: StringName in order.lines:
		plain += roundi(order.lines[good] * Goods.CATALOG[good].sell)
	if order.is_express():
		plain = roundi(plain * Order.EXPRESS)
	check(order.reward == roundi(plain * Game.CALL_FACTOR), "Lohn %d statt %d" % [order.reward, roundi(plain * Game.CALL_FACTOR)])
	# Danach ist die Leitung besetzt, auch nach dem Laden.
	check(_player.prompt().begins_with("Leitung besetzt"), "Hinweis: %s" % _player.prompt())
	await _tap(KEY_E)
	check(_game.orders.size() == before + 1, "Zweiter Anruf trotz besetzter Leitung")
	check(_game.to_save().call_left > Game.CALL_PAUSE - 5.0, "Pause fehlt im Spielstand")
	# Die Liste lässt sich nur um einen Platz überziehen.
	_game.call_left = 0.0
	while _game.orders.size() < _game.progress.max_orders():
		_game._new_order()
	check(_game.call_customer(), "Bei voller Liste geht kein Anruf")
	_game.call_left = 0.0
	check(not _game.call_customer() and _game.orders.size() == _game.progress.max_orders() + 1, "Liste läuft über: %d" % _game.orders.size())
	# Vom Tisch abgewandt oder weiter weg gilt die Taste wieder anderem.
	_player.rig.yaw = PI
	check(not _player.at_desk(), "Leitstand reagiert im Rücken")
	_player.rig.yaw = PI / 2
	_player.global_position.x = Hall.WEST + 4.0
	check(not _player.at_desk(), "Leitstand reagiert aus der Ferne")


func test_hall_desk_call_asks_for_goods_in_stock() -> void:
	await _start()
	_game.progress.stats[&"shipped"] = 5
	var fits := 0
	for i in 12:
		_game.orders.clear()
		_game.call_left = 0.0
		_game._order_count = 40
		check(_game.call_customer(), "Anruf %d geht nicht" % i)
		var there := _game.stock()
		var order: Order = _game.orders[-1]
		if order.lines.keys().all(func(good: StringName) -> bool: return there.get(good, 0) >= order.lines[good]):
			fits += 1
	check(fits >= 10, "Nur %d von 12 Aufträgen sind auf Lager: %s" % [fits, _game.stock()])


func test_hall_floor_mirrors_no_sun_through_the_roof() -> void:
	await _start()
	var sun: Light3D = _game.get_node("Sun")
	_player.global_position = Vector3(4, 0, 4)
	await _frames(10)
	check(sun.light_specular < 0.01, "Sonnenfleck unter dem Dach: %.2f" % sun.light_specular)
	_player.global_position = Vector3(Hall.WEST - 10.0, 0, 16)
	await _frames(10)
	check(sun.light_specular > 0.8, "auf dem Hof glänzt die Sonne nicht: %.2f" % sun.light_specular)


func test_hall_full_truck_pays_a_bonus() -> void:
	await _start()
	var truck := _game.hall.trucks[2]
	var light: DockLight = _game.hall.get_children().filter(func(node: Node) -> bool: return node is DockLight and node._truck == truck)[0]
	await _frames(2)
	check(light.is_green() and light.filled() == 0, "leerer Lkw: Ampel falsch")
	_game._lane_pay[0] = 1000
	var money := _game.money
	var earned: int = _game.progress.stats[&"earned"]
	for i in Truck.CAPACITY:
		check(_game.money == money, "Prämie schon nach %d Paletten" % i)
		var pallet := Pallet.create()
		_game.add_child(pallet)
		pallet.global_position = Vector3(truck.global_position.x, 0, -14)
		_game.send_off(pallet, 0)
	check(_game.money == money + 100 and _game.progress.stats[&"earned"] == earned + 100, "Prämie falsch: %d" % (_game.money - money))
	check(not light.is_green() and light.filled() == Truck.CAPACITY, "voller Lkw: Ampel noch grün")
	truck.loads = 0
	truck.loads = Truck.CAPACITY
	_game._pay_full_truck(0)
	check(_game.money == money + 100, "Prämie zweimal bezahlt")


func test_delivery_truck_load_survives_the_save() -> void:
	await _start()
	for i in 4:
		var pallet := _game._add_pallet([&"aepfel", &"gurken"], Transform3D(Basis.IDENTITY, Vector3(_game.truck_at(0).global_position.x, 0, -14)))
		pallet.remove_from_group("pallets")
		_game.send_off(pallet, 0)
	_game._lane_pay[0] = 800
	_game._lane_own[0] = true
	# Am zweiten Tor ist der Lkw voll, eine Palette wartet schon auf den nächsten.
	_game.truck_at(1).loads = Truck.CAPACITY
	_game.send_off(_game._add_pallet([&"zitronen"], Transform3D(Basis.IDENTITY, Vector3(_game.truck_at(1).global_position.x, 0, -14))), 1)
	var data: Dictionary = bytes_to_var(var_to_bytes(_game.to_save()))
	_game.free()
	for old in [false, true]:
		if old:
			data.erase("trucks")
		_game = load("res://scenes/main.tscn").instantiate()
		_game._saved = data
		add_child(_game)
		await physics_frames(5)
		var first := _game.truck_at(0)
		check(first.loads == (0 if old else 4) and _game._lane_pay[0] == (0 if old else 800), "Ladung nach dem Laden: %d" % first.loads)
		if not old:
			check(first.freight()[3].crates == [&"aepfel", &"gurken"] and first.freight()[3].position.z < -8.0, "Palette steht nicht im Lkw")
			check(first.freight().all(func(pallet: Pallet) -> bool: return not pallet.is_in_group("pallets")), "Ladung zählt als Bestand")
			check(_game.truck_at(1).loads == 1, "wartende Palette fehlt: %d" % _game.truck_at(1).loads)
			_game.free()


func test_save_written_aside_is_whole_and_from_one_moment() -> void:
	await _start()
	var path := "user://test_nebenher.dat"
	var before := _game.to_save()
	_game._save_aside(before, path)
	# Das Spiel läuft weiter, während geschrieben wird; ein zweiter Auftrag wartet auf den ersten.
	_game.money += 5000
	before.pallets.clear()
	before.floors[0][1].clear()
	_game._finish_saving()
	var first: Dictionary = FileAccess.open(path, FileAccess.READ).get_var()
	check(first.money == _game.money - 5000 and not first.pallets.is_empty() and first.floors[0][1].size() > 0, "Spielstand mischt zwei Augenblicke")
	for i in 5:
		_game.money += 1
		_game._save_aside(_game.to_save(), path)
	_game._finish_saving()
	var last: Dictionary = FileAccess.open(path, FileAccess.READ).get_var()
	check(last.money == _game.money, "der letzte Stand fehlt")
	check(last.keys() == first.keys() and last.version == Game.SAVE_VERSION, "Spielstand unvollständig")
	check(not FileAccess.file_exists(path + ".neu"), "angefangene Datei bleibt liegen")
	DirAccess.remove_absolute(path)


func test_plan_gates_promise_the_truck_bonus() -> void:
	await _start(true)
	var truck := _game.truck_at(0)
	await _frames(20)
	truck.loads = 4
	_game._lane_pay[0] = 900
	await _frames(20)
	_tap(KEY_TAB)
	await _frames(120)
	check(_game.marks._signs[0].text.ends_with("+90 €") and &"verladen" in _icons(_game.marks._signs[0]), _game.marks._signs[0].text)
	_tap(KEY_F1)
	await _frames(30)
	check(_game.marks._signs[0].text.ends_with("Lkw voll: +90 €"), _game.marks._signs[0].text)
	truck.loads = Truck.CAPACITY
	truck._leave()
	await _frames(30)
	check(_game.marks._signs[0].text.ends_with("Lkw unterwegs"), _game.marks._signs[0].text)
	check(PlanMarks.load_colors(truck)[0] == Rack.FREE, "Ladung angezeigt, obwohl kein Lkw da ist")


func test_hall_truck_leaves_full_and_comes_back() -> void:
	await _start()
	var truck := _game.hall.trucks[2]
	var home := truck.global_position
	for i in Truck.CAPACITY + 1:
		var pallet := Pallet.create()
		_game.add_child(pallet)
		pallet.global_position = Vector3(home.x, 0, -14)
		_game.send_off(pallet, 0)
	check(truck.loads == Truck.CAPACITY, "geladen: %d" % truck.loads)
	var last := truck.global_position
	var jump := 0.0
	var turn := 0.0
	var facing := truck.global_basis.z
	var hits := {}
	var ticks := 0
	var left := false
	while ticks < 60 * 200 and not (left and truck.is_docked()):
		var before := truck.state
		await physics_frames(1)
		ticks += 1
		left = left or not truck.is_docked()
		if before == truck.state or truck.state == Truck.State.REVERSING:
			jump = maxf(jump, truck.global_position.distance_to(last))
			turn = maxf(turn, rad_to_deg(truck.global_basis.z.angle_to(facing)))
		last = truck.global_position
		facing = truck.global_basis.z
		for z: float in [0.5, -8.0, -15.5]:
			var spot := truck.to_global(Vector3(0, 0, z))
			if not truck.is_docked() and spot.x > Hall.WEST + 1.0 and Hall.room_rect().has_point(Vector2(spot.x, spot.z)):
				hits["Halle"] = spot
			for other in _game.hall.trucks:
				if other != truck and absf(spot.z - other.global_position.z) < 2.9 and spot.x < Hall.WEST and spot.x > Hall.WEST - 17.5:
					hits["Lkw"] = spot
	print("Lkw: Runde %.0f s, Sprung %.2f m, Drehung %.2f Grad" % [ticks / 60.0, jump, turn])
	check(left and truck.is_docked(), "nicht zurück nach %d s, Zustand %s" % [ticks / 60, truck.state])
	check(truck.global_position.is_equal_approx(home), "steht schief: %s" % truck.global_position)
	check(jump < 0.3, "springt um %.2f m" % jump)
	check(turn < 2.0, "dreht ruckartig um %.1f Grad" % turn)
	check(hits.is_empty(), "fährt durch: %s" % hits)
	await physics_frames(5)
	check(truck.loads == 1, "die wartende Palette ist nicht drin: %d" % truck.loads)


func test_hall_extension_keeps_the_trucks() -> void:
	await _start()
	var before := _game.hall.trucks.duplicate()
	_game.hall.open_zone(&"gang_2")
	await physics_frames(3)
	check(_game.hall.trucks == before and before.size() == 4, "Lkw nach dem Ausbau: %d" % _game.hall.trucks.size())
	check(before.all(func(truck: Variant) -> bool: return is_instance_valid(truck)), "Lkw beim Ausbau gelöscht")


func test_hall_truck_waits_for_people_in_the_way() -> void:
	await _start()
	var truck := _game.hall.trucks[2]
	truck.loads = Truck.CAPACITY
	truck._leave()
	var ahead := truck.global_position + Vector3(-Truck.LENGTH - 4.0, 0, 0)
	_player.global_position = ahead
	await physics_frames(240)
	check(truck.global_position.x > ahead.x + Truck.LENGTH, "fährt den Spieler um: %s" % truck.global_position)
	check(truck._speed < 0.01, "rollt mit %.2f m/s weiter" % truck._speed)
	_player.global_position = Vector3(0, 0, 0)
	await physics_frames(240)
	check(truck.global_position.x < ahead.x + Truck.LENGTH, "fährt nicht weiter: %s" % truck.global_position)
	check(not truck.is_docked(), "ist nicht losgefahren")


func test_hall_truck_stops_from_full_speed() -> void:
	await _start()
	var truck := _game.hall.trucks[2]
	truck.loads = Truck.CAPACITY
	truck._leave()
	var ticks := 0
	var cab := truck._tractor_unit
	var ahead := func() -> Vector3: return cab.to_global(Vector3(0, 0, -3.6 - 17.0))
	# Der Mensch steht wirklich auf der Strecke und nicht hinter der nächsten Kurve.
	var on_way := func() -> bool: return truck._way.get_closest_point(ahead.call()).distance_to(ahead.call()) < 0.5
	while ticks < 3600 and not (truck._speed > Truck.SPEED - 0.1 and truck._bend() < 0.0001 and on_way.call()):
		await physics_frames(1)
		ticks += 1
	check(on_way.call(), "Kein gerades Stück bei voller Fahrt")
	_player.global_position = ahead.call()
	await physics_frames(300)
	var gap := -cab.to_local(_player.global_position).z - 3.6
	print("Lkw aus voller Fahrt: hält %.1f m vor dem Spieler" % gap)
	check(truck._speed < 0.01 and gap > 1.0, "hält erst bei %.1f m, Tempo %.1f" % [gap, truck._speed])


func test_hall_pallets_wait_stacked_at_the_gate() -> void:
	await _start()
	var truck := _game.hall.trucks[2]
	truck.loads = Truck.CAPACITY
	truck._leave()
	var pallets: Array[Pallet] = []
	for i in Truck.CAPACITY + 2:
		var pallet := Pallet.create()
		_game.add_child(pallet)
		pallet.set_carried(true)
		for k in 4:
			pallet.add_crate(&"aepfel")
		pallet.global_position = Vector3(12, 0, -14)
		_game.send_off(pallet, 0)
		pallets.append(pallet)
	await physics_frames(120)
	var there := pallets.filter(func(pallet: Variant) -> bool: return is_instance_valid(pallet))
	check(there.size() == Truck.CAPACITY, "es warten %d Paletten" % there.size())
	for i in there.size():
		for k in range(i + 1, there.size()):
			var apart: Vector3 = (there[i].global_position - there[k].global_position).abs()
			check(apart.z > 1.19 or apart.x > 0.79 or apart.y > there[i].height() - 0.01, "Palette %d und %d stecken ineinander: %s" % [i, k, apart])
	truck.state = Truck.State.DOCKED
	truck.loads = 0
	await physics_frames(5)
	check(truck.loads == Truck.CAPACITY and _game._waiting[0].is_empty(), "nach der Rückkehr geladen: %d" % truck.loads)


func test_hud_report_shows_income_and_bottleneck() -> void:
	await _start()
	var report := Report.new()
	report.note(300)
	report.tick(30.0)
	check(report.per_minute() == 300, "nach 30 s: %d" % report.per_minute())
	report.tick(90.0)
	check(report.per_minute() == 150, "nach 2 min: %d" % report.per_minute())
	report.tick(1000.0)
	check(report.per_minute() == 0 and report.bars.size() == Report.BARS, "alter Verdienst zählt noch")
	var order := _game.orders[0]
	_game.orders.assign([order])
	order.lines = {&"aepfel": 1}
	var full := Vector2i(4, 4)
	var room := Vector2i(1, 12)
	check("fehlen" in Report.advice(_game, {}, room, room).text, "fehlende Ware nicht gemeldet")
	check("Wareneingang voll" in Report.advice(_game, {}, room, full).text, "voller Wareneingang nicht gemeldet")
	for case: Array in [[{}, room, room], [{}, room, full], [{&"aepfel": 5}, full, room], [{&"aepfel": 5}, room, room]]:
		var hint := Report.advice(_game, case[0], case[1], case[2])
		check(hint.has("sign") != hint.has("good") and hint.get("note", "") != "", "Rat ohne Zeichen: %s" % hint)
	check(Report.advice(_game, {&"aepfel": 0}, room, room).note == "−1", "Rat nennt nicht, wie viel fehlt")
	check("Kein Lagerplatz" in Report.advice(_game, {&"aepfel": 5}, full, room).text, "volle Regale nicht gemeldet")
	check(Report.advice(_game, {&"aepfel": 5}, room, room).text == "1 Auftrag wartet auf dich", "wartender Auftrag fehlt")
	order.helper = 0
	check(Report.advice(_game, {&"aepfel": 5}, room, room).text == "Alles läuft", "meldet einen Engpass, wo keiner ist")
	_game.order_goods(&"aepfel")
	order.lines = {&"aepfel": 500}
	check("fehlen" not in Report.advice(_game, {}, room, room).text, "bestellte Ware wird noch einmal verlangt")


func test_plan_ordered_goods_show_where_they_arrive() -> void:
	await _start()
	var arrivals: Arrivals = _game.get_node("Arrivals")
	_game.money = 5000
	var slot: int = _game.free_inbound_slots()[0]
	check(_game.order_goods(&"zitronen"), "Bestellung abgelehnt")
	await _frames(5)
	check(arrivals.shown(slot) == "5 s", "Kein Platz markiert: '%s'" % arrivals.shown(slot))
	check(_game.crates_coming(&"zitronen") == Game.DELIVERY_CRATES, "bestellte Kisten fehlen")
	check(_game.take_back(&"zitronen"), "Abbestellen klappt nicht")
	await _frames(5)
	check(arrivals.shown(slot) == "" and _game.crates_coming(&"zitronen") == 0, "Markierung bleibt nach dem Abbestellen")
	_game.order_goods(&"zitronen")
	_player.rig.toggle_plan()
	await physics_frames(330)
	# Am Tor zählt die Palette schon als Bestand, nicht noch einmal als unterwegs.
	check(_game.is_reserved(slot) and _game.crates_coming(&"zitronen") == 0, "hereinrollende Ware zählt doppelt")
	check(arrivals._marks.has(slot) and not arrivals._marks[slot].label.visible, "Platz verschwindet, bevor die Palette steht")
	await physics_frames(330)
	check(not _game.is_reserved(slot) and arrivals._marks.is_empty(), "Markierung bleibt unter der Palette liegen")


func test_plan_orders_can_be_taken_back() -> void:
	await _start()
	var hud: Hud = _game.get_node("Hud")
	_player.rig.toggle_plan()
	await _frames(120)
	var tile: PlanBar.Tile = hud._plan._goods[&"aepfel"]
	var place := tile.get_global_rect()
	_game.money = 1000
	tile.mouse_entered.emit()
	var pallets := _pallets().size()
	check(not _game.take_back(&"aepfel"), "Ohne Bestellung gibt es Geld zurück")
	check(_game.order_goods(&"aepfel") and _game.order_goods(&"aepfel"), "Bestellung abgelehnt")
	await _frames(20)
	check("Rechtsklick" in texts_of(tile) and tile._badge.text == "2" and tile._mark.id == &"unterwegs", "Kachel sagt nichts: %s" % texts_of(tile))
	for label: Label in [tile._title, tile._sub]:
		check(label.get_theme_font("font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x <= label.size.x, "Text zu breit: %s" % label.text)
	check("+%s" % Ui.euro(tile.price) == tile._sub.text, "Sagt nicht, was es zurückgibt: %s" % tile._sub.text)
	check(tile.get_global_rect() == place, "Kachel springt")
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_RIGHT
	event.pressed = true
	event.position = place.get_center()
	event.global_position = event.position
	get_viewport().push_input(event, true)
	await _frames(3)
	check(_game.money == 1000 - _game.delivery_price(&"aepfel"), "Nur eine soll zurück: %d €" % _game.money)
	# Die andere kommt an; danach gibt es nichts mehr zurück.
	await physics_frames(330)
	check(_pallets().size() == pallets + 1 and not _game.take_back(&"aepfel"), "%d Paletten kamen an" % (_pallets().size() - pallets))
	# Was der Einkäufer bestellt, nimmt man ihm nicht aus der Hand.
	_game.order_goods(&"gurken", false)
	check(_game.open_delivery(&"gurken").is_empty(), "Bestellung des Einkäufers lässt sich zurücknehmen")
	check_fits(hud._plan)


func test_plan_sums_up_waiting_bonuses() -> void:
	await _start()
	_player.rig.toggle_plan()
	await _frames(120)
	var sign := _game.marks._bonus_sign
	for pallet: Pallet in _pallets():
		pallet.fresh = false
	await _frames(20)
	check(not sign.visible, "Schild ohne frische Ware")
	_game._spawn_inbound(&"aepfel", 3)
	_game._spawn_inbound(&"gurken", 4).set_carried(true)
	_game._spawn_inbound(&"gurken", 5)
	await _frames(20)
	check(sign.visible and sign.text.strip_edges() == "2×\n+48 €" and _icons(sign) == [&"fach", &""], "Schild: '%s' %s" % [sign.text, _icons(sign)])
	_tap(KEY_F1)
	await _frames(26)
	check(sign.text == "2× einlagern\n+48 €" and _icons(sign) == [&"", &""], "Schild mit F1: '%s'" % sign.text)


func test_plan_signs_show_what_waits_at_the_gates() -> void:
	await _start()
	_player.rig.toggle_plan()
	await _frames(120)
	var order := _game.orders[0]
	_game.orders.assign([order])
	order.lane = 0
	order.helper = -1
	await _frames(20)
	var sign := _game.marks._signs[0]
	var worth := "+" + Ui.euro(_game.reward_for(order, true))
	check(sign.text.strip_edges() == "1×\n" + worth and _icons(sign) == [&"vertraege", &""], "Schild: '%s' %s" % [sign.text, _icons(sign)])
	# Das Zeichen steht links neben der Zahl, nicht darauf und nicht außerhalb der Karte.
	var icon: GlyphSprite = _game.marks._icons[sign][0]
	var left := icon.offset.x * icon.pixel_size - PlanMarks.ICON / 2
	check(left > -_game.marks.card_size(sign).x / 2 and left < 0.0, "Zeichen steht bei %.2f" % left)
	_tap(KEY_F1)
	await _frames(20)
	check(sign.text == "WA 1: 1 offen\n" + worth, "Schild mit F1: '%s'" % sign.text)
	_tap(KEY_F1)
	order.helper = 0
	await _frames(26)
	check(not sign.visible, "Schild ohne Neuigkeit: '%s'" % sign.text)
	_tap(KEY_F1)
	await _frames(20)
	check(sign.visible and sign.text.ends_with("/min"), "F1 zeigt den Verdienst nicht: '%s'" % sign.text)
	_tap(KEY_F1)
	# Was die Planung anblickt, liegt mitten im freien Bild über der Leiste.
	for yaw: float in [0.0, PI / 2]:
		_player.rig.plan_yaw = yaw
		await _frames(30)
		var free := (_game.get_node("Hud") as Hud)._plan.get_global_rect().position.y
		var at := _player.rig.camera.unproject_position(_player.rig.plan_focus).y
		check(absf(at - free / 2.0) < 30.0, "Blickpunkt bei %.0f, frei sind %.0f" % [at, free])


func test_plan_names_the_bottleneck() -> void:
	await _start()
	var hud: Hud = _game.get_node("Hud")
	var row := hud._plan.report_row()
	_player.rig.toggle_plan()
	hud._help_full = true
	await _frames(120)
	var progress := _game.progress
	progress.level = 5
	progress.owned = {&"personal": 6, &"vertraege": 1}
	var order := _game.orders[0]
	order.lines = {&"aepfel": 1}
	order.helper = 0
	_game.orders.assign([order])
	_game.report._idle = 0.0
	var ask := func() -> Dictionary: return Report.advice(_game, _game.stock(), Vector2i(1, 9), Vector2i(1, 12))
	check(ask.call().action == &"", "Kurze Pause gilt schon als Engpass: %s" % ask.call())
	_game.report.tick(60.0, 5)
	var hint: Dictionary = ask.call()
	check(hint.get("id") == &"auftraege" and "Leerlauf" in hint.text, "Leerlauf nicht erkannt: %s" % hint)
	var texts := [hint.text]
	progress.owned[&"auftraege"] = 10
	check(ask.call().action == &"", "Rät zu einem fertigen Ausbau")
	progress.owned[&"personal"] = 1
	var second := Order.random(2, _game.rng)
	second.lines = {&"aepfel": 1}
	_game.orders.append(second)
	check(ask.call().get("id") == &"personal", "Rät nicht zum Einstellen: %s" % ask.call())
	texts.append(ask.call().text)
	progress.owned[&"personal"] = 8
	for i in 7:
		var more := Order.random(3 + i, _game.rng)
		more.lines = {&"aepfel": 1}
		more.helper = 1 + i
		_game.orders.append(more)
	hint = ask.call()
	check(hint.get("id") == &"schulung", "Rät nicht zur Schulung: %s" % hint)
	texts.append(hint.text)
	for text: String in texts:
		var wide := row._advice.get_theme_font("font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.BODY).x
		check(wide <= row._advice.size.x, "Abgeschnitten: %s" % text)
	row.helped.emit(hint)
	await _frames(30)
	check(hud._shop.is_open and hud._shop.chosen() == &"schulung", "Knopf öffnet nicht den passenden Ausbau")


func test_plan_help_button_solves_the_problem() -> void:
	await _start()
	var hud: Hud = _game.get_node("Hud")
	var row := hud._plan.report_row()
	_player.rig.toggle_plan()
	await _frames(120)
	_game.money = 5000
	var order := _game.orders[0]
	_game.orders.assign([order])
	order.lines = {&"nektarinen": 900}
	await _frames(20)
	check(row.advice.action == &"order" and row._help_text.text == "Bestellen", "Kein Bestellknopf: %s" % row.advice)
	check(row._kinds[0].is_visible_in_tree() and row.lacking.has(&"nektarinen") and "€" in row._help_price.text and row._cap_sign.is_visible_in_tree() == (row.basket.cap != &"") and not row._picture.is_visible_in_tree() and not row._advice.visible, "Rat steht nicht als Bild da: %s, %.0f von %.0f" % [row._cap.text, row._brief.get_combined_minimum_size().x, row._place.size.x])
	_tap(KEY_F1)
	await _frames(20)
	check(row._advice.is_visible_in_tree() and not row._brief.visible, "F1 zeigt den Rat nicht als Satz")
	_tap(KEY_F1)
	await _frames(20)
	var place := row._help.get_global_rect()
	check(get_viewport().get_visible_rect().encloses(place), "Knopf ragt aus dem Bild: %s" % place)
	_tap(KEY_F)
	await _frames(20)
	check(_game.is_on_the_way(&"nektarinen") and _game.money < 5000, "F bestellt nicht")
	order.lines = {&"aepfel": 1}
	order.lane = 1
	await _frames(20)
	check(row.advice.action == &"show" and _game.marks._ring.visible, "Ring fehlt: %s" % row.advice)
	check(row._help.get_global_rect() == place, "Knopf wandert: %s statt %s" % [row._help.get_global_rect(), place])
	# Auch die längste Meldung passt und verschiebt nichts.
	var bar := hud._plan.get_global_rect()
	order.number = 999
	order.lines = {&"nektarinen": 900}
	_game._reserved.clear()
	await _frames(20)
	hud._help_full = true
	await _frames(20)
	check(row._advice.get_theme_font("font").get_string_size(row._advice.text, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.BODY).x <= row._advice.size.x,
			"Lage ist abgeschnitten: %s" % row._advice.text)
	hud._help_full = false
	await _frames(20)
	check(row._help.get_global_rect() == place and hud._plan.get_global_rect() == bar, "Leiste verschiebt sich")
	order.lines = {&"aepfel": 1}
	await _frames(20)
	var gate := Hall.outbound_lane(1).get_center()
	row._help.pressed.emit()
	await _frames(60)
	check(absf(_player.rig.plan_focus.x - gate.x) < 0.5, "Kamera fliegt nicht zum Tor")
	order.helper = 0
	await _frames(40)
	check(row._help.modulate.a == 0.0 and not _game.marks._ring.visible, "Zeigt ein Problem, wo keines ist")
	_game.report.note(240, 1)
	_tap(KEY_F1)
	await _frames(20)
	check(_game.marks._signs[1].visible and "240" in _game.marks._signs[1].text, "Tor zeigt seinen Verdienst nicht")
	check("0 €" in _game.marks._signs[0].text and not _game.marks._signs[2].visible, "Falsches Tor")
	_tap(KEY_F1)
	_player.rig.toggle_plan()
	await _frames(150)
	check(not _game.marks.visible, "Schilder bleiben im Lager stehen")


func test_hall_two_trucks_share_the_yard() -> void:
	await _start()
	var pair: Array[Truck] = [_game.hall.trucks[2], _game.hall.trucks[3]]
	for truck in pair:
		truck.loads = Truck.CAPACITY
		truck._wait = 0.1
	var gone := {}
	var close := INF
	var where := ""
	var bend := 0.0
	var ticks := 0
	while ticks < 60 * 260 and not (gone.size() == 2 and pair.all(func(truck: Truck) -> bool: return truck.is_docked())):
		await physics_frames(1)
		ticks += 1
		for truck in pair:
			if not truck.is_docked():
				gone[truck] = true
			bend = maxf(bend, absf(rad_to_deg(truck._tractor_unit.rotation.y)))
		if ticks % 6:
			continue
		var was := close
		for a: float in [0.0, -5.5, -11.0]:
			for b: float in [0.0, -5.5, -11.0]:
				close = minf(close, pair[0].to_global(Vector3(0, 0, a)).distance_to(pair[1].to_global(Vector3(0, 0, b))))
			close = minf(close, pair[0]._tractor_unit.to_global(Vector3(0, 0, -3)).distance_to(pair[1].to_global(Vector3(0, 0, a))))
			close = minf(close, pair[1]._tractor_unit.to_global(Vector3(0, 0, -3)).distance_to(pair[0].to_global(Vector3(0, 0, a))))
		if close < was:
			where = "%s" % [pair.map(func(t: Truck) -> String: return "%d bei %s" % [t.state, t.global_position])]
	print("Lkw zu zweit: %.0f s, Abstand %.1f m, Knick %.0f Grad" % [ticks / 60.0, close, bend])
	check(pair.all(func(truck: Truck) -> bool: return truck.is_docked()), "bleiben hängen: %s" % [pair.map(func(t: Truck) -> String: return "%d bei %s" % [t.state, t.global_position])])
	check(close > 2.9, "kommen sich auf %.1f m nahe: %s" % [close, where])
	check(bend > 15.0 and bend < 60.0, "knickt um %.0f Grad" % bend)
	check(pair.all(func(truck: Truck) -> bool: return is_zero_approx(truck._tractor_unit.rotation.y)), "steht geknickt am Tor")


func test_delivery_waits_for_the_truck() -> void:
	await _start()
	var truck := _game.hall.trucks[Hall.INBOUND_GATES.find(_game._inbound_gate(_game._free_inbound_slot()))]
	for other: Truck in _game.hall.trucks.slice(0, Hall.INBOUND_GATES.size()):
		other.loads = Truck.CAPACITY
		other._leave()
	var before := get_tree().get_node_count_in_group("pallets")
	_game.order_goods(&"zitronen")
	await physics_frames(int(Game.DELIVERY_TIME * 60) + 30)
	check(get_tree().get_node_count_in_group("pallets") == before, "Ware kommt aus einem Lkw, der nicht da ist")
	truck.state = Truck.State.DOCKED
	truck.loads = 0
	await physics_frames(5)
	check(get_tree().get_node_count_in_group("pallets") == before + 1, "Ware fehlt nach der Rückkehr")
	check(truck.loads == 1, "Lieferung nicht gezählt")


func test_whole_crew_has_its_own_faces() -> void:
	await _start()
	var heads := {}
	check(Crew.LOOKS.size() == Crew.NAMES.size(), "%d Aussehen für %d Namen" % [Crew.LOOKS.size(), Crew.NAMES.size()])
	for i in Crew.LOOKS.size():
		var avatar := Avatar.new()
		avatar.outfit = Crew.outfit(i)
		_game.add_child(avatar)
		heads[avatar.outfit.head] = true
		var pieces := avatar.find_children("*", "MeshInstance3D", true, false).filter(
				func(piece: MeshInstance3D) -> bool: return piece.skin != null)
		check(pieces.size() == 3, "%s hat %d Teile" % [Crew.NAMES[i], pieces.size()])
		for piece: MeshInstance3D in pieces:
			var skeleton := piece.get_node(piece.skeleton) as Skeleton3D
			check(skeleton != null, "%s: Teil hängt an keinem Skelett" % Crew.NAMES[i])
			for bind in piece.skin.get_bind_count():
				check(skeleton.find_bone(piece.skin.get_bind_name(bind)) >= 0, "%s: Knochen %s fehlt" % [Crew.NAMES[i], piece.skin.get_bind_name(bind)])
		avatar.update(null, 1.4, true, 0.0, false)
	check(heads.size() == Crew.NAMES.size(), "nur %d verschiedene Gesichter" % heads.size())


func test_hud_noises_are_clean() -> void:
	for id: StringName in Noises.SHOTS:
		var variants := Noises.stream(id) as AudioStreamRandomizer
		check(variants.streams_count >= 2, "%s hat nur %d Varianten" % [id, variants.streams_count])
		for i in variants.streams_count:
			var sound := variants.get_stream(i)
			var data := _heard(sound, sound.get_length())
			var peak := _peak(data)
			check(peak > 0.15 and peak < 0.96, "%s_%d: Spitze %.2f" % [id, i + 1, peak])
			check(_peak(data.slice(0, 2)) < 0.05 and _peak(data.slice(-200)) < 0.01, "%s_%d knackt am Rand" % [id, i + 1])
	for id: StringName in Noises.LOOPS:
		var sound := Noises.stream(id) as AudioStreamOggVorbis
		var length := sound.get_length()
		var data := _heard(sound, length + 0.1)
		check(_peak(data) > 0.15 and _peak(data) < 0.96, "%s: Spitze %.2f" % [id, _peak(data)])
		if id in Noises.ONCE:
			continue
		# Über die Naht hinweg darf kein Sprung größer sein als sonst in der Schleife.
		var seam := int(length * AudioServer.get_mix_rate())
		var inside := _step(data, 1000, seam - 1000)
		var across := _step(data, seam - 100, seam + 100)
		check(across <= inside, "%s knackt an der Naht: %.3f, sonst höchstens %.3f" % [id, across, inside])
		check(_peak(data.slice(seam + 10)) > 0.0, "%s endet, statt weiterzulaufen" % id)


func _heard(sound: AudioStream, seconds: float) -> PackedVector2Array:
	var playback := sound.instantiate_playback()
	playback.start()
	return playback.mix_audio(1.0, int(seconds * AudioServer.get_mix_rate()))


func _peak(data: PackedVector2Array) -> float:
	var peak := 0.0
	for value in data:
		peak = maxf(peak, absf(value.x))
	return peak


func _step(data: PackedVector2Array, from: int, to: int) -> float:
	var step := 0.0
	for i in range(from, to):
		step = maxf(step, absf(data[i].x - data[i - 1].x))
	return step


func test_whole_only_loud_and_far_noises_echo() -> void:
	await _start()
	_player.global_position = Vector3(0, 0, -14.0)
	await physics_frames(3)
	var eye := _player.rig.camera.global_position
	var near := Vector3(0, 0, -11.0)
	var far := Vector3(0, 0, 26.0)
	check(far.distance_to(eye) > 25.0, "Halle zu kurz für die Probe: %.1f m" % far.distance_to(eye))
	for probe: Array in [[&"pallet_down", near, false], [&"pallet_down", far, true], [&"collapse", far, true], [&"crate", near, false], [&"step", near, false]]:
		Noises._playing.clear()
		Noises._last.clear()
		Noises.play(_game, probe[0], probe[1])
		var echoes := Noises._playing.any(func(player: AudioStreamPlayer3D) -> bool: return player.bus == &"Halle")
		check(not Noises._playing.is_empty() and echoes == probe[2], "%s bei %s: Hall %s" % [probe[0], probe[1], echoes])
	var share := 0.0
	for metres in range(0, 45, 5):
		var next := Noises.echo_share(&"collapse", near, metres)
		check(next >= share and next - share < 0.4, "Hall springt bei %d m: %.2f nach %.2f" % [metres, share, next])
		share = next
	check(Noises.echo_share(&"collapse", Vector3(Hall.WEST - 12.0, 0, 16), 40.0) == 0.0, "Auf dem Hof hallt es")
	for id: StringName in [&"crate", &"crate_put", &"step", &"brake", &"put_shrink", &"joint", &"pallet_up", &"rattle_hit"]:
		check(Noises.echo_share(id, near, 40.0) == 0.0, "%s hallt" % id)
	check(_vehicle("Ameise").sounds.motor.bus == &"Betrieb", "Der Motor hallt")


func test_whole_far_noises_fade_and_walls_muffle() -> void:
	await _start()
	_player.global_position = Vector3(0, 0, -14.0)
	await physics_frames(3)
	var camera := _player.rig.camera
	for group: StringName in SoundMix.GROUPS:
		var last := 0.0
		for metres: float in [1.0, 2.0, 5.0, 10.0, 20.0, 40.0, 80.0]:
			var loss := SoundMix.far_db(group, metres)
			check(loss <= last and loss > -40.0, "%s bei %d m: %.1f dB nach %.1f" % [group, metres, loss, last])
			last = loss
		check(SoundMix.far_db(group, 2.0) == 0.0 and last < -1.5, "%s: nah leiser oder fern nicht" % group)
	# Vom Tor weg zur Seite steht die Hallenwand dazwischen, nach vorn ist frei.
	check(SoundMix.wall_between(camera, camera.global_position + Vector3(0, 0, 6)) == 0.0, "Freie Sicht dämpft")
	check(SoundMix.wall_between(camera, Vector3(Hall.EAST + 8.0, 1.0, -12.0)) == 1.0, "Die Hallenwand dämpft nicht")
	check(SoundMix.cutoff(20.0, 1.0) < SoundMix.cutoff(20.0, 0.0) and SoundMix.cutoff(20.0, 0.0) < SoundMix.cutoff(2.0, 0.0), "Fernes klingt nicht dumpfer")


func test_whole_important_noises_duck_the_rest() -> void:
	await _start()
	await physics_frames(3)
	var air := AudioServer.get_bus_index(&"Umgebung")
	check(AudioServer.get_bus_volume_db(air) == 0.0, "Die Umgebung ist schon vorher gedämpft")
	Noises.play(_game, &"collapse", _player.rig.camera.global_position + Vector3(2, 0, 0))
	await _frames(15)
	check(AudioServer.get_bus_volume_db(air) < -5.0, "Beim Einsturz tritt nichts zurück: %.1f dB" % AudioServer.get_bus_volume_db(air))
	await _frames(120)
	check(AudioServer.get_bus_volume_db(air) == 0.0, "Danach kommt die Umgebung nicht wieder: %.1f dB" % AudioServer.get_bus_volume_db(air))


func test_whole_hall_wakes_up_with_the_day_and_the_crew() -> void:
	await _start()
	var sounds: HallSounds = _game.get_node("HallSounds")
	check(sounds.daytime == &"betrieb" and sounds.staffing() == 0.0, "Ohne Personal ist die Halle zu %.2f belegt" % sounds.staffing())
	_player.global_position = Vector3(0, 0, Hall.NORTH + 5.0)
	await _frames(int(HallSounds.TURN * 60) + 10)
	check(not sounds._bustle.playing and sounds._air.playing, "Ohne Personal klingt es nach Betrieb")
	var loud := sounds._air.volume_db
	sounds.daytime = &"morgen"
	await _frames(int(HallSounds.TURN * 60) + 10)
	check(sounds._air.volume_db < loud - 3.0, "Morgens ist die Halle nicht leiser: %.1f nach %.1f dB" % [sounds._air.volume_db, loud])
	for time: StringName in HallSounds.DAYTIMES:
		var part: Dictionary = HallSounds.DAYTIMES[time]
		check(part.bustle <= HallSounds.DAYTIMES[&"betrieb"].bustle and part.calm >= 1.0, "%s ist lauter als der Betrieb" % time)


func test_whole_collapse_of_thirty_packs_stays_within_limits() -> void:
	await _start()
	await physics_frames(3)
	Noises._playing.clear()
	var ear := _player.rig.camera.global_position
	Noises.play(_game, &"collapse", ear + Vector3(2, 0, 0))
	for i in 30:
		Noises.play(_game, [&"put_carton", &"put_cans", &"put_box"][i % 3], ear + Vector3(2, 0, 0.1 * (i % 5)), 3.0, 0.7)
		if i % 3 == 2:
			await physics_frames(3)
	var count := func(id: StringName) -> int: return Noises._playing.filter(func(player: Variant) -> bool:
			return is_instance_valid(player) and player.stream == Noises.stream(id) and not player.is_queued_for_deletion()).size()
	check(count.call(&"put_carton") in range(2, Noises.SAME + 1), "%d Kartons zugleich" % count.call(&"put_carton"))
	check(Noises._playing.size() <= Noises.VOICES, "%d Stimmen" % Noises._playing.size())
	# Ferne gleiche Geräusche dürfen das eigene nicht verdrängen.
	Noises._playing.clear()
	for i in Noises.SAME:
		Noises.play(_game, &"step", ear + Vector3(9.0 + 0.1 * i, 0, 0))
		await physics_frames(3)
	Noises.play(_game, &"step", ear + Vector3.DOWN * 1.6)
	var steps := Noises._playing.filter(func(player: Variant) -> bool: return is_instance_valid(player) and player.global_position.distance_to(ear) < 2.0)
	check(steps.size() == 1, "Der eigene Schritt fehlt neben fünf fernen")


func test_vehicle_rolls_over_floor_joints_and_brakes_with_a_clack() -> void:
	await _start()
	var jack := _vehicle("Ameise")
	_put(jack, Vector3(0, 0, 8), 0.0)
	_player.enter(jack)
	await physics_frames(5)
	check(not jack.sounds.motor.playing, "Motor läuft im Stand")
	Noises._playing.clear()
	Input.action_press("move_forward")
	await physics_frames(60)
	var slow := jack.sounds.motor.pitch_scale
	check(jack.sounds.motor.playing, "Motor bleibt beim Fahren stumm")
	await physics_frames(60)
	check(jack.sounds.motor.pitch_scale > slow, "Motor dreht mit dem Tempo nicht höher")
	Input.action_release("move_forward")
	check(_was_played(&"joint"), "Rollen fahren stumm über die Fuge")
	# Das kurze Klacken ist auf einem langsamen Rechner nach 90 Bildern schon wieder vorbei: in jedem Bild hinhören.
	_send_keys([KEY_SPACE], true)
	var clacked := false
	for i in 90:
		await physics_frames(1)
		clacked = clacked or _was_played(&"brake")
	_send_keys([KEY_SPACE], false)
	check(clacked, "Bremse fällt stumm ein")


func _was_played(id: StringName) -> bool:
	return Noises._playing.any(func(player: Variant) -> bool: return is_instance_valid(player) and player.stream == Noises.stream(id))


func test_whole_noises_have_a_limited_number_of_voices() -> void:
	await _start()
	await physics_frames(2)
	var ear := get_viewport().get_camera_3d().global_position
	for id: StringName in Noises.SHOTS:
		Noises.play(_game, id, ear)
	check(Noises._playing.size() == Noises.VOICES, "%d Stimmen zugleich" % Noises._playing.size())
	Noises._playing.clear()
	Noises.play(_game, &"crate", ear + Vector3.RIGHT * 200.0)
	check(Noises._playing.is_empty(), "Unhörbar Fernes belegt eine Stimme")


func test_building_traffic_is_heard_only_nearby() -> void:
	await _start()
	var cars := get_tree().get_nodes_in_group("cars")
	_player.global_position = Vector3(0, 0, Grounds.PUBLIC_ROAD + 6.0)
	await physics_frames(60)
	var ear := get_viewport().get_camera_3d().global_position
	for car: Traffic.Car in cars:
		var away := car.global_position.distance_to(ear)
		if absf(away - Traffic.EARSHOT) > 1.0:
			check(car.noise.playing == (away < Traffic.EARSHOT), "Auto in %.0f m: %s" % [away, car.noise.playing])


func test_vehicle_bicycle_collects_lost_parcels() -> void:
	await _start()
	var parcels := _game.parcels
	await _frames(5)
	check(not parcels.is_running(), "Päckchen schon vor den ersten Aufträgen")
	_game.progress.stats[&"shipped"] = 2
	parcels._pause = 0.0
	await _frames(3)
	check(parcels.is_running() and parcels._parcels.size() == Parcels.COUNT, "Runde beginnt nicht")
	for parcel in parcels._parcels:
		check(Hall.room_rect().has_point(Vector2(parcel.position.x, parcel.position.z)), "Päckchen draußen: %s" % parcel.position)
	# Zu Fuß einfach, auf dem Fahrrad doppelt.
	var money := _game.money
	_player.global_position = parcels._parcels[0].position + Vector3(0.8, 0.05, 0)
	await _frames(3)
	check(parcels.found == 1 and _game.money == money + _game.tip_amount(Parcels.PAY), "Zu Fuß: %d" % (_game.money - money))
	var bike := _vehicle("Fahrrad") as Bicycle
	_player.enter(bike)
	check("Päckchen 2/5" in Guide.next_step(_game).text, "Wegweiser: %s" % Guide.next_step(_game))
	money = _game.money
	_put(bike, parcels._parcels[0].position, 0.0)
	await _frames(3)
	check(_game.money == money + _game.tip_amount(Parcels.PAY * Parcels.BIKE), "Mit dem Rad: %d" % (_game.money - money))
	check(bike._load.size() == 2, "In der Kiste: %d" % bike._load.size())
	# In der Planung wartet die Uhr.
	_player.rig.toggle_plan()
	await _frames(60)
	var left := parcels.left
	await _frames(30)
	check(parcels.left == left, "Uhr läuft in der Planung weiter")
	_player.rig.toggle_plan()
	await _frames(90)
	money = _game.money
	# Vorher gerechnet: Die Runde kann eine Stufe bringen, und die hebt den Lohn.
	var expected := 3 * _game.tip_amount(Parcels.PAY * Parcels.BIKE) + _game.tip_amount(Parcels.PAY * Parcels.FULL * Parcels.BIKE)
	for i in 3:
		_put(bike, parcels._parcels[0].position, 0.0)
		await _frames(3)
	check(_game.money == money + expected, "Ganze Runde: %d statt %d" % [_game.money - money, expected])
	check(not parcels.is_running() and _game.progress.stats[&"parcels"] == Parcels.COUNT, "nicht alle gezählt")
	check(bike._load.size() == Parcels.COUNT, "In der Kiste: %d" % bike._load.size())
	parcels.start()
	check(bike._load.is_empty(), "Kiste ist zur nächsten Runde nicht leer")
	parcels.left = 0.01
	await _frames(3)
	check(not parcels.is_running(), "Runde endet nicht")
	# Die dritte Runde liegt auf dem Hof und bringt mehr.
	parcels.start()
	check(parcels.outside and parcels._parcels.size() == Parcels.COUNT, "keine Hofrunde")
	for parcel in parcels._parcels:
		check(Parcels.YARD.has_point(Vector2(parcel.position.x, parcel.position.z)) and parcel.position.x < Hall.WEST - 4.0,
				"Päckchen nicht auf dem Hof: %s" % parcel.position)
	money = _game.money
	expected = _game.tip_amount(Parcels.PAY * Parcels.BIKE * Parcels.YARD_PAY)
	_put(bike, parcels._parcels[0].position, 0.0)
	await _frames(3)
	check(_game.money == money + expected, "Hof: %d statt %d" % [_game.money - money, expected])
	parcels._finish()
	parcels.start()
	check(not parcels.outside, "auch die nächste Runde liegt draußen")


func test_vehicle_e_bike_whirrs_only_while_pedalling() -> void:
	await _start()
	var bike: Bicycle = _vehicle("Fahrrad")
	_put(bike, Vector3(0, 0, 6), 0.0)
	_player.enter(bike)
	await physics_frames(5)
	await _hold([KEY_W], 40)
	check(not bike._whirr.playing, "Surrt ohne Motor")
	_game.progress.owned[&"rad_tempo"] = 2
	_game.progress.changed.emit()
	Input.action_press("move_forward")
	await physics_frames(30)
	check(bike._whirr.playing, "E-Bike bleibt beim Treten stumm")
	Input.action_release("move_forward")
	await physics_frames(40)
	check(not bike._whirr.playing, "E-Bike surrt beim Rollen weiter")


func test_vehicle_fork_is_heard_while_it_moves() -> void:
	await _start()
	var lift := _vehicle("Gabelstapler")
	_player.enter(lift)
	await physics_frames(5)
	check(not lift.sounds.pump.playing, "Gabel summt im Stand")
	lift.set_fork_level(1)
	await physics_frames(30)
	check(lift.sounds.pump.playing, "Gabel bleibt beim Heben stumm")
	await physics_frames(600)
	check(not lift.sounds.pump.playing, "Gabel summt oben weiter")


## Die Waren der obersten Karte, wie man sie liest: „2× Äpfel“.
func _card_lines(hud: Hud) -> Array:
	return hud._orders.cards()[0]._lines.filter(func(line: OrderCards.Line) -> bool: return line.visible) \
			.map(func(line: OrderCards.Line) -> String: return "%s %s" % [line.amount.text, line.title.text])


func test_hud_card_counts_own_crates() -> void:
	await _start()
	var hud: Hud = _game.get_node("Hud")
	var order := _game.orders[0]
	order.lines = {&"aepfel": 2, &"gurken": 1}
	_game.orders.assign([order])
	await _frames(12)
	check("2× Äpfel" in _card_lines(hud), "ohne Palette: %s" % [_card_lines(hud)])
	var jack := _vehicle("Ameise")
	_player.enter(jack)
	jack.grab(Pallet.create())
	jack.load_pallet.add_crate(&"aepfel")
	_player.leave()
	_player.carry([&"gurken"])
	await _frames(12)
	check("1/2 Äpfel" in _card_lines(hud) and "1/1 Gurken" in _card_lines(hud), "gepackt: %s" % [_card_lines(hud)])
	check_fits(hud._orders)
	order.helper = 0
	await _frames(12)
	var row := hud._orders.cards()[0]
	check(not row._mine and not row._grid.visible, "zählt beim Auftrag des Personals mit")
	check(row._load.visible and row._pallets.text == "1" and row._packs.text == "3" and not row._minis[0].visible, "Zeile nennt falschen Umfang")


func test_hud_sounds_are_clean() -> void:
	for id: StringName in Sounds.VOLUMES:
		var sound := Sounds.stream(id)
		var data := _heard(sound, sound.get_length())
		var peak := _peak(data)
		check(peak > 0.18 and peak < 0.95, "%s: Spitze %.2f" % [id, peak])
		check(_peak(data.slice(-2)) < 0.002, "%s endet mit einem Knacks" % id)


func test_vehicle_load_rattles_and_only_the_forklift_beeps() -> void:
	await _start()
	var jack := _vehicle("Ameise")
	var lift := _vehicle("Gabelstapler")
	check(jack.sounds.beeper == null, "Die Ameise piept beim Zurücksetzen")
	_put(lift, Vector3(0, 0, 0), 0.0)
	lift.speed = -1.0
	lift.sounds._process(0.1)
	check(lift.sounds.beeper.playing, "Der Stapler setzt stumm zurück")
	lift.speed = 1.0
	lift.sounds._process(0.1)
	check(not lift.sounds.beeper.playing, "Der Stapler piept vorwärts")
	_put(jack, Vector3(4, 0, 0), 0.0)
	jack.speed = 2.0
	jack.sounds._process(0.1)
	check(not jack.sounds.rattle.playing, "Leere Gabel klappert wie eine Ladung")
	var pallet := Pallet.create()
	for i in 10:
		pallet.crates.append(&"aepfel")
	jack.grab(pallet)
	jack.speed = 1.0
	jack.sounds._process(0.1)
	var slow := jack.sounds.rattle.volume_db
	check(jack.sounds.rattle.playing, "Ladung klappert nicht")
	jack.speed = 2.5
	jack.sounds._process(0.1)
	check(jack.sounds.rattle.volume_db > slow + 3.0, "Schnelle Fahrt klappert nicht lauter")


func test_vehicle_horn_on_the_pad_and_heads_turn() -> void:
	await _start()
	var lift := _vehicle("Gabelstapler")
	_player.enter(lift)
	await physics_frames(2)
	for action: StringName in [&"fork_up", &"fork_down"]:
		var event := InputEventJoypadButton.new()
		event.button_index = Pad.BUTTONS[action]
		event.pressed = true
		Noises._playing.clear()
		Input.parse_input_event(event)
		await _frames(2)
		var honks := Noises._playing.any(func(player: AudioStreamPlayer3D) -> bool: return player.stream == Noises.stream(&"honk"))
		check(honks == (action == &"fork_down"), "Hupe bei %s: %s" % [action, honks])
	for action: StringName in [&"fork_up", &"fork_down"]:
		var event := InputEventJoypadButton.new()
		event.button_index = Pad.BUTTONS[action]
		Input.parse_input_event(event)
	await _frames(2)
	var member := CrewMember.new()
	_game.add_child(member)
	member.hear_horn(member.position + Vector3(0, 0, 6))
	for i in 85:
		member.work(1.0 / 60)
	check(absf(angle_difference(member.heading(), PI)) < 0.1, "Schaut nicht zur Hupe: %.2f" % member.heading())


func test_whole_yard_is_wet_after_rain() -> void:
	await _start()
	var yard := Vector3(Hall.WEST - 12.0, 0, 16)
	_game.weather.wet = 0.0
	await _frames(2)
	check(Noises.step_at(yard) == &"step_out" and Noises.step_at(Vector3.ZERO) == &"step", "Trockene Schritte falsch")
	Noises.wet = 1.0
	check(Noises.step_at(yard) == &"step_wet" and Noises.step_at(Vector3.ZERO) == &"step", "Nasse Schritte falsch")
	var sounds: HallSounds = _game.get_node("HallSounds")
	check(sounds._wind.playing and not sounds._crickets.playing, "Abends weht kein Wind oder es zirpt schon")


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
	await _start(true)
	var planner: Planner = _game.get_node("Planner")
	_game.money = 1000
	var count := _racks().size()
	check(planner.place(&"regal", Vector3(4, 0, 30), 0.0), "freier Platz abgelehnt")
	await physics_frames(2)
	check(_game.money == 1000 - Rack.PRICE and _racks().size() == count + 1, "Regal nicht gekauft")
	for blocked: Vector3 in [Vector3(4, 0, 30), Vector3(6, 0, -4), Vector3(18, 0, 40), Vector3(0, 0, 16), Vector3(24, 0, 0)]:
		check(not planner.can_place(&"regal", blocked, 0.0), "Regal bei %s erlaubt" % blocked)
	_game.money = 100
	check(not planner.place(&"regal", Vector3(4, 0, 34), 0.0), "Kauf ohne Geld")
	check(planner.demolish(Vector3(4, 0, 30)), "leeres Regal nicht abgerissen")
	check(not planner.demolish(_racks()[0].global_position), "volles Regal abgerissen")
	check(_game.money == 100 + Rack.PRICE / 2, "Geld nach Abriss: %d" % _game.money)


func test_quality_levels_can_be_cycled() -> void:
	await _start()
	var lamps := get_tree().get_nodes_in_group("lamps")
	check(not lamps.is_empty(), "keine Lampen in der Halle")
	for expected: bool in [true, false, true]:
		await _hold([KEY_F3], 2)
		check(lamps.all(func(lamp: Light3D) -> bool: return lamp.visible == expected), "Lampen passen nicht zur Grafikstufe")


func test_quality_drops_only_when_it_stays_slow() -> void:
	# Kopflos ist das Fenster winzig, dort rechnet das Spiel immer voll.
	var before := get_window().size
	get_window().size = Vector2i(1280, 720)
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
	get_window().size = before


## Füttert die Regelung mit gleichen Bildern und zählt die Wechsel: [hinunter, hinauf].
func _watch(watch: QualityWatch, seconds: float, delta: float, work: float, low := false) -> Array:
	var changes := [0, 0]
	for i in ceili(seconds / delta):
		var change := watch.feed(delta, work, 1.0 / 60.0, low)
		changes[0] += int(change > 0)
		changes[1] += int(change < 0)
	return changes


func test_quality_watch_ignores_other_programs() -> void:
	var watch := QualityWatch.new()
	check(_watch(watch, 120.0, 1.0 / 25.0, 0.011) == [0, 0], "schaltet um, obwohl andere Programme bremsen")
	check(_watch(watch, 20.0, 1.0 / 50.0, 0.0) == [0, 0], "schaltet ohne Messwert schon bei 50 Bildern")
	# Ladepausen und verschobene Fenster.
	check(_watch(watch, 60.0, 2.0, 2.0) == [0, 0], "zählt Ladepausen")
	# Jedes dritte Bild zu lang: noch im Schnitt flüssig.
	var changed := 0
	for i in 4000:
		changed += absi(watch.feed(0.03 if i % 3 == 0 else 1.0 / 60.0, 0.028 if i % 3 == 0 else 0.013, 1.0 / 60.0))
	check(changed == 0, "schaltet wegen einzelner Bilder")


func test_quality_watch_holds_sixty() -> void:
	var watch := QualityWatch.new()
	check(_watch(watch, 5.0, 0.021, 0.0205) == [0, 0], "schaltet zu früh")
	check(_watch(watch, 1.0, 0.021, 0.0205) == [1, 0], "hält 48 eigene Bilder für schnell genug")
	# Nach Niedrig nur, wenn viel fehlt oder es lange so bleibt.
	check(_watch(watch, 15.0, 0.0195, 0.019, true) == [0, 0], "zu früh auf Niedrig")
	check(_watch(watch, 10.0, 0.0195, 0.019, true) == [1, 0], "bleibt auf Dauer unter 60 Bildern")
	check(_watch(QualityWatch.new(), 6.0, 0.03, 0.03, true) == [1, 0], "wartet bei 33 Bildern zu lange")


func test_quality_watch_rises_once_without_flicker() -> void:
	var watch := QualityWatch.new()
	check(_watch(watch, 6.0, 0.03, 0.03) == [1, 0], "geht nicht hinunter")
	check(_watch(watch, 50.0, 1.0 / 60.0, 0.007) == [0, 0], "steigt zu früh")
	check(_watch(watch, 15.0, 1.0 / 60.0, 0.007) == [0, 1], "steigt nicht wieder")
	# Oben reicht es doch nicht: wieder hinunter, und dann bleibt es dabei.
	check(_watch(watch, 10.0, 0.03, 0.03)[0] == 1, "bleibt oben, obwohl es ruckelt")
	check(_watch(watch, 600.0, 1.0 / 60.0, 0.007) == [0, 0], "Stufe wechselt hin und her")
	# Knapp genug für die jetzige Stufe ist zu knapp für die nächste.
	var other := QualityWatch.new()
	_watch(other, 6.0, 0.03, 0.03)
	check(_watch(other, 300.0, 1.0 / 60.0, 0.011) == [0, 0], "steigt ohne genug Luft")


func test_quality_follows_the_watch_through_all_levels() -> void:
	await _start()
	_game.choose_quality(Settings.AUTO)
	var seen := [0]
	var run := func(delta: float, work: float, seconds: float) -> void:
		for i in ceili(seconds / delta):
			var before := _game._quality
			_game.watch_speed(delta, work)
			if _game._quality != before:
				seen.append(_game._quality)
	run.call(0.04, 0.04, 40.0)
	check(seen == [0, 1, 2] and _game._fewer_pixels, "Stufen hinunter: %s" % [seen])
	run.call(1.0 / 60.0, 0.006, 200.0)
	check(seen == [0, 1, 2, 1, 0] and not _game._fewer_pixels, "Stufen hinauf: %s" % [seen])


func test_quality_applies_from_the_start() -> void:
	# Kopflos ist das Fenster winzig, dort rechnet das Spiel immer voll.
	var before := get_window().size
	get_window().size = Vector2i(1280, 720)
	# Erst verstellen, damit ein früherer Test das Ergebnis nicht vorwegnimmt.
	var view := get_viewport()
	view.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2
	view.scaling_3d_scale = 0.5
	view.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	await _start()
	check(view.scaling_3d_mode == Viewport.SCALING_3D_MODE_BILINEAR and view.scaling_3d_scale == 1.0, "Hoch rechnet nicht jeden Bildpunkt")
	check(view.screen_space_aa == Viewport.SCREEN_SPACE_AA_SMAA, "Kanten bleiben beim Start hart")
	get_window().size = Vector2i(3840, 2160)
	_game.set_quality(Game.Quality.HIGH)
	check(view.scaling_3d_mode == Viewport.SCALING_3D_MODE_FSR and is_equal_approx(view.scaling_3d_scale, 0.77), "4K: %.2f" % view.scaling_3d_scale)
	get_window().size = Vector2i(1280, 720)
	_game.set_quality(Game.Quality.MEDIUM)
	check(view.scaling_3d_mode == Viewport.SCALING_3D_MODE_FSR and view.scaling_3d_scale < 1.0, "Mittel spart keine Bildpunkte")
	get_window().size = before


## Die Shader dafür kosten Gigabytes: Nur wer FSR 2 wählt, bekommt sie, und Niedrig nie.
func test_fsr2_only_when_chosen() -> void:
	await _start()
	var view := get_viewport()
	for quality: Game.Quality in Game.Quality.values():
		_game.set_quality(quality)
		check(view.scaling_3d_mode != Viewport.SCALING_3D_MODE_FSR2 and not view.use_taa, "Stufe %d lädt FSR 2 ungefragt" % quality)
	Settings.change(&"glaettung", Settings.FSR2)
	_game.set_quality(Game.Quality.HIGH)
	check(view.scaling_3d_mode == Viewport.SCALING_3D_MODE_FSR2 and view.screen_space_aa == Viewport.SCREEN_SPACE_AA_DISABLED, "FSR 2 lässt sich nicht wählen")
	_game.set_quality(Game.Quality.LOW)
	check(view.scaling_3d_mode != Viewport.SCALING_3D_MODE_FSR2, "Niedrig nimmt FSR 2")
	Settings.change(&"glaettung", 0)
	_game.set_quality(Game.Quality.HIGH)


func test_film_comes_off_with_the_first_crate() -> void:
	await _start()
	var pallet := Pallet.create(&"aepfel", Pallet.MAX_CRATES)
	_game.add_child(pallet)
	check(pallet._film.visible, "volle Palette ohne Folie")
	check(pallet._slip.visible and pallet._slip.mesh == Pallet.slip_mesh(&"aepfel"), "Palettenschein fehlt oder zeigt falsche Ware")
	pallet.take_crate()
	check(not pallet._film.visible, "Folie bleibt nach dem Anbrechen")
	check(not pallet._slip.visible, "Palettenschein schwebt ohne Folie")


func test_hands_hint_lights_only_for_wanted_crates() -> void:
	await _start()
	var hud: Hud = _game.get_node("Hud")
	var order := _game.orders[0]
	order.helper = -1
	_game.orders.assign([order])
	var jack := _vehicle("Ameise")
	_put(jack, Vector3(4, 0, 4), 0.0)
	jack.grab(Pallet.create())
	_game._add_pallet([&"aepfel", &"aepfel", &"aepfel", &"aepfel", &"aepfel", &"aepfel", &"aepfel", &"aepfel"], Transform3D(Basis.IDENTITY, Vector3(0, 0, 3)))
	_player.global_position = Vector3(0, 0, 4.5)
	_player.rig.yaw = 0.0
	for case: Array in [[{&"aepfel": 1}, true], [{&"aepfel": 8}, true], [{&"gurken": 2}, false]]:
		order.lines.assign(case[0])
		await physics_frames(5)
		await _frames(3)
		var text := _player.prompt()
		check(text.begins_with("E  Äpfel nehmen") and "halten" not in text, "%s: %s" % [case[0], text])
		check(hud._prompt_key.strong == case[1], "%s: Taste leuchtet falsch" % [case[0]])


func test_small_window_keeps_the_signs_readable() -> void:
	await _start()
	var window := get_window()
	var before := window.size
	_game._fewer_pixels = true
	for lines: int in [540, 720, 1080]:
		window.size = Vector2i(lines * 16 / 9, lines)
		_game.set_quality(Game.Quality.LOW)
		var scale := get_viewport().scaling_3d_scale
		check(lines * scale >= Game.LEAST_LINES - 0.5 and scale <= 1.0, "%d Zeilen: %.2f" % [lines, scale])
		check(lines == 540 or is_equal_approx(scale, 0.67), "Großes Fenster rechnet mehr als vorher: %.2f" % scale)
	window.size = before
	_game._fewer_pixels = false
	_game.set_quality(Game.Quality.HIGH)


func test_hands_hold_only_one_unit() -> void:
	await _start()
	var order := _game.orders[0]
	order.helper = -1
	order.lines = {&"zitronen": 1, &"aepfel": 1}
	_game.orders.assign([order])
	var jack := _vehicle("Ameise")
	_put(jack, Vector3(6, 0, 4), 0.0)
	jack.grab(Pallet.create())
	var opened: Pallet = _game._add_pallet([&"aepfel", &"aepfel", &"aepfel"], Transform3D(Basis.IDENTITY, Vector3(0, 0, 3)))
	_player.global_position = Vector3(0, 0, 4.5)
	_player.rig.yaw = 0.0
	# Mit der Zitrone in der Hand gehen Äpfel weder dazu, noch kommt sie darauf: Das sagt der Hinweis.
	_player.carry([&"zitronen"])
	await physics_frames(5)
	check(_player.prompt().begins_with("Falsche Ware: Zitronen") and _player.unwanted, "Kein klares Zeichen: %s" % _player.prompt())
	await _tap(KEY_E)
	await physics_frames(5)
	check(_player.carried == [&"zitronen"] and opened.crates.size() == 3, "In der Hand: %s" % [_player.carried])
	# Dieselbe Ware kommt mit einem Druck zurück, auch wenn der Auftrag sie noch braucht.
	_player.carry([&"aepfel"])
	check(_player.prompt() == "E  Äpfel zurücklegen" and not _player.unwanted, "Zurücklegen: %s" % _player.prompt())
	await _tap(KEY_E)
	await physics_frames(5)
	check(_player.carried.is_empty() and opened.crates.size() == 4, "Nicht zurückgelegt: %s" % [_player.carried])


func test_hands_follow_the_crate() -> void:
	await _start()
	var pallet: Pallet = _game._add_pallet([&"aepfel", &"aepfel", &"aepfel", &"aepfel", &"aepfel", &"aepfel"], Transform3D(Basis.IDENTITY, Vector3(0, 0, 3)))
	_player.global_position = Vector3(0, 0, 4.5)
	_player.rig.yaw = 0.0
	await physics_frames(5)
	var hands := _player._avatar._carry_hands
	check(_player.find_target() == pallet, "Palette nicht in Reichweite")
	_player.interact()
	await physics_frames(3)
	check(hands[0].position.z < -0.7, "Hand greift nicht nach der Kiste: %s" % hands[0].position)
	await physics_frames(40)
	check(hands[0].position.distance_to(Vector3(-0.29, 1.03, -0.46)) < 0.03, "Hand hält die Kiste nicht: %s" % hands[0].position)
	check(absf(hands[1].position.y - hands[0].position.y) < 0.02, "rechte Hand bleibt oben: %s" % hands[1].position)
	_player.interact()
	await physics_frames(3)
	check(hands[1].position.z < -0.6, "rechte Hand stellt die Kiste nicht ab: %s" % hands[1].position)
	_player.carry([])
	await physics_frames(40)
	check(_player._avatar._rig.hands.is_empty(), "leere Hände halten noch fest")


func test_hands_holding_the_key_takes_only_one() -> void:
	await _start()
	_game.orders.clear()
	var full := Pallet.create(&"aepfel", 16)
	_game.add_child(full)
	full.global_position = Vector3(0, 0, 3)
	_player.global_position = Vector3(0, 0, 4.5)
	_player.rig.yaw = 0.0
	await physics_frames(5)
	await _hold([KEY_E], 150)
	check(_player.carried.size() == 1 and full.crates.size() == 15, "Gehalten: %d in der Hand, %d auf der Palette" % [_player.carried.size(), full.crates.size()])


func test_hands_holding_the_key_puts_down_only_one() -> void:
	await _start()
	var jack := _vehicle("Ameise")
	_player.enter(jack)
	var pallet := Pallet.create()
	jack.grab(pallet)
	_player.leave()
	_game.orders.resize(1)
	_game.orders[0].lines = {&"aepfel": 3}
	_player.carry([&"aepfel"])
	_look_at_from(pallet, Vector3(1.4, 0, 0))
	_player.rig.yaw = PI / 2
	await physics_frames(5)
	check(_player.find_target() == pallet, "Palette nicht in Reichweite")
	var button := InputEventJoypadButton.new()
	button.button_index = JOY_BUTTON_X
	button.pressed = true
	Input.parse_input_event(button.duplicate())
	await physics_frames(150)
	button.pressed = false
	Input.parse_input_event(button)
	await physics_frames(3)
	check(pallet.crates.size() == 1 and _player.carried.is_empty(), "%d Kisten auf der Palette" % pallet.crates.size())


func test_hands_driver_looks_back_when_reversing() -> void:
	await _start()
	_player.rig.zoom_target = CameraRig.THIRD
	await _frames(60)
	for title: String in ["Gabelstapler", "Ameise", "Fahrrad"]:
		var vehicle := _vehicle(title)
		_put(vehicle, Vector3(0, 0, 4), 0.0)
		_player.enter(vehicle)
		await _hold([KEY_S], 60)
		check(vehicle.speed < -0.5, "%s rollt nicht zurück" % title)
		var rig := _player._avatar._rig
		check((rig._twist < -0.3) == vehicle.has_fork, "%s: Oberkörper dreht um %.2f" % [title, rig._twist])
		await _hold([KEY_SPACE], 90)
		check(absf(rig._twist) < 0.05, "%s: bleibt verdreht" % title)
		# Gleich aufs nächste Fahrzeug: Die Kamera schwenkt noch vom Heck zurück.
		await _hold([KEY_S], 30)
		_player.leave()
		_put(vehicle, Vector3(20, 0, -5), 0.0)
		vehicle.position.y = 50.0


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
				# An einem Rohr oder Knauf dreht sich die Hand mit dem Griff, siehe hands_test.
				if vehicle.hands[i] is not HandGrip:
					backs.append((index - hand).cross(little - index).normalized().dot(vehicle.global_basis.y) * (1.0 if side == "L" else -1.0))
				if vehicle.feet.size() == 2:
					var foot := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("Bip01 %s Foot" % side)).origin
					worst[0] = maxf(worst[0], foot.distance_to(vehicle.feet[i].global_position) - 0.03)
		skeleton.skeleton_updated.connect(measure, CONNECT_ONE_SHOT)
		await physics_frames(3)
		check(worst[0] > 0.0 and worst[0] < 0.22, "%s: Hand oder Fuß %.2f m daneben" % [vehicle.title, worst[0]])
		check(backs.is_empty() or backs.min() > 0.6, "%s: Handfläche zeigt nicht nach unten: %s" % [vehicle.title, backs])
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


func test_pallet_draws_the_flying_crate_and_counts() -> void:
	await _start()
	var order := _game.orders[0]
	order.lines = {&"aepfel": 2}
	order.lane = 1
	_game.orders.assign([order])
	var jack := _vehicle("Ameise")
	_put(jack, Vector3(-3, 0, 4.5), 0.0)
	var pallet := Pallet.create(&"gurken", 0)
	_game.add_child(pallet)
	jack.grab(pallet)
	await physics_frames(3)
	var texts: Array[String] = []
	for good: StringName in [&"aepfel", &"gurken", &"aepfel"]:
		_player.carry([good])
		await _look_at_from(pallet, Vector3(1.3, 0, 0))
		var before := pallet.crates.size()
		_player.interact()
		check(pallet.crates.size() == before + 1, "Kiste nicht abgestellt")
		texts.append(_game._packed_text.text)
		check(pallet._flight.is_running(), "Kiste springt, statt zu fliegen")
		await physics_frames(40)
		check(not pallet._flight.is_running(), "Kiste landet nicht")
		if good == &"gurken":
			_player.interact()
			check(_player.carried == [&"gurken"], "falsche Kiste nicht zurückgenommen")
			await physics_frames(30)
			check(_player._carry_nodes[0].position.distance_to(Vector3(0, 0.95, 0)) < 0.6, "Kiste bleibt unterwegs hängen")
	check(", ".join(texts) == "1/2 Äpfel\n+1 €, Gurken: nicht bestellt, Komplett! Ab zu WA 2\n+2 €", "Packstand: %s" % ", ".join(texts))


func test_full_pallets_share_their_model() -> void:
	await _start()
	var full := Pallet.create(&"aepfel", Pallet.MAX_CRATES)
	var other := Pallet.create(&"aepfel", Pallet.MAX_CRATES)
	other._variant = full._variant
	_game.add_child(full)
	_game.add_child(other)
	check(full.drawn_crates() == Pallet.MAX_CRATES, "voll: %d Kisten gezeichnet" % full.drawn_crates())
	var shown := func(pallet: Pallet) -> Array:
		return pallet.find_children("*", "MeshInstance3D", true, false).filter(func(node: Node3D) -> bool: return node.visible) \
				.map(func(node: MeshInstance3D) -> Mesh: return node.mesh)
	check(shown.call(full) == shown.call(other), "gleiche volle Paletten teilen sich nicht alle Netze")
	check(full.find_children("*", "MultiMeshInstance3D", true, false).is_empty(), "volle Palette zeichnet ihre Kisten einzeln")
	full.take_crate()
	check(full.drawn_crates() == Pallet.MAX_CRATES - 1 and full._near_crates.mesh != other._near_crates.mesh, "angebrochen: %d Kisten gezeichnet" % full.drawn_crates())
	full.add_crate(&"aepfel")
	full.fly_in([Transform3D.IDENTITY] as Array[Transform3D])
	check(full._flying[0].visible and full.drawn_crates() == Pallet.MAX_CRATES, "die letzte Kiste fliegt nicht")
	await physics_frames(30)
	check(not full._flying[0].visible and full._near_crates.mesh == other._near_crates.mesh, "nach dem Flug nicht wieder am Stück")
	full.take_crate()
	full.add_crate(&"gurken")
	check(full.drawn_crates() == Pallet.MAX_CRATES and full._near_loads[3].mesh == Goods.load_mesh(&"gurken") and full._near_loads[2].mesh == Goods.load_mesh(&"aepfel"), "gemischte Palette zeigt nur eine Ware")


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
	jack.refresh_screen()
	check("AUFTRAG 7" in jack._list.text() and "3 × Nektarinen" in jack._list.text(), "Zettel: %s" % jack._list.text())
	var pallet := Pallet.create(&"zitronen", 1)
	_game.add_child(pallet)
	jack.load_pallet = pallet
	jack.show_orders(orders)
	jack.refresh_screen()
	check("AUFTRAG 8" in jack._list.text() and "0/1 Gurken" in jack._list.text(), "Zettel: %s" % jack._list.text())
	# Das Display wiederholt den Auftrag nicht: nur Zeichen und Balken.
	check(jack._display.text().strip_edges() == "" and jack._display._sign.id == &"kiste" and is_equal_approx(jack.page.bar, 0.5), "Display: %s" % jack.page)
	second.lines = {&"zitronen": 1}
	jack.show_orders(orders)
	jack.refresh_screen()
	check(jack._display._sign.id == &"verladen" and jack.page.done and "WA 2" in jack._list.text(), "fertige Palette: %s" % jack.page)
	jack.load_pallet = null
	jack.show_orders([] as Array[Order])
	jack.refresh_screen()
	check("verladen" in jack._display.text(), "ohne Aufträge: %s" % jack._display.text())
	_game.lend_forklift()
	var lift: Forklift = _game.find_children("*", "Forklift", true, false)[0]
	lift.load_pallet = pallet
	lift.show_orders(orders)
	lift.refresh_screen()
	check("1× Zitronen" in lift._display.text() and "WA 2" in lift._display.text(), "Stapler: %s" % lift._display.text())
	lift.load_pallet = null
	lift.show_orders(orders)
	lift.refresh_screen()
	check("leer" in lift._display.text(), "Stapler ohne Palette: %s" % lift._display.text())
	# Nichts ragt über die Scheibe, auch nicht bei den längsten Namen.
	for screen: VehicleScreen in [lift._display, jack._display]:
		screen.show_page({"head": "AUFTRAG 12345", "big": "100/120", "bar": 0.5, "gauge": 4.5, "top": 4.5,
				"rows": [["−12 Nektarinen", &"nektarinen"], ["12× Nektarinen", &"nektarinen"], ["+20 Zitronen", &"zitronen"], ["20× Gurken", &"gurken"]]})
		for label: Label3D in screen.find_children("*", "Label3D", true, false):
			var box := label.transform * label.get_aabb()
			check(absf(box.get_center().x) + box.size.x / 2 <= screen.size.x / 2 and absf(box.get_center().y) + box.size.y / 2 <= screen.size.y / 2 + 0.002,
					"„%s“ ragt über den Bildschirm: %s" % [label.text, box])
	# Pickzettel: abhaken, Falsches melden, und nichts ragt über das Blatt.
	var long := Order.new()
	long.number = 1234
	long.rush = 50.0
	long.lines = {&"nektarinen": 5, &"zitronen": 1, &"gurken": 5}
	pallet = Pallet.create(&"zitronen", 1)
	_game.add_child(pallet)
	for i in 12:
		pallet.add_crate(&"aepfel")
	jack._list.show_order(long, pallet, "+999.999 €")
	var paper := jack._list.text()
	check("1/1 Zitronen" in paper and "0/5 Nektarinen" in paper and "−12 Äpfel" in paper and not "FERTIG" in paper, "Pickzettel: %s" % paper)
	for label: Label3D in jack._list.find_children("*", "Label3D", true, false):
		var box := label.transform * label.get_aabb()
		check(label.text == "" or (box.position.x > -PickList.PAPER.x / 2 and box.end.x < PickList.PAPER.x / 2), "„%s“ ragt über das Blatt: %s" % [label.text, box])
	long.lines = {&"zitronen": 1, &"aepfel": 12}
	jack._list.show_order(long, pallet, "")
	check("FERTIG" in jack._list.text(), "fertige Palette ohne Stempel")


func test_vehicle_bike_shows_the_way() -> void:
	await _start()
	var bike: Bicycle = _vehicle("Fahrrad")
	_put(bike, Vector3(0, 0, 8), 0.0)
	_player.enter(bike)
	_player.rig.zoom_target = 0.0
	_player.rig.yaw = 0.0
	_player.rig.pitch = 0.0
	await physics_frames(90)
	check(bike._arrow.visible and " m" in bike._phone.text(), "kein Wegweiser am Lenker: %s" % bike._phone.text())
	check(bike._phone._sign.visible and not Guide.next_step(_game).text in bike._phone.text(), "Am Lenker steht ein Satz: %s" % bike._phone.text())
	for step: Dictionary in [Guide._step("", Vector3.ZERO, 1.0, &"nektarinen", &"", "12×"), Guide._step("", Vector3.ZERO, 1.0, &"", &"kiste", "5/5 · 120 s")]:
		bike.show_way(step)
		for label: Label3D in bike._phone.find_children("*", "Label3D", true, false):
			var box := label.transform * label.get_aabb()
			check(label.text == "" or box.position.x > -bike._phone.size.x / 2 and box.end.x <= bike._phone.size.x / 2 and box.position.y > -bike._phone.size.y / 2 - 0.002,
					"„%s“ ragt über das Handy: %s" % [label.text, box])
	var camera := _player.rig.camera
	check(camera.is_position_in_frustum(bike._phone.global_position), "Halterung liegt außerhalb des Bilds")
	for way: Array in [[Vector3(0, 0, -5), 0.0], [Vector3(-9, 0, 8.58), PI / 2], [Vector3(9, 0, 8.58), -PI / 2]]:
		bike._goal = way[0]
		bike._animate(0.0)
		check(absf(angle_difference(bike._arrow.rotation.z, way[1])) < 0.2, "Pfeil zu %s steht auf %.2f" % [way[0], bike._arrow.rotation.z])
	bike.show_way({})
	check(not bike._arrow.visible, "Pfeil ohne Ziel")
	var look := _player._avatar._body_look
	check(look.get_shader_parameter("hollow") == true, "Rücken steht auf dem Rad vor der Kamera")
	_player.rig.zoom_target = CameraRig.THIRD
	await physics_frames(60)
	check(look.get_shader_parameter("hollow") == false, "Rumpf fehlt in der dritten Person")


func test_vehicle_wheel_is_in_the_drivers_view() -> void:
	await _start()
	for title: String in ["Ameise", "Fahrrad", "Gabelstapler"]:
		var vehicle := _vehicle(title)
		_put(vehicle, Vector3(0, 0, 6), 0.0)
		_player.enter(vehicle)
		_player.rig.zoom_target = 0.0
		_player.rig.yaw = 0.0
		_player.rig.pitch = -0.3
		await physics_frames(90)
		var camera := _player.rig.camera
		# Am Stapler liegt die rechte Hand am Hebel neben dem Sitz.
		for hand: Node3D in vehicle.hands.slice(0, 1 if title == "Gabelstapler" else 2):
			check(camera.is_position_in_frustum(hand.global_position), "%s: Hand am Lenkrad liegt außerhalb des Bilds" % title)
		_leave()
		_put(vehicle, Vector3(20, 0, -5), 0.0)
		vehicle.position.y = 50.0


func test_vehicle_fork_camera_shows_what_the_driver_cannot_see() -> void:
	await _start()
	var lift := _vehicle("Gabelstapler")
	var view: ForkView = _game.find_children("ForkView", "", true, false)[0]
	_player.enter(lift)
	_player.rig.zoom_target = 0.0
	await _frames(60)
	check(not view.is_shown(), "Gabelkamera bei gesenkter Gabel")
	lift.fork_height = 4.2
	await _frames(20)
	check(view.is_shown() and view.modulate.a == 1.0, "keine Gabelkamera bei hoher Gabel")
	check(view._eye.is_position_in_frustum(lift.fork.to_global(Vector3(0, 0.5, lift.load_z))), "Palette nicht im Bild")
	_game.storing_paid.emit("Punktlandung!  ×3  +12.345 €")
	await _frames(20)
	check(view._pay.modulate.a > 0.9, "Lohn fehlt im Bild")
	check_fits(view)
	var hud: Control = view.get_parent()
	for other: Control in hud.find_children("*", "Gauge", false, false) + hud.find_children("*", "OrderCards", false, false):
		check(not other.get_global_rect().intersects(view.get_global_rect()), "Gabelkamera verdeckt %s" % other)
	# In der weiten dritten Person ist die Gabel zu sehen, in der Planung sowieso.
	_player.rig.zoom_target = CameraRig.THIRD
	await _frames(90)
	check(not view.is_shown(), "Gabelkamera in der weiten dritten Person")
	_player.rig.zoom_target = 0.0
	await _frames(90)
	_tap(KEY_TAB)
	await _frames(2)
	check(not view.is_shown(), "Gabelkamera in der Planung")


func test_vehicle_mirrors_only_run_for_the_driver() -> void:
	await _start()
	_game.lend_forklift()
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


func test_vehicle_mirrors_rest_after_the_curtain() -> void:
	await _start()
	_game.add_vehicle(Forklift.new(), Vector3(3, 0, 6), 0.0)
	_game.add_vehicle(Forklift.new(), Vector3(-3, 0, 6), 0.0)
	var curtain := Curtain.new()
	_game.add_child(curtain)
	var lifted := [false]
	curtain.lifted.connect(func() -> void: lifted[0] = true)
	for i in 300:
		if lifted[0]:
			break
		# Ohne Fenster zeichnet niemand, der Vorhang wartet aber auf gezeichnete Bilder.
		RenderingServer.frame_post_draw.emit()
		await get_tree().process_frame
	check(lifted[0] and not _game.warm_up, "Startbild geht nicht weg")
	for lift: Forklift in _game.find_children("*", "Forklift", true, false):
		check(not lift.warm_up, "Spiegel laufen nach dem Startbild weiter")


## Fordert der Stapler in den nächsten Bildern ein neues Spiegelbild an?
func _mirrors_draw(lift: Forklift) -> bool:
	lift._rear_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	await physics_frames(10)
	return lift._rear_view.render_target_update_mode != SubViewport.UPDATE_DISABLED


func test_plan_preview_shows_the_real_thing() -> void:
	await _start(true)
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
		# Eine Bodenreihe ist nur eine Markierung.
		check(bounds.size.y > (0.0 if item == &"boden" else 1.0) and bounds.size.length() < Rack.POST + 1.5, "Vorschau für %s ist %s groß" % [item, bounds.size])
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
		[Vector3(0, 1.7, 16), PI / 2, true, "zum Fahrtor"],
		[Vector3(-30, 1.7, 4), PI / 2, true, "in den Lkw"],
		[Vector3(-10, 1.7, 0), 2.2, true, "schräg zu den Toren"],
		[Vector3(Hall.WEST - 12, 1.7, 16), -PI / 2, true, "vom Hof"],
		[Vector3(0, Hall.HEIGHT + 2, 0), PI, true, "über dem Dach"],
		[Vector3(0, Hall.HEIGHT + 60, 0), PI, true, "aus der Luft"],
	]:
		camera.global_position = view[0]
		camera.rotation.y = view[1]
		check(hall.sees_outside(camera) == view[2], "Außenwelt falsch beim Blick %s" % view[3])
		check(hall.hides_inside(camera) == (view[3] in ["vom Hof", "aus der Luft"]), "Hallenwand verdeckt falsch beim Blick %s" % view[3])
	camera.position = Vector3(0, 1.7, 0)
	hall.set_open(0.3)
	check(hall.sees_outside(camera), "Außenwelt fehlt, während das Dach ausblendet")
	camera.position = Vector3(Hall.WEST - 12, 1.7, 16)
	check(not hall.hides_inside(camera), "Halle fehlt, während das Dach ausblendet")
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


func test_whole_hall_stands_and_can_be_walked() -> void:
	starts_new = true
	await _start()
	starts_new = false
	_game.money = 3000
	var zone := _game.hall.next_zone()
	check(zone == Hall.ZONE_ORDER[0], "Alles schon freigeschaltet")
	# Gesperrte Fläche ist leere, begehbare Halle.
	var area: Rect2 = Areas.ZONES[&"aktuell"]
	_player.global_position = Vector3(-4, 0, area.position.y - 1.5)
	_player.rig.yaw = PI
	await _hold([KEY_W], 90)
	check(_player.global_position.z > area.position.y + 1.0, "An der Grenze steht etwas: %s" % _player.global_position)
	_player.global_position = Vector3(4, 0, 50)
	await _hold([KEY_W], 90)
	check(_player.global_position.z < Hall.MAX_SOUTH and absf(_player.global_position.y) < 0.05, "Südwand hält nicht: %s" % _player.global_position)
	# Gebaut wird erst, wenn die Fläche frei ist.
	var planner: Planner = _game.get_node("Planner")
	var spot := Areas.rack_spots(zone)[-1]
	check(planner.problem(&"regal", spot, 0.0) == "Noch nicht freigeschaltet", "Auf gesperrter Fläche darf gebaut werden")
	check(_game.extend_hall(), "Erweiterung abgelehnt")
	check(planner.problem(&"regal", spot, 0.0) == "", "Nach dem Kauf: %s" % planner.problem(&"regal", spot, 0.0))
	check(not _game.extend_hall(), "Erweiterung ohne Geld")


func test_every_step_opens_its_area_and_lights_its_floor() -> void:
	starts_new = true
	await _start()
	starts_new = false
	var hall := _game.hall
	var lit := func() -> float: return hall._lamps.reduce(func(sum: float, lamp: Light3D) -> float: return sum + lamp.light_energy, 0.0)
	var walls := hall._content
	var trucks := hall.trucks.duplicate()
	while hall.next_zone() != &"":
		var zone := hall.next_zone()
		check(hall._edges[zone].visible and not hall.is_open((Areas.ZONES[zone] as Rect2).grow(-1.0)), "%s ist schon offen" % zone)
		var before: float = lit.call()
		hall.open_zone(zone)
		check(not hall._edges[zone].visible and hall.is_open((Areas.ZONES[zone] as Rect2).grow(-1.0)), "%s bleibt zu" % zone)
		check(lit.call() > before + 0.1, "Licht bleibt gedimmt in %s" % zone)
		check(hall._lamps.all(func(lamp: Light3D) -> bool: return lamp.get_meta("energy") == lamp.light_energy), "Nach der goldenen Welle wird es wieder dunkel")
	check(hall._edges.values().all(func(edge: Node3D) -> bool: return not edge.visible), "Am Ende noch etwas gesperrt")
	check(hall._content == walls and hall.trucks == trucks, "Freischalten baut die Halle neu")


## Die Kühle bekommt beim Freischalten Wände und ein Rolltor, das nur für Leute und Fahrzeuge aufgeht.
func test_whole_cool_room_opens_its_shutter() -> void:
	await _start()
	var hall := _game.hall
	check(hall.cool_room == null, "Die Kühle steht schon")
	hall.open_zone(&"kuehle")
	var room := hall.cool_room
	check(room != null and room.high.all(func(part: GeometryInstance3D) -> bool: return part in hall._shown_fading), "Kühle fehlt oder verdeckt die Planung")
	_player.global_position = CoolRoom.DOOR + Vector3(0, 0.05, 12)
	await physics_frames(10)
	check(room.opened == 0.0 and not room._stop.disabled, "Tor steht ohne Grund offen")
	_player.rig.yaw = 0.0
	await _hold([KEY_W], 420)
	check(_player.global_position.z < Areas.COOL.end.y - 4.0, "Kommt nicht hinein: %s" % _player.global_position)
	_player.global_position = Vector3(0, 0.05, 16)
	await physics_frames(120)
	check(room.opened == 0.0 and not room._stop.disabled, "Tor geht nicht wieder zu")
	# Die Wege des Personals führen durch das Tor.
	_game.progress.owned[&"personal"] = 1
	var crew: Crew = _game.get_children().filter(func(node: Node) -> bool: return node is Crew)[0]
	await physics_frames(120)
	check(not crew._grid.path(Vector3(-28, 0, -14), Vector3(-28, 0, -24)).is_empty(), "Das Personal findet nicht in die Kühle")


## Wenige Stützen: gleichmäßig, keine in Fahrwegen, Stellplätzen, vor Toren oder auf den ersten Bodenplätzen.
func test_plan_columns_keep_the_ways_clear() -> void:
	await _start(true)
	var posts := Hall.columns()
	check(posts.size() == 10, "%d Stützen" % posts.size())
	var kept: Array = Hall.KEPT_CLEAR + Hall.WAYS + [Hall.INBOUND_AREA, Hall.ASIDE_AREA, Areas.STAGING, Areas.SHIPPING, Areas.TURNING, Areas.OUTBOUND, Areas.INBOUND,
			Areas.CHARGING, Areas.WASTE, Areas.WORKSHOP, Areas.BOSS_OFFICE,
			Rect2(Areas.AISLE_WAY - Areas.AISLE_WAY_WIDTH / 2, Areas.AISLE_2.position.y, Areas.AISLE_WAY_WIDTH, 45.0),
			Rect2(Areas.COOL_DOOR - 2.5, Areas.COOL.end.y - 4.0, 5.0, 8.0)]
	for store: Store in get_tree().get_nodes_in_group("stores"):
		kept.append(Planner.area_of(store))
	for at in posts:
		var foot := Rect2(at, Vector2.ZERO).grow(Hall.COLUMN_FOOT / 2)
		check(Hall.room_rect().encloses(foot), "Stütze %s steht nicht in der Halle" % at)
		for area: Rect2 in kept:
			check(not area.intersects(foot), "Stütze %s steht in %s" % [at, area])
	# Ein Spielstand mit einem Regal an dieser Stelle verliert es nicht, es rückt.
	check(_game._is_built_over(Transform3D(Basis.IDENTITY, Vector3(posts[0].x, 0, posts[0].y)), false), "Regal steht in der Stütze")


## Jedes vorgesehene Regal passt, ohne eine Säule, einen Weg oder ein anderes zu berühren.
func test_whole_rack_spots_are_all_free() -> void:
	await _start()
	var planner: Planner = _game.get_node("Planner")
	for store in get_tree().get_nodes_in_group("stores"):
		store.free()
	for vehicle in get_tree().get_nodes_in_group("vehicles"):
		vehicle.free()
	await physics_frames(2)
	for zone: StringName in [&"gang_1", &"gang_2"]:
		_game.hall.open_zone(zone)
		for at in Areas.rack_spots(zone):
			check(planner.problem(&"regal", at, 0.0) == "", "%s bei %s: %s" % [zone, at, planner.problem(&"regal", at, 0.0)])
			_game.add_rack(at, 0.0)


func test_truck_beds_are_flush_with_the_hall_floor() -> void:
	await _start()
	for truck: Truck in _game.hall.trucks:
		check(is_equal_approx(truck.global_position.y, Hall.YARD_Y), "Lkw steht nicht auf dem Hof: %.2f" % truck.global_position.y)
	var pallet := Pallet.new()
	_game.add_child(pallet)
	_game.hall.trucks[2].stow(pallet)
	check(absf(pallet.global_position.y) < 0.05, "Ladefläche %.2f m neben dem Hallenboden" % pallet.global_position.y)


func test_up_and_down_between_yard_and_hall() -> void:
	await _start()
	for truck: Truck in _game.hall.trucks:
		truck.set_physics_process(false)
	# Zu Fuß hinaus und wieder hinein
	_player.global_position = Vector3(Hall.WEST + 2.0, 0.05, 17)
	_player.rig.yaw = PI / 2
	await _hold([KEY_W], 420)
	check(_player.global_position.x < Hall.WEST - 12.0 and absf(_player.global_position.y - Hall.YARD_Y) < 0.06, "Nicht unten im Hof: %s" % _player.global_position)
	_player.rig.yaw = -PI / 2
	await _hold([KEY_W], 480)
	check(_player.global_position.x > Hall.WEST and absf(_player.global_position.y) < 0.06, "Nicht wieder oben: %s" % _player.global_position)
	# Jedes Fahrzeug folgt der Schräge, ohne an ihren Kanten hängen zu bleiben.
	for vehicle: Vehicle in get_tree().get_nodes_in_group("vehicles"):
		_put(vehicle, Vector3(Hall.WEST + 4.0, 0, 16), PI / 2)
		_player.enter(vehicle)
		await _hold([KEY_W], 600)
		check(vehicle.global_position.x < Hall.WEST - 11.0 and absf(vehicle.global_position.y - Hall.YARD_Y) < 0.01, "%s nicht im Hof: %s" % [vehicle.name, vehicle.global_position])
		_put(vehicle, Vector3(Hall.WEST - 14.0, 0, 16), -PI / 2)
		await _hold([KEY_W], 600)
		check(vehicle.global_position.x > Hall.WEST + 1.0 and absf(vehicle.global_position.y) < 0.01, "%s nicht wieder oben: %s" % [vehicle.name, vehicle.global_position])
		_player.leave()
		_put(vehicle, Vector3(-10, 0, 40), 0.0)
		await physics_frames(2)


func test_boss_office_keeps_its_place() -> void:
	await _start()
	var hall := _game.hall
	for zone in Hall.ZONE_ORDER:
		hall.open_zone(zone)
	var middle := Hall.BOSS_OFFICE.get_center()
	var at := Vector3(middle.x, 0, middle.y)
	var planner: Planner = _game.get_node("Planner")
	check(planner.problem(&"regal", at, 0.0) != "" and planner.problem(&"boden", at, 0.0) != "", "Der Platz des Chefbüros ist nicht gesperrt")
	# Ein älterer Spielstand mit gefüllter Bodenreihe und Regal genau dort
	var save := _game.to_save()
	var crates: Array = save.pallets[0][1]
	save.floors.append([Transform3D(Basis.IDENTITY, at), [crates]])
	save.racks.append([Transform3D(Basis(Vector3.UP, PI / 2), at + Vector3(2, 0, 2)), [crates], RackWear.USED])
	var before: int = save.floors.size() + save.racks.size()
	for store in get_tree().get_nodes_in_group("stores"):
		store.free()
	_game.from_save(save)
	await physics_frames(3)
	var stores := get_tree().get_nodes_in_group("stores")
	check(stores.size() == before, "%d statt %d Lagerplätze" % [stores.size(), before])
	for i in stores.size():
		var area := Planner.area_of(stores[i])
		check(not area.grow(-0.05).intersects(Hall.BOSS_OFFICE) and Hall.room_rect().encloses(area), "%s steht im Weg" % stores[i].name)
		for j in i:
			check(not area.grow(-0.05).intersects(Planner.area_of(stores[j])), "Zwei Lagerplätze stehen ineinander")
	var moved := stores.filter(func(store: Store) -> bool: return store.global_position.z > 5.0 and store.slots.any(func(pallet: Pallet) -> bool: return pallet != null))
	check(moved.size() >= 2, "Die Ware ist beim Umräumen verschwunden")


func test_hall_stays_calm_and_uncluttered() -> void:
	await _start()
	# Tornamen und zwei Abstellflächen am Boden, Säulenschilder und Regalplätze reichen; kein Text steht zweimal.
	var texts := {}
	for label: Label3D in _game.hall.find_children("*", "Label3D", true, false):
		if Hall.room_rect().grow(-0.05).has_point(Vector2(label.global_position.x, label.global_position.z)) and label.global_position.y < Hall.HEIGHT:
			var text := label.text
			texts[text] = texts.get(text, 0) + 1
			check(RegEx.create_from_string("^(WE|WA) \\d$|^[ABC]\\d\\d?$|^Sonstige ab$|^Versand$").search(text) != null, "Überflüssiger Text in der Halle: %s" % text)
	for text: String in texts:
		check(texts[text] <= (2 if text[0] in "ABC" else 1), "%s hängt %d mal" % [text, texts[text]])


func test_evening_sun_is_only_drawn_where_it_shines() -> void:
	await _start()
	var camera := Camera3D.new()
	_game.add_child(camera)
	await _hold([], 40)
	var sun: Node3D = _game.get_node("EveningSun")
	sun.rotation_degrees = Vector3(-14, 290, 0)
	for case: Array in [[Vector3(0, 1.7, 16), -PI / 2, false], [Vector3(0, 1.7, 16), PI / 2, true], [Vector3(-36, 1.7, 16), -PI / 2, true], [Vector3(-10, 1.7, 40), PI, false], [Vector3(Hall.WEST - 12, 1.7, 16), -PI / 2, true]]:
		camera.global_transform = Transform3D(Basis(Vector3.UP, case[1]), case[0])
		check(_game.hall.sees_evening_sun(camera, sun) == case[2], "Abendsonne bei %s, Blick %.0f°: nicht %s" % [case[0], rad_to_deg(case[1]), case[2]])
	camera.queue_free()


func test_south_yard_leads_down_to_the_parking() -> void:
	await _start()
	var ramp := Entrance.RAMP
	var middle := ramp.get_center().y
	for step: Array in [[ramp.position.x - 1.0, Hall.YARD_Y], [ramp.get_center().x, (Hall.YARD_Y + Entrance.PARKING_Y) / 2], [ramp.end.x + 0.5, Entrance.PARKING_Y]]:
		check(absf(Hall.ground_at(Vector3(step[0], 0, middle)) - step[1]) < 0.01, "Boden bei x %.1f: %.2f" % [step[0], Hall.ground_at(Vector3(step[0], 0, middle))])
	# Zu Fuß trägt das Gefälle genau dort, wo man es sieht.
	var space := _game.get_world_3d().direct_space_state
	for x: float in [ramp.position.x + 3.0, ramp.get_center().x, ramp.end.x - 3.0]:
		var ray := PhysicsRayQueryParameters3D.create(Vector3(x, 2, middle), Vector3(x, -5, middle), Layers.WORLD | Layers.SLOPE)
		var hit := space.intersect_ray(ray)
		check(not hit.is_empty() and absf(hit.position.y - Hall.ground_at(Vector3(x, 0, middle))) < 0.06, "Gefälle bei x %.1f trägt nicht" % x)
	# Insel und Mauern liegen auf dem Platz, nicht im Weg der Lkw.
	check(Grounds.SOUTH_YARD.encloses(Grounds.ISLAND) and not Grounds.ISLAND.intersects(ramp), "Insel steht falsch")


func test_south_gates_stay_shut() -> void:
	await _start()
	var space := _game.get_world_3d().direct_space_state
	for x in Hall.SOUTH_GATES:
		var ray := PhysicsRayQueryParameters3D.create(Vector3(x, 1, Hall.MAX_SOUTH - 2), Vector3(x, 1, Hall.MAX_SOUTH + 1), Layers.WORLD)
		check(not space.intersect_ray(ray).is_empty(), "Tor bei %.1f ist offen" % x)
		for exit in Hall.SOUTH_EXITS:
			check(absf(x - exit) > Hall.SOUTH_GATE.x / 2 + 0.6, "Notausgang steht im Tor")


func test_way_from_the_entrance_is_bright_on_the_first_day() -> void:
	await _start()
	check(_game.hall.next_zone() != &"", "Halle ist schon ausgebaut")
	var per_row := func(lamp: Light3D) -> float: return lamp.light_energy / lamp.get_meta("rows")
	var brightest: float = _game.hall._lamps.map(per_row).max()
	for walk in Hall.WALKS:
		var over := _game.hall._lamps.filter(func(lamp: Light3D) -> bool: return (lamp.get_meta("area") as Rect2).intersects(walk))
		check(not over.is_empty() and over.any(func(lamp: Light3D) -> bool: return per_row.call(lamp) > brightest * 0.7), "Weg vom Eingang ist gedimmt")


## Ist die Halle voll, findet das Regal aus dem Wendeplatz keinen Platz: Es wird mit seiner Ware erstattet, statt in einem
## anderen zu stehen. Eine gemischte Palette darin bleibt.
func test_old_saves_pay_for_racks_without_a_place() -> void:
	await _start(true)
	var save := _game.to_save()
	save.layout = 3
	var planner: Planner = _game.get_node("Planner")
	var room := Hall.room_rect()
	for x in range(ceili(room.position.x), floori(room.end.x) + 1):
		for z in range(ceili(room.position.y), floori(room.end.y) + 1):
			for yaw: float in [0.0, PI / 2]:
				if planner.problem(&"regal", Vector3(x, 0, z), yaw) == "":
					var store: Store = _game.add_store(&"regal", Vector3(x, 0, z), yaw)
					var empty := []
					empty.resize(store.slots.size())
					save.racks.append([store.global_transform, empty])
	var racks: int = save.racks.size()
	var pallets: int = save.pallets.size()
	var slots := []
	slots.resize(save.racks[-1][1].size())
	slots[0] = [&"mehl", &"mehl"] as Array[StringName]
	slots[1] = [&"mehl", &"zucker"] as Array[StringName]
	save.racks.append([Transform3D(Basis.IDENTITY, Vector3(8.45, 0, 1)), slots])
	var money: int = save.money
	for turn in ["alt", "neu"]:
		_game.free()
		_game = load("res://scenes/main.tscn").instantiate()
		_game._saved = save
		var told: Array[String] = []
		_game.message.connect(func(text: String) -> void: told.append(text))
		add_child(_game)
		await physics_frames(5)
		check(_game.may_save, "%s: Lässt sich nicht sichern" % turn)
		var back := roundi(Planner.ITEMS[&"regal"].price + Goods.buy(&"mehl") * 2)
		check(_game.money == money + back, "%s: %d € statt %d €" % [turn, _game.money, money + back])
		check(told.any(func(text: String) -> bool: return "erstattet" in text) == (turn == "alt"), "%s: Meldungen %s" % [turn, told])
		save = _game.to_save()
		check(save.racks.size() == racks, "%s: %d statt %d Regale" % [turn, save.racks.size(), racks])
		check(save.pallets.size() == pallets + 1, "%s: %d statt %d Paletten" % [turn, save.pallets.size(), pallets + 1])


## Wo jetzt der BT wendet, standen Regale und Paletten. Beim Laden ziehen sie um, und nichts geht verloren.
func test_old_saves_leave_the_turning_place_free() -> void:
	await _start(true)
	for i in 2:
		_game.add_rack(Vector3(8.45 - i * 2.9, 0, 1), 0.0)
	var save := _game.to_save()
	save.layout = 3
	var crates: Array = save.pallets[0][1]
	for at: Vector3 in [Vector3(4.8, 0, -1.5), Vector3(8, 0, -1.5), Vector3(4.8, 0, 3), Vector3(9.6, 0, 3)]:
		save.pallets.append([Transform3D(Basis.IDENTITY, at), crates, false, false, true])
	# Hierhin zöge das erste Regal sonst um.
	var near := (_game.get_node("Planner") as Planner).nearest_free(&"regal", Vector3(8.45, 0, 1), 0.0)
	save.pallets.append([Transform3D(Basis.IDENTITY, near), crates, false, false, true])
	var racks: int = save.racks.size()
	var pallets: int = save.pallets.size()
	for turn in ["alt", "neu"]:
		_game.free()
		_game = load("res://scenes/main.tscn").instantiate()
		_game._saved = save
		var told: Array[String] = []
		_game.message.connect(func(text: String) -> void: told.append(text))
		add_child(_game)
		await physics_frames(5)
		check(_game.may_save, "Lässt sich nicht sichern")
		save = _game.to_save()
		check(save.racks.size() == racks and save.pallets.size() == pallets, "%s: %d von %d Regalen, %d von %d Paletten" % [turn, save.racks.size(), racks, save.pallets.size(), pallets])
		for rack: Array in save.racks:
			check(not Planner.area_of(get_tree().get_nodes_in_group("racks")[save.racks.find(rack)]).intersects(Areas.TURNING), "Regal steht noch im Wendeplatz")
		for rack: Rack in get_tree().get_nodes_in_group("racks"):
			for entry: Array in save.pallets:
				check(not Planner.area_of(rack).grow(0.3).has_point(Vector2(entry[0].origin.x, entry[0].origin.z)), "Regal steht in einer Palette bei %s" % entry[0].origin)
		check(save.pallets.all(func(entry: Array) -> bool: return not Areas.TURNING.has_point(Vector2(entry[0].origin.x, entry[0].origin.z))), "Palette steht noch im Wendeplatz")
		var kept: Array = save.pallets.map(func(entry: Array) -> StringName: return Flow.station_at(entry[0].origin))
		check(kept.count(Flow.BEREIT) == 2 and kept.count(Flow.VERSAND) == 2, "%s: Stehen auf %s" % [turn, kept])
		check(told.any(func(text: String) -> bool: return "BT" in text) == (turn == "alt"), "%s: Meldungen %s" % [turn, told])


## Der alte Versandplatz hatte zwölf Stellplätze, jetzt sind es acht: Was übrig ist, steht daneben auf freiem Boden.
func test_old_saves_keep_every_pallet_of_a_full_shipping_place() -> void:
	await _start(true)
	var save := _game.to_save()
	save.layout = 3
	var crates: Array = save.pallets[0][1]
	for x: float in [4.8, 6.4, 8.0, 9.6]:
		for z: float in [3.0, 5.0, 7.0]:
			save.pallets.append([Transform3D(Basis.IDENTITY, Vector3(x, 0, z)), crates, false, false, true])
	var pallets: int = save.pallets.size()
	_game.free()
	_game = load("res://scenes/main.tscn").instantiate()
	_game._saved = save
	add_child(_game)
	await physics_frames(5)
	var spots: Array = _game.to_save().pallets.map(func(entry: Array) -> Vector3: return entry[0].origin)
	check(_game.may_save and spots.size() == pallets, "%d von %d Paletten" % [spots.size(), pallets])
	check(spots.filter(func(at: Vector3) -> bool: return Flow.station_at(at) == Flow.VERSAND).size() == Flow.room(Flow.VERSAND), "Versandplatz ist nicht voll")
	for i in spots.size():
		check(not Areas.TURNING.has_point(Vector2(spots[i].x, spots[i].z)), "Palette im Wendeplatz: %s" % spots[i])
		for k in i:
			check(spots[i].distance_to(spots[k]) > 1.0, "Zwei Paletten ineinander: %s und %s" % [spots[i], spots[k]])


func test_old_saves_leave_the_new_rooms_free() -> void:
	await _start()
	var save := _game.to_save()
	check(save.layout == Hall.LAYOUT, "Spielstand kennt den Umbau nicht")
	save.erase("layout")
	var room := Hall.BOSS_OFFICE.get_center()
	var gate := Hall.KEPT_CLEAR[1].get_center()
	var crates: Array = save.pallets[0][1]
	var pallets: int = save.pallets.size() + 3
	for at: Vector2 in [room, room + Vector2(2, 3), gate]:
		save.pallets.append([Transform3D(Basis.IDENTITY, Vector3(at.x, 0, at.y)), crates, false])
	for entry: Array in save.vehicles:
		entry[1].origin = Vector3(room.x + 2.5, 0, room.y)
	save.player[0] = Vector3(30, 0.05, 0)
	for pallet in get_tree().get_nodes_in_group("pallets"):
		pallet.free()
	for vehicle in get_tree().get_nodes_in_group("vehicles"):
		vehicle.free()
	_game.from_save(save)
	await physics_frames(3)
	var things := get_tree().get_nodes_in_group("pallets") + get_tree().get_nodes_in_group("vehicles")
	check(get_tree().get_nodes_in_group("pallets").size() >= pallets, "Paletten verloren")
	for thing: Node3D in things + [_player]:
		var at := Vector2(thing.global_position.x, thing.global_position.z)
		check(not Hall.KEPT_CLEAR.any(func(kept: Rect2) -> bool: return kept.has_point(at)) and Hall.room_rect().has_point(at), "%s steckt fest: %s" % [thing.name, thing.global_position])
	for i in things.size():
		for k in i:
			if things[i] is Vehicle or things[k] is Vehicle:
				check(things[i].global_position.distance_to(things[k].global_position) > 1.0, "%s steht in %s" % [things[i].name, things[k].name])


func test_steps_lead_up_to_the_emergency_exits() -> void:
	await _start()
	for place: Array in [[Vector3(Hall.SOUTH_EXITS[0], 0, Hall.MAX_SOUTH + 0.6), 0.0], [Vector3(Hall.WEST - 0.6, 0, Hall.WEST_EXIT), -PI / 2]]:
		var out := Basis(Vector3.UP, place[1]) * Vector3.BACK
		_player.global_position = place[0] + out * 3.2 + Vector3(0, Hall.YARD_Y + 0.05, 0)
		_player.rig.yaw = place[1]
		await physics_frames(10)
		check(absf(_player.global_position.y - Hall.YARD_Y) < 0.06, "Steht nicht unten: %s" % _player.global_position)
		await _hold([KEY_W], 150)
		check(absf(_player.global_position.y) < 0.12, "Kommt die Stufen nicht hinauf: %s" % _player.global_position)
		check(Noises.step_at(_player.global_position) == &"step_concrete", "Beton klingt wie Hallenboden")
	check(VehicleSounds.bridges.size() == _game.hall.trucks.size(), "Nicht jedes Tor hat ein klingendes Blech")


func test_old_save_with_things_in_the_yard_lands_on_its_ground() -> void:
	await _start()
	var save := _game.to_save()
	var out := Transform3D(Basis.IDENTITY, Vector3(Hall.WEST - 14.0, 0, 12.5))
	for entry: Array in save.vehicles:
		if entry[0] == "Fahrrad":
			entry[1] = out
	save.pallets.append([out.translated(Vector3(0, 0, 6)), save.pallets[0][1], false])
	save.player[0] = Vector3(Hall.WEST - 14.0, 0, 16)
	_game.from_save(save)
	await physics_frames(5)
	var bikes := get_tree().get_nodes_in_group("vehicles").filter(func(each: Vehicle) -> bool: return each is Bicycle and each.global_position.x < Hall.WEST)
	check(bikes.size() == 1 and is_equal_approx(bikes[0].global_position.y, Hall.YARD_Y), "Fahrrad schwebt über dem Hof")
	check(get_tree().get_nodes_in_group("pallets").any(func(each: Pallet) -> bool:
		return each.global_position.x < Hall.WEST - 10.0 and is_equal_approx(each.global_position.y, Hall.YARD_Y)), "Palette schwebt über dem Hof")


func test_nobody_falls_out_of_an_empty_dock() -> void:
	await _start()
	var truck: Truck = _game.hall.trucks[2]
	truck._leave()
	truck.set_physics_process(false)
	truck.global_position += Vector3(-30, 0, 0)
	await _frames(120)
	_player.global_position = Vector3(Hall.WEST + 2.0, 0.05, truck._z)
	_player.rig.yaw = PI / 2
	await _hold([KEY_W], 120)
	check(_player.global_position.x > Hall.WEST - 0.3 and absf(_player.global_position.y) < 0.05, "Aus dem Tor gefallen: %s" % _player.global_position)


func test_ground_leaves_room_for_the_sunken_parking() -> void:
	await _start()
	for hole: Rect2 in [Entrance.PIT, Entrance.RAMP]:
		var parts := Grounds._around(Rect2(-500, -500, 1000, 1000), [Entrance.PIT, Entrance.RAMP] as Array[Rect2])
		check(parts.all(func(part: Rect2) -> bool: return not part.grow(-0.01).intersects(hole)), "Wiese liegt über dem Parkplatz")
		check(is_equal_approx(parts.reduce(func(sum: float, part: Rect2) -> float: return sum + part.get_area(), 0.0),
				1000000.0 - Entrance.PIT.get_area() - Entrance.RAMP.get_area()), "Lücken in der Wiese")


func test_gates_are_high_enough_for_the_biggest_truck() -> void:
	await _start()
	check(Hall.DOCK_HEIGHT >= 3.2, "Tore zu niedrig: %.2f m" % Hall.DOCK_HEIGHT)


func test_unlocking_floor_is_celebrated_in_plan() -> void:
	starts_new = true
	await _start()
	starts_new = false
	_tap(KEY_TAB)
	await physics_frames(60)
	check(_player.rig.is_plan(), "nicht in der Planung")
	_game.money = 3000
	var seen: Array[String] = []
	_game.built.connect(func() -> void: seen.append_array(_game.get_children().filter(func(n: Node) -> bool:
		return n is Label3D and n.text.ends_with("m²")).map(func(n: Label3D) -> String: return n.text)))
	check(_game.extend_hall(), "Erweiterung abgelehnt")
	check(seen.is_empty(), "Gefeiert, bevor die Fläche frei ist")
	await physics_frames(280)
	check(seen == (["+%d m²" % roundi((Areas.ZONES[Hall.ZONE_ORDER[0]] as Rect2).get_area())] as Array[String]), "Kein Abschluss gefeiert: %s" % [seen])
	# Dieselbe Halle ohne Bewegung gebaut: Alles muss an derselben Stelle stehen.
	var place := func(part: Node) -> Array:
		return [(part as Node3D).position, (part as Node3D).visible] if part is Node3D else []
	var grown := _game.hall._content.get_children().map(place)
	await _game.hall.rebuild(true)
	_game.set_quality(_game._quality)
	# Das Dach blendet die Planung erst im nächsten Bild aus.
	await physics_frames(5)
	var built := _game.hall._content.get_children()
	check(grown.size() == built.size(), "%d Teile statt %d" % [grown.size(), built.size()])
	for i in mini(grown.size(), built.size()):
		check(grown[i] == place.call(built[i]), "%s: %s statt %s" % [built[i].name, grown[i], place.call(built[i])])


func test_whole_crew_files_exist() -> void:
	for i in Crew.LOOKS.size():
		for file in Avatar.files(Crew.outfit(i)):
			check(ResourceLoader.exists(file), "%s fehlt" % file)


func test_delivery_arrives() -> void:
	await _start()
	var before := _pallets().size()
	var money := _game.money
	check(_game.order_goods(&"zitronen"), "Bestellung abgelehnt")
	check(_game.money == money - ceili(Goods.CATALOG[&"zitronen"].buy * Pallet.MAX_CRATES), "falscher Preis: %d" % (money - _game.money))
	await physics_frames(330)
	check(_pallets().size() == before + 1, "Lieferung fehlt")
	var fresh: Pallet = _pallets()[-1]
	check(fresh.global_position.x < Hall.WEST, "Lieferung kommt nicht aus dem Lkw")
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
				if away.x < 1.2 and away.z < 0.8 and away.y < 1.0:
					check(false, "Lieferung auf Platz %d rollt durch eine Palette" % slot)
					return


## shelves: Alle Waren gehören ins Regal, für die Tests rund um Regale, Hubmast und Fachanzeige.
## Die Szenen hier stellen Obstaufträge nach; Regalware in eigenen Verpackungen prüft pack_order_test.
func test_whole_big_jack_is_louder_and_deeper_than_the_small_one() -> void:
	await _start()
	var small: PalletJack = _vehicle("Ameise")
	var big: LongJack = _game.add_vehicle(LongJack.new(), Vector3(16, 0, 4), 0.0)
	_player.global_position = Vector3(12, 0, 4)
	await physics_frames(5)
	check(small.sounds.motor.stream == Noises.stream(&"motor") and big.sounds.motor.stream == Noises.stream(&"bt_motor"), "Beide klingen gleich")
	for part: String in ["motor", "roll"]:
		check(Noises.LOOPS["bt_" + part].volume >= Noises.LOOPS[part].volume + 4.0, "%s des BT ist nicht lauter" % part)
	check(not big.sounds.motor.playing, "Der leere BT brummt")
	Noises._playing.clear()
	_player.enter(big)
	await physics_frames(110)
	check(Noises._playing.any(func(one: Variant) -> bool: return is_instance_valid(one) and one.stream == Noises.stream(&"bt_on")), "Das Schütz zieht nicht an")
	check(big.sounds.motor.playing, "Eingeschaltet ist der BT stumm")
	big.speed = big.max_forward
	await physics_frames(4)
	check(big.sounds.empty.playing and not big.sounds.heavy.playing, "Leere Gabel klappert nicht")
	big.speed = 0.0
	for i in 3:
		big.grab(Pallet.create(&"aepfel", Pallet.MAX_CRATES))
		check(is_equal_approx(big.sounds._weight(), (i + 1) / 3.0), "%d Paletten wiegen %.2f" % [i + 1, big.sounds._weight()])
	big.speed = big.max_forward
	await physics_frames(4)
	check(big.sounds.heavy.playing and not big.sounds.empty.playing, "Volle Gabel klappert leer")
	big.speed = 0.0
	_player.leave()
	await physics_frames(90)
	check(not big.sounds.motor.playing, "Abgestellt brummt der BT weiter")


func test_whole_crank_turns_load_creaks_and_empty_jack_coasts_without_motor() -> void:
	await _start()
	var small: PalletJack = _vehicle("Ameise")
	var big: LongJack = _game.add_vehicle(LongJack.new(), Vector3(16, 0, 4), 0.0)
	_player.enter(big)
	await physics_frames(5)
	check(not big.sounds.crank.playing, "Die Kurbel läuft ohne Einschlag")
	for i in 6:
		# Der Fahrer stellt je Bild einen Schritt zurück.
		big.steer += 3.0 * big.steer_speed / 60.0
		await physics_frames(1)
	check(big.sounds._cranking > 0.1, "Die Kurbel hört den Einschlag nicht")
	_player.leave()
	await physics_frames(60)
	check(not big.sounds.crank.playing, "Die Kurbel läuft weiter")
	small.sounds.sway = 1.0
	await physics_frames(5)
	check(not small.sounds.creak.playing, "Die leere Gabel knarrt")
	small.grab(Pallet.create(&"aepfel", Pallet.MAX_CRATES))
	await physics_frames(5)
	check(small.sounds.creak.playing, "Kippelnde Ladung ist stumm")
	small.sounds.sway = 0.0
	_player.enter(small)
	await physics_frames(5)
	small.speed = small.max_forward
	await physics_frames(3)
	check(small.sounds._power == 1.0 and small.sounds.motor.playing, "Der Motor zieht nicht")
	small.speed = 0.0
	_player.leave()
	check(small.driver == null, "Nicht abgestiegen")
	for i in 30:
		small.speed = small.max_forward
		await physics_frames(1)
	check(small.sounds._power == 0.0 and small.sounds._roll.playing and not small.sounds.motor.playing, "Leer rollt sie nicht ohne Motor aus")
	check(not small.sounds.creak.playing, "Ruhige Ladung knarrt")


func test_whole_hand_jack_walks_along_and_its_tiller_snaps_up() -> void:
	await _start()
	var jack: PalletJack = _vehicle("Ameise")
	# Die Klasse HandJack kommt aus einem anderen Zweig.
	jack.sounds._hand = true
	_player.global_position = jack.global_position + Vector3(1.2, 0.05, 0)
	await physics_frames(3)
	var heard := func(id: StringName) -> bool:
		return Noises._playing.any(func(one: Variant) -> bool: return is_instance_valid(one) and one.stream == Noises.stream(id))
	Noises._playing.clear()
	_player.enter(jack)
	await physics_frames(3)
	check(heard.call(&"tiller_grab"), "Deichsel fassen ist stumm")
	jack.sounds._walk(VehicleSounds.STRIDE + 0.1)
	check(heard.call(Noises.step_at(_player.global_position)), "Neben der Hand-Ameise geht niemand")
	_player.leave()
	await physics_frames(3)
	check(heard.call(&"tiller_up"), "Die Deichsel schnappt stumm hoch")


func test_whole_landing_follows_height_ground_and_goods() -> void:
	await _start()
	var heard := func(fall: float, load: int) -> Array:
		Noises._playing.clear()
		Noises._last.clear()
		LandNoises.land(_player, fall, load)
		var ids := []
		for id: StringName in [&"land", &"land_wood", &"land_metal", &"land_heavy", &"land_load"]:
			if Noises._playing.any(func(one: AudioStreamPlayer3D) -> bool: return one.stream == Noises.stream(id)):
				ids.append(id)
		return ids
	_player.global_position = Vector3(12, 0, 4)
	await physics_frames(3)
	check(heard.call(1.0, 0) == [], "Ein Schritt klingt wie eine Landung")
	check(heard.call(3.0, 0) == [&"land"], "Beton: %s" % [heard.call(3.0, 0)])
	check(heard.call(7.0, 2) == [&"land", &"land_heavy", &"land_load"], "Hoch mit Ware: %s" % [heard.call(7.0, 2)])
	var pallet := Pallet.create()
	_game.add_child(pallet)
	pallet.global_position = Vector3(12, 0, 8)
	_player.global_position = Vector3(12, 0.2, 8)
	await physics_frames(3)
	check(LandNoises.ground(_player) == &"land_wood", "Auf der Palette: %s" % LandNoises.ground(_player))


func test_hud_pallets_of_an_order_rise_and_less_money_is_quieter() -> void:
	var sounds := Sounds.new()
	add_child(sounds)
	var last := 0.0
	for number in range(1, 7):
		sounds.pallet_ready(number)
		var pitch: float = sounds._players[&"ready"].pitch_scale
		check(pitch > last, "Palette %d klingt nicht höher" % number)
		last = pitch
	check(Sounds.VOLUMES[&"payout_less"] < Sounds.VOLUMES[&"payout"], "Weniger Geld klingt genauso groß")
	sounds.queue_free()


func test_whole_pushed_pallet_scrapes_empty_and_drags_full_then_falls_silent() -> void:
	await _start()
	for many: int in [0, Pallet.MAX_CRATES]:
		var pallet := Pallet.create(&"aepfel", many) if many else Pallet.create()
		_game.add_child(pallet)
		pallet.global_position = _player.global_position + Vector3(0, 0, -2)
		for i in 30:
			PalletNoises.push(pallet, 1.2)
			await physics_frames(1)
		var noises: PalletNoises = pallet.get_node("PalletNoises")
		check(noises._scrape.playing and noises._drag.playing == (many > 0), "%d Kisten: falsches Schaben" % many)
		if many:
			check(noises._drag.level > noises._scrape.level + 3.0, "Voll schabt es wie leer")
		await physics_frames(40)
		check(pallet.get_node_or_null("PalletNoises") == null, "Es schabt weiter, obwohl niemand schiebt")
		Noises._playing.clear()
		PalletNoises.set_down(pallet)
		check(Noises._playing[0].stream == Noises.stream(&"pallet_down_full" if many else &"pallet_down"), "Falsch abgesetzt")
		pallet.queue_free()


func test_whole_hall_is_heard_through_the_passage_only_from_inside_the_building() -> void:
	await _start()
	var sounds: HallSounds = _game.get_node("HallSounds")
	var room: Rect2 = Entrance.AREAS[0]
	HallSounds.passages.assign([Vector3(room.end.x, 1.5, room.get_center().y)])
	_player.global_position = Vector3(0, 0, 6)
	await physics_frames(5)
	check(sounds._passage and not sounds._passage.playing, "In der Halle rauscht der Durchgang")
	_player.global_position = Vector3(room.get_center().x, 0, room.get_center().y)
	await physics_frames(10)
	check(sounds._passage.playing, "Im Flur hört man die Halle nicht")
	HallSounds.passages.clear()
	var eye := _player.rig.camera.global_position
	HallSounds.fans.assign([eye + Vector3(2, 1, 0), eye + Vector3(30, 1, 0)])
	await physics_frames(5)
	check(sounds._fan.playing and sounds._fan.global_position.distance_to(eye) < 3.0, "Der nahe Lüfter steht")
	HallSounds.fans.assign([eye + Vector3(9, 1, 0)])
	await physics_frames(5)
	check(not sounds._fan.playing, "Der Lüfter ist im ganzen Haus zu hören")
	HallSounds.fans.clear()


func test_whole_tiles_concrete_and_dock_plates_sound_where_they_lie() -> void:
	await _start()
	var here := Vector3(14, 0, 4)
	check(Noises.step_at(here) == &"step", "In der Halle klingt der Schritt falsch")
	Noises.lay(&"probe", &"step_tile", [Rect2(13, 3, 2, 2)])
	check(Noises.step_at(here) == &"step_tile", "Auf Fliesen klingt es wie in der Halle")
	Noises.lay(&"probe", &"step_tile", [])
	Noises.lay(&"probe", &"step_concrete", [Rect2(13, 3, 2, 2)])
	Noises.lay(&"probe 2", &"step_concrete", [Rect2(0, 0, 1, 1)])
	check(Noises.step_at(here) == &"step_concrete", "Auf der Betontreppe klingt es wie in der Halle")
	Noises.lay(&"probe", &"step_concrete", [])
	Noises.lay(&"probe 2", &"step_concrete", [])
	check(Noises.step_at(here) == &"step", "Aufgeräumt klingt es noch nach Beton")
	VehicleSounds.bridges.assign([Rect2(-50, -50, 100, 100)])
	for vehicle: Vehicle in [_vehicle("Ameise"), _game.add_vehicle(LongJack.new(), Vector3(16, 0, 4), 0.0)]:
		vehicle.sounds._on_bridge.assign([false, false])
		Noises._playing.clear()
		vehicle.sounds._cross_bridges(2.0)
		var wanted := &"dock_plate_big" if vehicle is LongJack else &"dock_plate"
		check(Noises._playing.any(func(one: AudioStreamPlayer3D) -> bool: return one.stream == Noises.stream(wanted)), "%s fehlt" % wanted)
		Noises._playing.clear()
		vehicle.sounds._cross_bridges(2.0)
		check(Noises._playing.is_empty(), "Auf der Brücke schlägt es dauernd")
	VehicleSounds.bridges.clear()


func _start(shelves := false) -> void:
	Goods.moved = {}
	Goods.only_fruit = true
	if shelves:
		for good: StringName in Goods.CATALOG:
			Goods.moved[good] = &"regal"
	_game = add_scene("res://scenes/main.tscn")
	_player = _game.get_node("Player")
	# Kein Schauer mitten in einem Test, der Löhne nachrechnet.
	_game.weather._left = INF
	# Der Zeiger bleibt sonst da, wo ihn der vorige Test gelassen hat.
	var home := InputEventMouseMotion.new()
	Input.parse_input_event(home)
	Input.flush_buffered_events()
	await physics_frames(5)


func _vehicle(title: String) -> Vehicle:
	if title == "Gabelstapler":
		# Im neuen Spiel kommt er erst mit Gang 1.
		_game.lend_forklift()
	return get_tree().get_nodes_in_group("vehicles").filter(func(v: Vehicle) -> bool: return v.title == title)[0]


func _pallets() -> Array:
	return get_tree().get_nodes_in_group("pallets")


func clean_up() -> void:
	Goods.moved = {}
	Goods.only_fruit = false
	await super()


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


func test_plan_pointing_at_goods_finds_them_in_the_racks() -> void:
	await _start(true)
	var bar: PlanBar = _game.get_node("Hud")._plan
	_tap(KEY_TAB)
	await _frames(120)
	var racks := get_tree().get_nodes_in_group("racks")
	var good := &"aepfel"
	bar.point_at(bar._goods[good])
	await _frames(3)
	var found := 0
	for rack: Rack in racks:
		var there := rack.amount_of(good)
		found += there
		check((rack.tag.modulate == Rack.FOUND) == (there > 0), "%s: %d Äpfel, Schild %s" % [rack.name, there, rack.tag.text])
		check((rack.tag.transparency > 0.5) == (there == 0), "%s: falsch ausgeblendet" % rack.name)
		if there:
			check("%d×" % there in rack.tag.text, "Menge fehlt: %s" % rack.tag.text)
	check(found > 0, "im Startlager liegen keine Äpfel im Regal")
	_tap(KEY_TAB)
	await _frames(120)
	check(Rack.sought == &"", "Suche läuft nach der Planung weiter")
	# Halb verdeckte Schilder rücken ein Stück zur Seite, ganz verdeckte bleiben bei ihrem Regal.
	var card: Array[Rect2] = [Rect2(0, 0, 300, 300)]
	var screen := Rect2(0, 0, 1280, 720)
	check(PlanMarks.beside(Rect2(280, 100, 60, 20), screen, card) == 30.0, "rückt nicht neben die Karte")
	check(PlanMarks.beside(Rect2(100, 100, 60, 20), screen, card) == 0.0, "rückt zu weit weg")
	check(PlanMarks.beside(Rect2(500, 100, 60, 20), screen, card) == 0.0, "rückt ohne Grund")


func test_plan_gate_signs_show_the_truck_load() -> void:
	await _start(true)
	_game.truck_at(0).loads = 4
	_game.truck_at(1).loads = Truck.CAPACITY
	_tap(KEY_TAB)
	await _frames(120)
	for lane in 2:
		var colors: PackedColorArray = _game.marks._loads[lane].get_shader_parameter("fields")
		var lit := Array(colors).filter(func(color: Color) -> bool: return color != Rack.FREE)
		check(lit.size() == [4, Truck.CAPACITY][lane], "WA %d zeigt %d Paletten" % [lane + 1, lit.size()])
		check(lit[0] == [PlanMarks.WAITING, PlanMarks.EARNED][lane], "WA %d: falsche Farbe" % (lane + 1))
		check(_game.marks._loads[lane].get_shader_parameter("count") == Truck.CAPACITY, "falsche Zahl der Felder")


func test_plan_tags_fit_their_rack() -> void:
	await _start(true)
	var rack: Rack = get_tree().get_first_node_in_group("racks")
	var tag: Label3D = rack.get_node("Tag")
	check(not tag.visible, "Regalschild ist zu Fuß zu sehen")
	# Rücken an Rücken stehen die Mitten 2 m auseinander.
	for view: Array in [[0.0, Rack.LENGTH], [PI / 2, 1.95], [PI, Rack.LENGTH], [-PI / 2, 1.95]]:
		rack.show_tag(1.0, rack.global_rotation.y + view[0])
		check(tag.visible and "/15" in tag.text, "Belegung fehlt: %s" % tag.text)
		var font := tag.font if tag.font else ThemeDB.fallback_font
		var size := font.get_multiline_string_size(tag.text, HORIZONTAL_ALIGNMENT_CENTER, -1, tag.font_size).x
		var width := (size + tag.outline_size) * tag.pixel_size
		check(width > 0.1 and width < view[1], "Schild ragt über das Regal: %.2f m" % width)


func test_plan_racks_show_bars_and_numbers_on_demand() -> void:
	await _start(true)
	_tap(KEY_TAB)
	await physics_frames(90)
	var rack: Rack = _racks()[0]
	check(rack.tag.visible and rack.tag.text == "" and rack._bar.is_visible_in_tree(), "Regal zeigt '%s'" % rack.tag.text)
	_tap(KEY_F1)
	await physics_frames(10)
	check("/15" in rack.tag.text, "F1 zeigt keine Zahl: '%s'" % rack.tag.text)
	_tap(KEY_F1)
	await physics_frames(10)
	var spot := rack.tag_rect(_player.rig.camera)
	check(spot.size.is_finite() and spot.size.y > 1.0 and spot.size.x > spot.size.y, "Platz des Balkens: %s" % spot)
	rack.hovered = true
	await physics_frames(2)
	check("/15" in rack.tag.text, "Gezeigtes Regal ohne Text: '%s'" % rack.tag.text)
	rack.hovered = false
	Rack.sought = &"aepfel"
	await physics_frames(2)
	for one: Rack in _racks():
		check((one.tag.text != "") == (one.amount_of(&"aepfel") > 0), "Suche nach Äpfeln: '%s'" % one.tag.text)
	Rack.sought = &""
	_player.rig.zoom_target = CameraRig.PLAN_NEAR
	await physics_frames(90)
	check("/15" in rack.tag.text, "Nah dran fehlt der Text")


func test_plan_built_rack_glows_even_if_its_goods_vanish() -> void:
	await _start(true)
	_tap(KEY_TAB)
	await physics_frames(30)
	var rack := _game.add_rack(Vector3(16, 0, 14), 0.0)
	var pallet := _game._add_pallet([&"aepfel"], Transform3D())
	rack.put(pallet, 0)
	pallet.reparent(rack)
	(_game.get_node("Planner") as Planner)._settle(rack)
	await physics_frames(5)
	pallet.free()
	rack.slots[0] = null
	# Ein Skriptfehler dabei macht den Test von selbst rot.
	await physics_frames(60)
	check(rack.find_children("*", "MeshInstance3D", true, false).all(func(part: MeshInstance3D) -> bool: return part.material_overlay == null), "Regal leuchtet weiter")


func test_delivery_free_slots_match_the_pallets_on_the_floor() -> void:
	await _start()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for round in 12:
		var pallet := _game._add_pallet([&"aepfel"], Transform3D())
		var spot := Hall.inbound_slot(rng.randi_range(0, Report.INBOUND_SLOTS - 1))
		pallet.global_position = spot + Vector3(rng.randf_range(-2.2, 2.2), rng.randf_range(0.0, 2.0), rng.randf_range(-2.2, 2.2))
		var expected: Array[int] = []
		for slot in Report.INBOUND_SLOTS:
			if not _game.is_reserved(slot) and _pallets().all(func(one: Pallet) -> bool: return one.global_position.distance_to(Hall.inbound_slot(slot)) > 1.5):
				expected.append(slot)
		check(_game.free_inbound_slots() == expected, "frei: %s statt %s" % [_game.free_inbound_slots(), expected])


func test_delivery_contents_follow_every_change_of_the_crates() -> void:
	await _start()
	var pallet := _game._add_pallet([&"aepfel", &"gurken"], Transform3D(Basis.IDENTITY, Vector3(0, 0, 8)))
	check(pallet.contents() == {&"aepfel": 1, &"gurken": 1}, "am Anfang: %s" % pallet.contents())
	pallet.add_crate(&"gurken")
	check(pallet.contents() == {&"aepfel": 1, &"gurken": 2}, "nach dem Packen: %s" % pallet.contents())
	pallet.remove_crate(&"aepfel")
	check(pallet.contents() == {&"gurken": 2}, "nach dem Nehmen: %s" % pallet.contents())
	pallet.crates.assign([&"zitronen"])
	check(pallet.contents() == {&"zitronen": 1}, "nach dem Laden: %s" % pallet.contents())
	pallet.crates.clear()
	check(pallet.contents().is_empty(), "leer: %s" % pallet.contents())


func test_whole_upgrade_wall_fills_when_someone_looks() -> void:
	await _start()
	var wall: UpgradeWall = _game.get_node("UpgradeWall")
	check(UpgradeWall.GRID.size() == 2 * UpgradeWall.COLUMNS and UpgradeWall.GRID.keys().all(func(id: StringName) -> bool: return Progress.UPGRADES.has(id)), "Wand passt nicht zu den Ausbauten")
	_player.global_position = Vector3(15, 0, 5)
	for id: StringName in UpgradeWall.GRID:
		var most: int = Progress.UPGRADES[id].max
		check(UpgradeWall.GRID[id].x * UpgradeWall.GRID[id].y >= most, "%s hat zu wenig Platz" % id)
		_game.progress.owned[id] = most
	await physics_frames(5)
	check(wall.shown(&"schuhe") == 0, "füllt sich, obwohl niemand hinsieht")
	_player.global_position = Vector3(19.5, 0, 33.8)
	await physics_frames(60)
	for id: StringName in UpgradeWall.GRID:
		check(wall.shown(id) == Progress.UPGRADES[id].max, "%s: %d im Fach" % [id, wall.shown(id)])
		for piece: Node3D in wall._items[id]:
			check(piece.scale.is_equal_approx(Vector3.ONE), "%s stellt sich nicht ganz auf" % id)
	for text: Label3D in wall.find_children("*", "Label3D", true, false):
		var wide := text.get_aabb().size.x
		check(wide < UpgradeWall.WIDTH and (text.text == "AUSBAUTEN" or wide < 0.66), "%s ist zu breit: %.2f m" % [text.text, wide])


func _aim_at(wall: UpgradeWall, id: StringName) -> void:
	var spot := wall.to_global(UpgradeWall._corner(id) + Vector3(UpgradeWall.CELL.x / 2, UpgradeWall.CELL.y / 2, UpgradeWall.DEPTH))
	_player.global_position = Vector3(spot.x, 0, spot.z) + wall.global_basis.z * 1.5
	var way := spot - (_player.global_position + Vector3.UP * Player.EYE_HEIGHT)
	_player.rig.yaw = atan2(-way.x, -way.z)
	_player.rig.pitch = atan2(way.y, Vector2(way.x, way.z).length())


func test_hall_gets_furnished_with_the_level() -> void:
	await _start()
	var fittings := _game.fittings
	var hud: Hud = _game.get_node("Hud")
	await _frames(5)
	check(Fittings.LIST.all(func(one: Dictionary) -> bool: return not fittings.has(one.id)), "Stufe 1 ist schon ausgestattet")
	_game.progress.level = 5
	await _frames(5)
	check(fittings.has(&"racks") and not fittings.has(&"floor"), "Falsche Ausstattung auf Stufe 5")
	check("Licht über den Reihen" in texts_of(hud._notices), "Nicht gemeldet: %s" % texts_of(hud._notices))
	_game.progress.level = 15
	await _frames(180)
	var high: float = fittings._high.map(func(part: GeometryInstance3D) -> float: return part.get_aabb().size.z).max()
	check(Fittings.LIST.all(func(one: Dictionary) -> bool: return fittings.has(one.id)), "Auf Stufe 15 fehlt etwas")
	check(Hall._polish == 1.0, "Boden nicht versiegelt")
	for part in fittings._high:
		var box := part.global_transform * part.get_aabb()
		check(box.position.y > 3.5 and box.end.y <= Hall.HEIGHT + 0.01, "%s hängt falsch: %s" % [part.name, box])
	# Von oben verdeckt nichts den Blick in die Halle.
	_player.rig.toggle_plan()
	await _frames(150)
	check(fittings._high.all(func(part: GeometryInstance3D) -> bool: return not part.visible), "Ausstattung verdeckt die Planung")
	_game.progress.level = 1
	await _frames(5)
	check(fittings._parts.is_empty() and Hall._polish == 0.0, "Neuer Standort beginnt nicht leer")


func test_whole_upgrade_wall_sells_what_you_look_at() -> void:
	await _start()
	var wall: UpgradeWall = _game.get_node("UpgradeWall")
	_game.progress.level = 2
	for id: StringName in UpgradeWall.GRID:
		_aim_at(wall, id)
		_game.money = 0
		await physics_frames(2)
		check(_player.aimed_upgrade() == id, "%s nicht anvisiert, sondern '%s'" % [id, _player.aimed_upgrade()])
		check(not _player.prompt().begins_with("E "), "%s ohne Geld angeboten" % id)
		_game.money = _game.progress.price(id)
		var open := _game.progress.is_unlocked(id)
		check(_player.prompt().begins_with("E ") == open, "%s: '%s'" % [id, _player.prompt()])
		await _tap(KEY_E)
		check(_game.progress.count(id) == int(open), "%s: Kauf falsch" % id)
	# Gedrückt halten kauft weiter, bis das Geld aus ist.
	_game.progress.level = 5
	_game.progress.owned.clear()
	_game.money = 2500
	_aim_at(wall, &"schuhe")
	await _hold([KEY_E], 150)
	var held := _game.progress.count(&"schuhe")
	check(held >= 4 and _game.money < _game.progress.price(&"schuhe"), "Halten kauft %d Stufen, übrig %d €" % [held, _game.money])
	_game.money = 100000
	await _hold([], 60)
	check(_game.progress.count(&"schuhe") == held, "Kauft nach dem Loslassen weiter")
	_player.global_position = Vector3(15, 0, 5)
	await physics_frames(2)
	check(_player.aimed_upgrade() == &"", "Wand aus der Ferne bedient")


func test_building_staff_walks_around_each_other() -> void:
	await _start()
	var crew: Crew = _game.get_children().filter(func(node: Node) -> bool: return node is Crew)[0]
	_game.progress.owned[&"personal"] = 8
	await _frames(20)
	var resting := crew._members.filter(func(member: CrewMember) -> bool: return member.is_resting())
	check(not resting.is_empty() and resting.all(func(member: CrewMember) -> bool: return member._avatar._cup.visible), "kein Kaffee in der Pause")
	# Aufeinander zu, auf derselben Linie.
	_game.orders.clear()
	await _frames(5)
	var one: CrewMember = resting[-1]
	var two: CrewMember = resting[-2]
	var a := Vector3(0, 0, 4)
	var b := Vector3(0, 0, 10)
	one.position = a
	two.position = b
	one.rest(b)
	two.rest(a)
	var nearest := INF
	for i in 60 * 9:
		await physics_frames(1)
		nearest = minf(nearest, one.position.distance_to(two.position))
	check(one.position.distance_to(b) < 0.3 and two.position.distance_to(a) < 0.3, "kommen nicht an: %s, %s" % [one.position, two.position])
	check(nearest > 0.42, "laufen ineinander: %.2f m" % nearest)


func test_plan_staff_tags_do_not_overlap() -> void:
	await _start()
	var crew: Crew = _game.get_children().filter(func(node: Node) -> bool: return node is Crew)[0]
	_game.progress.owned[&"personal"] = 8
	_player.global_position = Vector3(-15, 0, -5)
	_tap(KEY_TAB)
	await physics_frames(90)
	check(crew._break_tag.visible and crew._break_tag.text.begins_with("Pause: "), "kein Schild für die Pause")
	# Alle dicht beieinander: Auch dann muss jedes Schild lesbar sein.
	var tags: Array[Label3D] = [crew._break_tag]
	for i in crew.members().size():
		var member := crew.members()[i]
		member.order = _game.orders[0]
		member.position = Vector3(-14.0 + i * 0.3, 0, -5)
		member.tag.show()
		member.tag.text = "%s\n#1 · 50 %%" % member.nickname
		tags.append(member.tag)
	crew.set_process(false)
	for i in 120:
		crew._spread_tags(1.0 / 60.0)
	var camera := _player.rig.camera
	var rects: Array[Rect2] = []
	for tag in tags:
		if not tag.visible:
			continue
		var depth := -(camera.global_transform.affine_inverse() * tag.global_position).z
		var px := camera.get_viewport().get_visible_rect().size.y / (2.0 * tan(deg_to_rad(camera.fov) / 2.0) * depth)
		var size := Crew.tag_size(tag) * px
		var middle := camera.unproject_position(tag.global_position) - Vector2(0, tag.offset.y * tag.pixel_size * px)
		var rect := Rect2(middle - size / 2, size).grow(-1.0)
		for other in rects:
			check(not rect.intersects(other), "%s überlappt ein anderes Schild" % tag.text)
		rects.append(rect)
	check(rects.size() >= 8, "nur %d Schilder" % rects.size())


func test_plan_staff_tags_keep_clear_of_the_panels() -> void:
	await _start()
	var crew := _game.crew
	_game.progress.owned[&"personal"] = 8
	_player.rig.toggle_plan()
	await _frames(150)
	crew.set_process(false)
	var camera := _player.rig.camera
	var shown := 0
	var hidden := 0
	# Einmal quer durch die Halle, also auch unter den Anzeigen hindurch.
	for step in 12:
		for i in crew.members().size():
			var member := crew.members()[i]
			member.order = _game.orders[0]
			member.position = Vector3(-22.0 + step * 4.0, 0, -15.0 + i * 4.0)
			member.tag.text = "%s 50 %%" % member.nickname
		for n in 60:
			for member in crew.members():
				member.tag.show()
			crew._spread_tags(1.0 / 20.0)
		for member in crew.members():
			if not member.tag.visible:
				hidden += 1
				continue
			shown += 1
			var tag := member.tag
			var px := Crew.scale_at(tag.global_position, camera)
			var size := Crew.tag_size(tag) * px
			var middle := camera.unproject_position(tag.global_position) + tag.offset * Vector2(1, -1) * tag.pixel_size * px
			for panel in _game.marks.panels:
				check(not panel.intersects(Rect2(middle - size / 2, size)), "%s liegt unter einer Anzeige" % tag.text)
	check(shown > 20 and hidden > 5, "%d gezeigt, %d ausgeblendet" % [shown, hidden])


func test_whole_racks_light_up_with_the_level() -> void:
	await _start(true)
	var racks := get_tree().get_nodes_in_group("racks")
	check(racks.size() > 1 and racks.all(func(rack: Rack) -> bool: return rack._lamps == null), "Regale leuchten schon am Anfang")
	_game.progress.level = 5
	await _frames(3)
	check(racks.any(func(rack: Rack) -> bool: return not rack._lamps.visible), "Das Licht geht nicht nacheinander an")
	await _seconds(0.12 * racks.size() + 0.3)
	check(racks.all(func(rack: Rack) -> bool: return rack._lamps.visible), "Ein Regal bleibt dunkel")
	var fresh := _game.add_rack(Vector3(10, 0, 0), 0.0)
	check(fresh._lamps.visible, "Neues Regal ohne Licht")
	fresh.assemble()
	check(not fresh._lamps.visible, "Licht hängt beim Aufbau in der Luft")
	await _seconds(2.5)
	check(fresh._lamps.visible, "Nach dem Aufbau bleibt es dunkel")
	# Neustart mitten im Einschalten
	_game.progress.level = 1
	await _frames(3)
	_game.progress.level = 5
	await _frames(8)
	_game.progress.level = 1
	await _frames(30)
	check(not Rack.lit and racks.all(func(rack: Rack) -> bool: return rack._lamps == null), "Neuer Standort beginnt mit Licht")


func test_whole_level_up_is_celebrated() -> void:
	await _start()
	var lamps := get_tree().get_nodes_in_group("lamps")
	var before := lamps.map(func(lamp: Light3D) -> float: return lamp.light_energy)
	_player.global_position = Vector3(0, 0, 0)
	await physics_frames(3)
	_game.progress.at_evening = false
	_game.progress.add_xp(_game.progress.xp_needed() + _game.progress.xp_needed(2))
	check(_game.progress.level == 3, "Stufe %d" % _game.progress.level)
	await physics_frames(12)
	check(_game.find_children("Confetti*", "CPUParticles3D", false, false).size() == 1, "Konfetti fehlt oder kommt doppelt")
	check(range(lamps.size()).any(func(i: int) -> bool: return lamps[i].light_energy > before[i] * 1.1), "Licht bleibt gleich")
	check(_game.find_children("Cannon*", "CPUParticles3D", false, false).size() == 2, "Kanonen fehlen oder kommen doppelt")
	check(_player._avatar._rig.hands == _player._avatar._cheer_hands, "Figur jubelt nicht")
	await physics_frames(400)
	check(range(lamps.size()).all(func(i: int) -> bool: return is_equal_approx(lamps[i].light_energy, before[i])), "Licht bleibt verändert")
	check(_game.find_children("Confetti*", "CPUParticles3D", false, false).is_empty(), "Konfetti verschwindet nicht")
	check(_game.find_children("Cannon*", "CPUParticles3D", false, false).is_empty(), "Kanonen verschwinden nicht")
	check(_player._avatar._rig.hands.is_empty(), "Figur jubelt weiter")


func test_plan_zooms_out_to_the_aerial_view() -> void:
	await _start(true)
	var rig := _player.rig
	_tap(KEY_TAB)
	await physics_frames(90)
	check(_game.hall.openness() > 0.95, "Dach ist in der Planung nicht offen")
	for i in 10:
		rig.wheel(1)
	await physics_frames(240)
	check(rig.aerial() > 0.99 and rig.is_plan(), "Kein Luftbild: %.2f" % rig.zoom)
	check(_game.hall.openness() < 0.01, "Dach ist im Luftbild nicht zu")
	# Ein Bauwerkzeug holt die Kamera zurück und öffnet das Dach.
	(_game.get_node("Planner") as Planner).select(&"regal")
	await physics_frames(240)
	check(rig.aerial() < 0.01 and _game.hall.openness() > 0.95, "Werkzeug öffnet das Dach nicht")
	for i in 3:
		rig.wheel(1)
	await physics_frames(240)
	rig.wheel(-1)
	await physics_frames(240)
	check(rig.aerial() < 0.01 and rig.is_plan(), "Mausrad führt nicht zurück in die Planung")


func test_old_saves_load_at_every_hall_size() -> void:
	starts_new = true
	await _start()
	starts_new = false
	var save := _game.to_save()
	check(save.zones == Hall.START_ZONES, "Gespeichert sind %s" % [save.zones])
	save.erase("zones")
	save.layout = 2
	for step in 4:
		_game.hall.open_zones = Hall.START_ZONES.duplicate()
		save.south = 12.0 + step * 10.0
		_game.from_save(save)
		check(_game.hall.open_zones == Hall.START_ZONES + Hall.ZONE_ORDER.slice(0, 2 + step), "Stufe %d: %s" % [step, _game.hall.open_zones])
	# Wo schon etwas steht, ist offen.
	_game.hall.open_zones = Hall.START_ZONES.duplicate()
	save.south = 12.0
	save.floors.append([Transform3D(Basis.IDENTITY, Vector3(-12, 0, 30)), [null]])
	_game.from_save(save)
	check(&"aktuell" in _game.hall.open_zones and &"gang_2" not in _game.hall.open_zones, "Offen: %s" % [_game.hall.open_zones])


func test_whole_express_gate_opens_and_pays_more() -> void:
	await _start(true)
	check(Hall.outbound_gates().size() == 2 and _game.hall.trucks.size() == 4, "Express-Tor ist schon offen")
	for i in 40:
		check(not Order.random(i, _game.rng).is_express(), "Express-Auftrag ohne Tor")
	_game.money = 1000000
	_game.progress.level = 10
	var lane := Hall.outbound_lane(Hall.EXPRESS_LANE)
	var rack := _game.add_rack(Vector3(lane.get_center().x, 0, lane.get_center().y), 0.0)
	check(not _game.buy_upgrade(&"tor"), "Tor öffnet sich hinter einem Regal")
	rack.free()
	check(_game.buy_upgrade(&"tor"), "Tor lässt sich nicht kaufen")
	await physics_frames(60)
	check(Hall.outbound_gates().size() == 3 and _game.hall.trucks.size() == 5, "Tor oder Lkw fehlt")
	var truck := _game.truck_at(Hall.EXPRESS_LANE)
	check(not truck.is_docked(), "Lkw steht sofort am Tor")
	Engine.time_scale = 6.0
	for i in 40:
		await physics_frames(30)
		if truck.is_docked():
			break
	Engine.time_scale = 1.0
	check(truck.is_docked() and absf(truck.global_position.z - Areas.EXPRESS_GATE) < 0.01, "Lkw kommt nicht am Express-Tor an")
	var order := Order.new()
	while not order.is_express():
		order = Order.random(1, _game.rng)
	var plain := 0
	for good: StringName in order.lines:
		plain += roundi(order.lines[good] * Goods.CATALOG[good].sell)
	check(order.reward == roundi((plain + Balance.ORDER_FEE + Balance.KIND_FEE * order.lines.size()) * 1.5), "Express zahlt %d" % order.reward)
	# Von Hand verladen
	_game.orders.assign([order])
	var goods: Array[StringName] = []
	for good: StringName in order.lines:
		for i in order.lines[good]:
			goods.append(good)
	var pallet := Pallet.new()
	_game.add_child(pallet)
	for good in goods:
		pallet.add_crate(good)
	pallet.global_position = Vector3(lane.get_center().x, 0, lane.get_center().y)
	_game._on_pallet_dropped(pallet)
	check(_game.orders.is_empty() and truck.loads == 1, "Auftrag am Express-Tor wird nicht verladen")


func test_plan_rack_under_the_mouse_shows_its_goods() -> void:
	await _start(true)
	var planner: Planner = _game.get_node("Planner")
	_tap(KEY_TAB)
	await physics_frames(90)
	planner.set_process(false)
	var racks := get_tree().get_nodes_in_group("racks")
	planner.hover(racks[0])
	await physics_frames(3)
	check("28× " in racks[0].tag.text, "Inhalt fehlt: %s" % racks[0].tag.text)
	planner.hover(racks[1])
	await physics_frames(3)
	check(not "×" in racks[0].tag.text and "×" in racks[1].tag.text, "Das falsche Regal zeigt seinen Inhalt")
	planner.set_process(true)
	planner.select(&"abriss")
	await physics_frames(3)
	check(not racks[1].hovered, "Inhalt bleibt mit Werkzeug stehen")


func test_plan_staff_tags_avoid_rack_tags() -> void:
	await _start(true)
	var crew: Crew = _game.get_children().filter(func(node: Node) -> bool: return node is Crew)[0]
	_game.progress.owned[&"personal"] = 4
	_tap(KEY_TAB)
	await physics_frames(90)
	var camera := _player.rig.camera
	crew.set_process(false)
	var racks := get_tree().get_nodes_in_group("racks")
	for i in crew.members().size():
		var member := crew.members()[i]
		member.order = _game.orders[0]
		member.global_position = racks[i].tag.global_position - Vector3(0, 2.35, 0)
		member.tag.text = "%s\n#1 · 50 %%" % member.nickname
		member.tag.show()
	for i in 120:
		crew._spread_tags(1.0 / 60.0)
	var hits := 0
	for member in crew.members():
		var mine := Crew.tag_rect(member.tag, camera)
		mine.position.y -= member.tag.offset.y * mine.size.y / Crew.tag_size(member.tag).y * member.tag.pixel_size
		for rack: Rack in racks:
			if mine.grow(-1.0).intersects(Crew.tag_rect(rack.tag, camera)):
				hits += 1
	check(hits == 0, "%d Regalschilder verdeckt" % hits)


func test_plan_shows_goods_by_colour_and_shortage() -> void:
	await _start(true)
	var rack := Rack.new()
	_game.add_child(rack)
	for i in 3:
		var pallet := Pallet.create(&"zitronen" if i == 0 else &"aepfel", 4)
		_game.add_child(pallet)
		rack.put(pallet, i * 3)
	var colors := rack.bar_colors()
	check(colors.size() == rack.slots.size() and colors[0] == Goods.mark(&"aepfel") and colors[1] == colors[0]
			and colors[2] == Goods.mark(&"zitronen") and colors[3] == Rack.FREE, "Balken: %s" % colors)
	var bar: PlanBar = _game.find_children("*", "PlanBar", true, false)[0]
	_game.orders.resize(1)
	_game.orders[0].lines = {&"gurken": _game.stock()[&"gurken"] + 3}
	bar.refresh()
	var tile: PlanBar.Tile = bar._goods[&"gurken"]
	check(tile._badge.text == "1" and tile._mark.id == &"einkaeufer" and tile._needs, "Kachel: %s" % tile._badge.text)
	check(tile._badge.get_rect().position.x >= 0.0, "Hinweis ragt aus der Kachel")
	_game.order_goods(&"gurken")
	bar.refresh()
	check(tile._badge.text == "1" and tile._mark.id == &"unterwegs" and not tile._needs, "bestellt: %s" % tile._badge.text)
	_game.orders[0].lines = {&"gurken": 1}
	bar.refresh()
	var there: int = _game.stock()[&"gurken"]
	check(tile._badge.text == "1" and tile._mark.id == &"unterwegs", "genug und unterwegs: %s" % tile._badge.text)
	_game.take_back(&"gurken")
	bar.refresh()
	check(tile._badge.text == str(there) and not tile._mark.visible, "genug: %s" % tile._badge.text)


func test_hud_gamepad_walks_looks_and_drives() -> void:
	await _start()
	var from := _player.global_position
	var yaw := _player.rig.yaw
	_axis(JOY_AXIS_LEFT_Y, -1.0)
	await physics_frames(30)
	_axis(JOY_AXIS_LEFT_Y, 0.0)
	check(_player.global_position.distance_to(from) > 0.8, "Der linke Stick geht nicht")
	_axis(JOY_AXIS_RIGHT_X, 1.0)
	await physics_frames(20)
	_axis(JOY_AXIS_RIGHT_X, 0.0)
	check(angle_difference(yaw, _player.rig.yaw) < -0.3, "Der rechte Stick dreht den Blick nicht nach rechts")
	var caps := get_tree().get_nodes_in_group("keycaps")
	check(caps.any(func(label: KeyCap) -> bool: return label.text == "≡"), "Die Tastenkappen zeigen nicht das Gamepad")
	var bt := _vehicle("Ameise")
	_player.enter(bt)
	await physics_frames(3)
	_axis(JOY_AXIS_TRIGGER_LEFT, 1.0)
	await physics_frames(20)
	check(bt.speed < -0.2, "LT fährt nicht rückwärts: %.2f" % bt.speed)
	_axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	_tap(KEY_H)
	check(not Pad.active and caps.any(func(label: KeyCap) -> bool: return is_instance_valid(label) and label.text == "U"), "Tastatur schaltet nicht zurück")


func test_hud_gamepad_plans_and_shops() -> void:
	await _start(true)
	_pad(JOY_BUTTON_BACK, true)
	_pad(JOY_BUTTON_BACK, false)
	await physics_frames(90)
	check(_player.rig.is_plan(), "View öffnet die Planung nicht")
	var bar: PlanBar = _game.find_children("*", "PlanBar", true, false)[0]
	var tile: Control = bar.tiles()[0]
	var place := tile.global_position
	_tap(KEY_F15)
	await physics_frames(5)
	check(not Pad.active and tile.global_position.is_equal_approx(place), "Die Kacheln verrutschen beim Gerätewechsel")
	var before := get_viewport().get_mouse_position()
	_axis(JOY_AXIS_RIGHT_X, 1.0)
	await physics_frames(20)
	_axis(JOY_AXIS_RIGHT_X, 0.0)
	check(get_viewport().get_mouse_position().x > before.x + 50.0, "Der Zeiger folgt dem Stick nicht")
	var planner: Planner = _game.get_node("Planner")
	planner.select(&"regal")
	_pad(JOY_BUTTON_B, true)
	_pad(JOY_BUTTON_B, false)
	await physics_frames(3)
	check(planner.tool == &"", "B bricht das Bauen nicht ab")
	var hud: Hud = _game.get_children().filter(func(node: Node) -> bool: return node is Hud)[0]
	_pad(JOY_BUTTON_START, true)
	_pad(JOY_BUTTON_START, false)
	await physics_frames(3)
	check(_player.in_menu, "Start öffnet den Laden nicht")
	var chosen: StringName = hud._shop.chosen()
	_pad(JOY_BUTTON_DPAD_RIGHT, true)
	_pad(JOY_BUTTON_DPAD_RIGHT, false)
	check(hud._shop.chosen() != chosen, "Das Steuerkreuz wählt keine Karte")
	_axis(JOY_AXIS_LEFT_X, -1.0)
	await physics_frames(6)
	_axis(JOY_AXIS_LEFT_X, 0.0)
	check(hud._shop.chosen() == chosen, "Der linke Stick wählt keine Karte")
	_pad(JOY_BUTTON_B, true)
	_pad(JOY_BUTTON_B, false)
	await physics_frames(3)
	check(not _player.in_menu, "B schließt den Laden nicht")


func test_hud_gamepad_reaches_tiles_and_staff() -> void:
	await _start(true)
	_game.progress.owned[&"personal"] = 1
	_pad(JOY_BUTTON_BACK, true)
	_pad(JOY_BUTTON_BACK, false)
	await physics_frames(120)
	var press := func(button: JoyButton) -> void:
		_pad(button, true)
		_pad(button, false)
	var bar: PlanBar = _game.find_children("*", "PlanBar", true, false)[0]
	var planner: Planner = _game.get_node("Planner")
	var row := bar.tiles().filter(func(tile: Control) -> bool: return tile.is_visible_in_tree())
	# Zwei Reihen, spaltenweise.
	row.sort_custom(func(a: Control, b: Control) -> bool: return a.global_position.x < b.global_position.x or a.global_position.x == b.global_position.x and a.global_position.y < b.global_position.y)
	var at := func() -> int:
		for i in row.size():
			if row[i].get_global_rect().has_point(get_viewport().get_mouse_position()):
				return i
		return -1
	check(at.call() == -1, "Der Zeiger steht schon auf einer Kachel")
	press.call(JOY_BUTTON_DPAD_DOWN)
	await physics_frames(2)
	check(at.call() == 0, "Steuerkreuz runter: Kachel %d" % at.call())
	var yaw := _player.rig.plan_yaw
	_pad(JOY_BUTTON_DPAD_RIGHT, true)
	await physics_frames(10)
	_pad(JOY_BUTTON_DPAD_RIGHT, false)
	check(at.call() == 1 and _player.rig.plan_yaw == yaw, "rechts: Kachel %d, Karte dreht um %.2f" % [at.call(), _player.rig.plan_yaw - yaw])
	press.call(JOY_BUTTON_DPAD_LEFT)
	press.call(JOY_BUTTON_DPAD_LEFT)
	await physics_frames(2)
	check(at.call() == 0, "links: Kachel %d" % at.call())
	press.call(JOY_BUTTON_A)
	await physics_frames(3)
	check(planner.tool == &"regal" and at.call() == -1, "A wählt '%s', der Zeiger steht auf Kachel %d" % [planner.tool, at.call()])
	press.call(JOY_BUTTON_B)
	# Dieselbe Kachel wie vorher, und hoch geht es zurück.
	press.call(JOY_BUTTON_DPAD_DOWN)
	await physics_frames(2)
	check(at.call() == 0, "merkt sich die Kachel nicht")
	press.call(JOY_BUTTON_DPAD_UP)
	await physics_frames(2)
	check(at.call() == -1, "hoch führt nicht zurück")
	# Auf einer Person haftet der Zeiger, auch wenn sie weiterläuft; A spornt sie an.
	var member: CrewMember = null
	for i in 1200:
		await physics_frames(1)
		if _game.crew.members().size() > 0 and _game.crew.members()[0].can_be_cheered():
			member = _game.crew.members()[0]
			break
	check(member != null, "Niemand arbeitet")
	if member == null:
		return
	var camera := _player.rig.camera
	(_game.get_children().filter(func(node: Node) -> bool: return node is Pad)[0] as Pad)._point(camera.unproject_position(member.global_position + Vector3.UP))
	var from := member.global_position
	for i in 240:
		await physics_frames(1)
		if member.global_position.distance_to(from) > 1.5:
			break
	check(member.global_position.distance_to(from) > 1.5, "Die Person steht nur")
	check(planner.helper() == member, "Der Zeiger verliert die Person")
	press.call(JOY_BUTTON_A)
	await physics_frames(2)
	check(member.boost > 0.0, "A spornt nicht an")


func test_camera_glances_at_the_handlebar_when_mounting() -> void:
	await _start()
	var rig := _player.rig
	_player.enter(_vehicle("Fahrrad"))
	check(rig.pitch > -0.1, "Der Blick springt")
	await physics_frames(90)
	check(absf(rig.pitch - CameraRig.MOUNT_PITCH) < 0.02, "Blick auf den Lenker: %.2f" % rig.pitch)
	await _leave()
	rig.pitch = 0.0
	_player.enter(_vehicle("Gabelstapler"))
	await physics_frames(60)
	check(rig.pitch > -0.1, "Im Stapler senkt sich der Blick: %.2f" % rig.pitch)
	await _leave()
	# Wer selbst schaut, behält seinen Blick.
	_player.enter(_vehicle("Fahrrad"))
	rig.look(Vector2(0, -100), 0.002)
	var own := rig.pitch
	await physics_frames(60)
	check(is_equal_approx(rig.pitch, own), "Der Blick zieht gegen die Maus")


func test_vehicle_displays_show_what_the_team_packs() -> void:
	await _start()
	var jack: PalletJack = _vehicle("Ameise")
	var bike: Bicycle = _vehicle("Fahrrad")
	_game.progress.owned[&"personal"] = 2
	_game.orders.clear()
	_game._new_order()
	_game._order_timer = 20.0
	await physics_frames(60)
	check(_game.orders.size() == 1 and _game.orders[0].helper >= 0, "Das Personal packt nicht")
	jack.refresh_screen()
	var text := jack._display.text()
	check("20 s" in text or "19 s" in text, "Display zählt nicht: %s" % text)
	await physics_frames(240)
	jack.refresh_screen()
	check("16 s" in jack._display.text() or "15 s" in jack._display.text(), "Display bleibt stehen: %s" % jack._display.text())
	check("Team packt 1" in text, "Display nennt das Team nicht: %s" % text)
	var who := _game.crew.members()[_game.orders[0].helper].nickname
	check("Team packt" in jack._list.text() and who in jack._list.text(), "Klemmbrett: %s" % jack._list.text())
	for label: Label3D in jack._list.find_children("*", "Label3D", true, false):
		var box := label.transform * label.get_aabb()
		check(box.end.x <= PickList.PAPER.x / 2, "„%s“ ragt über das Blatt" % label.text)
	bike.pause_note = _game.pause_note()
	bike.show_way({})
	check("Team packt 1" in bike._phone.text(), "Handy am Rad: %s" % bike._phone.text())
	# Volle Liste: Da kommt nichts nach, also zählt auch nichts herunter.
	while _game.orders.size() < _game.progress.max_orders():
		_game._new_order()
	check(_game.pause_note().page.head == "LISTE VOLL", "volle Liste: %s" % _game.pause_note())
	# Mit eigenem Auftrag steht wieder der auf dem Brett.
	for order in _game.orders:
		order.helper = -1
	jack.show_orders(_game.orders)
	check("AUFTRAG" in jack._list.text() and not "Team" in jack._list.text(), "eigener Auftrag: %s" % jack._list.text())


func test_whole_conveyor_carries_more_crates_with_every_step() -> void:
	await _start()
	var belt: Conveyor = _game.get_node("Conveyor")
	_game.progress.level = Balance.UPGRADES[&"bahn"].level
	_game.money = 1000000
	check(not _game.buy_upgrade(&"bahn"), "Förderbahn ohne Einkäufer")
	check(belt.find_children("*", "GeometryInstance3D", true, false).is_empty(), "Bahn hängt schon")
	_game.progress.add(&"einkaeufer")
	check(not _game.buy_upgrade(&"bahn"), "Förderbahn ohne Express-Tor")
	_game.progress.add(&"tor")
	check(_game.buy_upgrade(&"bahn") and _game.buy_upgrade(&"bahn"), "Förderbahn abgelehnt")
	await _frames(3)
	var count := func() -> int:
		return belt.find_children("*", "MultiMeshInstance3D", true, false).filter(func(node: Node) -> bool: return not node.is_queued_for_deletion()).reduce(
				func(sum: int, node: MultiMeshInstance3D) -> int: return sum + node.multimesh.instance_count, 0) / 2
	# Jede Kiste hängt in einem Bügel, gezählt wird deshalb das Paar.
	check(count.call() == 2 * Conveyor.CRATES_PER_STEP, "%d Kisten auf der Bahn" % count.call())
	check(_game.progress.passive_income() > 0.0 and _game.progress.gain(&"bahn", 0.0) > 0.0, "Förderbahn bringt nichts")
	# Der Rundkurs ist geschlossen, bleibt in der Halle, und die Kisten schauen in Fahrtrichtung.
	var way := 0.0
	while way < belt.length():
		var here := belt.place(way)
		var ahead := belt.place(way + 0.05).origin - here.origin
		if absf(ahead.length() - 0.05) > 0.002 or here.basis.z.dot(ahead.normalized()) < 0.99 or here.origin.z > Hall.MAX_SOUTH - 1.5:
			check(false, "Sprung nach %.1f m: %s" % [way, here])
			break
		way += 0.5
	_game.progress.owned[&"bahn"] = Progress.UPGRADES[&"bahn"].max
	await _frames(3)
	check(count.call() == 20 * Conveyor.CRATES_PER_STEP, "voll: %d Kisten" % count.call())
	check(belt.length() / count.call() > Goods.CRATE_SIZE.z + 0.2, "Kisten stecken ineinander")
	_game.progress.owned.clear()
	await _frames(3)
	check(count.call() == 0, "Bahn bleibt nach dem Umzug hängen")


func test_whole_conveyor_waits_for_a_raised_mast() -> void:
	await _start()
	var belt: Conveyor = _game.get_node("Conveyor")
	_game.progress.owned = {&"einkaeufer": 1, &"bahn": 4}
	var lift := _vehicle("Gabelstapler")
	# Der Mast steht genau unter der östlichen Schiene.
	_put(lift, Vector3(Conveyor.SIDE - 1.2, 0, 2.0), -PI / 2)
	await _frames(5)
	check(belt._noise.playing, "Bahn läuft stumm")
	# Bei gesenkter Gabel fährt alles durch, bei gehobener keine Kiste mehr in den Mast.
	for high: bool in [false, true]:
		lift.fork_height = 4.4 if high else 0.0
		lift._fork_target = -1.0
		# Der Raum unter der Schiene ist frei, wenn der Mast hochfährt.
		# Eine Kiste ist gerade noch drei Meter davor.
		belt._way = 0.0
		while not range(belt.crates()).any(func(n: int) -> bool:
				var soon := belt.place(belt._way + 3.0 + belt.length() / belt.crates() * n).origin
				return soon.x > 0.0 and absf(soon.z - 2.0) < 0.1):
			belt._way += 0.1
		var came := 0
		var stood := false
		for i in 500:
			await _frames(1)
			for n in belt.crates():
				var at := belt.place(belt._way + belt.length() / belt.crates() * n).origin
				if absf(at.z - 2.0) < 0.5 and at.x > 0.0:
					came += 1
			stood = stood or belt._speed == 0.0
		check(stood == high and (came == 0) == high, "Mast %s: %d Bilder im Mast, gewartet %s" % ["oben" if high else "unten", came, stood])
	check(not belt._noise.playing, "Stehende Bahn surrt")
	lift.fork_height = 0.0
	await _frames(40)
	check(is_equal_approx(belt._speed, Conveyor.SPEED), "Bahn läuft nicht wieder an")


func test_whole_name_badges_stay_small_up_close() -> void:
	await _start()
	_game.progress.owned[&"personal"] = 1
	await _frames(20)
	var member: CrewMember = _game.crew._members[0]
	member._size_badge(8.0)
	var full := member.badge.pixel_size
	member._size_badge(4.0)
	check(is_equal_approx(member.badge.pixel_size, full), "Aus vier Metern schon kleiner")
	member._size_badge(1.0)
	check(is_equal_approx(member.badge.pixel_size, full / 4.0), "Aus einem Meter wächst das Schild im Bild")
	check(member.badge.position.y > member._bar.position.y and member._bar.position.y > 1.95, "Schild rutscht in den Helm")


func test_whole_pictures_are_not_smoothed() -> void:
	await _start()
	for camera: Camera3D in _game.find_children("*", "Camera3D", true, false):
		if camera.get_parent() is SubViewport:
			check(not camera.is_physics_interpolated(), "Bildkamera wird geglättet: %s" % camera.get_path())


func test_building_road_lamps_stand_beside_the_road() -> void:
	await _start()
	var lamps := _game.find_children("RoadLamp*", "MeshInstance3D", true, false)
	check(lamps.size() == Grounds.ROAD_LAMPS.size(), "Laternen: %d" % lamps.size())
	for lamp: MeshInstance3D in lamps:
		var at := lamp.global_position
		check(absf(at.z - Grounds.PUBLIC_ROAD) > 4.3 and absf(absf(at.x - 8.0) - 41.0) > 3.6, "Laterne auf der Straße: %s" % at)
		var spot := Vector2(at.x, at.z)
		check(not Grounds.PARKING.has_point(spot) and not Grounds.TRAILER_LOT.has_point(spot), "Laterne auf dem Stellplatz: %s" % at)
		# Der Ausleger reicht über den Asphalt
		var head := lamp.global_transform * Vector3(0, 0, -1.7)
		var over := Vector2(head.x, head.z)
		check(absf(head.z - Grounds.PUBLIC_ROAD) < 4.2 or absf(head.x - Grounds.DRIVE_X) < 4.2
				or Grounds.SOUTH_YARD.has_point(over) and not Grounds.ISLAND.has_point(over) or Grounds.PARKING.has_point(over) or Grounds.TRAILER_LOT.has_point(over),
				"Laterne leuchtet neben die Straße: %s" % head)


func test_building_second_hall_is_lit_at_night() -> void:
	for site: int in [0, 3]:
		var game: Game = load("res://scenes/main.tscn").instantiate()
		game._saved = {"progress": {"site": site, "level": 16, "owned": {&"fluegel": 2}}}
		add_child(game)
		await physics_frames(3)
		check(game._wing.built == 2, "Abschnitte: %d" % game._wing.built)
		# Je Abschnitt zwei Wandleuchten zum Hof und ein Strahler über den Rampen
		var lights := game._wing.find_children("*", "SpotLight3D", true, false)
		check(lights.size() == (6 if site == 3 else 0), "Lichter an Halle 2 am Standort %d: %d" % [site, lights.size()])
		check(Site.lit_pane(8.0) is ShaderMaterial == (site == 3), "Fenster am Standort %d falsch" % site)
		game.free()
		await _frames(2)
	Site.current = 0


func test_whole_grass_grows_only_on_the_lawn() -> void:
	await _start()
	var bare := Tufts.bare_ground()
	check(bare.size() <= 32, "Der Shader kennt nur 32 Flächen, es sind %d" % bare.size())
	var covered := func(at: Vector2) -> bool: return bare.any(func(area: Rect2) -> bool: return area.has_point(at))
	for at: Vector2 in [Vector2(0, 0), Vector2(20, 50), Vector2(0, -30), Vector2(36, 30), Vector2(30, 70), Vector2(14, 60), Wing.APPROACH.get_center(), Vector2(-33, 60), Vector2(0, 63), Vector2(0, 80), Vector2(-50, 10), Vector2(50, 20), Vector2(100, 92)]:
		check(covered.call(at), "Gras wächst auf %s" % at)
	for at: Vector2 in [Vector2(-20, -60), Vector2(40, -30), Vector2(-100, -15)]:
		check(not covered.call(at), "Kein Gras auf %s" % at)
	var tufts: Tufts = _game.find_children("Tufts", "", true, false)[0]
	_player.global_position = Vector3(40, -0.9, -30)
	_player.rig.zoom_target = 0.0
	await _frames(40)
	check(tufts.visible, "Auf der Wiese fehlt das Gras")
	# Geplant wird nur in der Halle.
	_player.global_position = Vector3(0, 0.05, 0)
	await _frames(3)
	_player.rig.toggle_plan()
	await _frames(150)
	check(get_viewport().get_camera_3d().global_position.y > Tufts.TOP and not tufts.visible, "Halme werden auch in der Planung gezeichnet")


func test_whole_staff_learns_with_every_order() -> void:
	await _start()
	var progress := _game.progress
	progress.owned[&"personal"] = 2
	await _frames(20)
	check(_game.crew.pace(0) == 1.0 and _game.crew.members()[0].title() == Crew.NAMES[0], "Beginnt nicht auf Stufe 1")
	progress.train(0, Progress.SKILL_STEPS[0] - 2)
	var member := _game.crew.members()[0]
	member.boost = 0.0
	_game.crew.learn(0)
	check(progress.skill_level(0) == 1, "Steigt zu früh auf")
	progress.skill[0] -= 1
	member.boost = 5.0
	var said: Array[String] = []
	_game.message.connect(func(text: String) -> void: said.append(text))
	_game.crew.learn(0)
	member.boost = 0.0
	check(progress.skill_level(0) == 2 and progress.skill_level(1) == 1, "Angespornt zählt nicht doppelt: %s" % [progress.skill])
	check(said.size() == 1 and "Stufe 2" in said[0], "Meldung: %s" % [said])
	check(is_equal_approx(_game.crew.pace(0), 1.0 + Progress.SKILL_PACE), "Nicht schneller: %s" % _game.crew.pace(0))
	# Wer schneller packt, bringt auch im Verdienst mehr, und das bleibt gespeichert.
	progress.owned[&"auftraege"] = 10
	var copy := Progress.new()
	copy.from_save(progress.to_save())
	check(copy.skill == progress.skill, "Erfahrung fehlt im Spielstand: %s" % [copy.skill])
	var skilled := copy.idle_income()
	copy.skill.clear()
	check(copy.idle_income() < skilled, "Erfahrung bringt keinen Verdienst")
	copy.train(0, 99999)
	check(copy.skill_level(0) == Progress.SKILL_STEPS.size() + 1 and copy.skill_pace(0) < CrewMember.BOOST_PACE, "Höchste Stufe: %d" % copy.skill_level(0))
	copy.move()
	check(copy.skill.size() == copy.count(&"personal"), "Nach dem Umzug: %s" % [copy.skill])


func test_whole_trailers_stand_on_asphalt_with_their_name() -> void:
	await _start()
	check(Grounds.TRAILER_LOT.position.x <= Grounds.RING_EAST + Grounds.ROAD_WIDTH / 2, "Zwischen Straße und Stellplatz wächst Gras")
	var firms := Grounds.TRAILERS.map(func(firm: Array) -> String: return firm[0])
	var labels := _game.find_children("*", "Label3D", true, false).filter(func(label: Label3D) -> bool:
		return label.text in firms and Grounds.TRAILER_LOT.has_point(Vector2(label.global_position.x, label.global_position.z)))
	check(labels.size() == 14, "Schriftzüge auf 7 Aufliegern: %d" % labels.size())
	for label: Label3D in labels:
		check(label.get_aabb().size.x < Grounds.TRAILER.z - 1.0, "%s ragt über den Auflieger" % label.text)
		check(absf(label.position.x) > Grounds.TRAILER.x / 2, "%s steckt in der Wand" % label.text)


func test_whole_lorries_on_the_road_keep_their_legs_up() -> void:
	await _start()
	var seen := {}
	for car: Node3D in get_tree().get_nodes_in_group("cars"):
		if car.length < 10.0:
			continue
		var names := car.find_children("*", "Label3D", true, false).map(func(label: Label3D) -> String: return label.text)
		check(names.size() == 2 and names[0] == names[1], "Schrift am Lkw: %s" % [names])
		seen[names[0]] = true
	check(seen.size() >= 3, "Zu wenig verschiedene Speditionen: %s" % [seen.keys()])
	# Unter dem Auflieger ohne Räder bleibt Luft, abgestellt steht er auf dem Boden.
	check(Grounds.trailer(false).get_aabb().position.y > 0.25, "Stützen schleifen: %.2f" % Grounds.trailer(false).get_aabb().position.y)
	check(Grounds.trailer().get_aabb().position.y < 0.05, "Abgestellt ohne Stützen")


func test_whole_windows_show_the_sky_outside() -> void:
	await _start()
	var glass := Site.glass(1.0, 1.0)
	var sky: ShaderMaterial = _game.environment().sky.sky_material
	check(glass.get_shader_parameter("panorama") == sky.get_shader_parameter("panorama"), "Im Fenster steht ein anderer Himmel")
	check(glass.get_shader_parameter("tint") == sky.get_shader_parameter("tint"), "Der Himmel im Fenster hat eine andere Farbe")
	var turned: float = glass.get_shader_parameter("turned")
	check(absf(turned + _game.environment().sky_rotation.y) < 0.001, "Der Himmel im Fenster ist verdreht: %s" % turned)


func test_whole_leaves_are_cut_out_cleanly() -> void:
	await _frames(1)
	var texture: Texture2D = Grounds.leaf_material().get_shader_parameter("leaves")
	var image := texture.get_image()
	if image.is_compressed():
		image.decompress()
	check(image.has_mipmaps(), "Das Laub flimmert ohne kleine Fassungen")
	var near := _covered(image)
	check(near > 0.2 and near < 0.6, "Laub deckt %.2f des Kärtchens" % near)
	image.clear_mipmaps()
	check(image.get_pixel(0, 0).a < 0.1, "Das Kärtchen hat sichtbare Ecken")


## Anteil der Fläche, der nach dem Ausschneiden übrig bleibt.
func _covered(image: Image) -> float:
	var hits := 0
	for y in range(0, image.get_height(), 8):
		for x in range(0, image.get_width(), 8):
			hits += int(image.get_pixel(x, y).a > 0.4)
	return hits * 64.0 / (image.get_width() * image.get_height())


func test_whole_trees_stand_on_roots() -> void:
	await _frames(1)
	for variant in 3:
		var mesh := Grounds._tree(variant)
		var foot := 0.0
		var chest := 0.0
		for surface in mesh.get_surface_count():
			if mesh.surface_get_material(surface) != Grounds._bark_material():
				continue
			var arrays := mesh.surface_get_arrays(surface)
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			for i in points.size():
				var away := Vector2(points[i].x, points[i].z)
				if points[i].y < 0.0:
					foot = maxf(foot, away.length())
				elif absf(points[i].y - 0.8) < 0.01:
					chest = maxf(chest, away.length())
					check(away.dot(Vector2(normals[i].x, normals[i].z)) > 0.0, "Die Rinde von Baum %d zeigt nach innen" % variant)
		check(chest > 0.1 and chest < 0.36, "Baum %d ist auf Brusthöhe %.2f m dick" % [variant, chest])
		check(foot > chest * 1.6, "Baum %d steckt wie ein Rohr im Boden: %.2f zu %.2f" % [variant, foot, chest])


func test_whole_fruit_shows_its_outside() -> void:
	for good: StringName in [&"aepfel", &"nektarinen", &"zitronen"]:
		var arrays := Goods._fruit(good)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var wrong := 0
		for i in range(0, indices.size(), 3):
			var a := points[indices[i]]
			# Vorderseiten laufen in Godot im Uhrzeigersinn.
			var face := (points[indices[i + 2]] - a).cross(points[indices[i + 1]] - a)
			if face.length() > 0.0001 and face.dot(normals[indices[i]]) < 0.0:
				wrong += 1
			if absf(a.y) < 0.5 and normals[indices[i]].dot(a) < 0.0:
				wrong += 1
		check(wrong == 0, "%s: %d Flächen zeigen nach innen" % [good, wrong])


func test_whole_cars_are_rounded() -> void:
	for shape: StringName in [&"klein", &"limousine", &"kombi"]:
		var car := CarModel.body(shape)
		var nose := 0.0
		var waist := 0.0
		var count := 0
		for i in car.get_surface_count():
			var arrays := car.surface_get_arrays(i)
			count += (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			for j in points.size():
				if points[j].z < CarModel.length_of(shape) / -2 + 0.15:
					nose = maxf(nose, absf(points[j].x))
				elif absf(points[j].z) < 0.3 and points[j].y < 0.9:
					waist = maxf(waist, absf(points[j].x))
				if not is_equal_approx(normals[j].length(), 1.0):
					check(false, "Kaputte Normale in Modell %s: %s" % [shape, normals[j]])
					return
		check(nose < waist - 0.08, "Nase %s so breit wie die Türen: %.2f, %.2f" % [shape, nose, waist])
		check(count < 13000, "%d Dreiecke für ein Auto" % count)


func test_whole_player_stands_on_the_asphalt() -> void:
	await _start()
	_player.global_position = Vector3(-34, 0.1, 12)
	_player.reset_physics_interpolation()
	await physics_frames(40)
	# Der Asphalt liegt bei -4 mm; tiefer verschwänden Sohlen und Bodenschatten darin.
	check(_player.is_on_floor() and _player.global_position.y > Hall.YARD_Y - 0.008, "Spieler steckt %.1f cm im Hof" % ((Hall.YARD_Y - _player.global_position.y) * 100.0))


func test_whole_windows_show_the_real_stock() -> void:
	await _start(true)
	var view: WindowView = _game.get_node("WindowView")
	_player.global_position = Vector3(0, 0.1, 5.0)
	await _frames(3)
	check(view.map == null, "Karte entsteht, obwohl niemand draußen ist")
	var rack := _game.add_rack(Vector3(-16.0, 0, 9.0), 0.0)
	var pallet := _game._add_pallet([], Transform3D())
	for i in 20:
		pallet.add_crate(&"zitronen")
	rack.put(pallet, 7)
	_player.global_position = Vector3(Hall.WEST - 10, 0.1, 9.0)
	_player.reset_physics_interpolation()
	view._wait = 0.0
	await _frames(5)
	check(view.map != null, "Draußen fehlt die Karte")
	if view.map == null:
		return
	var image := view._image
	var spot := rack.slot_transform(7).origin
	var cell := func(at: Vector3) -> Color:
		return image.get_pixel(int((at.x - Hall.WEST) / WindowView.CELL), int((at.z - Hall.NORTH) / WindowView.CELL))
	var here: Color = cell.call(spot)
	check(absf(here.a * WindowView.TALLEST - spot.y - pallet.height()) < 0.05, "Stapel %.2f m hoch" % (here.a * WindowView.TALLEST))
	check(absf(here.r - Goods.mark(&"zitronen").r) < 0.02, "Falsche Farbe: %s" % here)
	check(cell.call(Vector3(-6.0, 0, 9.0)).a == 0.0, "Ware im leeren Gang")
	check(_game.hall.pane.get_shader_parameter("stock") == view.map, "Fenster kennt die Karte nicht")


func test_whole_solar_panels_keep_clear_of_the_roof_units() -> void:
	await _start()
	var hall := _game.hall
	var fields := hall._solar_fields()
	check(fields.size() > 100, "nur %d Solarfelder auf dem großen Dach" % fields.size())
	for at: Vector3 in fields:
		var field := Rect2(at.x - 3.3, at.z - 0.65, 6.6, 1.3)
		var z := Hall.NORTH + 5.0
		while z < Hall.MAX_SOUTH - 2.0:
			for x in Hall.SKYLIGHTS:
				check(not field.intersects(Rect2(x - 0.9, z - 1.2, 1.8, 2.4)), "Solarfeld auf der Lichtkuppel bei %s" % at)
			z += 9.0
		z = Hall.NORTH + Hall.ROOF_UNIT_Z
		while z < Hall.MAX_SOUTH - 2.5:
			for x: float in [-Hall.ROOF_UNIT_X, Hall.ROOF_UNIT_X]:
				check(not field.intersects(Rect2(Hall.MIDDLE + x - 1.5, z - 0.85, 3.0, 1.7)), "Solarfeld auf der Lüftung bei %s" % at)
			z += Hall.ROOF_UNIT_STEP


func test_whole_purchase_on_foot_shows_its_gain() -> void:
	await _start()
	var wall := _player.upgrade_wall
	_game.progress.level = Balance.UPGRADES[&"fluegel"].level
	_game.money = 100
	wall.buy(&"schuhe")
	check(not wall.has_node("Gain") and not wall._flash.visible, "Ohne Geld wird gefeiert")
	_game.money = 100000
	wall.buy(&"schuhe")
	check(wall._gain.text == "+7 % Gehtempo" and wall._flash.visible, "Gewinn nicht gezeigt: %s" % wall._gain.text)
	wall.buy(&"schuhe")
	check(wall._gain.text == "+14 % Gehtempo", "Zweiter Kauf: %s" % wall._gain.text)
	await get_tree().create_timer(2.2).timeout
	check(not is_instance_valid(wall._gain) and not wall._flash.visible, "Gewinn bleibt stehen")
	# Halle 2 wächst außer Sicht: Der nächste Blick von oben geht zu ihr, aber nur der eine.
	_game.progress.add(&"tor")
	check(_game.buy_upgrade(&"fluegel"), "Kauf abgelehnt")
	_tap(KEY_TAB)
	await _frames(110)
	check(_player.rig.plan_focus.x < Wing.EAST, "Blick geht nicht zu Halle 2: %s" % _player.rig.plan_focus)
	_tap(KEY_TAB)
	await _frames(60)
	_tap(KEY_TAB)
	await _frames(110)
	check(_player.rig.plan_focus.x > Hall.WEST, "Blick geht immer wieder zu Halle 2")


func test_whole_building_waits_until_the_shop_closes() -> void:
	await _start()
	var wing: Wing = _game._wing
	_game.progress.level = Balance.UPGRADES[&"fluegel"].level
	_game.money = 100000
	_player.rig.toggle_plan()
	await _frames(90)
	var hud: Hud = _game.get_node("Hud")
	hud.toggle_shop()
	await _frames(20)
	check(_game.buy_upgrade(&"tor") and _game.buy_upgrade(&"fluegel"), "Kauf abgelehnt")
	await _frames(60)
	check(wing.built == 0 and not Hall.express, "Hinter dem Laden wird schon gebaut")
	hud.toggle_shop()
	# Auch mitten im Umbau lässt sich speichern.
	for i in 100:
		await _frames(1)
		check(_game.to_save().get("money", -1) == _game.money, "Speichern bricht beim Bau des Tors ab")
	check(wing.built == 1 and Hall.express, "Nach dem Schließen wird nicht gebaut")
	_game.look_at_spot(Vector3(Wing.EAST - Wing.WIDTH / 2, 0, -13))
	await _frames(90)
	check(_player.rig.plan_focus.x < Wing.EAST, "Die Karte reicht nicht bis Halle 2: %s" % _player.rig.plan_focus)


func test_whole_second_hall_grows_and_earns() -> void:
	await _start()
	var wing: Wing = _game.get_children().filter(func(node: Node) -> bool: return node is Wing)[0]
	check(wing.built == 0, "Die zweite Halle steht schon am Anfang")
	_game.progress.level = Balance.UPGRADES[&"fluegel"].level
	_game.money = 100000
	_game.progress.add(&"tor")
	check(_game.buy_upgrade(&"fluegel") and _game.buy_upgrade(&"fluegel"), "Kauf abgelehnt")
	check(wing.built == 2, "%d Abschnitte statt 2" % wing.built)
	var before := _game.money
	var rate := _game.progress.wing_income()
	await physics_frames(330)
	check(absf(_game.money - before - rate * 5.0) < rate, "Verdient %d statt %.0f" % [_game.money - before, rate * 5.0])
	check(Wing.BRIDGE_LOW > 4.4, "Ein Lkw passt nicht unter die Brücke")
	# Nach dem Laden steht sie fertig da: mit Abschlusswand, ohne Bauschild.
	var other: Game = load("res://scenes/main.tscn").instantiate()
	other._saved = bytes_to_var(var_to_bytes(_game.to_save()))
	other._saved.time = Time.get_unix_time_from_system()
	add_child(other)
	await _frames(3)
	check(other._wing.built == 2 and other._wing._end != null and not other._wing._sign.visible, "Halle 2 nach dem Laden unfertig")
	other.queue_free()
	await _frames(2)


func test_whole_traffic_keeps_its_distance_and_brakes_for_people() -> void:
	await _start()
	var traffic: Traffic = _game.get_children().filter(func(node: Node) -> bool: return node is Traffic)[0]
	_player.global_position = Vector3(20, 0, Grounds.NORTH_ROAD + Traffic.LANE)
	var closest := INF
	var hit := false
	for i in 900:
		await physics_frames(1)
		_player.global_position.z = Grounds.NORTH_ROAD + Traffic.LANE
		for list in traffic.lanes:
			for a: Traffic.Car in list:
				for b: Traffic.Car in list:
					if a != b and absf(a.position.x) < 200.0:
						closest = minf(closest, absf(a.position.x - b.position.x) - (a.length + b.length) / 2)
		for car: Traffic.Car in traffic.lanes[0]:
			hit = hit or absf(car.position.x - _player.global_position.x) < car.length / 2
	check(closest > 1.0, "Zwei Fahrzeuge kommen sich auf %.1f m nah" % closest)
	check(not hit, "Der Verkehr fährt durch die Spielfigur")
	check(traffic.lanes[0].any(func(car: Traffic.Car) -> bool: return car.speed < 0.2), "Niemand hält an")
	check(traffic.lanes[1].all(func(car: Traffic.Car) -> bool: return car.speed > 5.0), "Die Gegenspur steht auch")


func test_whole_trucks_keep_right_and_touch_nobody() -> void:
	await _start()
	var trucks: Array[Truck] = []
	trucks.assign(get_tree().get_nodes_in_group("trucks"))
	for i in trucks.size():
		trucks[i]._wait = 0.1 + i * 2.0
	var cars := get_tree().get_nodes_in_group("cars")
	var home := {}
	var touched := {}
	var wrong := 0
	# Nur Lkw und Verkehr rechnen; der Rest der Halle ändert an ihren Wegen nichts und kostet die meiste Zeit.
	for node in _game.get_children():
		if node is not Traffic:
			node.process_mode = Node.PROCESS_MODE_DISABLED
	for truck in trucks:
		truck.process_mode = Node.PROCESS_MODE_PAUSABLE
	var gone := {}
	for frame in 60 * 300:
		if home.size() == trucks.size():
			break
		await physics_frames(1)
		for truck in trucks:
			if truck.is_docked():
				if gone.has(truck):
					home[truck] = true
				continue
			gone[truck] = true
			var way := -truck.global_basis.z
			if absf(way.x) > 0.99 and absf(truck.global_position.z - Grounds.PUBLIC_ROAD) < 5.0 and absf(truck._bumper().x - Grounds.DRIVE_X) > 25.0:
				wrong += int((truck.global_position.z - Grounds.PUBLIC_ROAD) * way.x < 0.0)
			for other: Node3D in cars + trucks:
				if other == truck or other.global_position.distance_squared_to(truck.global_position) > 1100.0 or (other is Truck and other.is_docked()):
					continue
				# Autos sind um ihre Mitte gebaut, Lkw ab dem Heck.
				var front := -16.0 if other is Truck else -(other as Traffic.Car).length / 2
				var back := 0.0 if other is Truck else (other as Traffic.Car).length / 2
				for at: float in [0.0, -4.0, -8.0, -12.0, -16.0]:
					var spot := other.to_local(truck.to_global(Vector3(0, 0, at)))
					if absf(spot.x) < 1.9 and spot.z > front and spot.z < back:
						touched["%s z%.0f" % [other.get_class(), truck.global_position.z]] = true
	check(wrong == 0, "Lkw fährt %d Bilder lang links" % wrong)
	check(touched.is_empty(), "Lkw fährt durch andere: %s" % [touched.keys()])
	check(home.size() == trucks.size(), "nur %d von %d Lkw sind wieder am Tor" % [home.size(), trucks.size()])


func test_building_hull_lights_hollows_from_outside() -> void:
	# U-Form: Die Flächen in der Kehle müssen in die Öffnung zeigen, sonst sind Radkästen verkehrt beleuchtet.
	var geo := Geo.new()
	geo.hull(Geo.material(Color.WHITE), [Vector2(-2, 0), Vector2(-2, 2), Vector2(2, 2), Vector2(2, 0), Vector2(1, 0), Vector2(1, 1), Vector2(-1, 1), Vector2(-1, 0)],
			1.0, Vector3.ZERO, 0.1, 0.05)
	var arrays := geo.mesh().surface_get_arrays(0)
	var spots: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var seen := 0
	for i in spots.size():
		if absf(spots[i].z) < 0.85 and absf(spots[i].y - 1.0) < 0.06 and absf(normals[i].x) < 0.1:
			seen += 1
			check(normals[i].y < 0.0, "Kehle zeigt nach innen: %s" % normals[i])
	for i in spots.size():
		if absf(spots[i].z) < 1.95 and spots[i].y > 1.99 and absf(normals[i].x) < 0.1:
			seen += 1
			check(normals[i].y > 0.0, "Oberseite zeigt nach innen")
	check(seen > 0, "keine Punkte geprüft")


func test_hands_quick_grips_pay_more_and_only_once() -> void:
	await _start()
	var jack := _vehicle("Ameise")
	_player.enter(jack)
	var pallet := Pallet.create()
	jack.grab(pallet)
	_player.leave()
	_game.orders.resize(1)
	var order := _game.orders[0]
	order.lines = {&"aepfel": 3}
	var got := []
	for i in 3:
		var before := _game.money
		pallet.add_crate(&"aepfel")
		_game._show_packed(pallet)
		got.append(_game.money - before)
		await physics_frames(5)
	check(got == [1, 2, 3], "Griffe bringen %s" % [got])
	var before := _game.money
	pallet.take_crate()
	pallet.add_crate(&"aepfel")
	_game._show_packed(pallet)
	check(_game.money == before, "Dieselbe Kiste zahlt zweimal")
	check(_game.grips == 3, "Folge steht auf %d" % _game.grips)
	_game.grip_left = 0.01
	await physics_frames(5)
	check(_game.grips == 0, "Die Folge läuft nicht ab")


func test_hands_fresh_pallets_show_their_bonus() -> void:
	await _start()
	var pallet := _game._spawn_inbound(&"aepfel", 3)
	await physics_frames(2)
	var tag := pallet._bonus_tag
	check(tag != null and tag.visible and tag.text == "Einlagern\n+24 €", "Schild fehlt")
	check(tag.position.y > pallet.height(), "Schild steckt in der Ware")
	_game.progress.owned[&"vertraege"] = 9
	_game.progress.changed.emit()
	check(tag.text != "Einlagern\n+24 €" and tag.text.ends_with(Pallet.bonus), "Schild zeigt alten Betrag: %s" % tag.text)
	var jack := _vehicle("Ameise")
	jack.grab(pallet)
	check(not tag.visible, "Schild stört auf der Gabel")
	pallet.set_carried(false)
	check(tag.visible, "Schild fehlt nach dem Absetzen")
	pallet.fresh = false
	check(not tag.visible, "Schild ohne Prämie")
	check(_pallets().all(func(one: Pallet) -> bool: return one.rack == null or one._bonus_tag == null), "Eingelagerte Ware trägt ein Schild")


func test_hands_storing_prompt_guides_to_the_middle() -> void:
	await _start(true)
	var lift := _vehicle("Gabelstapler")
	_player.enter(lift)
	var rack: Rack = get_tree().get_nodes_in_group("racks")[0]
	var index := rack.slots.find(null)
	var slot := rack.slot_transform(index)
	var pallet := Pallet.create(&"aepfel", 20)
	pallet.fresh = true
	lift.grab(pallet)
	# So hinstellen, dass die Last über dem Fach hängt, erst daneben, dann genau.
	for aside: float in [0.25, 0.0]:
		lift.fork_height = slot.origin.y + 0.1
		lift.global_transform = Transform3D(slot.basis, slot.origin - slot.basis * Vector3(aside, 0, lift.load_z))
		lift.global_position.y = 0.0
		var text := _player.prompt()
		if aside > 0.0:
			for turn: float in [0.0, PI]:
				_player.rig.yaw = lift.global_rotation.y + turn
				text = _player.prompt()
				check(Pallet.bonus in text and "25 cm nach %s" % ("links" if turn else "rechts") in text, "Zielhilfe: '%s'" % text)
		else:
			check("Punktlandung" in text and Pallet.precise_bonus in text, "genau getroffen: '%s'" % text)
		var aim := _aim()
		check(aim.key == "F" and aim.fits == (aside == 0.0) and aim.pay == (Pallet.bonus if aside else Pallet.precise_bonus), "Zeichen: %s" % aim)
		if aside > 0.0:
			for look: float in [0.0, PI]:
				var turn := ForkAim.turn(aim, lift.global_rotation.y + look)
				check(is_equal_approx(sin(turn), -1.0 if look else 1.0), "Pfeil zeigt falsch: %.2f" % turn)
	check(Pallet.bonus == "+24 €" and Pallet.precise_bonus == "+48 €", "Beträge: %s / %s" % [Pallet.bonus, Pallet.precise_bonus])
	pallet.fresh = false
	check(not "€" in _player.prompt(), "Verspricht Geld für alte Ware")


func test_forklift_tap_lifts_to_the_next_useful_level() -> void:
	await _start(true)
	var truck := _vehicle("Gabelstapler")
	var rack: Rack = _racks()[0]
	for i in rack.slots.size():
		if rack.slots[i]:
			(rack.slots[i] as Pallet).free()
			rack.slots[i] = null
	for i in [1, 4]:
		rack.put(_game._add_pallet([&"aepfel"], rack.slot_transform(i)), i)
	# Mit der Gabel zum Regal, zwei Meter davor
	var spot := rack.slot_transform(1).origin + rack.global_basis.z * 3.6
	_put(truck, Vector3(spot.x, 0, spot.z), rack.global_rotation.y)
	_player.enter(truck)
	truck.grab(Pallet.create(&"gurken", 5))
	await physics_frames(5)
	check(truck.next_level() == 2, "Freie Ebene ist %d statt 2" % truck.next_level())
	check(_player.prompt().begins_with("R  Antippen hebt auf Ebene 3"), "Hinweis: " + _player.prompt())
	var hud: Hud = _game.get_node("Hud")
	await _frames(3)
	check(_aim().key == "R" and hud._prompt_arrow.is_visible_in_tree() and not hud._prompt_text.visible, "Kein Pfeil nach oben: %s" % _aim())
	hud._help_full = true
	await _frames(3)
	check("Antippen hebt" in hud._prompt_text.text and not hud._prompt_arrow.visible, "F1 nennt den Handgriff nicht: %s" % hud._prompt_text.text)
	hud._help_full = false
	await _hold([KEY_R], 5)
	await physics_frames(500)
	check(absf(truck.fork_height - Rack.LEVELS[2] - 0.2) < 0.02, "Gabel steht auf %.2f m" % truck.fork_height)
	check(truck.load_pallet != null, "Antippen hat die Palette abgesetzt")
	check(_player.prompt().begins_with("W  Hineinfahren") and _aim().key == "W", "Hinweis oben: " + _player.prompt())
	# Halten bleibt Handbetrieb: Beim Loslassen steht die Gabel.
	truck.fork_height = 0.2
	await _hold([KEY_R], 40)
	await physics_frames(60)
	check(truck.fork_height < 1.0, "Gehalten fährt sie weiter: %.2f m" % truck.fork_height)
	# Leer geht es zur Ware und wieder ganz nach unten.
	truck.load_pallet.free()
	truck.load_pallet = null
	truck.fork_height = 0.0
	await physics_frames(2)
	check(truck.next_level() == 1, "Ware liegt auf %d statt 1" % truck.next_level())
	truck.fork_height = 3.0
	await _frames(3)
	check(_player.prompt() == "F  Antippen senkt die Gabel", "Hinweis zum Senken: " + _player.prompt())
	check(_aim().key == "F" and ForkAim.lifts(_aim()) and is_equal_approx(ForkAim.turn(_aim(), 0.0), PI), "Zeichen zum Senken: %s" % _aim())
	check(hud._prompt.visible and hud._prompt_key.text == "F" and not hud._prompt_text.visible and hud._prompt_arrow.id == &"hydraulik"
			and is_equal_approx(hud._prompt_arrow.turn, PI), "Kein Pfeil nach unten: %s %.2f" % [hud._prompt_arrow.id, hud._prompt_arrow.turn])
	await _hold([KEY_F], 5)
	await physics_frames(2)
	check(truck.fork_travels() and _aim().is_empty(), "Unterwegs steht noch ein Pfeil: %s" % _aim())
	await physics_frames(400)
	check(truck.fork_height < 0.01 and _pallets().size() > 0, "Leere Gabel hängt auf %.2f m" % truck.fork_height)


func test_forklift_laser_marks_slot_and_pallet() -> void:
	await _start(true)
	var lift: Forklift = _vehicle("Gabelstapler")
	var laser := lift.laser
	await physics_frames(20)
	check(not laser.visible, "Laser ohne Fahrer")
	_player.enter(lift)
	var rack: Rack = _racks()[0]
	var index := rack.slots.find(null)
	var slot := rack.slot_transform(index)
	lift.grab(Pallet.create(&"aepfel", 20))
	var stand := func(aside: float, away: float, high: float) -> void:
		lift.fork_height = high
		lift.global_transform = Transform3D(slot.basis, slot.origin + slot.basis * Vector3(aside, 0, away - lift.load_z))
		lift.global_position.y = 0.0
		lift.speed = 0.0
	stand.call(0.3, 1.8, slot.origin.y + 0.9)
	await physics_frames(20)
	check(laser.visible and not laser.side_fits and not laser.height_fits, "daneben und zu hoch: Seite %s, Höhe %s" % [laser.side_fits, laser.height_fits])
	check(absf(laser.to_local(slot.origin).x) < 0.01 and absf(laser.to_local(slot.origin).y) < 0.01, "Rahmen sitzt neben dem Fach: %s" % laser.to_local(slot.origin))
	check(laser.to_local(lift.global_position).z > 0.0, "Rahmen auf der falschen Seite des Regals")
	stand.call(0.0, 1.8, slot.origin.y + 0.2)
	await physics_frames(20)
	check(laser.side_fits and laser.height_fits, "Es passt, der Laser ist rot")
	# Was grün ist, muss auch wirklich hineingehen.
	stand.call(0.0, 0.0, slot.origin.y + 0.2)
	await physics_frames(2)
	check(lift.slot_in_reach().get("index", -1) == index, "grün, aber kein Fach in Reichweite")
	lift.global_position = Vector3(0, 0, 14)
	await physics_frames(40)
	check(not laser.visible, "Laser mitten in der Halle")
	# Leere Gabel vor einer Palette
	lift.load_pallet.free()
	lift.load_pallet = null
	var pallet := _game._add_pallet([&"aepfel", &"aepfel"], Transform3D(Basis.IDENTITY, Vector3(0, 0, 4)))
	lift.fork_height = 0.0
	lift.global_transform = Transform3D(Basis.IDENTITY, Vector3(0, 0, 7.5))
	await physics_frames(20)
	check(laser.visible and laser.side_fits and laser.height_fits, "Palette voraus nicht markiert")
	check(absf(laser.to_local(pallet.global_position).x) < 0.05, "Rahmen neben der Palette")
	_player.rig.toggle_plan()
	await physics_frames(40)
	check(not laser.visible, "Laser in der Planung")


func test_vehicle_light_burns_while_driving() -> void:
	await _start()
	for title: String in ["Gabelstapler", "Ameise", "Fahrrad"]:
		var vehicle := _vehicle(title)
		await _frames(2)
		check(not vehicle._beam.visible, "%s: Licht im Stand" % title)
		_player.enter(vehicle)
		await _frames(2)
		check(vehicle._beam.visible, "%s fährt ohne Licht" % title)
		# Der Kegel zeigt in Fahrtrichtung.
		check((-vehicle._beam.global_basis.z).dot(-vehicle.global_basis.z) > 0.9, "%s leuchtet nach hinten" % title)
		check(vehicle._tail.visible and vehicle._tail.position.z > 0.2, "%s ohne Rücklicht" % title)
		var calm := vehicle._tail.light_energy
		vehicle.speed = 2.0
		vehicle.drive(0.0, 0.0, true, 0.01)
		vehicle._light_tail()
		check(vehicle._tail.light_energy > calm * 2.0, "%s: Bremslicht fehlt" % title)
		vehicle.speed = -1.0
		vehicle.drive(-1.0, 0.0, false, 0.01)
		vehicle._light_tail()
		check(vehicle._tail.light_color.g > 0.8, "%s: Licht zum Zurücksetzen fehlt" % title)
		vehicle.speed = 0.0
		_player.leave()


func test_whole_forklift_drives_without_blue_lights() -> void:
	await _start()
	var lift: Forklift = _vehicle("Gabelstapler")
	_put(lift, Vector3(4, 0, 2), 0.0)
	check(lift.get_node_or_null("Warning") == null, "blauer Punkt ist noch da")
	_player.enter(lift)
	for key: Key in [KEY_W, KEY_S]:
		_send_keys([key], true)
		for i in 90:
			await physics_frames(1)
			check(not lift.path.visible, "blaue Spur am Stapler")
		check((lift.speed < 0.0) == ("ZURÜCK" in lift.screen.text()), "Bildschirm bei %.1f m/s: %s" % [lift.speed, lift.screen.text()])
		_send_keys([key], false)
	check(lift.speed < 0.0, "fährt nicht zurück")


func test_hands_precise_storing_pays_double_once() -> void:
	await _start(true)
	var rack: Rack = get_tree().get_nodes_in_group("racks")[0]
	var got := []
	for missed: float in [0.2, 0.03]:
		var pallet := _game._spawn_inbound(&"aepfel", 3)
		pallet.missed = missed
		rack.put(pallet, rack.slots.find(null))
		var before := _game.money
		_game.tour = 0
		_game._on_pallet_dropped(pallet)
		got.append(_game.money - before)
		_game._on_pallet_dropped(pallet)
		check(_game.money - before == got[-1], "Das zweite Einlagern zahlt noch einmal")
	check(got == [24, 48], "Einlagern bringt %s" % [got])


func test_hands_storing_tour_pays_more_until_time_runs_out() -> void:
	await _start(true)
	var got := []
	for i in 4:
		var rack: Rack = _racks().filter(func(r: Rack) -> bool: return r.slots.has(null))[0]
		var pallet := _game._spawn_inbound(&"aepfel", 3)
		pallet.missed = 0.3
		rack.put(pallet, rack.slots.find(null))
		check(Pallet.bonus == "+" + Ui.euro(_game.storing_pay()), "Schild nennt %s" % Pallet.bonus)
		var before := _game.money
		_game._on_pallet_dropped(pallet)
		got.append(_game.money - before)
	check(got == [24, 36, 48, 48], "Tour bringt %s" % [got])
	check(_game.progress.stats[&"tours"] == 1, "Volle Touren: %d" % _game.progress.stats[&"tours"])
	# Der Ring zeigt im Fahrzeug die Tour, zu Fuß nicht.
	var ring: GripRing = (_game.get_node("Hud") as Hud)._ring
	await _frames(2)
	check(ring._chain == 0, "Zu Fuß zeigt der Ring die Tour")
	_player.enter(_vehicle("Gabelstapler"))
	await _frames(2)
	check(ring.visible and ring._chain == 4, "Im Stapler fehlt die Tour")
	_game.tour_left = 0.01
	await _frames(4)
	check(_game.tour == 0 and Pallet.bonus == "+24 €", "Tour endet nicht: %s" % Pallet.bonus)


func test_pallet_draws_a_mark_on_every_covered_crate() -> void:
	await _start()
	var pallet := Pallet.create(&"aepfel", 6)
	_game.add_child(pallet)
	pallet.add_crate(&"gurken")
	await physics_frames(2)
	var marks := 0
	for node: MeshInstance3D in pallet._mark_nodes.values():
		# Vier Rechtecke je Kiste, je zwei Dreiecke.
		marks += node.mesh.surface_get_array_index_len(0) / 24 if node.visible else 0
	check(marks == 3, "%d Farbstreifen auf 3 verdeckten Kisten" % marks)


func test_plan_vehicle_comes_in_a_crate() -> void:
	await _start()
	var planner: Planner = _game.get_node("Planner")
	_game.money = 100000
	for item: StringName in [&"bt", &"stapler", &"langer_bt"]:
		var before := get_tree().get_nodes_in_group("vehicles")
		check(planner.place(item, Vector3(14, 0, {&"bt": 3, &"stapler": -3, &"langer_bt": 8}[item]), 0.7), "%s lässt sich nicht kaufen" % item)
		var fresh: Vehicle = get_tree().get_nodes_in_group("vehicles").filter(func(each: Node) -> bool: return each not in before)[0]
		check(not fresh.visible and _game.has_node("ShippingCrate"), "%s kommt ohne Kiste" % item)
		await physics_frames(130)
		check(fresh.visible, "%s bleibt unsichtbar" % item)
		check(not _game.has_node("ShippingCrate"), "Kiste bleibt stehen")


func test_plan_opens_with_few_tiles() -> void:
	await _start()
	_player.rig.toggle_plan()
	await _frames(90)
	var bar: PlanBar = (_game.get_node("Hud") as Hud)._plan
	var shown := func() -> Array: return bar.in_order().filter(func(tile: Control) -> bool: return tile.is_visible_in_tree())
	check(shown.call().size() == 2 + Goods.CATALOG.size(), "Neue sehen %d Kacheln" % shown.call().size())
	var planner: Planner = _game.get_node("Planner")
	_tap(KEY_2)
	await _frames(2)
	check(planner.tool == &"", "Eine Ziffer wählt eine Kachel, die nicht da ist")
	_tap(KEY_4)
	await _frames(2)
	check(planner.tool == &"bt", "Die Ziffer der Ameise hat sich verschoben: %s" % planner.tool)
	planner.tool = &""
	_tap(KEY_F1)
	await _frames(12)
	check(shown.call().size() == bar.tiles().size(), "F1 zeigt nicht alle Kacheln")
	_tap(KEY_F1)
	_game.progress.goal = 1
	await _frames(12)
	check(shown.call().size() == bar.tiles().size(), "Nach dem ersten Auftrag fehlen Kacheln")


func test_plan_tiles_say_what_they_bring() -> void:
	await _start(true)
	_game.progress.goal = 1
	_player.rig.toggle_plan()
	await _frames(90)
	var bar: PlanBar = (_game.get_node("Hud") as Hud)._plan
	var place := bar.get_global_rect()
	var first: Rect2 = bar._tools[&"regal"].get_global_rect()
	for tile: PlanBar.Tile in bar.tiles():
		tile.mouse_entered.emit()
		await _frames(2)
		check(bar._info.visible and not bar._work.visible and bar._info_text.text.length() < 16 and bar._info_gain.text.begins_with("+"), "%s erklärt sich nicht" % tile._title.text)
		check(bar._work.get_combined_minimum_size().y <= 24.0 and bar._info.get_combined_minimum_size().y <= 24.0, "Zeilen sind höher als ihr Platz")
		check_fits(bar._info)
		check(bar.get_global_rect().is_equal_approx(place) and first.is_equal_approx(bar._tools[&"regal"].get_global_rect()),
				"Bei %s wandert die Leiste" % tile._title.text)
	bar._tools[&"regal"].mouse_entered.emit()
	check(bar._info_text.text == "55 frei", "Regal kurz: %s" % bar._info_text.text)
	bar.full = true
	bar._show_info()
	check("5 von 60" in bar._info_text.text and "+15" in bar._info_gain.text, "Regal: %s %s" % [bar._info_gain.text, bar._info_text.text])
	bar.point_at(bar._goods[&"aepfel"])
	var apple: Dictionary = Goods.CATALOG[&"aepfel"]
	check(bar._info_gain.text == "+%s je Palette" % Ui.euro(roundi((apple.sell - apple.buy) * Pallet.MAX_CRATES)), "Äpfel: %s" % bar._info_gain.text)
	bar._goods[&"aepfel"].mouse_exited.emit()
	await _frames(2)
	check(not bar.strip.visible and not bar._info.visible, "Der Streifen bleibt ohne Kachel stehen")


func test_plan_says_why_something_does_not_fit() -> void:
	await _start(true)
	var planner: Planner = _game.get_node("Planner")
	_game.money = 5000
	var lift := _vehicle("Gabelstapler")
	_player.rig.toggle_plan()
	await _frames(60)
	var rack: Rack = _racks()[0]
	for expected: Array in [["Fahrweg freihalten", Vector3(0, 0, 16)], ["Nur in der Halle", Vector3(90, 0, 0)],
			["Hier steht ein Regal", rack.global_position], ["Hier steht ein Fahrzeug", lift.global_position]]:
		check(planner.problem(&"regal", expected[1], rack.global_rotation.y) == expected[0],
				"%s: %s" % [expected[0], planner.problem(&"regal", expected[1], rack.global_rotation.y)])
	for lane in Hall.EXPRESS_LANE + 1:
		var middle := Hall.outbound_lane(lane).get_center()
		check(planner.problem(&"regal", Vector3(middle.x, 0, middle.y), 0.0) == "Ladebahn freihalten", "Ladebahn %d" % lane)
		check(planner.problem(&"bt", Vector3(middle.x, 0, middle.y), 0.0) != "Ladebahn freihalten", "Fahrzeuge dürfen auf die Ladebahn")
	planner.select(&"regal")
	await _frames(30)
	check(planner._note.visible and planner._note.text != "", "kein Hinweis an der Vorschau")
	check(planner._zones.all(func(zone: MeshInstance3D) -> bool: return zone.visible), "gesperrte Flächen fehlen")
	# Gleich nach dem Bauen liegt keine rote Vorschau auf dem neuen Regal.
	# Ohne Fenster zeigt die Maus fest ins Freie: Dort gilt etwas als eben gebaut.
	check(planner.place(&"regal", Vector3(4, 0, 30), 0.0), "Regal lässt sich nicht aufstellen")
	await _frames(150)
	# Die Maus zeigt auf freien Boden: Erst das fehlende Geld macht die Vorschau dort rot.
	_game.money = 10
	planner._steps[-1].at = planner.snapped_position(planner.mouse_on_floor())
	await _frames(10)
	check(not planner._ghost.visible and not planner._note.visible, "Vorschau liegt auf dem neuen Regal")
	planner._steps[-1].at = Vector3(4, 0, 30)
	await _frames(10)
	check(planner._ghost.visible and planner._note.visible, "Vorschau kommt nicht wieder")
	planner.select(&"stapler")
	_game.money = 10
	await _frames(30)
	check(planner._zones.all(func(zone: MeshInstance3D) -> bool: return not zone.visible), "gesperrte Flächen beim Fahrzeugkauf")
	if planner.can_place(&"stapler", planner.snapped_position(planner.mouse_on_floor()), planner._yaw):
		check(planner._note.text == "Es fehlen %s" % Ui.euro(3990), planner._note.text)
	planner.select(&"stapler")
	await _frames(3)
	check(not planner._note.visible, "Hinweis ohne Vorschau")


func test_plan_undo_takes_back_the_last_steps() -> void:
	await _start(true)
	var planner: Planner = _game.get_node("Planner")
	_player.rig.toggle_plan()
	await _frames(5)
	_game.money = 10000
	var racks := _racks().size()
	var vehicles := get_tree().get_nodes_in_group("vehicles").size()
	var counter: int = Store.counters[&"regal"]
	check(not planner.undo() and not planner.can_undo(), "Rückgängig ohne Schritt")
	check(planner.place(&"regal", Vector3(4, 0, 30), 0.0) and planner.place(&"bt", Vector3(4, 0, 25), 0.0), "Kauf klappt nicht")
	await _frames(4)
	_undo_key()
	await _frames(4)
	check(get_tree().get_nodes_in_group("vehicles").size() == vehicles and _game.money == 10000 - Rack.PRICE, "Ameise nicht zurück, Geld %d" % _game.money)
	check(_game.find_children("ShippingCrate*", "", true, false).is_empty(), "Kiste bleibt stehen")
	_undo_key()
	await physics_frames(3)
	check(_racks().size() == racks and _game.money == 10000 and Store.counters[&"regal"] == counter, "Regal nicht zurück, Geld %d" % _game.money)
	# Erst gekauft, dann abgerissen: der volle Preis kommt nicht noch obendrauf.
	planner.place(&"regal", Vector3(4, 0, 30), 0.0)
	var number: int = (planner.rack_at(Vector3(4, 0, 30)) as Rack).number()
	await physics_frames(2)
	planner.demolish(Vector3(4, 0, 30))
	await physics_frames(3)
	check(planner.undo(), "Abriss lässt sich nicht zurücknehmen")
	check(_game.money == 10000 - Rack.PRICE and planner.rack_at(Vector3(4, 0, 30)).number() == number, "Regal steht falsch wieder da, Geld %d" % _game.money)
	check(not planner.can_undo(), "Kauf zählt nach dem Abriss noch")
	# Volles Regal bleibt, und außerhalb der Planung verfällt alles.
	planner.place(&"regal", Vector3(4, 0, 34), 0.0)
	planner.rack_at(Vector3(4, 0, 34)).put(_game._add_pallet([&"aepfel"], Transform3D.IDENTITY), 0)
	check(not planner.undo() and planner.can_undo(), "volles Regal zurückgenommen")
	planner.place(&"regal", Vector3(7.5, 0, 34), 0.0)
	await physics_frames(2)
	_press_pad(JOY_BUTTON_X)
	check(planner.rack_at(Vector3(7.5, 0, 34)) == null, "X am Gamepad nimmt nichts zurück")
	_player.rig.toggle_plan()
	await _frames(5)
	check(not planner.can_undo(), "Rückgängig gilt noch nach der Planung")


func test_plan_pointed_rack_shows_a_card_above_itself() -> void:
	await _start(true)
	var rack: Rack = _racks()[0]
	for i in 3:
		rack.put(Pallet.create([&"aepfel", &"gurken", &"zitronen"][i], 20), i)
	rack.show_tag(1.0, 0.0)
	check(not rack.tag.has_node("Card"), "Karte ohne Zeigen")
	rack.hovered = true
	rack.show_tag(1.0, 0.0)
	var card := rack.tag.get_node("Card") as MeshInstance3D
	var look := card.material_override as ShaderMaterial
	check(card.visible and look.render_priority > 3, "Karte liegt nicht über den Nachbarschildern")
	var size: Vector2 = look.get_shader_parameter("size")
	var drop: float = look.get_shader_parameter("drop")
	check(size.y > 2.0, "Karte zu klein: %s" % size)
	check(-drop - size.y / 2 > -1.0, "Karte hängt %.2f m unter dem Schildplatz" % (drop + size.y / 2))
	rack.hovered = false
	rack.show_tag(1.0, 0.0)
	check(not card.visible and rack.tag.offset.y == 0.0, "Karte bleibt stehen")


func test_plan_racks_move_with_their_goods() -> void:
	await _start(true)
	var planner: Planner = _game.get_node("Planner")
	_player.rig.toggle_plan()
	await _frames(5)
	var money := _game.money
	var from := Vector3.INF
	for z in range(-12, 18):
		for x in range(-20, 20):
			if from == Vector3.INF and planner.can_place(&"regal", Vector3(x, 0, z), 0.0) \
					and planner.can_place(&"regal", Vector3(x + 0.5, 0, z), 0.0) and planner.can_place(&"regal", Vector3(x + 6, 0, z), PI / 2):
				from = Vector3(x, 0, z)
	check(from != Vector3.INF, "Kein Platz für den Test")
	var rack := _game.add_rack(from, 0.0)
	var goods := _game._add_pallet([&"aepfel"], rack.slot_transform(4))
	rack.put(goods, 4)
	await physics_frames(2)
	var number := rack.number()
	# Um einen halben Meter: Das alte Regal ist sich nicht selbst im Weg.
	check(planner.move_rack(rack, from + Vector3(0.5, 0, 0), 0.0), "Kleines Stück geht nicht")
	check(planner.move_rack(rack, from + Vector3(6, 0, 0), PI / 2), "Versetzen geht nicht")
	await physics_frames(2)
	check(goods.global_position.distance_to(rack.slot_transform(4).origin) < 0.01 and rack.slots[4] == goods, "Ware bleibt zurück: %s" % goods.global_position)
	check(rack.number() == number and _game.money == money, "Versetzen kostet oder ändert die Nummer")
	check(planner.can_place(&"regal", from, 0.0) and not planner.can_place(&"regal", from + Vector3(6, 0, 0), PI / 2), "Der alte Platz ist noch belegt")
	check(_game.crew._layout.is_empty() or _game.crew._layout[1] == _racks().size(), "Wege bleiben die alten")
	# Auf ein anderes Regal darf es nicht.
	var other: Rack = _racks().filter(func(each: Rack) -> bool: return each != rack)[0]
	check(not planner.move_rack(rack, other.global_position, other.global_rotation.y), "Zwei Regale ineinander")
	check(planner.undo() and planner.undo(), "Versetzen lässt sich nicht zurücknehmen")
	check(rack.global_position.distance_to(from) < 0.01 and goods.global_position.distance_to(rack.slot_transform(4).origin) < 0.01, "Nicht am alten Platz: %s" % rack.global_position)
	# Mit der Maus: Beim Klicken rührt sich nichts, erst beim Ziehen.
	planner.grab(rack, from + Vector3.UP * 2.0)
	check(planner._move_target(from + Vector3(3.2, 2.0, 0)).is_equal_approx(from + Vector3(3.0, 0, 0)), "Ziel: %s" % planner._move_target(from + Vector3(3.2, 2.0, 0)))
	planner._let_go()
	check(not planner.can_undo(), "Klick hinterlässt einen Schritt")


func test_plan_dragging_builds_a_row_of_racks() -> void:
	await _start(true)
	var planner: Planner = _game.get_node("Planner")
	_player.rig.toggle_plan()
	await _frames(5)
	planner.select(&"regal")
	_game.money = 10000
	var racks := _racks().size()
	var counter: int = Store.counters[&"regal"]
	# Von hier aus sind nach beiden Seiten zwei Plätze frei.
	var from := Vector3.INF
	for z in range(-12, 18):
		for x in range(-20, 20):
			if from == Vector3.INF and range(-2, 3).all(func(i: int) -> bool:
					return planner.can_place(&"regal", Vector3(x + i * Planner.ROW_STEP, 0, z), 0.0)):
				from = Vector3(x, 0, z)
	check(from != Vector3.INF, "Keine freie Reihe in der Halle")
	if from == Vector3.INF:
		return
	var pull := func(steps: float) -> void:
		for i in 30:
			planner._pull_row(from + Vector3(steps * Planner.ROW_STEP, 0, 0), 0.05)
	check(planner.place(&"regal", from, 0.0), "Erstes Regal geht nicht")
	planner._row = [planner._steps[-1]]
	pull.call(1.9)
	check(_racks().size() == racks + 3 and _game.money == 10000 - 3 * Rack.PRICE, "%d Regale, Geld %d" % [_racks().size() - racks, _game.money])
	check(planner._note.visible and planner._note.text.begins_with("3 Regale"), "Schild: %s" % planner._note.text)
	pull.call(1.1)
	check(planner._row.size() == 2 and _game.money == 10000 - 2 * Rack.PRICE, "Zurückziehen lässt %d stehen" % planner._row.size())
	pull.call(-1.0)
	check(planner._row.size() == 2 and planner._row[-1].at.x < from.x, "Andere Seite: %d" % planner._row.size())
	# Das Geld begrenzt die Reihe, ohne ins Minus zu gehen.
	_game.money = 10
	pull.call(-2.0)
	check(planner._row.size() == 2 and _game.money == 10 and "Geld" in planner._note.text, "Geld %d, Schild %s" % [_game.money, planner._note.text])
	# Liegt im letzten Regal schon Ware, bleibt es beim Zurückziehen stehen.
	var goods := _game._add_pallet([&"aepfel"], Transform3D.IDENTITY)
	(planner._row[-1].node as Rack).put(goods, 0)
	pull.call(0.0)
	check(planner._row.size() == 2 and _game.money == 10, "Regal mit Ware verschwindet")
	(planner._row[-1].node as Rack).slots[0] = null
	_game.money = 0
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	Input.parse_input_event(release)
	Input.flush_buffered_events()
	check(planner._row.is_empty(), "Reihe wächst nach dem Loslassen weiter")
	_undo_key()
	await physics_frames(3)
	check(_racks().size() == racks and _game.money == 2 * Rack.PRICE and Store.counters[&"regal"] == counter, "Reihe nicht ganz zurück: %d, Geld %d" % [_racks().size() - racks, _game.money])
	check(not planner.can_undo(), "Reihe hinterlässt Schritte")


func _undo_key() -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = KEY_Z
		event.physical_keycode = KEY_Y
		event.ctrl_pressed = true
		event.pressed = pressed
		Input.parse_input_event(event)
	Input.flush_buffered_events()


func test_plan_new_rack_settles_on_the_floor() -> void:
	await _start(true)
	var planner: Planner = _game.get_node("Planner")
	_game.money = 100000
	var before := get_tree().get_nodes_in_group("racks")
	check(planner.place(&"regal", Vector3(4, 0, 30), 0.0), "Regal lässt sich nicht aufstellen")
	var rack: Rack = get_tree().get_nodes_in_group("racks").filter(func(each: Node) -> bool: return each not in before)[0]
	await _hold([], 60)
	for part: MeshInstance3D in rack.find_children("*", "MeshInstance3D", true, false):
		check(absf(part.position.y) < 0.001, "Regal schwebt nach dem Bauen: %.3f" % part.position.y)
		check(part.material_overlay == null, "Regal leuchtet nach dem Bauen weiter")
		check(part.visible, "Teil des fertigen Regals fehlt: %s" % part.name)
	check(rack.find_children("*", "MeshInstance3D", true, false).size() == before[0].find_children("*", "MeshInstance3D", true, false).size(),
			"Teile vom Aufbau bleiben im Regal")
	check(planner.demolish(Vector3(4, 0, 30)), "Regal lässt sich nicht abreißen")
	check(planner.rack_at(Vector3(4, 0, 30)) == null, "abgerissenes Regal zählt noch mit")
	await physics_frames(2)
	check(planner.place(&"regal", Vector3(4, 0, 30), 0.0), "Platz bleibt nach dem Abreißen gesperrt")
	await _hold([], 90)
	check(not is_instance_valid(rack), "abgerissenes Regal verschwindet nicht")
	await _hold([], 90)
	check(not _game.has_node("Reward") and not _game.has_node("Dust"), "Staub oder Preis bleiben stehen")


func test_hud_stays_inside_the_screen() -> void:
	await _start()
	var hud: Hud = _game.get_node("Hud")
	var screen := hud._gauge.get_viewport_rect().grow(-8)
	var riders: Array = [null]
	riders.append_array(get_tree().get_nodes_in_group("vehicles"))
	_game.progress.streak = 3
	_game.progress.streak_left = 50.0
	await _frames(8)
	for vehicle: Vehicle in riders:
		if vehicle:
			_player.enter(vehicle)
		hud._show_prompt("F  Absetzen   ·   12× Nektarinen, 11× Zitronen, 10× Gurken, 10× Äpfel")
		hud._gauge.show_vehicle(vehicle)
		hud.set_process(false)
		await _frames(2)
		var parts: Array[Control] = [hud._prompt, hud._gauge, hud._status, hud._orders]
		for i in parts.size():
			var rect := parts[i].get_global_rect()
			check(screen.encloses(rect), "%s ragt aus dem Bild: %s" % [parts[i], rect])
			for other in parts.slice(i + 1):
				check(not rect.intersects(other.get_global_rect()), "%s überdeckt %s" % [parts[i], other])
		for part: Control in [hud._prompt, hud._status]:
			check_fits(part)
		if vehicle:
			_player.leave()


func test_hud_has_no_list_of_keys() -> void:
	await _start()
	var hud: Hud = _game.get_node("Hud")
	for vehicle: Vehicle in [null] + get_tree().get_nodes_in_group("vehicles"):
		if vehicle:
			_player.enter(vehicle)
		for i in 2:
			await _frames(15)
			for word: String in ["Gehen", "Fahren", "Alle Tasten", "Absteigen", "WASD", "Gabel heben / senken"]:
				check(not word in texts_of(hud._root), "%s: „%s“ steht im Bild" % [vehicle, word])
			_tap(KEY_F1)
		if vehicle:
			_player.leave()
	_player.rig.toggle_plan()
	await _frames(60)
	check(not "WASD" in texts_of(hud._root) and not hud._plan.strip.visible, "Tastenzeile in der Planung: %s" % texts_of(hud._plan))


func test_hud_clipboard_replaces_the_own_card() -> void:
	await _start()
	var hud: Hud = _game.get_node("Hud")
	while _game.orders.size() < 2:
		_game._new_order()
	_game.orders.resize(2)
	_game.crew.hide()
	for order in _game.orders:
		order.helper = -1
		order.lane = 0
	_game.orders[0].lines = {&"aepfel": 2}
	_game.orders[1].lines = {&"gurken": 3}
	var jack := _vehicle("Ameise")
	jack.grab(Pallet.create(&"aepfel", 1))
	_put(jack, Vector3(0, 0, 4), 0.0)
	var numbers := func() -> Array: return hud._orders.cards().map(func(card: OrderCards.Card) -> int: return card.number)
	var own := _game.orders[0].number
	var other := _game.orders[1].number
	# Drittperson: Den Zettel kann man nicht lesen, also steht die Karte da.
	_player.enter(jack)
	_player.rig.zoom_target = CameraRig.THIRD
	await _seconds(2.0)
	check(own in numbers.call(), "Karte fehlt in der dritten Person: %s" % [numbers.call()])
	_player.rig.zoom_target = 0.0
	_player.rig.yaw = 0.0
	_player.rig.pitch = -0.2
	await _seconds(2.0)
	check(jack.board_order.number == own and numbers.call() == [other], "Auftrag steht doppelt da: %s" % [numbers.call()])
	check(hud._orders.cards()[0]._slim, "Der nächste Auftrag drängt sich auf")
	# Ein kurzer Blick zurück lässt nichts springen, ein längerer holt die Karte.
	_player.rig.yaw = PI
	await _seconds(0.3)
	check(own not in numbers.call(), "Karte springt bei jedem Blick")
	await _seconds(1.5)
	check(own in numbers.call(), "Beim Blick nach hinten steht der Auftrag nirgends")
	# Die Uhr eines Eilauftrags hat der Zettel nicht: Sie bleibt, allein.
	_player.rig.yaw = 0.0
	_game.orders[0].rush = 50.0
	await _seconds(1.0)
	var card: OrderCards.Card = hud._orders.cards()[0]
	check(card.number == own and "EILT" in texts_of(card) and not "Äpfel" in texts_of(card) and not "WA" in texts_of(card), "Uhr: %s" % texts_of(card))


## Dass bestellt werden muss, steht in der Halle nur einmal da: am Wegweiser, ohne ihn über den Karten.
func test_hud_asks_only_once_to_order() -> void:
	await _start()
	var hud: Hud = _game.get_node("Hud")
	var order := _game.orders[0]
	order.quirks.clear()
	order.lines = {&"nektarinen": 3}
	_game.orders.assign([order])
	for pallet: Pallet in _pallets():
		pallet.fresh = false
		if &"nektarinen" in pallet.crates:
			pallet.queue_free()
	_vehicle("Ameise").grab(Pallet.create())
	_game.guide_on = true
	await _frames(40)
	check(hud._waypoint.step().get("note") == "bestellen" and not hud._orders._lack.visible, "Doppelt: %s" % hud._waypoint.step())
	_game.guide_on = false
	await _frames(40)
	check(hud._orders._lack.visible, "Ohne Wegweiser sagt es niemand")


func test_hud_orders_fit_their_panel() -> void:
	await _start()
	var hud: Hud = _game.get_node("Hud")
	while _game.orders.size() < Game.MAX_ORDERS:
		_game.orders.append(Order.random(_game.orders.size() + 1, _game.rng))
	for order: Order in _game.orders:
		order.job = null
		for good: StringName in Goods.CATALOG:
			order.lines[good] = 5
	await _frames(12)
	var cards := hud._orders.cards()
	check(cards.size() == _game.orders.size(), "Aufträge unvollständig: %d Karten" % cards.size())
	for card in cards:
		var text := texts_of(card)
		# Nur der nächste ist groß und zeigt Waren, die übrigen sagen, wie viel Arbeit kommt.
		check(card._slim == (card != cards[0]), "Auftrag #%d hat die falsche Größe" % card.number)
		if card != cards[0]:
			check(card._load.visible and card._packs.text == str(Goods.CATALOG.size() * 5), "Kommender Auftrag zeigt seinen Umfang nicht: %s" % text)
			continue
		for good: StringName in Goods.CATALOG:
			check("5× %s" % Goods.title(good) in _card_lines(hud), "Auftrag ohne %s: %s" % [good, text])
	check_fits(hud._orders)
	check(is_equal_approx(hud._orders.size.x, OrderCards.WIDTH), "Aufträge zu breit: %d" % hud._orders.size.x)
	check(hud._orders.get_global_rect().end.y < hud._gauge.get_global_rect().position.y,
			"Aufträge zu hoch: bis %d" % hud._orders.get_global_rect().end.y)


## Der Zielpunkt gehört zur Ich-Ansicht, zu Fuß wie am Steuer, und geht weich.
func test_hud_aims_only_through_own_eyes() -> void:
	await _start()
	var hud: Hud = _game.get_node("Hud")
	var rig := _player.rig
	await _frames(30)
	check(hud._crosshair.visible and is_equal_approx(hud._crosshair.modulate.a, 1.0), "Kein Zielpunkt zu Fuß")
	_player.enter(_vehicle("Ameise"))
	await _frames(90)
	check(hud._crosshair.visible, "Kein Zielpunkt am Steuer")
	_player.leave()
	for goal: float in [CameraRig.THIRD_NEAR, CameraRig.THIRD, CameraRig.PLAN]:
		rig.zoom_target = goal
		await _frames(2)
		check(hud._crosshair.modulate.a > 0.0 and hud._crosshair.modulate.a < 1.0, "Bei %s springt er: %s" % [goal, hud._crosshair.modulate.a])
		await _frames(100)
		check(not hud._crosshair.visible, "Zielpunkt bei %s" % goal)
		rig.zoom_target = 0.0
		await _frames(3)
		check(rig.zoom > 0.01 and not hud._crosshair.visible, "Zielpunkt schon auf dem Weg zurück von %s" % goal)
		await _frames(160)
		check(hud._crosshair.visible, "Nach %s kommt er nicht wieder" % goal)
	_tap(KEY_U)
	await _frames(20)
	check(not hud._crosshair.visible, "Zielpunkt im Laden")


func test_hud_orders_are_single_lines_while_planning() -> void:
	await _start()
	var hud: Hud = _game.get_node("Hud")
	while _game.orders.size() < 9:
		_game.orders.append(Order.random(_game.orders.size() + 1, _game.rng))
	for order: Order in _game.orders:
		order.number += 90
		for good: StringName in Goods.CATALOG:
			order.lines[good] = 120
	_game.orders[1].work = 0.5
	await _frames(12)
	var tall := hud._orders.cards()[0].size.y
	_tap(KEY_TAB)
	await _frames(12)
	var cards := hud._orders.cards()
	check(cards.size() == OrderCards.SLIM_MOST and "+5 weitere" in texts_of(hud._orders), "%d Zeilen, Rest nicht gezählt: %s" % [cards.size(), texts_of(hud._orders)])
	check(cards[0].size.y < tall * 0.5, "Zeile zu hoch: %d statt %d" % [cards[0].size.y, tall])
	check_fits(hud._orders)
	check(is_equal_approx(hud._orders.size.x, OrderCards.WIDTH), "Zeilen zu breit: %d" % hud._orders.size.x)
	check(not cards[0]._number.visible and cards[0]._payout.visible, "zu lange Zeile lässt die Nummer nicht weg")
	for good: StringName in Goods.CATALOG:
		_game.orders[0].lines[good] = 5
	await _frames(12)
	check(cards[0]._number.visible, "größter echter Auftrag ohne Nummer")
	_tap(KEY_TAB)
	await _frames(120)
	check(is_equal_approx(hud._orders.cards()[0].size.y, tall), "Karte bleibt nach der Planung klein")


func test_hud_staff_orders_shrink_to_lines() -> void:
	await _start()
	var hud: Hud = _game.get_node("Hud")
	while _game.orders.size() < 8:
		_game.orders.append(Order.random(_game.orders.size() + 1, _game.rng))
	for i in 6:
		_game.orders[i].helper = i
		_game.orders[i].work = 0.3
	hud._orders.refresh()
	var cards := hud._orders.cards()
	check(cards.size() == 1 + OrderCards.SLIM_HALL and "+4 weitere" in texts_of(hud._orders), "%d Karten: %s" % [cards.size(), texts_of(hud._orders)])
	check(cards[0].number == _game.orders[6].number and cards[1].number == _game.orders[7].number, "Offene Aufträge stehen nicht oben")
	check(cards[0]._grid.visible and not cards[1]._grid.visible and not cards[2]._grid.visible and cards[2].number == _game.orders[0].number, "Zeilen und Karten vertauscht")
	check(cards[2].get_combined_minimum_size().y < cards[0].get_combined_minimum_size().y * 0.7, "Zeile zu hoch")
	# Übernimmt das Personal einen Auftrag, gleitet er nach unten statt zu springen.
	await _frames(40)
	var number := _game.orders[6].number
	var before := cards[0].get_global_transform_with_canvas().origin.y
	_game.orders[6].helper = 6
	hud._orders.refresh()
	await _frames(1)
	var now := hud._orders.cards()
	var moved: OrderCards.Card = null
	for card in now:
		if card.number == _game.orders[7].number:
			moved = card
	check(moved == now[0] and moved.offset_transform_position.y > 20.0, "Karte springt: %s" % moved.offset_transform_position)
	check(now.all(func(card: OrderCards.Card) -> bool: return card.number != number), "Fünfte Zeile")
	await _frames(40)
	check(is_zero_approx(moved.offset_transform_position.y) and absf(moved.global_position.y - before) < 1.0, "Karte kommt nicht an")
	# Wird ein Auftrag eilig, braucht er dich wieder.
	_game.orders[3].rush = 60.0
	hud._orders.refresh()
	check(hud._orders.cards()[0].number == _game.orders[3].number and hud._orders.cards()[0]._grid.visible, "Eiliger Auftrag bleibt eine Zeile")


func test_hud_many_orders_end_in_a_count() -> void:
	await _start()
	var hud: Hud = _game.get_node("Hud")
	while _game.orders.size() < 14:
		_game.orders.append(Order.random(_game.orders.size() + 1, _game.rng))
	for order: Order in _game.orders:
		for good: StringName in Goods.CATALOG:
			order.lines[good] = 5
	_game.orders[0].work = 0.5
	_player.enter(_vehicle("Gabelstapler"))
	await _frames(12)
	var cards := hud._orders.cards()
	check(cards.size() >= 3 and cards.size() < 14, "%d Karten für 14 Aufträge" % cards.size())
	check(hud._orders._more.visible and "+%d weitere" % (14 - cards.size()) in texts_of(hud._orders),
			"Rest nicht gezählt: %s" % hud._orders._more_text.text)
	check(cards[0].number == _game.orders[0].number, "der älteste Auftrag steht nicht oben")
	check_fits(hud._orders)
	check(not hud._orders.get_global_rect().intersects(hud._gauge.get_global_rect()), "Aufträge überdecken den Tacho")
	_leave()
	_tap(KEY_TAB)
	await _frames(12)
	check(hud._plan.is_visible_in_tree(), "Werkzeugleiste fehlt in der Planung")
	check(not hud._orders.get_global_rect().intersects(hud._plan.get_global_rect()), "Aufträge überdecken die Werkzeugleiste")
	# Wird wieder Platz, rücken die übrigen nach.
	_game.orders.resize(2)
	await _frames(12)
	check(hud._orders.cards().size() == 2 and not hud._orders._more.visible, "Karten bleiben nach dem Verladen stehen")


func test_hud_shop_tree_tells_what_is_open() -> void:
	var usual := get_window().size
	get_window().size = Vector2i(1920, 1080)
	await _start()
	var hud: Hud = _game.get_node("Hud")
	var shop := hud._shop
	var tree := shop.skills().tree
	var progress := _game.progress
	var top := Vector2.INF
	_game.money = 1000
	for level in [1, 3, 5, 12]:
		progress.level = level
		hud.toggle_shop()
		await _frames(20)
		for id: StringName in Progress.UPGRADES:
			var state := tree.state_of(id)
			var wanted := SkillTree.Knot.State.LOCKED
			if progress.is_unlocked(id):
				wanted = SkillTree.Knot.State.OPEN if _game.money >= progress.price(id) else SkillTree.Knot.State.DEAR
			check(state == wanted, "Stufe %d: %s ist %d statt %d" % [level, id, state, wanted])
			var knot := tree._knots[id]
			check(tree.get_global_rect().encloses(Rect2(knot.get_global_transform() * (SkillTree.Knot.middle() - Vector2.ONE * 30), Vector2.ONE * 60 * tree.zoom)),
					"Übersicht zeigt %s nicht ganz" % id)
		check(tree.names_fit() and tree._knots.values().all(func(knot: SkillTree.Knot) -> bool: return knot.title.visible), "In der Übersicht fehlen Namen: Bild %s, Laden %s, Zoom %s, längster %s" % [get_window().size, shop.size, tree.zoom, tree._widest])
		# Reiter und Schließen bleiben stehen, egal welche Seite offen ist.
		if top == Vector2.INF:
			top = shop._tabs[0].global_position
		for page in 4:
			shop._show_page(page)
			await _frames(3)
			check(shop._tabs[0].global_position.is_equal_approx(top), "Reiter wandern auf Stufe %d, Seite %d: %s statt %s" % [level, page, shop._tabs[0].global_position, top])
			check_fits(shop)
		shop._show_page(0)
		# Steigt die Stufe, während der Laden offen ist, wird der Knoten sofort frei.
		if level == 1:
			progress.level = 2
			await _frames(12)
			check(tree.state_of(&"tragen") == SkillTree.Knot.State.OPEN, "Neuer Ausbau bleibt gesperrt")
		hud.toggle_shop()
	get_window().size = usual


func test_hud_shop_offers_one_of_two() -> void:
	await _start()
	var hud: Hud = _game.get_node("Hud")
	var tree := hud._shop.skills().tree
	var progress := _game.progress
	progress.level = 20
	progress.owned = {&"schuhe": 2}
	_game.money = 1000000
	hud.toggle_shop()
	hud._shop.choose(&"ausdauer")
	check("oder Sprinter" in texts_of(hud._shop.skills()), "Die Wahl steht nicht da: %s" % texts_of(hud._shop.skills()))
	hud._shop._buy(&"sprint")
	await _frames(3)
	check(tree.state_of(&"ausdauer") == SkillTree.Knot.State.BLOCKED and "Sprinter gewählt" in texts_of(hud._shop.skills()), "Beide bleiben wählbar")
	hud._shop._buy(&"ausdauer")
	check(progress.count(&"ausdauer") == 0, "Beide gekauft")
	# Ein Schalter in den Daten hebt das auf.
	progress.rivals = false
	hud._shop._shown = []
	hud._shop.refresh()
	hud._shop._buy(&"ausdauer")
	check(progress.count(&"ausdauer") == 1 and not "oder" in texts_of(hud._shop.skills()._before), "Ohne Entweder-oder bleibt einer gesperrt")


## Tippen sucht und löst sonst nichts aus, auch keine der Spieltasten.
func test_hud_shop_search_follows_every_letter() -> void:
	await _start()
	var hud: Hud = _game.get_node("Hud")
	var shop := hud._shop
	var page := shop.skills()
	_game.progress.level = 20
	_game.money = 1000000
	hud.toggle_shop()
	await _frames(20)
	var owned := _game.progress.owned.duplicate()
	var guide := _game.guide_on
	var muted := AudioServer.is_bus_mute(0)
	var typed := ""
	for letter in "erufmhbv q2":
		_type(letter)
		typed += letter
		check(page.field.text == typed, "Im Feld steht „%s“ statt „%s“" % [page.field.text, typed])
	await _frames(3)
	check(shop.is_open and shop._page == 0 and _game.progress.owned == owned and _game.guide_on == guide and AudioServer.is_bus_mute(0) == muted, "Eine Spieltaste wirkt beim Tippen")
	_tap(KEY_ESCAPE)
	check(shop.is_open and page.field.text == "" and page.tree.shows_all(), "Esc leert die Suche nicht")
	var many := Progress.UPGRADES.size() + 1
	for letter in "meise":
		_type(letter)
		var hits := page.tree._hits.size()
		check(hits > 0 and hits <= many, "„%s“: %d Treffer" % [page.field.text, hits])
		many = maxi(hits, 5)
		for id: StringName in Progress.UPGRADES:
			check((page.tree._knots[id].modulate.a == 1.0) == (id in page.tree._hits), "%s leuchtet falsch" % id)
	check(page.tree._hits.all(func(id: StringName) -> bool: return Progress.UPGRADES[id].area == &"ameise"), "„meise“ findet %s" % [page.tree._hits])
	await _frames(40)
	for id: StringName in page.tree._hits:
		check(page.tree.get_global_rect().has_point(page.tree._knots[id].get_global_transform() * SkillTree.Knot.middle()), "%s liegt außerhalb" % id)
	# Das erste Enter wählt den Treffer, erst das zweite kauft.
	var id := shop.chosen()
	_tap(KEY_ENTER)
	check(page.field.text == "" and shop.chosen() == id and _game.progress.owned == owned, "Enter wählt den Treffer nicht")
	_tap(KEY_ENTER)
	check(_game.progress.count(id) == 1, "Das zweite Enter kauft nicht")
	_type("x")
	_tap(KEY_BACKSPACE)
	check(page.field.text == "" and page.tree.shows_all(), "Rücktaste leert nicht")
	_tap(KEY_ESCAPE)
	check(not shop.is_open, "Esc schließt nicht")
	for each: Array in [["amiese", &"ameise"], ["forklift", &"stapler"], ["pallet jack", &"ameise"], ["Fahrad", &"mobil"], ["schnell bt", &"bt"], ["GESCHÄFT", &"geschaeft"]]:
		var hits := SkillSearch.find(each[0], Balance.AREAS, Progress.UPGRADES)
		check(not hits.is_empty() and Progress.UPGRADES[hits[0]].area == each[1], "„%s“ findet %s" % [each[0], hits])
	check(SkillSearch.find("zzz", Balance.AREAS, Progress.UPGRADES).is_empty(), "Unsinn findet etwas")


func _type(letter: String) -> void:
	var event := InputEventKey.new()
	event.keycode = OS.find_keycode_from_string(letter.to_upper()) if letter != " " else KEY_SPACE
	event.physical_keycode = event.keycode
	event.unicode = letter.unicode_at(0)
	for pressed: bool in [true, false]:
		var each := event.duplicate() as InputEventKey
		each.pressed = pressed
		Input.parse_input_event(each)
		Input.flush_buffered_events()


func test_hud_shop_works_with_keys() -> void:
	await _start()
	var hud: Hud = _game.find_children("*", "Hud", true, false)[0]
	_tap(KEY_TAB)
	await physics_frames(90)
	_game.money = 100000000
	_game.progress.level = 50
	hud.toggle_shop()
	await physics_frames(5)
	var focus := _player.rig.plan_focus
	var yaw := _player.rig.plan_yaw
	var first := hud._shop.chosen()
	# Jede Karte ist mit den Tasten zu erreichen.
	var seen := {first: true}
	var queue: Array[StringName] = [first]
	while not queue.is_empty():
		var from: StringName = queue.pop_back()
		for key: Key in [KEY_UP, KEY_LEFT, KEY_DOWN, KEY_RIGHT]:
			hud._shop.choose(from)
			_tap(key)
			await physics_frames(1)
			var now := hud._shop.chosen()
			if not seen.has(now):
				seen[now] = true
				queue.append(now)
	check(seen.size() == Progress.UPGRADES.size(), "nur %d Ausbauten mit Tasten erreichbar" % seen.size())
	_game.progress.add(&"vertraege")
	var id := &"auftraege"
	hud._shop.choose(id)
	var before := _game.progress.count(id)
	_tap(KEY_ENTER)
	await physics_frames(40)
	check(_game.progress.count(id) == before + 1, "Enter kauft %d statt einmal" % (_game.progress.count(id) - before))
	_key(KEY_ENTER, true)
	await physics_frames(100)
	_key(KEY_ENTER, false)
	await physics_frames(2)
	var held := _game.progress.count(id)
	check(held >= before + 4 or _game.progress.is_maxed(id), "Halten kauft nur %d" % (held - before - 1))
	await physics_frames(40)
	check(_game.progress.count(id) == held, "Kauft nach dem Loslassen weiter")
	check(_player.rig.plan_focus.is_equal_approx(focus) and is_equal_approx(_player.rig.plan_yaw, yaw), "Karte bewegt sich hinter dem Laden")
	# Dasselbe mit der Maus: kurz klicken kauft einmal, halten mehrmals, Loslassen kauft nichts dazu.
	id = &"vertraege" if Progress.UPGRADES.has(&"vertraege") else Progress.UPGRADES.keys()[0]
	var button: Button = hud._shop.skills()._price
	hud._shop.choose(id)
	before = _game.progress.count(id)
	_click_at(button, true)
	await physics_frames(3)
	_click_at(button, false)
	await physics_frames(3)
	check(_game.progress.count(id) == before + 1, "Klick kauft %d statt einmal" % (_game.progress.count(id) - before))
	_click_at(button, true)
	await physics_frames(100)
	held = _game.progress.count(id)
	_click_at(button, false)
	await physics_frames(40)
	check(held >= before + 4, "Halten mit der Maus kauft nur %d" % (held - before - 1))
	check(_game.progress.count(id) == held, "Loslassen kauft noch einmal")
	hud.toggle_shop()


func test_hud_shop_marks_the_best_buy() -> void:
	await _start()
	var hud: Hud = _game.get_node("Hud")
	var progress := _game.progress
	progress.level = 12
	progress.owned = {&"personal": 2, &"vertraege": 3, &"tor": 1}
	var owned := progress.owned.duplicate()
	# Die Schätzung ist der echte Unterschied im Verdienst und verändert nichts.
	var before := progress.idle_income()
	var gain := progress.gain(&"personal", 0.0)
	check(progress.owned == owned, "Schätzen verändert den Besitz")
	progress.add(&"personal")
	check(absf(progress.idle_income() - before - gain) < 0.001, "Personal: %.2f statt %.2f €/s" % [gain, progress.idle_income() - before])
	progress.owned = owned
	check(progress.gain(&"schuhe", 5.0) == 0.0, "Schuhe behaupten einen Verdienst")
	check(progress.gain(&"vertraege", 50.0) > progress.gain(&"vertraege", 0.0), "eigene Arbeit zählt nicht mit")
	check(progress.gain(&"einkauf", 5.0) > 0.0, "Mengenrabatt ohne Gewinn")
	for money: int in [100000, 0]:
		_game.money = money
		_game.report = Report.new()
		hud.toggle_shop()
		await _frames(20)
		var best: StringName = hud._shop._best
		check(best != &"" and hud._shop.chosen() == best, "Der beste Kauf ist nicht angewählt: %s" % best)
		var page := hud._shop.skills()
		var marked := 0
		for id: StringName in Progress.UPGRADES:
			marked += int(page.tree._knots[id].best)
			hud._shop.choose(id)
			var payback := progress.payback(id, 0.0)
			if progress.is_unlocked(id) and not progress.is_maxed(id):
				check((page._worth.text != "") == is_finite(payback), "%s: \"%s\"" % [id, page._worth.text])
				check(payback >= progress.payback(best, 0.0), "%s lohnt sich eher als %s" % [id, best])
			else:
				check(page._worth.text == "", "%s zeigt eine Zeit" % id)
		check(marked == 1, "%d Ausbauten als beste markiert" % marked)
		await _frames(3)
		check_fits(hud._shop)
		hud.toggle_shop()
		await _frames(5)
	# Leute und Aufträge brauchen einander: Einzeln wertlos, zusammen lohnend, und die Karte sagt es.
	progress.owned = {&"vertraege": 1, &"personal": 3, &"tor": 1}
	check(progress.gain(&"personal", 0.0) < 0.001, "drei Leute haben noch Luft")
	check(progress.partner(&"personal", 0.0) == &"auftraege" and is_finite(progress.payback(&"personal", 0.0)), "Personal ohne Partner")
	check(progress.owned == {&"vertraege": 1, &"personal": 3, &"tor": 1}, "Rechnen verändert den Besitz")
	hud.toggle_shop()
	await _frames(20)
	hud._shop.choose(&"personal")
	check(hud._shop.skills()._worth.text.begins_with("+ Kunden: "), "Personal: %s" % hud._shop.skills()._worth.text)
	await _frames(3)
	check_fits(hud._shop)
	hud.toggle_shop()
	await _frames(5)
	# Ohne Verdienst und ohne Zugang zum Personal gibt es nichts zu empfehlen.
	progress.owned = {}
	progress.level = 2
	hud.toggle_shop()
	await _frames(5)
	check(hud._shop._best == &"", "Empfehlung ohne Grundlage: %s" % hud._shop._best)


func test_hud_shop_shows_what_a_purchase_earns() -> void:
	await _start()
	var shop: Shop = _game.get_node("Hud")._shop
	_game.progress.level = 9
	_game.progress.owned = {&"personal": 1}
	_game.money = 1000000
	_tap(KEY_U)
	await _frames(30)
	check(shop._rate.text == Ui.rate(_game.progress.idle_income()), "Einkommen fehlt: %s" % shop._rate.text)
	var tree := shop.skills().tree
	var gains := func() -> Array: return tree.get_children().filter(func(part: Node) -> bool: return part is Label).map(func(label: Label) -> String: return label.text)
	var before := _game.progress.idle_income()
	shop.choose(&"vertraege")
	await _frames(2)
	var place := shop.skills()._price.get_global_rect()
	shop._buy(&"vertraege")
	check(gains.call() == [Ui.rate(_game.progress.idle_income() - before)], "Zuwachs fehlt: %s" % [gains.call()])
	await _frames(3)
	check(tree._pulse.has(&"vertraege"), "Kein Licht auf der Linie")
	await _frames(30)
	check(shop._rate.text == Ui.rate(_game.progress.idle_income()), "Einkommen bleibt alt: %s" % shop._rate.text)
	check_fits(shop)
	await get_tree().create_timer(1.2).timeout
	shop._buy(&"schuhe")
	check(gains.call().is_empty(), "Schuhe versprechen Einkommen: %s" % [gains.call()])
	await get_tree().create_timer(1.0).timeout
	check(tree._pulse.is_empty() and tree._knots[&"vertraege"].scale == Vector2.ONE, "Die Rückmeldung bleibt stehen")
	check(shop.skills()._price.get_global_rect().is_equal_approx(place), "Der Knopf wandert")


func test_hud_shop_opens_buys_and_closes() -> void:
	await _start()
	var hud: Hud = _game.get_node("Hud")
	_game.progress.level = 2
	_game.progress.owned = {&"tragen": 3}
	_game.money = 300
	_tap(KEY_U)
	await _frames(30)
	check(hud._shop.is_open and hud._shop.is_visible_in_tree(), "U öffnet den Laden nicht")
	check(_player.in_menu and not _player.has_control(), "Im Laden läuft die Figur weiter")
	check_fits(hud._shop)
	var page := hud._shop.skills()
	var place := page._price.get_global_rect()
	check(page.tree._knots.size() == Progress.UPGRADES.size(), "Im Laden fehlen Ausbauten")
	for expected: Array in [[&"vertraege", SkillTree.Knot.State.OPEN], [&"auftraege", SkillTree.Knot.State.LOCKED],
			[&"schuhe", SkillTree.Knot.State.OPEN], [&"tragen", SkillTree.Knot.State.MAXED], [&"personal", SkillTree.Knot.State.LOCKED]]:
		check(page.tree.state_of(expected[0]) == expected[1], "%s: Zustand %d" % [expected[0], page.tree.state_of(expected[0])])
	hud._shop.choose(&"personal")
	check("Ab Lagerstufe 3" in texts_of(page), "gesperrt ohne Stufe: %s" % texts_of(page))
	hud._shop.choose(&"auftraege")
	check("Bessere Verträge 1" in texts_of(page), "Was fehlt, steht nicht da: %s" % texts_of(page))
	hud._shop.choose(&"vertraege")
	check("+12 % Erlös" in texts_of(page), "Wirkung fehlt: %s" % texts_of(page))
	page._price.pressed.emit()
	check(_game.progress.count(&"vertraege") == 1 and _game.money == 80, "Kauf klappt nicht")
	check("+12 % → +25 % Erlös" in texts_of(page) and page.tree._knots[&"vertraege"].count == 1, "Der Kauf zeigt sich nicht sofort")
	check(page.tree.state_of(&"vertraege") == SkillTree.Knot.State.DEAR and page.tree.state_of(&"auftraege") == SkillTree.Knot.State.DEAR, "nach dem Kauf noch bezahlbar")
	hud._shop._buy(&"auftraege")
	check(_game.progress.count(&"auftraege") == 0, "zu teurer Ausbau gekauft")
	check(hud._notices.toasts().size() == 1, "kein Hinweis, dass das Geld fehlt")
	await _frames(40)
	check(page._price.get_global_rect().is_equal_approx(place), "Preisknopf hat sich bewegt: %s -> %s" % [place, page._price.get_global_rect()])
	check_fits(hud._shop)
	_tap(KEY_ESCAPE)
	await _frames(3)
	check(not hud._shop.is_open and not hud._shop.visible and not _player.in_menu, "Esc schließt den Laden nicht")
	_tap(KEY_TAB)
	await _frames(3)
	hud._status._shop.pressed.emit()
	check(hud._shop.is_open, "Knopf öffnet den Laden in der Planung nicht")
	hud._shop._show_page(1)
	_tap(KEY_U)
	await _frames(3)
	check(not hud._shop.is_open, "U schließt den Laden nicht")


func test_plan_names_keys_only_with_a_tool() -> void:
	await _start(true)
	var hud: Hud = _game.get_node("Hud")
	var bar := hud._plan
	while _game.orders.size() < 7:
		_game.orders.append(Order.random(_game.orders.size() + 1, _game.rng))
	_player.rig.toggle_plan()
	await _frames(100)
	var place := bar.get_global_rect()
	check(not bar.strip.visible, "Umschauen zeigt: %s" % texts_of(bar.strip))
	check(not bar.strip.get_global_rect().intersects(place) and get_viewport().get_visible_rect().encloses(bar.strip.get_global_rect()), "Streifen liegt falsch: %s" % bar.strip.get_global_rect())
	check(not bar.strip.get_global_rect().intersects(hud._status.get_global_rect()) and not bar.strip.get_global_rect().intersects(hud._orders.get_global_rect()), "Streifen verdeckt Karten")
	check(hud._orders.cards().size() == 4 and "weitere" in texts_of(hud._orders), "Auftragsliste: %s" % texts_of(hud._orders))
	_tap(KEY_F1)
	await _frames(15)
	check(not bar.strip.visible and bar.in_order()[0]._cap.visible, "F1 zeigt keine Ziffern oder bringt die Tastenzeile zurück")
	# Vor dem ersten Auftrag bringt F1 weitere Kacheln: Die Leiste wächst nach beiden Seiten, bleibt aber auf ihrer Höhe.
	var wide := bar.get_global_rect()
	check(wide.position.y == place.position.y and wide.size.y == place.size.y and is_equal_approx(wide.get_center().x, place.get_center().x), "Leiste verrutscht: %s statt %s" % [wide, place])
	check_fits(bar)
	_tap(KEY_F1)
	await _frames(15)
	_game.progress.goal = 1
	await _frames(15)
	place = bar.get_global_rect()
	_tap(KEY_F1)
	await _frames(15)
	check(bar.get_global_rect() == place, "Leiste verrutscht: %s statt %s" % [bar.get_global_rect(), place])
	_tap(KEY_F1)
	await _frames(15)
	check(not bar.in_order()[0]._cap.visible, "Ziffern bleiben stehen")
	(_game.get_node("Planner") as Planner).select(&"regal")
	await _frames(3)
	check(bar._work.visible and "Weglegen" in texts_of(bar._work), "Mit Werkzeug: %s" % texts_of(bar.strip))
	check_fits(bar)


func test_hud_upgrade_card_shows_only_what_changes() -> void:
	for each: Array in [["", "+7 % Gehtempo", "+7 % Gehtempo"], ["+7 % Gehtempo", "+14 % Gehtempo", "+7 % → +14 % Gehtempo"],
			["1 eingestellt", "2 eingestellt", "1 → 2 eingestellt"], ["+3,1 €/s von allein", "+6 €/s von allein", "+3,1 €/s → +6 €/s von allein"],
			["5 Aufträge, alle 38 s", "6 Aufträge, alle 32 s", "6 Aufträge, alle 32 s"], ["Ohne Dach", "Mit Dach und Tor", "Mit Dach und Tor"]]:
		check(SkillPage.change(each[0], each[1]) == each[2], "%s statt %s" % [SkillPage.change(each[0], each[1]), each[2]])
	# Was auch immer ein Ausbau bringt, die Zeile muss auf die Karte passen.
	await _start()
	var progress := _game.progress
	progress.level = 60
	progress.stars = 40
	_game.money = 999999999
	var hud: Hud = _game.get_node("Hud")
	for part: float in [0.0, 0.5, 0.99, 1.0]:
		for id: StringName in Progress.UPGRADES:
			progress.owned[id] = int(Progress.UPGRADES[id].max * part)
		hud.toggle_shop()
		await _frames(3)
		check_fits(hud._shop)
		hud.toggle_shop()


func test_hud_steps_back_for_the_skilled() -> void:
	await _start()
	var hud: Hud = _game.get_node("Hud")
	var status := hud._status
	_game.progress.goal = 5
	_game.money = 999999999
	status.set_money(_game.money)
	hud.set_process(false)
	var rest := func() -> void:
		status.fade(true, Rest.AFTER)
		status.fade(true, 1.0)
	_game.progress.level = Rest.LEVEL - 1
	status.refresh(3)
	rest.call()
	check(status._money_card.modulate.a == 1.0 and status._shop.modulate.a == 1.0, "Neulingen fehlt etwas")
	_game.progress.level = Rest.LEVEL
	status.refresh(3)
	rest.call()
	check(status._money_card.modulate.a == Rest.MONEY and status._shop.modulate.a == Rest.SHOP, "Nichts tritt zurück")
	# Von allein hereinkommendes Geld weckt nichts, eigenes und ausgegebenes schon.
	status.tick(0.01, _game.money + 100)
	status.pop_money()
	status.fade(true, 1.0)
	check(status._money_card.modulate.a == Rest.MONEY, "Fremdes Geld weckt das Konto")
	status.tick(0.01, _game.money - 5000)
	status.fade(true, 1.0)
	check(status._money_card.modulate.a == 1.0, "Beim Ausgeben fehlt das Konto")
	status.set_money(_game.money)
	status.tick(0.01, _game.money)
	rest.call()
	hud._on_paid(50, Vector3.ZERO, true)
	status.fade(true, 1.0)
	check(status._money_card.modulate.a == 1.0, "Eigener Lohn fliegt ins Leere")
	status.refresh(4)
	status.fade(true, 1.0)
	check(status._shop.modulate.a == 1.0, "Neues Angebot bleibt verborgen")
	rest.call()
	status.fade(false, 1.0)
	check(status._shop.modulate.a == 1.0 and status._money_card.modulate.a == 1.0, "Planung ohne Karten")
	var gauge := hud._gauge
	var jack: Vehicle = get_tree().get_nodes_in_group("vehicles").filter(func(v: Vehicle) -> bool: return v.fork_max <= 1.0).front()
	gauge.show_vehicle(jack, _game.progress)
	for i in 2:
		gauge.rest(true, Rest.AFTER)
	check(gauge.modulate.a == Rest.SPEED, "Tempo steht im Stehen da")
	jack.speed = 2.0
	gauge.show_vehicle(jack, _game.progress)
	gauge.rest(true, 1.0)
	check(gauge.modulate.a == 1.0, "Tempo fehlt beim Fahren")


func test_hud_calms_down_while_playing() -> void:
	await _start()
	var hud: Hud = _game.get_node("Hud")
	var status := hud._status
	var cards: Array = [status._goal_card, status._shop]
	var alphas := func() -> Array: return cards.map(func(card: Control) -> float: return card.modulate.a)
	# Zu wenig für jeden Ausbau: Sonst bleibt der Hinweis auf den Laden stehen.
	_game.money = 20
	_game.progress.goal = 5
	_player.rig.zoom_target = 0.0
	await _frames(60)
	check(_player.rig.is_first_person(), "nicht in der Ich-Ansicht")
	var spots := cards.map(func(card: Control) -> Vector2: return card.global_position)
	status.fade(true, Rest.AFTER)
	status.fade(true, 1.0)
	check(alphas.call() == [0.0, 0.0], "Karten bleiben stehen: %s" % [alphas.call()])
	check(status._money.is_visible_in_tree() and status._badge.is_visible_in_tree(), "Geld oder Stufe fehlt")
	check(cards.map(func(card: Control) -> Vector2: return card.global_position) == spots, "Karten verrutschen")
	# Wer etwas leistet, sieht nur die Karte, die es betrifft.
	status.refresh(2)
	status.fade(true, Rest.AFTER * 2.0)
	status.fade(true, 1.0)
	check(status._shop.modulate.a == 1.0 and status._goal_card.modulate.a == 0.0 and status._offers.text == "2", "Angebote nicht zu sehen: %s" % [alphas.call()])
	status.refresh(0)
	_tap(KEY_F1)
	status.fade(true, 0.5)
	check(alphas.call() == [1.0, 1.0], "F1 holt die Karten nicht zurück: %s" % [alphas.call()])
	status.fade(true, Rest.AFTER)
	status.fade(true, 1.0)
	_player.rig.zoom_target = CameraRig.THIRD
	await _frames(60)
	check(not _player.rig.is_first_person() and alphas.call() == [0.0, 0.0], "dritte Person unruhig: %s" % [alphas.call()])
	_player.rig.zoom_target = CameraRig.PLAN
	await _frames(60)
	check(alphas.call() == [1.0, 1.0], "Planung ohne Karten: %s" % [alphas.call()])
	# Der erste Auftrag bleibt für Neue immer sichtbar.
	_game.progress.goal = 0
	status.fade(true, Rest.AFTER * 2.0)
	status.fade(true, 1.0)
	check(status._goal_card.modulate.a == 1.0, "Neue sehen ihr Ziel nicht")
	status.refresh(2)
	status.fade(true, Rest.AFTER * 2.0)
	status.fade(true, 1.0)
	check(status._shop.modulate.a == 0.0, "Der Laden lenkt vom ersten Auftrag ab")
	_game.money = 999999999
	hud._status.set_money(_game.money)
	await _frames(3)
	check_fits(status)


func test_hud_move_asks_before_it_happens() -> void:
	await _start()
	var hud: Hud = _game.get_node("Hud")
	var progress := _game.progress
	hud.toggle_shop()
	await _frames(20)
	var card := hud._shop.move_card()
	check(not card.is_visible_in_tree(), "Der Umzug steht schon am ersten Tag im Laden")
	hud.toggle_shop()
	progress.level = Shop.MOVE_FROM
	hud.toggle_shop()
	hud._shop.skills()._star.pressed.emit()
	await _frames(20)
	check(card.state() == MoveCard.State.LOCKED and "Ab Lagerstufe %d" % Progress.MOVE_LEVEL in texts_of(card),
			"Umzug nicht gesperrt: %s" % texts_of(card))
	progress.level = Progress.MOVE_LEVEL
	await _frames(12)
	check(card.state() == MoveCard.State.EARLY and "Mehr Umsatz nötig" in texts_of(card), "Umzug ohne Umsatz: %s" % texts_of(card))
	progress.stars = 1
	progress.star_earned = Balance.STAR_PRICE
	progress.site_earned = roundi(Balance.STAR_PRICE * 26.0)
	await _frames(12)
	check(card.state() == MoveCard.State.READY and "jetzt 2 Sterne" in texts_of(card) and Ui.euro(roundi(37 * Balance.STAR_PRICE)) in texts_of(card), "Umzug nicht angeboten: %s" % texts_of(card))
	check(Site.title(1) in texts_of(card), "Umzug nennt das Ziel nicht")
	check_fits(hud._shop)
	var window := hud._shop._window.get_global_rect()
	card._go.pressed.emit()
	await _frames(4)
	var confirm := hud._shop.confirm()
	check(confirm.is_visible_in_tree() and progress.site == 0, "Umzug ohne Rückfrage")
	check("Kommt mit: ein Kommissionierer, das Express-Tor, der Einkäufer" in texts_of(confirm) and "Ab 5 Sternen" in texts_of(confirm),
			"Rückfrage nennt das Gepäck nicht: %s" % texts_of(confirm))
	var text := texts_of(confirm)
	for word: String in ["Geld", "Ausbauten", "Lagerstufe", "Lagerplätze", "Sterne: 1, dazu 2 neue", "Ziele", Site.title(1), "Abbrechen"]:
		check(word in text, "Rückfrage nennt „%s“ nicht: %s" % [word, text])
	check_fits(hud._shop)
	check(hud._shop._window.get_global_rect().is_equal_approx(window), "Fenster springt bei der Rückfrage")
	_tap(KEY_ESCAPE)
	await _frames(4)
	check(hud._shop.is_open and not confirm.visible and progress.site == 0, "Esc bricht die Rückfrage nicht ab")
	card._go.pressed.emit()
	await _frames(2)
	confirm.confirmed.emit()
	check(progress.site == 1 and progress.stars == 3, "Umzug findet nicht statt")
	check(not hud._shop.is_open, "Laden bleibt nach dem Umzug offen")
	await _frames(12)
	check(hud._status._stars.is_visible_in_tree() and hud._status._stars.text == "3", "Sterne fehlen neben der Stufe")
	check_fits(hud._status)


func test_camera_glides_down_at_the_new_site() -> void:
	_game = load("res://scenes/main.tscn").instantiate()
	_game._saved = {"progress": {"site": 1, "stars": 1}}
	add_child(_game)
	_player = _game.player
	var rig := _player.rig
	await _frames(20)
	check(rig.zoom == CameraRig.AERIAL and not rig.is_plan() and rig.global_position.y > 60.0, "Kein Luftbild bei der Ankunft: %s" % rig.global_position)
	var hud: Hud = _game.get_node("Hud")
	check(not hud._waypoint.visible, "Wegweiser im Luftbild")
	var last := rig.zoom
	var frames := 0
	while rig.zoom > 0.0 and frames < 900:
		await _frames(1)
		frames += 1
		check(rig.zoom <= last, "Kamera steigt wieder")
		last = rig.zoom
	check(frames > 150 and frames < 420, "Flug dauert %d Bilder" % frames)
	check(rig.is_first_person() and rig.global_position.distance_to(_player.global_position) < 2.5, "Kamera nicht bei der Figur")
	# Wer losläuft, will nicht zusehen.
	rig.arrive()
	_send_keys([KEY_W], true)
	await physics_frames(4)
	await _frames(2)
	check(not rig.is_arriving(), "Steuern kürzt den Flug nicht ab")
	await _frames(110)
	_send_keys([KEY_W], false)
	check(rig.zoom < CameraRig.THIRD_FAR, "Kamera noch oben: %.2f" % rig.zoom)
	# Beim gewöhnlichen Start bleibt die Kamera, wo sie ist.
	_game.queue_free()
	await _frames(3)
	await _start()
	check(_player.rig.zoom < CameraRig.THIRD_FAR, "Flug auch ohne Umzug")


func test_hud_greets_at_the_new_site() -> void:
	_game = load("res://scenes/main.tscn").instantiate()
	_game._saved = {"progress": {"site": 1, "stars": 3}}
	add_child(_game)
	await _frames(10)
	var banner := (_game.get_node("Hud") as Hud)._notices.banner()
	check(banner != null, "Keine Begrüßung am neuen Standort")
	if banner:
		var text := texts_of(banner)
		check(Site.title(1) in text and "+75 % Erlös" in text and "Mitgebracht" in text, "Begrüßung sagt: %s" % text)
		check_fits(banner)


func test_hud_move_works_with_keys() -> void:
	await _start()
	var hud: Hud = _game.get_node("Hud")
	var progress := _game.progress
	progress.level = Progress.MOVE_LEVEL
	progress.stars = 1
	hud.toggle_shop()
	await _frames(20)
	var shop := hud._shop
	var card := shop.move_card()
	for i in 8:
		_tap(KEY_DOWN)
	check(card.chosen and card.is_visible_in_tree() and not shop.skills()._detail.visible, "Nach unten kommt man nicht zum Umzug")
	_tap(KEY_ENTER)
	check(not shop.confirm().visible, "Umzug ohne Umsatz angeboten")
	_tap(KEY_UP)
	check(not card.chosen and not card.visible and shop.skills()._detail.visible, "Zurück zu den Ausbauten geht nicht")
	progress.site_earned = roundi(Balance.STAR_PRICE)
	await _frames(12)
	_tap(KEY_DOWN)
	await _frames(2)
	var money := _game.money
	_tap(KEY_ENTER)
	await _frames(2)
	check(shop.confirm().visible and _game.money == money, "Enter öffnet die Rückfrage nicht")
	check_fits(shop)
	_tap(KEY_E)
	await _frames(2)
	check(not shop.confirm().visible and progress.site == 0, "Zweimal bestätigen zieht schon um")
	_tap(KEY_ENTER)
	_tap(KEY_D)
	_tap(KEY_A)
	_tap(KEY_D)
	_tap(KEY_ENTER)
	check(progress.site == 1 and not shop.is_open, "Umzug mit Tasten klappt nicht")


func test_hud_move_works_with_the_gamepad() -> void:
	await _start()
	var hud: Hud = _game.get_node("Hud")
	_game.progress.level = Progress.MOVE_LEVEL
	_game.progress.site_earned = roundi(Balance.STAR_PRICE)
	hud.toggle_shop()
	await _frames(20)
	for i in 8:
		_press_pad(JOY_BUTTON_DPAD_DOWN)
	_press_pad(JOY_BUTTON_A)
	await _frames(2)
	check(hud._shop.confirm().visible, "A öffnet die Rückfrage nicht")
	_press_pad(JOY_BUTTON_DPAD_RIGHT)
	_press_pad(JOY_BUTTON_X)
	check(_game.progress.site == 1, "Umzug mit dem Gamepad klappt nicht")


func _press_pad(button: JoyButton) -> void:
	_pad(button, true)
	_pad(button, false)


func test_hud_holding_b_buys_the_best_upgrade() -> void:
	await _start()
	var hud: Hud = _game.get_node("Hud")
	var quick: QuickBuy = hud.find_children("*", "QuickBuy", true, false)[0]
	_game.progress.goal = 3
	_game.money = 20
	await _frames(80)
	check(quick.visible and not quick.affordable(), "Ohne Geld fehlt das Sparziel")
	var had := _game.progress.owned.hash()
	await _hold([KEY_B], 60)
	check(_game.progress.owned.hash() == had and _game.money >= 0, "Ohne Geld gekauft")
	_game.money = _game.progress.price(quick.id) + 5
	await _frames(20)
	var id := quick.id
	await _hold([KEY_B], 8)
	await _frames(10)
	check(_game.progress.count(id) == 0, "Antippen kauft schon")
	await _hold([KEY_B], 45)
	check(_game.progress.count(id) == 1, "Halten kauft %s nicht" % id)
	check(_game.money < 200, "Nicht bezahlt: %d" % _game.money)
	# Weiter halten kauft weiter, auch von oben.
	_player.rig.toggle_plan()
	await _frames(150)
	_game.money = 5000
	var before := _bought()
	await _hold([KEY_B], 110)
	check(_bought() >= before + 3, "In der Planung kauft Halten nur %d" % (_bought() - before))
	check(_game.money >= 0, "Konto im Minus")
	# Im offenen Laden gehört die Taste nicht dem Schnellkauf.
	_player.rig.toggle_plan()
	await _frames(150)
	_game.money = 5000
	hud.toggle_shop()
	before = _bought()
	await _hold([KEY_B], 60)
	check(_bought() == before, "Schnellkauf hinter dem offenen Laden")
	hud.toggle_shop()
	await _frames(5)
	_pad(JOY_BUTTON_DPAD_DOWN, true)
	await _frames(45)
	_pad(JOY_BUTTON_DPAD_DOWN, false)
	check(_bought() > before, "Steuerkreuz nach unten kauft nicht")
	for key: StringName in Progress.UPGRADES:
		_game.progress.owned[key] = Progress.UPGRADES[key].max
	await _frames(20)
	check(not quick.visible, "Alles ausgebaut und trotzdem ein Angebot")


func _bought() -> int:
	return _game.progress.owned.values().reduce(func(sum: int, n: int) -> int: return sum + n, 0)


func test_plan_number_keys_press_the_tiles() -> void:
	await _start(true)
	# Alle Kacheln gibt es ab dem zweiten Auftrag.
	_game.progress.goal = 1
	var hud: Hud = _game.get_node("Hud")
	var bar: PlanBar = get_tree().get_first_node_in_group("plan_bar")
	var planner: Planner = _game.get_node("Planner")
	_game.money = 20000
	_tap(KEY_1)
	check(planner.tool == &"", "Die 1 baut auch außerhalb der Planung")
	_player.rig.toggle_plan()
	await _frames(150)
	var row := bar.in_order()
	check(row.size() == bar.tiles().size(), "Nicht jede Kachel hat ihren Platz in der Reihe")
	for i in row.size() - 1:
		var one: Rect2 = row[i].get_global_rect()
		var next: Rect2 = row[i + 1].get_global_rect()
		check(one.end.x <= next.position.x or (one.position.x == next.position.x and one.end.y <= next.position.y), "Kachel %d steht weder links von noch über der nächsten" % i)
	_tap(KEY_1)
	check(planner.tool == &"regal", "Die 1 nimmt kein Regal in die Hand")
	_tap(KEY_1)
	check(planner.tool == &"", "Noch einmal legt es nicht weg")
	_tap(KEY_2)
	check(planner.tool == &"abriss", "Die 2 reißt nicht ab")
	_tap(KEY_2)
	var before := _game.money
	_tap(KEY_0)
	check(_game.money < before, "Die 0 bestellt nichts")
	before = _game.money
	hud.toggle_shop()
	await _frames(5)
	_tap(KEY_1)
	_tap(KEY_0)
	check(planner.tool == &"" and _game.money == before, "Ziffern wirken hinter dem offenen Laden")
	hud.toggle_shop()


func test_hud_big_numbers_fit() -> void:
	await _start()
	var hud: Hud = _game.get_node("Hud")
	var progress := _game.progress
	_game.money = 999999999
	progress.level = 30
	progress.xp = 1
	progress.owned = {&"vertraege": 29, &"personal": 8, &"schulung": 12, &"auftraege": 10, &"einkauf": 10}
	progress.goal = Progress.GOALS.size() - 1
	progress.stats[&"earned"] = 999999
	progress.streak = Progress.MAX_STREAK
	progress.streak_left = Balance.STREAK_TIME
	progress.stars = 99
	progress.site_earned = 2000000000
	while _game.orders.size() < progress.max_orders():
		_game.orders.append(Order.random(_game.orders.size() + 1, _game.rng))
	for order: Order in _game.orders:
		order.reward = 9999999
		order.work = 0.3
	hud._status.set_money(_game.money)
	_tap(KEY_TAB)
	check(Ui.euro(999999999) == "999 Mio. €" and Ui.euro(1250000) == "1,25 Mio. €" and Ui.euro(12500000) == "12,50 Mio. €"
			and Ui.euro(999999) == "999.999 €" and Ui.euro(2000000000) == "2,00 Mrd. €", "Beträge falsch gekürzt: %s" % Ui.euro(1250000))
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(2560, 1440), Vector2i(1920, 1200), Vector2i(2560, 1080)]:
		get_window().size = size
		await _frames(12)
		var screen := hud._status.get_viewport_rect()
		check(is_equal_approx(hud._status.size.x, StatusColumn.WIDTH), "Geldspalte wächst auf %d bei %s" % [hud._status.size.x, size])
		check("999 Mio. €" in texts_of(hud._status), "Kontostand fehlt: %s" % texts_of(hud._status))
		var parts: Array[Control] = [hud._status, hud._orders, hud._plan]
		for i in parts.size():
			check_fits(parts[i])
			check(screen.encloses(parts[i].get_global_rect()), "%s ragt bei %s aus dem Bild" % [parts[i], size])
			for other in parts.slice(i + 1):
				check(not parts[i].get_global_rect().intersects(other.get_global_rect()), "%s überdeckt %s bei %s" % [parts[i], other, size])
		hud.toggle_shop()
		await _frames(20)
		check_fits(hud._shop)
		check(screen.encloses(hud._shop._window.get_global_rect()), "Laden ragt bei %s aus dem Bild" % size)
		hud.toggle_shop()
	get_window().size = Vector2i(1280, 720)
	await _frames(2)


func test_hud_plan_bar_marks_what_is_too_expensive() -> void:
	await _start(true)
	# Als Nächstes käme Gang 2.
	_game.progress.level = 20
	_game.progress.goal = 1
	_game.progress.owned.merge({&"gang": 1, &"obst": 1}, true)
	var hud: Hud = _game.get_node("Hud")
	_tap(KEY_TAB)
	# Bis alle Kacheln an ihrem Platz sind.
	await _frames(120)
	_game.money = Rack.PRICE + 50
	await _frames(12)
	var planner: Planner = _game.get_node("Planner")
	var lift: PlanBar.Tile = hud._plan._tools[&"stapler"]
	var rack: PlanBar.Tile = hud._plan._tools[&"regal"]
	check(lift._dear and not rack._dear, "zu teuer falsch markiert")
	var before := lift.get_global_rect()
	lift.pressed.emit()
	await _frames(3)
	check(planner.tool == &"stapler" and lift.button_pressed, "zu teures Werkzeug lässt sich nicht wählen")
	hud._plan._hall.pressed.emit()
	check(hud._notices.toasts().size() == 1 and _game.money == Rack.PRICE + 50, "kein Hinweis beim zu teuren Anbau: %d €, %s" % [_game.money, hud._notices.toasts().map(func(toast: Control) -> String: return texts_of(toast))])
	_game.money = 100000
	await _frames(12)
	check(not lift._dear, "bleibt als zu teuer markiert")
	check(lift.get_global_rect().is_equal_approx(before), "Knopf hat sich bewegt: %s, vorher %s" % [lift.get_global_rect(), before])
	check_fits(hud._plan)


func test_whole_truck_signals_and_shuts_its_door() -> void:
	await _start()
	var truck: Truck = get_tree().get_nodes_in_group("trucks")[2]
	check(not truck._door.visible and not truck._brakes.visible, "Am Tor muss er offen und dunkel sein")
	truck.loads = Truck.CAPACITY
	truck._wait = 2.4
	var left := false
	var right := false
	var braked := false
	var backed := false
	var open_drive := 0
	for i in 60 * 240:
		await get_tree().physics_frame
		if truck.state == Truck.State.LEAVING or truck.state == Truck.State.RETURNING:
			open_drive += int(truck._closed < 0.99)
			left = left or truck.turn_signal() == 1
			right = right or truck.turn_signal() == -1
			braked = braked or truck._brakes.visible
			check(not truck._backing.visible, "Rückfahrlicht bei Vorwärtsfahrt")
		elif truck.state == Truck.State.REVERSING:
			backed = backed or truck._backing.visible
		elif backed:
			break
	check(open_drive == 0, "Fährt %d Bilder lang mit offenem Heck" % open_drive)
	check(left and right and braked and backed, "Lichter fehlen: links %s, rechts %s, Bremse %s, rückwärts %s" % [left, right, braked, backed])
	await _frames(120)
	check(truck.is_docked() and truck._closed == 0.0 and not truck._door.visible, "Am Tor bleibt das Heck zu")
	check(not truck._brakes.visible and not truck._backing.visible and not truck._blinkers[0][0].visible, "Am Tor brennt noch Licht")


func test_delivery_rush_pays_double_by_hand() -> void:
	await _start()
	var hud: Hud = _game.get_node("Hud")
	_game._rush_timer = 0.0
	await _frames(5)
	check(_game.rush_order() == null, "Eilt schon vor dem ersten Verladen")
	_game.progress.stats[&"shipped"] = 2
	_game.progress.level = 5
	_game.progress.owned[&"personal"] = 4
	for order in _game.orders:
		order.lines = {&"aepfel": 1}
	_game._rush_timer = 0.0
	await _frames(30)
	var hurried := _game.rush_order()
	check(hurried != null, "Kein Eilauftrag")
	if hurried == null:
		return
	var single := _game.orders.filter(func(order: Order) -> bool: return order.job == null)
	check(hurried == single.back(), "Es eilt nicht der neueste einzelne Auftrag, sondern #%d" % hurried.number)
	# Beide Beträge sind für sich auf ganze Euro gerundet.
	var normal := _game.reward_for(hurried)
	check(absi(_game.reward_for(hurried, true) - 2 * normal) <= 1, "Zahlt nicht doppelt: %d statt %d" % [_game.reward_for(hurried, true), 2 * normal])
	check(_game._rush_sign.visible, "Tafel über dem Tor fehlt")
	var card := hud._orders.cards()[0]
	check(card.number == hurried.number and "EILT" in card._worker.text, "Karte steht nicht oben: %s" % card._worker.text)
	check(Order.best_for(_game.orders, null) == hurried, "Wegweiser führt nicht zum eiligen")
	await _frames(120)
	check(hurried.helper < 0, "Personal schnappt sich den Eilauftrag")
	check(_game.orders[0].helper >= 0, "Personal lässt den anderen liegen")
	check("eilt" in Report.advice(_game, {}, Vector2i(1, 4), Vector2i(1, 12)).text, "Planung nennt den Eilauftrag nicht")
	# Abgelaufen: normaler Auftrag, das Personal darf wieder.
	hurried.rush = 0.05
	await _frames(60)
	check(_game.rush_order() == null and not _game._rush_sign.visible, "Eilt nach Ablauf weiter")
	check(hurried.helper >= 0 and hurried in _game.orders, "Bleibt nach Ablauf liegen")
	# Von Hand verladen: doppelter Lohn.
	hurried.rush = 60.0
	hurried.helper = -1
	var wanted := _game.reward_for(hurried, true)
	var money := _game.money
	_game.progress.goal = Progress.GOALS.size()
	_game._settle_order(hurried, Vector3.ZERO, true)
	check(_game.money == money + wanted and _game.rush_order() == null, "Falsch bezahlt: %d statt %d" % [_game.money - money, wanted])


func test_delivery_receipt_leaves_the_sign_readable() -> void:
	await _start()
	_player.global_position = Vector3(-31, 0.1, Areas.OUTBOUND_GATES[1])
	_player.rig.toggle_plan()
	await _frames(120)
	_game.progress.goal = Progress.GOALS.size()
	var order := _game.orders[0]
	order.rush = 30.0
	for yaw: float in [0.0, PI / 2]:
		_player.rig.plan_yaw = yaw
		await _frames(60)
		var camera := _player.rig.camera
		var sign_at := camera.unproject_position(_game.marks.lane_spot(order.lane)).y
		_game.progress.streak = 3
		_game._show_receipt(_game.receipt_steps(order, 500), Hall.from_docks(Vector3(Hall.outbound_gates()[order.lane], 0, -14)))
		var lines := _game.get_children().filter(func(n: Node) -> bool: return n is Label3D and n.name.begins_with("Receipt"))
		check(lines.size() == 4, "%d Zeilen" % lines.size())
		var above := sign_at + 20.0
		for line: Label3D in lines:
			var here := camera.unproject_position(line.position).y
			check(here > above + 8.0, "Drehung %.1f: '%s' steht auf %d, darüber endet es bei %d" % [yaw, line.text, here, above])
			above = here
			line.free()


func test_delivery_clean_ride_pays_more() -> void:
	await _start()
	var jack := _vehicle("Ameise")
	_player.enter(jack)
	var order := _game.orders[0]
	order.lines = {&"aepfel": 2}
	var pallet := Pallet.create(&"aepfel", 2)
	_game.add_child(pallet)
	pallet.global_transform = Transform3D(Basis.IDENTITY, jack.load_point())
	jack.grab(pallet)
	check(jack.load_pallet == pallet, "Palette nicht auf der Gabel")
	jack.speed = 2.0
	_game._ride(jack, 4.0)
	_game._time(order, pallet)
	check(order.clean == 1.0, "Nach 8 m schon Zuschlag")
	var before := _game.reward_for(order, true)
	_game._ride(jack, 2.0)
	_game._time(order, pallet)
	check(is_equal_approx(order.clean, Progress.CLEAN_FACTOR), "Nach 12 m kein Zuschlag")
	check(absi(_game.reward_for(order, true) - roundi(before * 1.2)) <= 1, "Lohn: %d statt %d" % [_game.reward_for(order, true), roundi(before * 1.2)])
	check(_game.receipt_steps(order, 1).has("Saubere Fahrt  ×1,2"), "Fehlt in der Abrechnung")
	# Gegen die Westwand fahren
	_put(jack, Vector3(Hall.WEST + 5.0, 0, 6), PI / 2)
	_send_keys([KEY_W], true)
	for i in 300:
		await physics_frames(1)
		if pallet.jolted:
			break
	_send_keys([KEY_W], false)
	check(pallet.jolted, "Wand zählt nicht als Anstoßen, x = %.1f" % jack.global_position.x)
	_game._time(order, pallet)
	check(order.clean == 1.0, "Trotz Anstoßen Zuschlag")


func test_plan_full_rack_rows_raise_the_pay() -> void:
	await _start(true)
	var step := Planner.ROW_STEP
	# Rechnen: sieben in einer Reihe sind eine volle Gruppe, ein gedrehter Nachbar zählt mit, eine Lücke trennt.
	var places: Array[Transform3D] = []
	for i in [3, 0, 6, 1, 5, 2, 4]:
		places.append(Transform3D(Basis(Vector3.UP, PI if i == 2 else 0.0), Vector3(i * step, 0, 5)))
	places.append(Transform3D(Basis.IDENTITY, Vector3(9 * step, 0, 5)))
	places.append(Transform3D(Basis(Vector3.UP, PI / 2), Vector3(7 * step, 0, 5)))
	var sizes: Array = RackRows.rows(places).map(func(row: Array) -> int: return row.size())
	sizes.sort()
	check(sizes == [1, 1, 7], "Reihen: %s" % [sizes])
	# Im Spiel: zwei Regale stehen schon nebeneinander, zwei kommen jenseits vom Mittelweg dazu.
	_game.money = 50000
	_game.rack_rows.count()
	check(_game.progress.rows == 0, "Der erste Tag beginnt mit %d vollen Reihen" % _game.progress.rows)
	var planner: Planner = _game.get_node("Planner")
	var base := _game.progress.income_factor()
	var third := Vector3(8.45, 0, -17)
	var fourth := Vector3(5.55, 0, -17)
	for i in 2:
		_game.add_rack(Vector3(19.55 + i * 2.9, 0, -17), 0.0)
	_game.rack_rows.count()
	check(_game.rack_rows.length_with(third, 0.0) == 3, "Vorschau zählt %d" % _game.rack_rows.length_with(third, 0.0))
	check(not _game.rack_rows.visible, "Schilder sind auch zu Fuß zu sehen")
	# Nur was in der laufenden Planung gebaut ist, lässt sich zurücknehmen.
	_player.rig.toggle_plan()
	await _frames(90)
	check(_game.rack_rows.visible, "Schilder fehlen in der Planung")
	check(planner.place(&"regal", third, 0.0), "Drittes Regal passt nicht: %s" % planner.problem(&"regal", third, 0.0))
	check(planner._row_note(fourth, 0.0).contains("Reihe voll"), "Vorschau: %s" % planner._row_note(fourth, 0.0))
	check(planner.place(&"regal", fourth, 0.0), "Viertes Regal passt nicht: %s" % planner.problem(&"regal", fourth, 0.0))
	await _frames(30)
	check(_game.progress.rows == 1, "Volle Reihen: %d" % _game.progress.rows)
	check(is_equal_approx(_game.progress.income_factor(), base * (1.0 + RackRows.BONUS)), "Erlös ×%.3f statt ×%.3f" % [_game.progress.income_factor(), base * (1.0 + RackRows.BONUS)])
	check(_game.rack_rows.find_children("RowBonus*", "Label3D", true, false).size() == 1, "Schild am Boden fehlt")
	# Zurückgenommen ist der Zuschlag wieder weg.
	check(planner.undo(), "Rückgängig geht nicht")
	await _frames(60)
	check(_game.progress.rows == 0 and is_equal_approx(_game.progress.income_factor(), base), "Zuschlag bleibt nach dem Rückgängigmachen")


func test_plan_rack_rows_count_right_after_loading() -> void:
	await _start(true)
	for i in 2:
		_game.add_rack(Vector3(8.45 - i * 2.9, 0, 1), 0.0)
	var data := _game.to_save()
	var game: Game = load("res://scenes/main.tscn").instantiate()
	game._saved = data
	add_child(game)
	check(game.progress.rows == 1, "Nach dem Laden zählen %d Reihen" % game.progress.rows)
	game.free()
	await _frames(2)


func test_plan_hall_asks_before_building() -> void:
	starts_new = true
	await _start()
	starts_new = false
	_game.money = 9000
	_game.progress.goal = 1
	_player.rig.toggle_plan()
	await _frames(90)
	var bar := get_tree().get_first_node_in_group("plan_bar") as PlanBar
	var price := _game.progress.price(&"gang")
	var zone := _game.hall.next_zone()
	bar._hall.push()
	check(_game.hall.next_zone() == zone and _game.money == 9000, "Baut beim ersten Druck")
	check(bar._hall._sub.text == "Bauen?", "Kachel: '%s'" % bar._hall._sub.text)
	check_fits(bar)
	bar._hall_ask = null
	bar.refresh()
	check(bar._hall._sub.text == Ui.euro(price), "Frage bleibt stehen")
	bar._hall.push()
	bar._hall.push()
	check(_game.money == 9000 - price, "Zweiter Druck baut nicht: %d €" % _game.money)


func test_delivery_driving_practice_pays_more() -> void:
	await _start()
	var progress := _game.progress
	var jack := _vehicle("Ameise")
	_player.enter(jack)
	await _frames(3)
	var seen := []
	progress.practice_leveled.connect(func(title: String, level: int) -> void: seen.append([title, level]))
	# Leer gefahren zählt nicht.
	jack.speed = 2.0
	_game._ride(jack, 50.0)
	check(progress.practice.is_empty(), "Leerfahrt zählt: %s" % progress.practice)
	var order := _game.orders[0]
	order.lines = {&"aepfel": 2}
	var pallet := Pallet.create(&"aepfel", 2)
	_game.add_child(pallet)
	pallet.global_transform = Transform3D(Basis.IDENTITY, jack.load_point())
	jack.grab(pallet)
	jack.speed = 2.0
	_game._ride(jack, 29.0)
	_game._time(order, pallet)
	check(seen.is_empty() and order.practice == 1.0, "Nach 58 m schon Stufe 2")
	var before := _game.reward_for(order, true)
	var alone := _game.reward_for(order)
	var storing := _game.storing_pay(100.0)
	_game._ride(jack, 1.5)
	_game._time(order, pallet)
	check(seen == [["BT", 2]], "Aufstieg: %s" % [seen])
	check(absi(_game.reward_for(order, true) - roundi(before * 1.05)) <= 1, "Lohn: %d nach %d" % [_game.reward_for(order, true), before])
	check(_game.reward_for(order) == alone, "Das Personal bekommt deine Fahrpraxis bezahlt")
	check(absi(_game.storing_pay(100.0) - roundi(storing * 1.05)) <= 1, "Einlagern: %d nach %d" % [_game.storing_pay(100.0), storing])
	check(_game.receipt_steps(order, 1).has("Fahrpraxis  +5 %"), "Abrechnung: %s" % [_game.receipt_steps(order, 1)])
	check(Pallet.bonus == "+" + Ui.euro(_game.storing_pay()), "Schild an der Palette zeigt %s" % Pallet.bonus)
	# Jedes Fahrzeug für sich, und zu Fuß zählt sie nicht.
	check(progress.practice_level("Gabelstapler") == 1, "Stapler steigt mit auf")
	jack.speed = 0.0
	_player.leave()
	await _frames(3)
	check(_player.vehicle == null and Pallet.bonus == "+" + Ui.euro(_game.storing_pay()), "Schild nach dem Absteigen: %s" % Pallet.bonus)
	progress.practice["BT"] = 99999.0
	check(progress.practice_level("BT") == 10 and progress.practice_part("BT") == 1.0, "Höchste Stufe")
	var copy := Progress.new()
	copy.from_save(progress.to_save())
	check(copy.practice == progress.practice, "Fahrpraxis nicht gespeichert")
	progress.move()
	check(progress.practice_level("BT") == 10, "Beim Umzug vergessen")


func test_delivery_sold_goods_level_up() -> void:
	await _start()
	var progress := _game.progress
	var order := _game.orders[0]
	order.lane = 0
	order.lines = {&"aepfel": 28}
	order.reward = 155
	var before := _game.reward_for(order)
	var idle := progress.idle_income()
	progress.sold[&"aepfel"] = 79
	check(progress.good_level(&"aepfel") == 1 and progress.good_left(&"aepfel") == 1, "79 Kisten sind noch Stufe 1")
	var seen := []
	progress.good_leveled.connect(func(good: StringName, level: int) -> void: seen.append([good, level]))
	_game._settle_order(order, Vector3.ZERO, false)
	check(seen == [[&"aepfel", 2]], "Aufstieg: %s" % [seen])
	check(progress.sold[&"aepfel"] == 107 and progress.good_part(&"aepfel") > 0.0, "Kisten: %s" % progress.sold)
	check(_game.reward_for(order) - before >= 7, "Stufe 2 bringt nichts: %d statt %d" % [_game.reward_for(order), before])
	check(_game.receipt_steps(order, 1).any(func(t: String) -> bool: return t.begins_with("Warenkunde")), "Fehlt in der Abrechnung")
	check(progress.idle_income() >= idle, "Personal hat nichts davon")
	progress.sold[&"gurken"] = 99999
	check(progress.good_level(&"gurken") == 10 and progress.good_left(&"gurken") == 0 and progress.good_part(&"gurken") == 1.0, "Höchste Stufe")
	_game.start_demand(&"gurken")
	var copy := Progress.new()
	copy.from_save(progress.to_save())
	check(copy.sold == progress.sold, "Warenkunde nicht gespeichert")
	var data := _game.to_save()
	check(data.demand == &"gurken" and data.demand_left > 100.0, "Nachfrage nicht gespeichert")
	progress.move()
	check(progress.good_level(&"gurken") == 10, "Beim Umzug vergessen")


func test_delivery_wanted_goods_pay_more() -> void:
	await _start()
	_game.orders.resize(2)
	var hot := _game.orders[0]
	var cold := _game.orders[1]
	hot.lane = 0
	hot.lines = {&"aepfel": 12}
	cold.lines = {&"gurken": 12}
	var before := [_game.reward_for(hot), _game.reward_for(cold)]
	_game.progress.stats[&"shipped"] = 0
	_game._demand_timer = 0.0
	await _frames(3)
	check(_game.demand == &"", "Nachfrage, bevor man das Verladen kennt")
	_game.start_demand(&"aepfel")
	await _frames(20)
	var extra: float = 12 * Goods.CATALOG[&"aepfel"].sell * 3.0 * _game.progress.income_factor()
	check(absi(_game.reward_for(hot) - before[0] - roundi(extra)) <= 1, "Gefragt: %d statt %d" % [_game.reward_for(hot), before[0] + roundi(extra)])
	check(_game.reward_for(cold) == before[1], "Andere Ware zahlt auch mehr")
	check(_game.receipt_steps(hot, 1).any(func(t: String) -> bool: return t.begins_with("Äpfel gefragt")), "Abrechnung: %s" % [_game.receipt_steps(hot, 1)])
	for i in 5:
		_game._new_order()
		check(_game.orders.back().lines.has(&"aepfel"), "Neuer Auftrag ohne die gefragte Ware")
	_game.demand_left = 0.01
	await _frames(3)
	check(_game.demand == &"" and _game.reward_for(hot) == before[0], "Nachfrage hört nicht auf")
	_game.progress.stats[&"shipped"] = 3
	_game._demand_timer = 0.0
	await _frames(3)
	check(_game.demand not in [&"", &"aepfel"], "Als Nächstes gefragt: '%s'" % _game.demand)


func test_delivery_fast_packing_beats_the_own_record() -> void:
	await _start()
	var jack := _vehicle("Ameise")
	_player.enter(jack)
	var pallet := Pallet.create()
	jack.grab(pallet)
	_player.leave()
	_game.orders.resize(1)
	var order := _game.orders[0]
	order.lines = {&"aepfel": 24}
	_game._clock = 1000.0
	var plain := _game.reward_for(order, true)
	pallet.add_crate(&"aepfel")
	_game._show_packed(pallet)
	await physics_frames(20)
	check(order.seconds >= 0.0 and order.haste == 1.0, "Ohne Bestzeit: Uhr %s, Zuschlag %s" % [order.seconds, order.haste])
	# 24 Kisten und der Weg bei 0,75 Sekunden je Kiste: 30 Sekunden.
	_game.progress.pace = 0.75
	await physics_frames(20)
	check(_game.reward_for(order, true) == roundi(plain * 1.5), "Unter der Bestzeit: %d statt %d" % [_game.reward_for(order, true), roundi(plain * 1.5)])
	check(_game.receipt_steps(order, 1).any(func(t: String) -> bool: return t == "Neue Bestzeit  ×1,5"), "Abrechnung: %s" % [_game.receipt_steps(order, 1)])
	_game.orders.append(Order.random(99, RandomNumberGenerator.new()))
	_game.orders[1].lines = {&"gurken": 5}
	pallet.begun = _game._clock - 33.0
	await physics_frames(20)
	check(order.haste == 1.2 and _game.orders[1].haste == 1.0, "Knapp darüber: %s, fremder Auftrag %s" % [order.haste, _game.orders[1].haste])
	pallet.begun = _game._clock - 60.0
	await physics_frames(20)
	check(order.haste == 1.0, "Viel zu langsam und trotzdem Zuschlag")
	pallet.begun = _game._clock - 20.0
	pallet.add_crates(&"aepfel", 23)
	_game._ship(order, pallet)
	check(absf(_game.progress.pace - 0.5) < 0.02, "Neue Bestzeit nicht gemerkt: %s" % _game.progress.pace)
	var copy := Progress.new()
	copy.from_save(_game.progress.to_save())
	check(copy.pace == _game.progress.pace, "Bestzeit fehlt im Spielstand")
	copy.note_time(24, 50.0)
	check(copy.pace == _game.progress.pace, "Langsamer verdirbt die Bestzeit")
	copy.note_time(24, -1.0)
	check(copy.pace == _game.progress.pace, "Ohne Uhr zählt eine Zeit")
	copy.move()
	check(copy.pace == 0.0, "Nach dem Umzug gilt die alte Bestzeit")


func test_delivery_receipt_lists_what_adds_up() -> void:
	await _start()
	var order := _game.orders[0]
	_game.progress.streak = 1
	check(_game.receipt_steps(order, 120) == (["+120 €"] as Array[String]), "Ohne Zuschlag: %s" % [_game.receipt_steps(order, 120)])
	_game.progress.streak = 3
	order.rush = 30.0
	_game.progress.goal = Progress.GOALS.size()
	var base := _game.reward_for(order)
	var before := _game.money
	_game._settle_order(order, Vector3(8, 0, -14), true)
	var steps: Array[String] = ["Lohn  %s" % Ui.euro(base), "4. in Serie  ×1,3", "Eilauftrag  ×2", "+" + Ui.euro(_game.money - before)]
	check(absi(roundi(base * 1.3 * 2.0) - (_game.money - before)) <= 3, "Rechnung geht nicht auf: %s" % [steps])
	var lines := _game.get_children().filter(func(n: Node) -> bool: return n is Label3D and n.text in steps)
	check(lines.size() == 4 and _game.has_node("Wave"), "Zeilen am Tor: %s statt %s" % [lines.map(func(l: Label3D) -> String: return l.text), steps])
	await get_tree().create_timer(4.2).timeout
	check(not _game.has_node("Receipt") and not _game.has_node("Wave"), "Abrechnung bleibt stehen")


func test_hud_new_site_starts_with_small_steps() -> void:
	await _start()
	var hud: Hud = _game.get_node("Hud")
	var progress := _game.progress
	check(not progress.is_fresh(), "Neustart am ersten Tag")
	progress.goal = 14
	progress.stats[&"shipped"] = 100
	progress.stats[&"bought"] = 60
	progress.site_earned = roundi(Balance.STAR_PRICE)
	progress.level = Progress.MOVE_LEVEL
	progress.move()
	await _frames(12)
	check("0 / 5" in texts_of(hud._status), "Kein kleiner Schritt: %s" % texts_of(hud._status))
	check_fits(hud._status)
	# Was früh geschafft ist, zählt trotzdem ab dem Umzug.
	progress.stats[&"bought"] = 65
	progress.stats[&"shipped"] = 104
	var copy := Progress.new()
	copy.from_save(progress.to_save())
	check(copy.is_fresh() and copy.goal_value() == 4, "Nach dem Laden %d statt 4" % copy.goal_value())
	await _frames(3)
	var money := _game.money
	var first: int = progress.current_goal().reward
	progress.stats[&"shipped"] = 105
	await _frames(1)
	var second := roundi(3.0 * Progress.TASK_ORDER * progress.income_factor() / 10.0) * 10
	await _frames(4)
	check(progress.fresh == 2 and _game.money == money + first + second, "Schritte: %d, %d statt %d €" % [progress.fresh, _game.money - money, first + second])
	# Das große Ziel zählt nebenher und kommt danach wieder nach vorn.
	progress.stats[&"shipped"] = 250
	await _frames(3)
	check(progress.goal == 15 and progress.fresh == 2, "Großes Ziel zählt nicht: %d, %d" % [progress.goal, progress.fresh])
	progress.level = 15
	progress.owned[&"personal"] = progress.count(&"personal") + 2
	await _frames(20)
	check(not progress.is_fresh() and progress.current_goal().text in texts_of(hud._status) and progress.goal_value() == progress.stat(&"earned"), "Neustart hört nicht auf: %s" % texts_of(hud._status))


func test_hud_level_banner_names_only_what_is_new() -> void:
	await _start()
	var progress := _game.progress
	var notices := (_game.get_node("Hud") as Hud)._notices
	progress.owned = {&"personal": 1, &"einkaeufer": 1, &"vertraege": 1, &"tor": 1}
	progress.level = 3
	notices.show_level(3, progress)
	await _frames(3)
	var text := texts_of(notices.banner())
	var signs := _glyphs(notices.banner())
	check(&"einkauf" in signs and &"personal" not in signs, "Mitgebrachtes gilt als neu: %s %s" % [text, signs])
	var late: int = Balance.UPGRADES[&"bahn"].level
	progress.level = late
	notices.show_level(late, progress)
	await _seconds(6.5)
	check(notices.banner() != null and &"bahn" in _glyphs(notices.banner()), "Förderbahn wird nicht angekündigt")


func test_hud_tasks_follow_the_last_goal() -> void:
	await _start()
	var hud: Hud = _game.get_node("Hud")
	var progress := _game.progress
	progress.stats[&"own"] = 40
	progress.goal = Progress.GOALS.size()
	await _frames(20)
	check(progress.current_goal().text in texts_of(hud._status) and "0 / 3" in texts_of(hud._status), "Aufgabe fehlt: %s" % texts_of(hud._status))
	progress.stats[&"own"] = 42
	# Angefangenes übersteht das Speichern.
	var copy := Progress.new()
	copy.from_save(progress.to_save())
	copy.tick(0.1)
	check(copy.goal == progress.goal and copy.goal_value() == 2, "Nach dem Laden %d statt 2" % copy.goal_value())
	var reward: int = progress.current_goal().reward
	var money := _game.money
	progress.stats[&"own"] = 43
	await _frames(3)
	check(_game.money == money + reward and progress.goal == Progress.GOALS.size() + 1, "Aufgabe nicht bezahlt")
	check(progress.goal_value() == 0, "Nächste Aufgabe beginnt mit %d" % progress.goal_value())
	# Wer nicht vorankommt, bekommt ohne Lohn eine andere.
	money = _game.money
	var stuck := progress.goal
	progress.tick(Progress.TASK_PATIENCE + 1.0)
	progress.tick(0.1)
	check(progress.goal == stuck + 1 and _game.money == money, "Aufgabe hängt fest")
	# Auch ein festes Ziel wird zurückgestellt, zahlt aber, sobald es geschafft ist.
	progress.goal = 3
	progress.stats[&"best_streak"] = 0
	progress.tick(0.1)
	progress.tick(Progress.TASK_PATIENCE + 1.0)
	check(progress.goal == 4 and progress._postponed == [3], "3er-Serie hält alles auf: %d %s" % [progress.goal, progress._postponed])
	var kept := Progress.new()
	kept.from_save(bytes_to_var(var_to_bytes(progress.to_save())))
	check(kept._postponed == [3], "zurückgestelltes Ziel nicht gespeichert")
	progress.stats[&"crates"] = 0
	progress.stats[&"best_streak"] = 3
	money = _game.money
	progress.check_goal()
	check(_game.money == money + 300 and progress._postponed.is_empty() and progress.goal == 4, "zurückgestelltes Ziel nicht bezahlt")
	# Jede passt auf die Karte, auch in späten Runden.
	progress.level = 40
	for i in Progress.TASKS.size() * 6:
		progress.goal = Progress.GOALS.size() + i
		await _frames(1)
		hud._status.refresh(3)
		var label := hud._status._goal_text
		var wide := label.get_theme_font("font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x
		check("%" not in label.text and wide <= label.size.x, "Passt nicht: %s" % label.text)
		check(int(progress.current_goal().target) <= 2 * int(Progress.TASKS[i % Progress.TASKS.size()].target), "Pensum zu groß")


func test_hud_milestones_pay_and_never_end() -> void:
	await _start()
	var hud: Hud = _game.get_node("Hud")
	var progress := _game.progress
	var before := progress.income_factor()
	progress.stats[&"shipped"] = 10
	progress.goal = Progress.GOALS.size()
	await _frames(30)
	check(is_equal_approx(progress.income_factor(), before * 1.02), "Meilenstein erhöht den Erlös nicht")
	check("Aufträge verladen: 10" in texts_of(hud._notices), "Meilenstein wird nicht gemeldet: %s" % texts_of(hud._notices))
	check(Progress.tier_target(&"shipped", 1) == 25 and Progress.tier_target(&"shipped", 3) == 100, "falsche Stufen")
	# Laden bringt dieselben Stufen zurück, ohne sie noch einmal zu feiern.
	var copy := Progress.new()
	var cheers := [0]
	copy.milestone_reached.connect(func(_id: StringName, _tier: int) -> void: cheers[0] += 1)
	copy.from_save(progress.to_save())
	copy.check_milestones()
	check(copy.tier(&"shipped") == 1 and cheers[0] == 0, "Spielstand verliert oder wiederholt Meilensteine")
	progress.site_earned = roundi(Balance.STAR_PRICE)
	progress.level = Progress.MOVE_LEVEL
	progress.move()
	check(progress.tier(&"shipped") == 1, "Umzug nimmt Meilensteine weg")
	# Meter zählen nur am Steuer.
	var driven: int = progress.stats[&"driven"]
	_player.position += Vector3(3, 0, 0)
	await _frames(5)
	check(progress.stats[&"driven"] == driven, "Gehen zählt als Fahren")


func test_hud_shop_shows_milestones_in_place() -> void:
	await _start()
	var hud: Hud = _game.get_node("Hud")
	for id: StringName in Progress.MILESTONES:
		_game.progress.stats[id] = 999999999
	_game.progress.level = Shop.MOVE_FROM - 1
	_tap(KEY_U)
	await _frames(20)
	var window := hud._shop._window.get_global_rect()
	var tabs := hud._shop._tabs.map(func(tab: Button) -> Rect2: return tab.get_global_rect())
	# Davor liegen Halle und Personal.
	_tap(KEY_TAB)
	await _frames(3)
	_tap(KEY_TAB)
	await _frames(3)
	_tap(KEY_TAB)
	await _frames(20)
	check(hud._shop._milestones.visible, "Tab öffnet die Meilensteine nicht")
	check(hud._shop._window.get_global_rect().is_equal_approx(window), "Fenster springt: %s statt %s" % [hud._shop._window.get_global_rect(), window])
	check(hud._shop._tabs.map(func(tab: Button) -> Rect2: return tab.get_global_rect()) == tabs, "Reiter wandern")
	check_fits(hud._shop._milestones)
	var money := _game.money
	_tap(KEY_ENTER)
	await _frames(4)
	check(_game.money == money, "Enter kauft auf der Seite der Meilensteine")
	# Dritte Seite: die Boni, mit den längsten Zahlen.
	var progress := _game.progress
	progress.level = 60
	progress.stars = 240
	progress.rows = 24
	progress.owned[&"vertraege"] = 29
	progress.sold[&"nektarinen"] = 9000
	progress.practice["Gabelstapler"] = 23000.0
	progress.streak = 30
	_tap(KEY_TAB)
	await _frames(20)
	var bonuses := hud._shop._bonuses
	check(bonuses.visible and not hud._shop._milestones.visible, "Tab öffnet die Boni nicht")
	check(hud._shop._window.get_global_rect().is_equal_approx(window), "Fenster springt bei den Boni: %s statt %s" % [hud._shop._window.get_global_rect(), window])
	check(hud._shop._tabs.map(func(tab: Button) -> Rect2: return tab.get_global_rect()) == tabs, "Reiter wandern bei den Boni")
	check_fits(bonuses)
	# Mit so hohen Zahlen steigen in jedem Bild Meilensteine auf.
	bonuses.refresh(progress)
	var product := 1.0
	for part: float in progress.income_parts().values():
		product *= part
	check(is_equal_approx(product, progress.income_factor()) and bonuses._total.text == BonusPage.times(product), "Summe: %s" % bonuses._total.text)
	check("Gabelstapler Stufe 9" in bonuses._lines[&"practice"].how.text, "Fahrpraxis: %s" % bonuses._lines[&"practice"].how.text)
	var owned := progress.owned.duplicate()
	_tap(KEY_ENTER)
	await _frames(4)
	check(progress.owned == owned, "Enter kauft auf der Seite der Boni")
	_tap(KEY_TAB)
	await _frames(4)
	check(hud._shop._collection.visible and not hud._shop._bonuses.visible, "Tab führt nicht zur Sammlung")
	_tap(KEY_TAB)
	await _frames(4)
	check(not hud._shop._milestones.visible and hud._shop.skills().visible, "Tab führt nicht zurück")
	check(hud._notices.banner() == null or not hud._notices.banner().visible, "Banner verdeckt den Laden")
	_tap(KEY_ESCAPE)
	await _frames(10)
	check(hud._notices.banner() != null and hud._notices.banner().is_visible_in_tree(), "Feier geht im Laden verloren")


func test_hud_level_comes_before_what_it_brings() -> void:
	await _start()
	var notices: Notices = _game.get_node("Hud")._notices
	_game.progress.level = 3
	_game.progress.at_evening = false
	_game.progress.add_xp(_game.progress.xp_needed() + _game.progress.xp_needed(4))
	await _frames(20)
	var text := texts_of(notices.banner())
	check("Lagerstufe 5" in text and "+10 % Erlös" in text, "Zuerst kommt: %s" % text)
	check(notices._banners.any(func(entry: Dictionary) -> bool: return entry.caption == "Neu in der Halle"), "Ausstattung fehlt in der Reihe")


func test_hud_level_waits_with_other_step_banners() -> void:
	# Warenkunde und Fahrpraxis tragen dasselbe Abzeichen wie der Aufstieg, sind aber keiner.
	for kind in 2:
		await _start()
		var notices: Notices = _game.get_node("Hud")._notices
		if kind == 0:
			notices.show_good(&"aepfel", 2)
		else:
			notices.show_practice("BT", 2)
		var waiting: String = notices._banners[0].title
		_game.progress.level = 2
		notices.show_level(2, _game.progress)
		check(notices._banners.size() == 2 and notices._banners[0].title == "Lagerstufe 2" and notices._banners[1].title == waiting,
				"In der Reihe stehen: %s" % [notices._banners.map(func(entry: Dictionary) -> String: return entry.title)])
		await clean_up()


func test_hud_celebrates_level_and_goal() -> void:
	await _start()
	var hud: Hud = _game.get_node("Hud")
	var screen := hud._notices.get_viewport_rect()
	_game.progress.owned[&"vertraege"] = 1
	_game.progress.level = 2
	_game.progress.at_evening = false
	_game.progress.add_xp(_game.progress.xp_needed())
	await _frames(30)
	var banner := hud._notices.banner()
	check(banner != null, "kein Banner zum Stufenaufstieg")
	if banner == null:
		return
	var text := texts_of(banner)
	check("+5 % Erlös" in text, "Banner nennt den Bonus nicht: %s" % text)
	check("Lagerstufe 3" in text and "NEU IM LADEN" in text and &"personal" in _glyphs(banner) and &"einkauf" in _glyphs(banner), "Banner zeigt das Neue nicht: %s %s" % [text, _glyphs(banner)])
	check_fits(banner)
	# Oben, nicht mitten im Bild, wo man beim Fahren hinsieht.
	check(banner.get_global_rect().end.y < screen.size.y * 0.25, "Banner verdeckt die Bildmitte: %s" % banner.get_global_rect())
	# Der Vorgänger war nur fürs Banner da; er würde sonst gleich das nächste Ziel mit abhaken.
	_game.progress.owned.erase(&"vertraege")
	_game.progress.stats[&"shipped"] = 1
	var money := _game.money
	await _frames(4)
	check(_game.money == money + 150, "Ziel zahlt %d statt 150" % (_game.money - money))
	for i in 5:
		hud.show_message("Meldung %d" % i)
	hud.show_message("Meldung 0")
	await _frames(4)
	check(hud._notices.toasts().size() == Notices.MOST, "%d Meldungen gleichzeitig" % hud._notices.toasts().size())
	check(screen.encloses(hud._notices.get_global_rect()) and hud._notices.get_global_rect().end.y < screen.size.y * 0.4,
			"Meldungen verdecken die Bildmitte: %s" % hud._notices.get_global_rect())
	await _frames(roundi((Notices.BANNER_TIME + 1.5) * 60))
	check(hud._notices.banner() != null and "Ziel erreicht".to_upper() in texts_of(hud._notices.banner()),
			"Ziel wird nicht nach dem Aufstieg gefeiert")
	check("Meldung 4" in texts_of(hud._notices), "wartende Meldungen kommen nicht nach: %s" % texts_of(hud._notices))


## Das Lager arbeitet nur, während das Spiel läuft.
func test_nothing_is_earned_while_the_game_is_off() -> void:
	await _start(true)
	_game.progress.owned[&"personal"] = 3
	var data := _game.to_save()
	data.time = Time.get_unix_time_from_system() - 20 * 3600.0
	var money := _game.money
	_game.free()
	_game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_game._saved = data
	add_child(_game)
	await physics_frames(3)
	check(_game.money == money, "Geld in Abwesenheit: %d statt %d" % [_game.money, money])
	check(Ui.duration(100 * 3600.0) == "4 Tage 4 Std." and Ui.duration(24 * 3600.0) == "1 Tag 0 Std.", "Dauer: %s" % Ui.duration(100 * 3600.0))


func test_hud_costs_little_each_frame() -> void:
	await _start()
	var hud: Hud = _game.get_node("Hud")
	while _game.orders.size() < 14:
		_game.orders.append(Order.random(_game.orders.size() + 1, _game.rng))
	_game.progress.owned[&"personal"] = 3
	_game.progress.streak = 3
	_game.progress.streak_left = 50.0
	await _frames(20)
	hud.set_process(false)
	# Der ruhigste von fünf Durchläufen: Was nebenher auf dem Rechner läuft, zählt nicht mit.
	var each := INF
	for round in 5:
		var start := Time.get_ticks_usec()
		for i in 200:
			hud._process(1.0 / 60.0)
		each = minf(each, (Time.get_ticks_usec() - start) / 200.0 / 1000.0)
	check(each < 0.3, "Anzeige braucht %.3f ms je Bild" % each)


## Zeichen vor den Zeilen eines Schilds in der Planung.
func _icons(sign: Label3D) -> Array:
	return _game.marks._icons[sign].map(func(icon: GlyphSprite) -> StringName: return icon.id)


## Alle sichtbaren Zeichen eines Teils der Anzeige.
func _glyphs(part: Control) -> Array:
	return part.find_children("*", "Control", true, false).filter(func(node: Control) -> bool: return node is Glyph and node.is_visible_in_tree()).map(
			func(node: Glyph) -> StringName: return node.id)


## Was die Zielhilfe an der Gabel gerade zeigt.
func _aim() -> Dictionary:
	return ForkAim.read(_player, _player.vehicle.fork_task())


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


## Ein Tastendruck, wie ihn auch die eingebauten Aktionen (Esc, Enter) erkennen.
func _click_at(target: Control, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = target.get_global_rect().get_center()
	event.global_position = event.position
	target.get_viewport().push_input(event, true)


func _pad(button: JoyButton, pressed: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _axis(axis: JoyAxis, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.axis = axis
	event.axis_value = value
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _key(key: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _tap(key: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = pressed
		Input.parse_input_event(event)
	Input.flush_buffered_events()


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


func _seconds(time: float) -> void:
	await get_tree().create_timer(time).timeout


## Beim Rangieren ist mal die eine, mal die andere Palette näher. Das Ziel springt deshalb nicht.
func test_whole_guide_sticks_to_the_pallet_while_turning() -> void:
	await _start(true)
	for slot in _game.free_inbound_slots():
		_game._add_pallet([&"aepfel", &"aepfel", &"aepfel", &"aepfel"], Hall.inbound_place(slot)).fresh = true
	var lift := _vehicle("Gabelstapler")
	_player.enter(lift)
	await physics_frames(3)
	var first: Vector3 = Guide.next_step(_game).at
	check(Guide.next_step(_game).text == "Palette aufnehmen", "Zuerst wird eingelagert: %s" % Guide.next_step(_game))
	for off: Vector3 in [Vector3(4, 0, 1.5), Vector3(4, 0, -1.5), Vector3(6, 0, 1.0)]:
		_player.global_position = first + off
		check(Guide.next_step(_game).at == first, "Das Ziel springt bei %s: %s" % [off, Guide.next_step(_game)])
	var last := first
	for slot in Report.INBOUND_SLOTS:
		if Hall.inbound_place(slot).origin.distance_to(first) > last.distance_to(first):
			last = Hall.inbound_place(slot).origin
	check(last.distance_to(first) > Guide.LOYALTY + 1.0, "Der Wareneingang ist zu klein für diesen Test")
	_player.global_position = last
	check(Guide.next_step(_game).at != first, "Weit weg bleibt es trotzdem dabei")


## Ein Platz wird frei, zwei Waren fehlen: Zuerst kommt, was auf der eigenen angefangenen Palette fehlt.
func test_whole_buyer_serves_the_begun_pallet_first() -> void:
	await _start(true)
	var own := _game.orders[0]
	own.quirks.clear()
	own.helper = -1
	own.lines = {&"aepfel": 1, &"nektarinen": 1}
	var other := _game.orders[1]
	other.quirks.clear()
	other.helper = 0
	other.lines = {&"zitronen": 40}
	_game.orders.assign([own, other])
	_game.money = 100000
	for pallet: Pallet in _pallets():
		if &"nektarinen" in pallet.crates or &"zitronen" in pallet.crates:
			pallet.free()
	var jack := _vehicle("Ameise")
	if jack.load_pallet:
		jack.load_pallet.free()
	var begun := Pallet.create(&"aepfel", 1)
	begun.fresh = false
	jack.grab(begun)
	for slot in _game.free_inbound_slots().slice(1):
		_game._add_pallet([&"gurken", &"gurken", &"gurken", &"gurken"], Hall.inbound_place(slot)).fresh = true
	await physics_frames(3)
	check(_game.free_inbound_slots().size() == 1, "Frei: %s" % [_game.free_inbound_slots()])
	_game._restock({&"aepfel": 50, &"gurken": 50})
	check(_game._reserved.values().has(&"nektarinen"), "Bestellt wurde %s" % [_game._reserved.values()])


## Zu viel in der Hand, und es waren die letzten: Auf die eigene Palette darf es nicht, also auf den Boden (Startwert 2, Tag 4).
func test_whole_guide_puts_the_last_spare_goods_on_the_floor() -> void:
	await _start(true)
	var order := _game.orders[0]
	order.quirks.clear()
	order.helper = -1
	order.lines = {&"aepfel": 2, &"gurken": 1}
	_game.orders.assign([order])
	for pallet: Pallet in _pallets():
		if &"aepfel" in pallet.crates:
			pallet.free()
	var jack := _vehicle("Ameise")
	if jack.load_pallet:
		jack.load_pallet.free()
	var begun := Pallet.create(&"aepfel", 2)
	begun.fresh = false
	jack.grab(begun)
	_player.global_position = jack.global_position + Vector3(1.5, 0, 0)
	_player.carried.assign([&"aepfel"])
	await physics_frames(3)
	var step := Guide.next_step(_game)
	check(step.get("key") == "put_down" and "zu viel" in step.text, "Wohin mit dem Rest: %s" % step)
	_player.carried.clear()
	# Ein Stapler mit leerer Palette steht näher: Die angefangene bleibt die eigene.
	var lift := _vehicle("Gabelstapler")
	lift.grab(Pallet.create())
	_player.global_position = lift.global_position + Vector3(1.5, 0, 0)
	await physics_frames(3)
	check(Guide.own_work(_game).get("pallet") == begun, "Neben der leeren Palette gilt die angefangene nicht mehr")


## Gang 1 kommt mit Stapler, jeder Kauf im Hallenplan öffnet seinen Bereich, und nach dem Laden ist er noch offen.
func test_buying_an_area_opens_it() -> void:
	starts_new = true
	await _start()
	starts_new = false
	_game.money = 1000000
	_game.progress.level = 12
	for zone in Hall.ZONE_ORDER:
		check(zone not in _game.hall.open_zones, "%s ist schon offen" % zone)
		check(_game.buy_upgrade(Areas.BOUGHT_AS[zone][0]), "%s nicht zu kaufen" % zone)
		check(zone == _game.hall.open_zones[-1], "%s bleibt zu: %s" % [zone, _game.hall.open_zones])
	check(_vehicle("Gabelstapler") != null, "Gang 1 ohne Stapler")
	var save := _game.to_save()
	save.erase("zones")
	_game.hall.open_zones.clear()
	_game.from_save(save)
	check(_game.hall.open_zones == Hall.ZONE_ORDER, "Nach dem Laden offen: %s" % [_game.hall.open_zones])
