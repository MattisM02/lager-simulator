extends TestCase
## Spielgefühl: aufheben, abstellen, absteigen, einfahren, weiterspielen. Alles über echte Tasten.

## Freier Platz in der Halle, weit weg von Regalen und Fahrzeugen.
const FREE := Vector3(0, 0, -6)

var _game: Game
var _player: Player


func test_handling_puts_a_crate_down_and_picks_it_up_again() -> void:
	await _start()
	for pad: bool in [false, true]:
		await _stand(FREE)
		_player.carry([&"aepfel"])
		await _press(pad, KEY_F, JOY_BUTTON_LEFT_SHOULDER)
		check(_player.carried.is_empty() and _lying().size() == 1, "Kiste steht nicht am Boden (Gamepad %s)" % pad)
		await _seconds(1.5)
		var crate: LooseCrate = _lying()[0]
		check(crate.global_position.distance_to(FREE) < 1.7 and crate.global_position.y < 0.2, "liegt bei %s" % crate.global_position)
		_look_at(crate.global_position)
		await physics_frames(2)
		check(_player.find_target() == crate and _player.mark.visible, "angesehen und nicht markiert")
		check(_player.prompt() == "E  Äpfel nehmen", _player.prompt())
		await _press(pad, KEY_E, JOY_BUTTON_X)
		check(_player.carried.size() == 1 and _player.carried[0] == &"aepfel" and _lying().is_empty(), "nicht aufgehoben (Gamepad %s)" % pad)
		_player.carry([])
	check(_player.vehicle == null, "sitzt plötzlich im Fahrzeug")


func test_handling_puts_down_the_one_unit() -> void:
	await _start()
	await _stand(FREE)
	_player.carry([&"zitronen"])
	await _hold([KEY_F], 100)
	check(_player.carried.is_empty() and _lying().size() == 1, "%d Kisten am Boden" % _lying().size())


func test_handling_aims_generously_at_what_you_look_at() -> void:
	await _start()
	await _stand(FREE)
	var near := await _lay(FREE + Vector3(0.5, 0, -1.5))
	var far := await _lay(FREE + Vector3(-0.2, 0, -2.6), &"zitronen")
	check(_player.find_target() == null, "nimmt, was man gar nicht ansieht")
	_look_at(near.global_position + Vector3(0.2, 0, 0))
	check(_player.find_target() == near, "ungefähr angesehen und nicht gemeint")
	_look_at(far.global_position + Vector3(0.25, 0, 0))
	check(_player.find_target() == far, "angesehen und trotzdem nicht gemeint")
	Settings.change(&"zielhilfe", 0)
	check(_player.find_target() == null, "ohne Zielhilfe reicht ein ungenauer Blick")
	_look_at(far.global_position)
	check(_player.find_target() == far, "genau angesehen und nicht gemeint")
	_player.rig.yaw = PI
	check(_player.find_target() == null, "ohne Zielhilfe nimmt man, was hinter einem liegt")


## Ein Druck, ein Teil, und zwar das angesehene. Gehalten passiert nichts weiter.
func test_handling_one_press_takes_one_thing() -> void:
	await _start()
	for taps: int in [0, 1]:
		Settings.change(&"tasten", taps)
		for pad: bool in [false, true]:
			for thing in _lying():
				thing.free()
			_player.carry([])
			await _stand(FREE)
			for i in 6:
				await _lay(FREE + Vector3(-0.8 + i % 3 * 0.8, 0, -1.2 - i / 3 * 0.7))
			var meant: Node3D = _lying()[1]
			_look_at(meant.global_position)
			_pad(JOY_BUTTON_X, true) if pad else _send(KEY_E, true)
			await _hold([KEY_W], 110)
			_pad(JOY_BUTTON_X, false) if pad else _send(KEY_E, false)
			check(_player.carried.size() == 1 and _lying().size() == 5, "%d nach einem langen Druck (Gamepad %s, Antippen %d)" % [_player.carried.size(), pad, taps])
			check(not is_instance_valid(meant), "nicht das angesehene Teil")


## Ohne Wartezeit: So schnell man drückt, so schnell greift er.
func test_handling_every_press_counts() -> void:
	await _start()
	await _stand(FREE)
	for i in 6:
		await _lay(FREE + Vector3(-0.6 + i % 3 * 0.6, 0, -1.0 - i / 3 * 0.8))
	for i in 5:
		_look_at(_lying()[0].global_position)
		await _tap(KEY_E)
		check(_player.carried.size() == 1, "Druck %d geht verloren" % (i + 1))
		_player.carry([])
	_player.carry([&"aepfel"])
	_look_at(_lying()[0].global_position)
	check(_player.find_target() == null and not _player.prompt().begins_with("E"), "bietet an, was nicht geht")


func test_handling_hits_small_scraps_reliably() -> void:
	await _start()
	await _stand(FREE)
	var scraps: Array[Node3D] = []
	for i in 9:
		scraps.append(_scrap(FREE + Vector3(-0.5 + i % 3 * 0.5, 0, -1.0 - i / 3 * 0.5), 1))
	for scrap in scraps:
		# Etwas daneben geschaut gilt noch, aber nie das Teil daneben.
		_look_at(scrap.grip_point() + Vector3(0.1, 0, 0.08))
		check(_player.find_target() == scrap, "bei %s ein anderes gemeint" % scrap.global_position)


func test_handling_aimed_goods_beat_crates_on_the_floor() -> void:
	await _start()
	await _stand(FREE)
	var pallet := _pallet(FREE + Vector3(0, 0, -1.7), &"zitronen", 8)
	await _lay(FREE + Vector3(0.3, 0, -0.8))
	await physics_frames(3)
	_look_at(pallet.top_place().origin)
	check(_player.find_target() == pallet, "Kiste am Boden drängt sich vor")


func test_handling_reaches_crates_on_top_of_goods() -> void:
	await _start()
	await _stand(FREE)
	_pallet(FREE + Vector3(0.9, 0, -1.6), &"zitronen", 16)
	await physics_frames(3)
	var crate := await _lay(FREE + Vector3(0.7, 1.15, -1.3))
	await _seconds(1.0)
	check(crate.global_position.y > 1.0, "liegt nicht oben: %s" % crate.global_position)
	_look_at(crate.global_position)
	check(_player.find_target() == crate, "oben auf der Ware nicht zu greifen")


func test_handling_full_hands_only_say_so_where_it_helps() -> void:
	await _start()
	var jack := _vehicle("Ameise")
	_put(jack, FREE, 0.0)
	await _stand(FREE + Vector3(-1.4, 0, 0))
	_player.rig.yaw = -PI / 2
	_player.carry([&"aepfel"])
	await physics_frames(3)
	check(_player.prompt() == "put_down  Äpfel abstellen", "vor dem leeren Ameise: %s" % _player.prompt())
	jack.grab(Pallet.create())
	await physics_frames(20)
	check(not _player.prompt().begins_with("F"), "schickt die Kiste auf den Boden statt auf die Palette: %s" % _player.prompt())


func test_handling_loads_from_the_floor_onto_the_own_pallet() -> void:
	await _start()
	var jack := _vehicle("Ameise")
	_put(jack, FREE, 0.0)
	var pallet := Pallet.create()
	jack.grab(pallet)
	_player.enter(jack)
	await physics_frames(5)
	var order: Order = _game.orders[0]
	_game.orders.assign([order])
	order.helper = -1
	order.lines = {&"aepfel": 2}
	var wrong := await _lay(_player.global_position + Vector3(-1.6, 0, -0.4), &"zitronen")
	_look_at(wrong.global_position)
	check(_player.crate_beside() == null, "lädt auf, was niemand bestellt hat")
	wrong.free()
	for i in 2:
		await _lay(_player.global_position + Vector3(-1.6, 0, -0.3 + i * 0.7))
	_look_at(_lying()[0].global_position.lerp(_lying()[1].global_position, 0.5))
	await _seconds(0.3)
	check(_player.prompt().begins_with("E  Äpfel aufladen"), _player.prompt())
	await _hold([KEY_E], 60)
	check(pallet.crates.size() == 1, "gehalten lädt %d auf" % pallet.crates.size())
	_look_at(_lying()[0].global_position)
	await physics_frames(2)
	await _tap(KEY_E)
	# Einmal zu viel gedrückt: Dafür fliegt man nicht vom Fahrzeug.
	await _tap(KEY_E)
	check(pallet.crates.size() == 2 and _player.vehicle == jack, "%d Kisten auf der Palette, sitzt noch: %s" % [pallet.crates.size(), _player.vehicle == jack])
	await _seconds(Assist.STAY_SEATED)
	await _tap(KEY_E)
	check(_player.vehicle == null, "E steigt nicht mehr ab")


func test_handling_crates_never_block_and_never_get_lost() -> void:
	await _start()
	var jack := _vehicle("Ameise")
	_put(jack, FREE, 0.0)
	_player.enter(jack)
	var crate := await _lay(FREE + Vector3(0, 0, -3.0))
	var hits := [0]
	jack.jolted.connect(func(_force: float) -> void: hits[0] += 1)
	await _hold([KEY_W], 120)
	check(jack.global_position.z < FREE.z - 4.0 and hits[0] == 0, "Kiste hält die Ameise auf: %s" % jack.global_position)
	check(crate.global_position.y > 0.0 and crate.global_position.y < 0.6, "Kiste nach dem Anstoß bei %s" % crate.global_position)
	for lost: Vector3 in [Vector3(2, -5, 0), Vector3(2, 9, 0)]:
		crate.sleeping = false
		crate.global_position = lost
		await _seconds(4.0)
		check(crate.global_position.y > 0.0 and crate.global_position.y < Player.EYE_HEIGHT, "von %s nicht zurück: %s" % [lost, crate.global_position])


func test_handling_drops_in_front_of_a_wall_stay_inside() -> void:
	await _start()
	# Freie Stücke der Westwand; dazwischen stehen Ladestation und Geräte.
	for z: float in [-12.0, -9.5, 2.0]:
		_player.carry([])
		var stand := Vector3(Hall.WEST + Player.NEAR * 0.2, 0, z)
		await _stand(stand)
		_player.rig.yaw = PI / 2
		await physics_frames(20)
		check(_player.global_position.distance_to(stand) < 0.1, "Kein freier Platz an der Wand: %s" % _player.global_position)
		_player.carry([&"aepfel"])
		await _tap(KEY_F)
		await _seconds(1.2)
		check(_lying()[0].global_position.x > Hall.WEST, "Kiste steckt in der Wand: %s" % _lying()[0].global_position)
		_look_at(_lying()[0].global_position)
		await _tap(KEY_E)
		check(_player.carried.size() == 1, "vor der Wand nicht mehr aufzuheben")


func test_handling_early_press_still_counts() -> void:
	await _start()
	for aid: int in [1, 0]:
		Settings.change(&"zielhilfe", aid)
		_player.carry([])
		await _stand(FREE)
		var pallet := _pallet(FREE + Vector3(0, 0, -4.5), &"zitronen", 8)
		await physics_frames(3)
		# Ein halber Schritt fehlt noch.
		while _player.find_target() == null:
			_player.global_position.z -= 0.05
			_look_at(pallet.top_place().origin)
		_player.global_position.z += 0.4
		_look_at(pallet.top_place().origin)
		_send(KEY_W, true)
		check(_player.find_target() == null, "schon in Reichweite")
		await _tap(KEY_E)
		await _hold([KEY_W], 14)
		_send(KEY_W, false)
		check((_player.carried.size() > 0) == (aid == 1), "Zielhilfe %d: %d Kisten nach zu frühem Druck" % [aid, _player.carried.size()])
		pallet.free()


func test_handling_gets_off_at_full_speed() -> void:
	await _start()
	for pad: bool in [false, true]:
		var jack := _vehicle("Ameise")
		_put(jack, FREE + Vector3(0, 0, 8), 0.0)
		_player.enter(jack)
		await _hold([KEY_W], 120)
		check(jack.speed > 3.0, "nur %.1f m/s" % jack.speed)
		var from := jack.global_position
		await _press(pad, KEY_E, JOY_BUTTON_X)
		check(_player.vehicle == null, "steigt nicht sofort ab, %.1f m/s (Gamepad %s)" % [jack.speed, pad])
		# Die Ameise rollt allein aus, dann steht sie. 0,1 m Zugabe für die Schritte, bis die Taste ankommt.
		await _seconds(1.6)
		check(is_zero_approx(jack.speed), "rollt immer noch, %.1f m/s (Gamepad %s)" % [jack.speed, pad])
		check(jack.global_position.distance_to(from) <= Balance.ROLL_MOST + 0.1, "rollt %.2f m (Gamepad %s)" % [jack.global_position.distance_to(from), pad])


func test_handling_nobody_gets_locked_in() -> void:
	await _start()
	var jack := _vehicle("Ameise")
	_put(jack, FREE, 0.0)
	_player.enter(jack)
	for x: float in [-1.5, -0.65, 0.65, 1.5]:
		for z: float in [-3.4, -2.2, -1.0, 0.2, 1.4, 2.6, 3.8]:
			if absf(x) > 1.0 or absf(z) > 2.0:
				_pallet(FREE + Vector3(x, 0, z), &"zitronen", 20)
	for z: float in [-1.2, 0.0, 1.2]:
		for x: float in [-1.3, 1.3]:
			_pallet(FREE + Vector3(x, 0, z), &"zitronen", 20)
	await physics_frames(5)
	await _tap(KEY_E)
	check(_player.vehicle == null, "eingesperrt")
	await physics_frames(3)
	check(_player._is_free(_player.global_position + Vector3.UP * 0.02), "steht in der Ware: %s" % _player.global_position)


func test_handling_docking_help_finds_the_pallet() -> void:
	await _start()
	for title: String in ["Ameise", "Gabelstapler"]:
		var vehicle := _vehicle(title)
		var way := signf(vehicle.load_z)
		var pallet: Pallet = null
		for aid: int in [1, 0]:
			if pallet:
				pallet.free()
			pallet = _pallet(FREE, &"zitronen", 4)
			Settings.change(&"einfahren", aid)
			await _approach(vehicle, 0.25, 0.0)
			check((vehicle.pallet_in_reach() == pallet) == (aid == 1), "%s, Hilfe %d: %s neben der Palette" % [title, aid, vehicle.to_local(pallet.global_position)])
		Settings.change(&"einfahren", 1)
		for case: Vector2 in [Vector2(-0.2, 1.5), Vector2(0.2, 1.5), Vector2(0.2, -1.5)]:
			pallet.free()
			pallet = _pallet(FREE, &"zitronen", 4)
			await _approach(vehicle, case.x, case.y)
			check(vehicle.pallet_in_reach() == pallet, "%s verfehlt sie von %s: %s" % [title, case, vehicle.to_local(pallet.global_position)])
		# Wer selbst lenkt, lenkt.
		check(Docking.steer(vehicle, -way, 0.4) == 0.4, "übersteuert den Fahrer")
		check(Docking.steer(vehicle, way, 0.0) == 0.0, "lenkt beim Wegfahren")
		vehicle.grab(Pallet.create(&"aepfel", 2))
		check(Docking.steer(vehicle, -way, 0.0) == 0.0, "lenkt mit Last")
		_player.leave()
		pallet.free()
		_put(vehicle, Vector3(18, 0, 6), 0.0)


func test_handling_continues_where_you_stopped() -> void:
	await _start()
	await _stand(FREE)
	await _lay(FREE + Vector3(3, 0, 0), &"zitronen")
	await _seconds(1.0)
	_player.rig.yaw = 1.2
	_player.rig.pitch = -0.3
	var saved := _game.to_save()
	await _restart(saved)
	check(_player.global_position.distance_to(FREE) < 0.1 and is_equal_approx(_player.rig.yaw, 1.2) and is_equal_approx(_player.rig.pitch, -0.3),
			"steht bei %s, Blick %.2f %.2f" % [_player.global_position, _player.rig.yaw, _player.rig.pitch])
	check(_lying().size() == 1 and _lying()[0].good == &"zitronen", "Kiste am Boden vergessen")
	check(_lying()[0].global_position.distance_to(FREE + Vector3(3, 0, 0)) < 0.5, "Kiste liegt bei %s" % _lying()[0].global_position)
	var lift := _vehicle("Gabelstapler")
	_player.enter(lift)
	saved = _game.to_save()
	await _restart(saved)
	check(_player.vehicle == _vehicle("Gabelstapler"), "sitzt nicht mehr im Stapler")
	# Ältere Spielstände kennen beides nicht.
	saved.erase("player")
	saved.erase("lying")
	await _restart(saved)
	check(_player.vehicle == null and _lying().is_empty(), "alter Spielstand lädt nicht richtig")


func test_handling_never_continues_inside_goods() -> void:
	await _start()
	await _stand(FREE)
	var saved := _game.to_save()
	var crates := []
	crates.resize(Pallet.MAX_CRATES)
	crates.fill(&"aepfel")
	saved.pallets.append([Transform3D(Basis.IDENTITY, FREE), crates, false])
	await _restart(saved)
	check(_player._is_free(_player.global_position + Vector3.UP * 0.02), "steckt in der Palette: %s" % _player.global_position)


func test_handling_keys_can_be_tapped_instead_of_held() -> void:
	await _start()
	Settings.change(&"tasten", 1)
	await _stand(FREE)
	_send(KEY_W, true)
	await _tap(KEY_SHIFT)
	await physics_frames(20)
	check(_player.sprinting, "Antippen rennt nicht")
	await _tap(KEY_SHIFT)
	await physics_frames(5)
	check(not _player.sprinting, "zweites Antippen hält nicht an")
	await _tap(KEY_SHIFT)
	_send(KEY_W, false)
	await physics_frames(5)
	await _hold([KEY_W], 5)
	check(not _player.sprinting, "rennt nach dem Stehenbleiben von selbst weiter")
	await _stand(FREE)
	var pallet := _pallet(FREE + Vector3(0, 0, -1.6), &"zitronen", 8)
	await physics_frames(3)
	_look_at(pallet.top_place().origin)
	await _tap(KEY_E)
	await _seconds(1.6)
	check(_player.carried.size() == 1, "%d nach einem Antippen" % _player.carried.size())


func test_handling_throw_goes_further_the_longer_you_hold() -> void:
	await _start()
	Settings.change(&"zielhilfe", 1)
	for pad: bool in [false, true]:
		var reached := []
		for held: int in [2, 25, 50, 150]:
			var far := 0.0
			for i in 3:
				await _stand(FREE)
				_player.rig.pitch = 0.0
				_player.carry([&"aepfel"] as Array[StringName])
				await _throw(pad, held)
				var crate: LooseCrate = _lying()[0]
				await _until(func() -> bool: return not crate.flying)
				far += FREE.distance_to(crate.global_position) / 3.0
				crate.free()
			reached.append(far)
		check(reached[0] < 1.6, "kurz gedrückt fliegt %.1f m (Gamepad %s)" % [reached[0], pad])
		check(reached[1] > reached[0] + 0.3 and reached[2] > reached[1] + 0.3, "länger halten hilft nicht: %s" % [reached])
		check(absf(reached[3] - reached[2]) < 0.6 and reached[3] < 6.0, "keine Obergrenze: %s" % [reached])
	check(Throwing.speed(1.0, 14.0) < Throwing.speed(1.0, 6.0), "Schweres fliegt so weit wie Leichtes")


func test_handling_throw_can_be_called_off() -> void:
	await _start()
	await _stand(FREE)
	_player.carry([&"aepfel"] as Array[StringName])
	_click(true)
	await physics_frames(20)
	check(_player.throwing.power() > 0.2, "holt nicht aus")
	_player.in_menu = true
	await physics_frames(2)
	_player.in_menu = false
	_click(false)
	await physics_frames(3)
	check(_player.carried.size() == 1 and _lying().is_empty(), "wirft nach dem Menü")
	_player.carry([])
	await _throw(false, 5)
	check(_lying().is_empty(), "wirft mit leeren Händen")


func test_handling_throw_hard_can_break() -> void:
	await _start()
	check(Throwing.chance(4.2) == 0.0 and Throwing.chance(7.0) > 0.1 and Throwing.chance(20.0) == 1.0, "Bruchregel")
	await _stand(FREE)
	for i in 8:
		_player.rig.yaw = i * TAU / 8
		_player.carry([&"aepfel"] as Array[StringName])
		if i % 2 == 0:
			_player.put_down()
		else:
			await _throw(false, 2)
		await _seconds(1.2)
	check(_lying().size() == 8 and not _lying().any(Tidy.is_broken), "sanft abgelegt und kaputt")
	for thing in _lying():
		thing.free()
	var broken := 0
	for i in 40:
		var crate := LooseCrate.drop(_game, &"zitronen", Transform3D(Basis.IDENTITY, FREE + Vector3(0, 1.0, 0)))
		crate.launch(Vector3(0, 1.6, -4.4), Vector3.ZERO)
		await _until(func() -> bool: return crate.broken or not crate.flying)
		broken += int(crate.broken)
		crate.free()
	check(broken > 0 and broken < 25, "%d von 40 kaputt" % broken)


func test_handling_broken_crate_goes_into_the_sack() -> void:
	await _start()
	await _stand(FREE)
	var crate := await _lay(FREE + Vector3(0, 0, -1.2))
	crate.global_position.y = 1.2
	crate.crush()
	for fruit: MeshInstance3D in crate.get_children().slice(2):
		check(fruit.global_position.y + Goods.FRUIT_HIGH < 0.1, "Obst schwebt bei %.2f m" % (fruit.global_position.y + Goods.FRUIT_HIGH))
	crate.global_position.y = 0.13
	await _restart(_game.to_save())
	check(_lying().size() == 1 and Tidy.is_broken(_lying()[0]), "kaputt nicht gespeichert")
	_player.global_position = FREE
	await physics_frames(2)
	_look_at(_lying()[0].global_position)
	await _tap(KEY_E)
	check(_player.carried.is_empty() and _player.tidy.scraps.size() == 1, "Kaputtes in der Hand")


func test_handling_thrown_onto_a_pallet_counts_when_it_lies_well() -> void:
	await _start()
	await _stand(FREE + Vector3(6, 0, 0))
	for case: Array in [[0.05, 0.0, 9], [0.35, 0.0, 8], [0.0, 0.6, 8]]:
		var pallet := _pallet(FREE, &"zitronen", 8)
		await physics_frames(2)
		var place := pallet.next_place()
		var crate := LooseCrate.drop(_game, &"zitronen", place.translated(Vector3(case[0], 0.05, 0)))
		crate.launch(Vector3.ZERO, Vector3.ZERO)
		if case[1]:
			# Verkantet liegen geblieben.
			crate.freeze = true
			crate.rotate_z(case[1])
			_game.settle(crate)
			crate.freeze = false
			crate.flying = false
		await _seconds(1.5)
		check(pallet.crates.size() == case[2], "%s: %d auf der Palette" % [case, pallet.crates.size()])
		if is_instance_valid(crate):
			crate.free()
		pallet.free()


## Aus jeder Richtung dicht vor der Wand, voll ausgeholt: Alles bleibt drin und lässt sich holen.
func test_handling_throw_never_leaves_through_a_wall() -> void:
	await _start()
	# Bis an die Wand gelaufen.
	await _stand(Vector3(-22.6, 0, -10))
	_player.rig.yaw = PI / 2
	await _hold([KEY_W], 60)
	for i in 10:
		_player.rig.yaw = PI / 2 + (i - 5) * 0.25
		_player.rig.pitch = -0.6 + i % 4 * 0.4
		_player.carry([&"gurken"] as Array[StringName])
		_player.throw_crate(1.0)
		await physics_frames(20)
	await _seconds(5.0)
	check(_lying().size() == 10, "%d von 10 noch da" % _lying().size())
	for crate: Node3D in _lying():
		check(crate.global_position.x > Hall.WEST and crate.global_position.y > 0.0 and crate.global_position.y < LooseCrate.HIGHEST, "liegt bei %s" % crate.global_position)


## Regalware: Wein bricht bei hartem Wurf, die Lache bleibt, die Scherben kommen in den Sack und in die Tonne.
func test_handling_thrown_wine_breaks_and_gets_cleaned_up() -> void:
	await _start()
	var many := Goods.unit(&"rotwein")
	var heavy := LooseCrate.drop(_game, &"rotwein", Transform3D(Basis.IDENTITY, FREE), Vector3.ZERO, many)
	check(heavy.size == Stack.block(&"rotwein", many) and is_equal_approx(heavy.mass, Packs.case_kilo(&"rotwein", many)), "Maß und Gewicht des Umkartons fehlen")
	var saved := _game.to_save()
	heavy.free()
	await _restart(saved)
	var back: LooseCrate = _lying()[0]
	check(back.scale.is_equal_approx(Vector3.ONE) and back.size == Stack.block(&"rotwein", many) and back.count == many, "Umkarton nach dem Laden verzerrt oder leerer")
	await _stand(FREE)
	Spills.clear()
	Breakage.last = []
	var throws := 0
	while Breakage.last.is_empty() and throws < 25:
		# Trifft der Wurf eine heile Packung vom Wurf davor, brechen zu Recht zwei.
		for whole in _lying():
			whole.free()
		_player.global_position = FREE
		_player.carry([&"rotwein"] as Array[StringName])
		await _throw(false, 55)
		check(_player.carried.is_empty(), "wirft keine Regalware")
		await _seconds(1.5)
		throws += 1
	check(not Breakage.last.is_empty(), "Wein bricht nie")
	var broken := _lying().filter(Tidy.is_broken)
	check(broken.size() == 1, "%d Reste liegen" % broken.size())
	if broken.is_empty():
		return
	for i in 900:
		await get_tree().physics_frame
		if Spills.is_calm():
			break
	var spilled := Spills.total()
	check(spilled > 0.1, "keine Lache nach dem Bruch")
	_player.global_position = Vector3(broken[0].global_position.x, 0, broken[0].global_position.z + 1.4)
	await physics_frames(2)
	_look_at(broken[0].grip_point())
	await _tap(KEY_E)
	check(_player.tidy.scraps == ([&"rotwein"] as Array[StringName]), "im Sack: %s" % [_player.tidy.scraps])
	var bin: Node3D = get_tree().get_nodes_in_group("bins").filter(func(node: Node) -> bool: return is_ancestor_of(node))[0]
	for i in 8:
		_player.global_position = bin.global_position * Vector3(1, 0, 1) + Vector3(0, 0, 1.7).rotated(Vector3.UP, i * TAU / 8)
		await physics_frames(2)
		_look_at(bin.global_position + Vector3.UP * 0.6)
		if _player.tidy.bin_in_reach():
			break
	await _tap(KEY_E)
	check(_player.tidy.scraps.is_empty(), "Tonne nimmt den Bruch nicht")
	check(Spills.total() > spilled * 0.7, "die Lache verschwindet von selbst")
	# Eine Bahn mit der Scheuersaugmaschine von Hand gefahren.
	var scrubber: Scrubber = _game.find_children("*", "Scrubber", true, false)[0]
	scrubber.global_transform = Transform3D(Basis.IDENTITY, Breakage.last[0] * Vector3(1, 0, 1) + Vector3(0, 0, 3))
	scrubber.set_physics_process(false)
	scrubber.set_working(true)
	for i in 360:
		await get_tree().physics_frame
		scrubber.drive(1.0, 0.0, false, 1.0 / 60)
		scrubber._animate(1.0 / 60)
		if scrubber.wipes():
			scrubber._clean()
	check(Spills.total() < spilled * 0.7 and scrubber.dirty > 0.0, "Maschine wischt nicht: %.2f von %.2f l" % [Spills.total(), spilled])


## Beule, Riss, geplatzt: Je härter der Aufprall, desto schlimmer sieht die Packung aus, und so bleibt sie nach dem Laden.
func test_handling_hard_landings_leave_marks() -> void:
	await _start()
	var crate := await _lay(FREE, &"toilettenpapier")
	var whole := crate._look.mesh
	_game.land(crate, Vector3(0, -2, 0))
	check(crate.damage == PackModels.Damage.WHOLE and crate._look.mesh == whole, "sanft aufgesetzt und verbeult")
	_game.land(crate, Vector3(0, -Balance.PACK_DENT.x - 0.1, 0))
	check(crate.is_queued_for_deletion() or crate.damage == PackModels.Damage.DENTED and crate._look.mesh != whole, "keine Beule: %d" % crate.damage)
	crate.free()
	crate = await _lay(FREE, &"toilettenpapier")
	crate.damage = PackModels.Damage.TORN
	_game.land(crate, Vector3(0, -1, 0))
	check(crate.damage == PackModels.Damage.TORN, "der Riss heilt von selbst")
	await _restart(_game.to_save())
	check(_lying().size() == 1 and _lying()[0].damage == PackModels.Damage.TORN, "der Riss ist nach dem Laden weg")


## Ausholen: Schweres dauert länger, Punkte zeigen den Anfang der Bahn, und im Lauf fliegt es weiter.
func test_handling_throw_shows_its_way_and_weight() -> void:
	await _start()
	await _stand(FREE)
	var dots := _player.throwing._dots
	var powers: Array[float] = []
	for good: StringName in [&"tee", &"bierkasten"]:
		_player.carry([good] as Array[StringName])
		_click(true)
		await physics_frames(25)
		powers.append(_player.throwing.power())
		await get_tree().process_frame
		check(dots.visible, "keine Flugbahn beim Ausholen")
		check(_player.rig.strain < -0.5, "der Blick zieht sich nicht zusammen")
		_player.carried.clear()
		_player._show_carried()
		_click(false)
		await physics_frames(3)
	check(powers[0] > powers[1] * 1.2, "leicht %.2f, schwer %.2f" % powers)
	await get_tree().process_frame
	check(not dots.visible, "Flugbahn bleibt stehen")
	Settings.change(&"zielhilfe", 0)
	_player.carry([&"aepfel"] as Array[StringName])
	_click(true)
	await physics_frames(25)
	await get_tree().process_frame
	check(not dots.visible, "Flugbahn trotz ausgeschalteter Hilfe")
	Settings.change(&"zielhilfe", 1)
	_click(false)
	var still := _player.throwing.push(1.0, 12.0)
	_player.velocity = Vector3(0, 0, -4)
	check(_player.throwing.push(1.0, 12.0).z < still.z - 3.0, "der eigene Lauf zählt nicht")


## Knapp neben die bestellte Ware geschaut: Gemeint ist trotzdem sie. Ohne Zielhilfe zählt der genaue Blick.
func test_handling_ordered_goods_win_beside_others() -> void:
	await _start()
	_game.orders.resize(1)
	_game.orders[0].lines = {&"aepfel": 8}
	_put(_vehicle("Ameise"), FREE + Vector3(-4, 0, 3), 0.0)
	_vehicle("Ameise").grab(Pallet.create())
	var other := _pallet(FREE + Vector3(-0.45, 0, -1.4), &"gurken", 12)
	var wanted := _pallet(FREE + Vector3(0.45, 0, -1.4), &"aepfel", 12)
	await _stand(FREE)
	_look_at(FREE + Vector3(-0.1, 0.5, -1.2))
	check(_player.find_target() == wanted, "greift daneben: %s" % _player.prompt())
	_look_at(FREE + Vector3(-0.6, 0.5, -1.2))
	check(_player.find_target() == other, "die andere Ware ist nicht mehr zu greifen: %s" % _player.prompt())
	_look_at(FREE + Vector3(-0.1, 0.5, -1.2))
	Settings.change(&"zielhilfe", 0)
	check(_player.find_target() == other, "hilft trotz ausgeschalteter Zielhilfe")
	Settings.change(&"zielhilfe", 1)
	# Mit dem Stick reicht es weiter.
	_look_at(FREE + Vector3(-0.16, 0.5, -1.2))
	check(_player.find_target() == other, "Maus: greift zu weit herüber")
	Pad.active = true
	check(_player.find_target() == wanted and Assist.PAD_SNAP > 1.0, "Gamepad: greift daneben")
	Pad.active = false


## Bestellt heißt warten statt noch einmal bestellen, und bei vollem Wareneingang geht es erst ans Einlagern.
func test_handling_guide_after_ordering() -> void:
	await _start()
	_game.lend_forklift()
	_game.money = 5000
	_game.orders.resize(1)
	_game.orders[0].lines = {&"aepfel": 8}
	for pallet: Pallet in get_tree().get_nodes_in_group("pallets"):
		if &"aepfel" in pallet.crates:
			pallet.free()
	var jack := _vehicle("Ameise")
	_put(jack, FREE, 0.0)
	jack.grab(Pallet.create())
	await _stand(FREE + Vector3(1.5, 0, 0))
	check(Guide.next_step(_game).get("key", "") == "Tab", "fehlt: %s" % Guide.next_step(_game))
	check(_game.order_goods(&"aepfel"), "Bestellung abgelehnt")
	var step := Guide.next_step(_game)
	check(step.text == "Äpfel unterwegs" and not step.has("key") and step.at.is_finite(), "bestellt: %s" % step)
	_game._reserved.clear()
	_game._coming.clear()
	for slot in _game.free_inbound_slots():
		_game._add_pallet([&"mehl", &"mehl"], Hall.inbound_place(slot)).fresh = true
	step = Guide.next_step(_game)
	check(step.text == "Wareneingang voll: Gabelstapler holen und einlagern" and step.at.is_finite(), "voll: %s" % step)


## „R  drehen“ mitten im Hinweis heißt auf dem Gamepad anders.
func test_handling_second_key_is_named_for_the_pad() -> void:
	await _start()
	var hud: Hud = _game.get_node("Hud")
	var text := "E  Mehl abstellen   ·   R  drehen"
	check(hud._second_key(text) == text, "Tastatur: %s" % hud._second_key(text))
	_pad(JOY_BUTTON_DPAD_LEFT, true)
	_pad(JOY_BUTTON_DPAD_LEFT, false)
	await physics_frames(2)
	check(Pad.active and "R  " not in hud._second_key(text) and Pad.cap("turn_pack") in hud._second_key(text), "Gamepad: %s" % hud._second_key(text))


## Der Stapel zwischen den Warenausgängen: von beiden Enden zu greifen, der Wegweiser schickt nach dem Verladen dorthin,
## gebaut wird dort nichts.
func test_handling_empty_pallets_wait_beside_the_gates() -> void:
	await _start()
	var jack := _vehicle("Ameise")
	for side: float in [-1.0, 1.0]:
		_put(jack, Hall.EMPTY_ASIDE + Vector3(side * jack.load_z, 0, 0), -side * PI / 2)
		await physics_frames(2)
		check(jack.empty_stack_in_reach(), "von der Seite %d nicht zu greifen" % side)
		check(jack.fork_task().do == &"pick_empty", "Aufgabe: %s" % jack.fork_task())
	_put(jack, Hall.EMPTY_ASIDE + Vector3(0, 0, -jack.load_z), 0.0)
	await physics_frames(2)
	check(not jack.empty_stack_in_reach(), "quer zu den Brettern gegriffen")
	_player.enter(jack)
	_put(jack, Vector3(Hall.OUTBOUND_GATES[1], 0, -12), PI)
	check(Guide.next_step(_game).at == Hall.EMPTY_ASIDE, "nach dem Verladen: %s" % Guide.next_step(_game))
	_put(jack, Vector3(3, 0, -3), PI)
	check(Guide.next_step(_game).at == Hall.EMPTY_STACK, "aus der Halle: %s" % Guide.next_step(_game))
	var planner: Planner = _game.get_node("Planner")
	check(planner.problem(&"regal", Hall.EMPTY_ASIDE + Vector3(3, 0, 0), 0.0) != "", "Regal vor dem Stapel erlaubt")


## Wer dort schon ein Regal stehen hat, behält es; der Stapel weicht.
func test_handling_old_racks_keep_their_place_beside_the_gates() -> void:
	await _start()
	_game.add_store(&"regal", Hall.EMPTY_ASIDE, 0.0)
	await _restart(_game.to_save())
	check(not _game.hall.has_aside and _game.hall.empty_stacks().size() == 1, "Stapel steht im Regal")
	for store: Store in get_tree().get_nodes_in_group("stores"):
		if store.global_position.distance_to(Hall.EMPTY_ASIDE) < 0.5:
			store.free()
	await _restart(_game.to_save())
	check(_game.hall.has_aside, "Der Platz ist frei, der Stapel fehlt")


## Palette, Fahrzeug, Ware oder Figur aus einem älteren Stand stecken nicht im Stapel: Er kommt erst, wenn der Platz
## frei ist. Wer beim Speichern nur mit der Gabel darin steht oder daneben, behält ihn.
func test_handling_old_things_keep_their_place_beside_the_gates() -> void:
	await _start()
	var side := Basis(Vector3.UP, PI / 2)
	var clean := _game.to_save()
	clean.pallets = clean.pallets.filter(func(entry: Array) -> bool: return entry[0].origin.distance_to(Hall.EMPTY_ASIDE) > 4.0)
	var crates: Array = clean.pallets[0][1]
	var jack: int = clean.vehicles.map(func(entry: Array) -> String: return entry[0]).find("BT")
	var reach := _vehicle("Ameise").load_z
	for case: Array in [
			["Palette", Transform3D(side, Hall.EMPTY_ASIDE), false],
			["Palette", Transform3D(side.rotated(Vector3.UP, 0.7), Hall.EMPTY_ASIDE + Vector3(0.6, 0, 0.4)), false],
			["Palette", Transform3D(side, Hall.EMPTY_ASIDE + Vector3(0, 0, 0.85)), true],
			["Ameise", Transform3D(side, Hall.EMPTY_ASIDE), false],
			["Ameise", Transform3D(side, Hall.EMPTY_ASIDE - side.z * reach), true],
			["Figur", Transform3D(side, Hall.EMPTY_ASIDE), false],
			["Figur", Transform3D(side, Hall.EMPTY_ASIDE + Vector3(0, 0, 1.0)), true]]:
		var save := clean.duplicate(true)
		match case[0]:
			"Palette": save.pallets.append([case[1], crates, false, false, false])
			"Ameise": save.vehicles[jack][1] = case[1]
			"Figur": save.player = [case[1].origin, 0.0, 0.0, -1]
		var told := "%s bei %s" % [case[0], case[1].origin - Hall.EMPTY_ASIDE]
		await _restart(save)
		check(_game.hall.has_aside == case[2], "%s: zweiter Stapel %s" % [told, _game.hall.has_aside])
		var now := _game.to_save()
		check(now.pallets.size() == save.pallets.size() and now.vehicles.size() == save.vehicles.size(), "%s: Etwas fehlt" % told)
		if case[0] == "Ameise":
			check(now.vehicles[jack][1].origin.distance_to(case[1].origin) < 0.05, "%s: verrückt" % told)
	await _restart(clean)
	check(_game.hall.has_aside, "Der Platz ist frei, der Stapel fehlt")


## Kurzes Gegenlenken und Rückwärtsfahren kosten kein Tempo, erst ein gehaltener Einschlag. Ladung wackelt nicht
## schon in der Kurve, wohl aber, wer darin hart bremst.
func test_handling_only_held_curves_slow_down() -> void:
	await _start()
	var jack := _vehicle("Ameise")
	jack.set_physics_process(false)
	_put(jack, FREE, 0.0)
	for i in 240:
		await physics_frames(1)
		jack.global_transform = Transform3D(Basis.IDENTITY, FREE)
		jack.drive(1.0, 1.0 if i % 40 < 6 else 0.0, false, 1.0 / 60)
	check(jack.speed > jack.max_forward * 0.88, "Antippen bremst auf %.2f" % jack.speed)
	jack.speed = 0.0
	for i in 240:
		await physics_frames(1)
		jack.global_transform = Transform3D(Basis.IDENTITY, FREE)
		jack.drive(-1.0, 1.0, false, 1.0 / 60)
	check(jack.speed < -jack.max_reverse * 0.95, "rückwärts nur %.2f" % jack.speed)
	jack.grab(_pallet(FREE + Vector3(3, 0, 0), &"wasser", 40))
	jack.speed = 0.0
	var worst := 0.0
	for i in 240:
		await physics_frames(1)
		jack.global_transform = Transform3D(Basis.IDENTITY, FREE)
		jack.drive(1.0, 1.0, false, 1.0 / 60)
		worst = maxf(worst, jack.force)
	check(worst < Balance.RIDE_MOST * Balance.RIDE_UNBONDED, "Schon die Kurve rüttelt: %.1f" % worst)
	jack.drive(0.0, 1.0, true, 1.0 / 60)
	check(jack.force > Balance.RIDE_MOST * Balance.RIDE_UNBONDED, "Vollbremsung in der Kurve rüttelt nicht: %.1f" % jack.force)


## Der Stick zielt in der Mitte ruhig und dreht bei vollem Ausschlag nach kurzer Zeit schneller.
func test_handling_full_stick_turns_faster() -> void:
	await _start()
	var turned: Array[float] = []
	for push: float in [0.85, 1.0]:
		await _stand(FREE)
		var event := InputEventJoypadMotion.new()
		event.axis = JOY_AXIS_RIGHT_X
		event.axis_value = push
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		for i in 30:
			await get_tree().process_frame
		var before := _player.rig.yaw
		for i in 10:
			await get_tree().process_frame
		turned.append(absf(wrapf(_player.rig.yaw - before, -PI, PI)))
		event.axis_value = 0.0
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await physics_frames(2)
	check(turned[1] > turned[0] * 1.9, "85 %%: %.2f, voll: %.2f" % turned)


## Schwere Ladung fährt träger an und bremst länger als leichte, und bei vollem Einschlag wird jedes Fahrzeug von selbst langsamer.
func test_handling_load_and_curves_are_felt() -> void:
	await _start()
	var jack := _vehicle("Ameise")
	jack.set_physics_process(false)
	var speeds: Array[float] = []
	var stops: Array[float] = []
	for load: Array in [[&"toilettenpapier", 6], [&"wasser", 40]]:
		_put(jack, FREE, 0.0)
		var pallet := _pallet(FREE + Vector3(3, 0, 0), load[0], load[1])
		jack.grab(pallet)
		for i in 40:
			await physics_frames(1)
			jack.drive(1.0, 0.0, false, 1.0 / 60)
		speeds.append(jack.speed)
		_put(jack, FREE, 0.0)
		jack.speed = 2.0
		for i in 120:
			await physics_frames(1)
			jack.drive(0.0, 0.0, true, 1.0 / 60)
		stops.append(FREE.distance_to(jack.global_position))
		jack.load_pallet.free()
		jack.load_pallet = null
	check(speeds[0] > speeds[1] + 0.2, "Tempo leicht %.2f, schwer %.2f" % speeds)
	check(stops[1] > stops[0] * 1.15, "Bremsweg leicht %.2f, schwer %.2f" % stops)
	_put(jack, FREE, 0.0)
	for i in 240:
		await physics_frames(1)
		jack.drive(1.0, 1.0, false, 1.0 / 60)
	check(jack.speed < jack.max_forward * (jack.curve + 0.05), "rast mit %.2f durch die Kurve" % jack.speed)


func test_handling_staff_steps_aside_for_a_thrown_crate() -> void:
	await _start()
	_game.progress.owned[&"personal"] = 1
	await physics_frames(20)
	var member := _game.crew.members()[0]
	member.position = FREE
	member.rest(FREE)
	await physics_frames(20)
	var crate := LooseCrate.drop(_game, &"aepfel", Transform3D(Basis.IDENTITY, FREE + Vector3(1.6, 1.2, 0.1)))
	crate.flying = true
	crate.linear_velocity = Vector3(-4, 1.5, 0)
	var stepped := 0.0
	for i in 40:
		await physics_frames(1)
		stepped = maxf(stepped, member.position.distance_to(FREE))
	check(stepped > 0.1, "weicht nur %.2f m aus" % stepped)


func test_handling_call_upgrade_waits_for_its_level() -> void:
	await _start()
	var progress := _game.progress
	progress.owned[&"ameise_tempo"] = 1
	_game.money = 200000
	for step in 3:
		progress.level = [7, 12, 17][step] - 1
		check(not progress.is_open(&"ruf") and not _game.buy_upgrade(&"ruf"), "Stufe %d zu früh zu kaufen" % (step + 1))
		check(progress.needed(&"ruf") == [7, 12, 17][step], "falsche Lagerstufe für Stufe %d" % (step + 1))
		progress.level += 1
		var before := _game.money
		check(_game.buy_upgrade(&"ruf") and before - _game.money == [1200, 5000, 25000][step], "Stufe %d kostet %d" % [step + 1, before - _game.money])
	check(progress.is_maxed(&"ruf") and progress.is_unlocked(&"ruf"), "voll und gesperrt")


func test_handling_calm_picture_keeps_the_view() -> void:
	await _start()
	Settings.change(&"bewegung", 0)
	var bike := _vehicle("Fahrrad")
	_put(bike, FREE + Vector3(0, 0, 8), 0.0)
	_player.enter(bike)
	await _hold([KEY_W], 120)
	await get_tree().process_frame
	check(bike.speed > 3.0 and is_equal_approx(_player.rig.camera.fov, float(Settings.value(&"sichtfeld"))), "Sichtfeld %.1f" % _player.rig.camera.fov)


func test_handling_sorts_a_mess_piece_by_piece() -> void:
	await _start()
	_order({&"aepfel": 4})
	_put(_vehicle("Ameise"), FREE + Vector3(7, 0, 0), 0.0)
	_vehicle("Ameise").grab(Pallet.create())
	for pad: bool in [false, true]:
		_player.carry([])
		await _stand(FREE)
		var bin := _bin(FREE + Vector3(0, 0, -3.0))
		for i in 9:
			var at := FREE + Vector3(-0.7 + i % 3 * 0.7, 0, -0.9 - i / 3 * 0.6)
			if i % 2 == 0:
				_scrap(at, 1)
			else:
				await _lay(at)
		await get_tree().process_frame
		await get_tree().process_frame
		var signs := _player.tidy._signs.filter(func(it: GlyphSprite) -> bool: return it.visible)
		var broken := signs.filter(func(it: GlyphSprite) -> bool: return it.id == &"tonne" and it.modulate == Tidy.BROKEN)
		# Nur über dem Nächsten: Ein ganzer Haufen Zeichen verdeckt, was da liegt.
		var near := _lying().map(func(thing: Node3D) -> float: return _player.tidy._far(thing))
		near.sort()
		check(signs.size() == Assist.SIGNS and broken.size() == 2, "%d Zeichen, %d davon für Kaputtes" % [signs.size(), broken.size()])
		check(signs.all(func(it: GlyphSprite) -> bool: return Vector2(it.global_position.x - FREE.x, it.global_position.z - FREE.z).length() < near[Assist.SIGNS] + 0.1), "Zeichen über Entferntem")
		var presses := 0
		var whole: Array[StringName] = []
		while not _lying().is_empty() and presses < 20:
			_look_at(_lying()[0].grip_point())
			await _press(pad, KEY_E, JOY_BUTTON_X)
			await physics_frames(2)
			presses += 1
			whole.append_array(_player.carried)
			_player.carry([])
		check(presses == 9, "%d Griffe für 9 Teile (Gamepad %s)" % [presses, pad])
		check(whole.size() == 4 and not &"gurken" in whole, "in der Hand: %s (Gamepad %s)" % [whole, pad])
		_look_at(bin.global_position)
		await _press(pad, KEY_E, JOY_BUTTON_X)
		check(_player.tidy.scraps.is_empty(), "noch %d Bruch im Sack (Gamepad %s)" % [_player.tidy.scraps.size(), pad])
		bin.free()


func test_handling_broken_things_need_a_bin() -> void:
	await _start()
	await _stand(FREE)
	_scrap(FREE + Vector3(0, 0, -1.2), Assist.SACK + 3)
	_look_at(_lying()[0].grip_point())
	await physics_frames(2)
	check(_player.prompt() == "E  %s einsammeln   ·   kaputt" % Goods.title(_lying()[0].good), _player.prompt())
	await _hold([KEY_E], 60)
	check(_player.tidy.scraps.size() == 1, "gehalten: %d im Sack" % _player.tidy.scraps.size())
	for i in Assist.SACK + 1:
		await _tap(KEY_E)
	check(_player.tidy.scraps.size() == Assist.SACK and _player.tidy._sack.visible, "%d im Sack" % _player.tidy.scraps.size())
	check(_player.find_target() == null and _player.prompt() == "", "voller Sack, trotzdem: %s" % _player.prompt())
	var saved := _game.to_save()
	check((saved.scraps as Array).size() == Assist.SACK, "Sack nicht gespeichert")
	var bin := _bin(FREE + Vector3(0, 0, -3.0))
	check(Guide.next_step(_game).get("sign", &"") == &"tonne" or Guide._carrier(_player) == null, "Wegweiser führt nicht zum Behälter")
	check(_player.prompt() == "E  Wegwerfen", _player.prompt())
	_player.rig.yaw = PI
	check(_player.tidy.bin_in_reach() == null, "wirft hinter sich")
	_player.rig.yaw = 0.0
	var thrown := [0]
	_player.tidy.emptied.connect(func(count: int) -> void: thrown[0] += count)
	await _seconds(0.1)
	await _tap(KEY_E)
	check(thrown[0] == Assist.SACK and _player.tidy.scraps.is_empty() and not _player.tidy._sack.visible, "%d weggeworfen" % thrown[0])
	check(_player.find_target() != null, "den Rest nicht mehr zu greifen")
	bin.free()
	await _restart(saved)
	check(_player.tidy.scraps.size() == Assist.SACK, "Sack nach dem Laden leer")


func test_handling_signs_can_be_turned_off() -> void:
	await _start()
	await _stand(FREE)
	_scrap(FREE + Vector3(0, 0, -1.2), 1)
	await get_tree().process_frame
	await get_tree().process_frame
	check(_player.tidy._signs.any(func(it: GlyphSprite) -> bool: return it.visible), "kein Zeichen über Kaputtem")
	Settings.change(&"zielhilfe", 0)
	await get_tree().process_frame
	await get_tree().process_frame
	check(not _player.tidy._signs.any(func(it: GlyphSprite) -> bool: return it.visible), "Zeichen trotz abgeschalteter Hilfe")


func test_handling_nothing_stays_behind_racks() -> void:
	await _start()
	await _stand(FREE + Vector3(6, 0, 0))
	# Ringsum volle Paletten, dicht an dicht: Von keiner Seite kommt eine Hand hin.
	for x: float in [-0.9, 0.0, 0.9]:
		for z: float in [-1.3, 1.3]:
			_pallet(FREE + Vector3(x, 0, z), &"zitronen", Pallet.MAX_CRATES)
	for x: float in [-0.9, 0.9]:
		_pallet(FREE + Vector3(x, 0, 0), &"zitronen", Pallet.MAX_CRATES)
	await physics_frames(3)
	var crate := await _lay(FREE)
	var shard := _scrap(FREE, 1)
	var free := await _lay(FREE + Vector3(4, 0, 0))
	check(not _player.tidy.can_be_reached(crate.grip_point()), "schon erreichbar, Test taugt nicht")
	await _seconds(4.0)
	for thing: Node3D in [crate, shard]:
		check(_player.tidy.can_be_reached(thing.grip_point()), "unerreichbar bei %s" % thing.global_position)
		check(thing.global_position.distance_to(FREE) < 3.3 and absf(thing.global_position.y) < 0.4, "zu weit weg: %s" % thing.global_position)
	check(not crate.freeze, "Kiste bleibt starr")
	check(free.global_position.distance_to(FREE + Vector3(4, 0, 0)) < 0.2, "verschiebt, was gut erreichbar liegt")


func test_handling_takes_back_what_is_wrong() -> void:
	await _start()
	var jack := _vehicle("Ameise")
	_put(jack, FREE, 0.0)
	var pallet := Pallet.create()
	jack.grab(pallet)
	_order({&"aepfel": 8})
	for pad: bool in [false, true]:
		_player.carry([])
		pallet.crates.assign([&"aepfel", &"aepfel", &"zitronen", &"aepfel", &"zitronen", &"aepfel"])
		pallet._refresh()
		await _stand(FREE + Vector3(-1.4, 0, 0.8))
		# Ein Druck nimmt die Kiste, die man ansieht: erst die obere falsche, dann die untere.
		for i: int in [4, 2]:
			_look_at((pallet.global_transform * pallet._place_of(i)).origin + Vector3.UP * 0.12)
			await physics_frames(3)
			check(_player.prompt().begins_with("E  %s zurücknehmen" % Goods.title(&"zitronen")), _player.prompt())
			await _press(pad, KEY_E, JOY_BUTTON_X)
			check(_player.carried == ([&"zitronen"] as Array[StringName]), "in der Hand: %s" % [_player.carried])
			_player.carry([])
		check(pallet.crates == ([&"aepfel", &"aepfel", &"aepfel", &"aepfel"] as Array[StringName]), "auf der Palette: %s" % [pallet.crates])
	var home := _pallet(FREE + Vector3(-3.5, 0, 0.8), &"zitronen", 4)
	await _stand(FREE + Vector3(-2.2, 0, 0.8))
	_player.carry([&"zitronen"])
	_look_at(home.top_place().origin)
	await physics_frames(3)
	await _tap(KEY_E)
	check(_player.carried.is_empty() and home.crates.size() == 5, "nicht zurückgelegt: %s" % [_player.carried])


func test_handling_early_tap_lifts_the_pallet() -> void:
	await _start()
	for title: String in ["Ameise", "Gabelstapler"]:
		for aid: int in [1, 0]:
			Settings.change(&"einfahren", aid)
			var vehicle := _vehicle(title)
			var way := signf(vehicle.load_z)
			var pallet := _pallet(FREE, &"zitronen", 4)
			_put(vehicle, FREE + Vector3(0, 0, -way * (absf(vehicle.load_z) + 1.1)), 0.0)
			_player.enter(vehicle)
			vehicle.fork_height = 0.0
			await physics_frames(3)
			check(vehicle.pallet_in_reach() == null, "schon in Reichweite")
			var gas := KEY_S if way > 0.0 else KEY_W
			_send(gas, true)
			await _hold([KEY_R], 5)
			await _seconds(1.2)
			_send(gas, false)
			check((vehicle.load_pallet == pallet) == (aid == 1), "%s, Hilfe %d: %s auf der Gabel" % [title, aid, vehicle.load_pallet])
			vehicle.speed = 0.0
			_player.leave()
			if vehicle.load_pallet:
				vehicle.load_pallet = null
				vehicle._load_shape.disabled = true
			pallet.free()
			_put(vehicle, Vector3(18, 0, 6), 0.0)


func test_handling_feels_when_the_fork_sits() -> void:
	await _start()
	var jack := _vehicle("Ameise")
	_pallet(FREE, &"zitronen", 4)
	await _approach(jack, 0.0, 0.0)
	check(jack._seated, "sitzt und merkt es nicht")
	await _hold([KEY_W], 60)
	check(not jack._seated, "fährt weg und sitzt noch immer")


func test_handling_wedged_vehicles_come_free() -> void:
	await _start()
	var jack := _vehicle("Ameise")
	for aid: int in [0, 1]:
		Settings.change(&"einfahren", aid)
		_put(jack, FREE, 0.3)
		_player.enter(jack)
		# Vorn und hinten etwas Festes, das in das Fahrzeug ragt: Von selbst geht es nicht vor und nicht zurück.
		var ahead := -jack.global_basis.z
		var stuck: Array[Node] = [_block(FREE + ahead * 1.68), _block(FREE - ahead * 0.81)]
		await physics_frames(3)
		for i in 3:
			await _hold([KEY_W], 40)
			await _hold([KEY_S], 40)
		await _seconds(0.6)
		var moved := jack.global_position.distance_to(FREE)
		check((moved > Assist.WEDGE_MOVE) == (aid == 1), "Hilfe %d: %.2f m bewegt" % [aid, moved])
		if aid == 1:
			check(not jack.would_hit(0.0, Vector3.ZERO), "steckt noch immer")
		_player.leave()
		for each in stuck:
			each.free()


## Ein fester Klotz, so groß wie eine hohe Palette.
func _block(at: Vector3) -> StaticBody3D:
	var result := StaticBody3D.new()
	result.collision_layer = Layers.WORLD
	_game.add_child(result)
	Geo.collider(result, Vector3(0.8, 1.6, 1.2), Vector3.UP * 0.8)
	result.global_position = at
	return result


func test_handling_a_wall_is_no_wedge() -> void:
	await _start()
	var jack := _vehicle("Ameise")
	_put(jack, Vector3(Hall.WEST + 1.4, 0, -4), PI / 2)
	_player.enter(jack)
	await _hold([KEY_W], 240)
	check(jack.global_position.x > Hall.WEST and absf(jack.global_position.z + 4) < 0.1, "rutscht an der Wand weg: %s" % jack.global_position)


func test_handling_waypoint_does_not_ask_to_get_off_while_loading() -> void:
	await _start()
	var jack := _vehicle("Ameise")
	_put(jack, FREE, 0.0)
	jack.grab(Pallet.create())
	_player.enter(jack)
	_order({&"aepfel": 2})
	await physics_frames(3)
	var crate := await _lay(_player.global_position + Vector3(-1.6, 0, -0.3))
	_look_at(crate.global_position)
	check(_player.crate_beside() == crate, "Kiste nicht gemeint")
	check(not Guide.next_step(_game).has("key"), "Wegweiser zeigt E zum Absteigen, während E auflädt")
	_player.rig.yaw += PI
	check(Guide.next_step(_game).get("key", "") == "E", "ohne Kiste im Blick fehlt das Absteigen")


func test_handling_call_needs_the_upgrade() -> void:
	await _start()
	var jack := _far_jack()
	for pad: bool in [false, true]:
		await _press(pad, KEY_T, JOY_BUTTON_DPAD_UP)
		await _seconds(0.5)
		check(jack.pilot == null and _game.summon.state == Summon.STANDS and jack.speed == 0.0, "kommt ohne Ausbau (Gamepad %s)" % pad)


func test_handling_called_jack_comes_beside_you() -> void:
	await _start()
	for pad: bool in [false, true]:
		for start: Array in [[Vector3(0, 0, 9), 0.0], [Vector3(0, 0, 9), PI], [Vector3(-6, 0, -9), PI / 2]]:
			var jack := _far_jack(start[0], start[1])
			_game.progress.owned[&"ruf"] = 2
			await _stand(FREE)
			var touched := [0]
			var note := func(_force: float) -> void: touched[0] += 1
			jack.jolted.connect(note)
			await _press(pad, KEY_T, JOY_BUTTON_DPAD_UP)
			check(_game.summon.state != Summon.STANDS and jack.pilot != null, "kein Aufbruch (Gamepad %s)" % pad)
			var fastest := 0.0
			var heard := false
			for i in 1500:
				await physics_frames(1)
				fastest = maxf(fastest, absf(jack.speed))
				heard = heard or jack.sounds.alone.playing and not jack.sounds.motor.playing
				if _game.summon.state == Summon.STANDS:
					break
			var away := jack.load_point().distance_to(_player.global_position)
			check(_game.summon.state == Summon.STANDS and away < 2.3 and away > 0.9, "von %s: hält %.1f m neben einem" % [start, away])
			check(touched[0] == 0 and jack.load_pallet.crates.size() == 6, "stößt an")
			check(heard, "klingt unterwegs wie mit Fahrer")
			check(fastest < jack.max_forward * 0.85 and fastest > 0.8, "fährt %.1f m/s" % fastest)
			check(_player.global_position.distance_to(FREE) < 0.1, "schiebt einen weg")
			jack.jolted.disconnect(note)


## Steht er auf einem leeren Platz der Warenreihe, böte sich beim Aufsteigen das Einlagern an, und er steckt zwischen der Ware.
func test_handling_called_jack_keeps_off_the_empty_places() -> void:
	await _start()
	_game.progress.owned[&"ruf"] = 2
	var emptied := 0
	for spot: Vector3 in [Vector3(-10.5, 0, 1.4), Vector3(-9.8, 0, 0.8), Vector3(-12.1, 0, 1.4), Vector3(-10.3, 0, 3.7)]:
		# Ringsum ist gerade alles ausverkauft.
		for store: Store in get_tree().get_nodes_in_group("stores"):
			for index in store.slots.size():
				if store.slots[index] and store.slot_transform(index).origin.distance_to(spot) < 2.5:
					store.slots[index].free()
					store.slots[index] = null
					emptied += 1
		var jack := _far_jack(Vector3(-8.2, 0, -2.2), 1.96)
		await _stand(spot)
		await _tap(KEY_T)
		await _until_it_stands(1800)
		check(jack.load_point().distance_to(spot) < 2.9, "kommt nicht zu %s" % spot)
		for store: Store in get_tree().get_nodes_in_group("stores"):
			for index in store.slots.size():
				var place := store.slot_transform(index).origin
				if place.y < 0.5 and place.distance_to(spot) < 5.0:
					var near := jack.load_point().distance_to(Vector3(place.x, jack.load_point().y, place.z))
					check(near > 0.5, "hält bei %s nur %.1f m neben einem Bodenplatz" % [spot, near])
	check(emptied > 3, "keine leeren Plätze geprüft")


## Gepackt wird von beiden Längsseiten: Dicht am Regal käme man an eine davon nicht heran.
func test_handling_called_jack_leaves_room_on_both_sides() -> void:
	await _start()
	_game.progress.owned[&"ruf"] = 2
	var query := PhysicsShapeQueryParameters3D.new()
	var room := BoxShape3D.new()
	room.size = WayFinder.SIDE_ROOM
	query.shape = room
	query.collision_mask = Layers.WORLD
	for spot: Vector3 in [Vector3(8, 0, 0.5), Vector3(8, 0, 2), Vector3(-9, 0, 0.5), FREE]:
		var jack := _far_jack(Vector3(-8.2, 0, -2.2), 1.96)
		await _stand(spot)
		await _tap(KEY_T)
		await _until_it_stands(1800)
		check(jack.load_point().distance_to(spot) < 2.9, "kommt nicht zu %s" % spot)
		var basis := Basis(Vector3.UP, jack.global_rotation.y)
		for side: float in [-1.0, 1.0]:
			var at := jack.load_point() + basis.x * side * (Pallet.SIZE.x / 2 + room.size.x / 2 + 0.05)
			query.transform = Transform3D(basis, Vector3(at.x, room.size.y / 2 + 0.1, at.z))
			var hits := _player.get_world_3d().direct_space_state.intersect_shape(query, 1)
			check(hits.is_empty(), "bei %s kommt man an eine Seite nicht heran: BT %s, Drehung %.2f, im Weg %s" % [spot, jack.global_position, jack.global_rotation.y,
					"" if hits.is_empty() else str(hits[0].collider.get_path()) + str(hits[0].collider.global_position)])


func test_handling_called_jack_goes_around_and_stops_for_people() -> void:
	await _start()
	var jack := _far_jack(Vector3(0, 0, 9), 0.0)
	_game.progress.owned[&"ruf"] = 2
	await _stand(FREE)
	var wall: Array[Pallet] = []
	for x in range(-3, 4):
		wall.append(_pallet(Vector3(x * 0.9, 0, 2), &"zitronen", 12))
	await _tap(KEY_T)
	# Gemessen: rund 1750 Bilder um die Reihe herum.
	await _until_it_stands(2700)
	check(jack.load_point().distance_to(_player.global_position) < 2.5, "nicht um die Reihe herum: %s" % jack.global_position)
	for pallet in wall:
		pallet.free()
	# Wer sich in den Weg stellt, wird nicht angefahren.
	_put(jack, Vector3(0, 0, 9), 0.0)
	await _tap(KEY_T)
	while jack.global_position.z > 6.0:
		await physics_frames(1)
	_player.global_position = jack.global_position + Vector3(0, 0, -2.6)
	await _seconds(2.0)
	var gap := jack.to_local(_player.global_position)
	check(-gap.z > 1.2 or absf(gap.x) > 0.6, "fährt in den Spieler: %s" % gap)


func test_handling_called_jack_gives_up_when_shut_in() -> void:
	await _start()
	var jack := _far_jack(Vector3(0, 0, 6), 0.0)
	_game.progress.owned[&"ruf"] = 2
	await _stand(FREE)
	for i in 14:
		var around := Vector3(2.6, 0, 0).rotated(Vector3.UP, i * TAU / 14.0)
		_pallet(Vector3(0, 0, 6.3) + around, &"zitronen", 16).rotation.y = i * TAU / 14.0
	await _tap(KEY_T)
	await _until_it_stands(2400)
	check(_game.summon.state == Summon.STANDS and jack.pilot == null, "versucht es ewig")
	check(not jack.load_pallet.jolted, "rempelt dabei")


func test_handling_second_press_stops_the_jack() -> void:
	await _start()
	var jack := _far_jack()
	_game.progress.owned[&"ruf"] = 1
	await _stand(FREE)
	await _tap(KEY_T)
	await _seconds(2.0)
	check(absf(jack.speed) > 0.3, "fährt nicht")
	await _tap(KEY_T)
	await _seconds(1.5)
	check(jack.speed == 0.0 and jack.pilot == null, "hält nicht an")
	jack.global_position = Vector3(0, 0, Balance.CALL_REACH[0] + 6.0)
	await _tap(KEY_T)
	check(_game.summon.state == Summon.STANDS, "hört den Ruf zu weit weg")
	jack.global_position = Vector3(0, 0, 9)
	await _tap(KEY_T)
	await _seconds(1.0)
	_player.enter(jack)
	await physics_frames(2)
	check(jack.pilot == null and _game.summon.state == Summon.STANDS, "fährt weiter von selbst, obwohl jemand aufsitzt")


func test_handling_jack_follows_while_packing() -> void:
	await _start()
	var jack := _far_jack(Vector3(0, 0, 2), 0.0)
	_order({&"aepfel": 20})
	await _stand(FREE + Vector3(0, 0, 3))
	_player.carry([&"aepfel"] as Array[StringName])
	await _seconds(2.0)
	check(jack.pilot == null, "fährt ohne Ausbau mit")
	_game.progress.owned[&"ruf"] = 3
	await _seconds(1.5)
	await _until_it_stands(1500)
	check(jack.load_point().distance_to(_player.global_position) < Balance.CALL_FOLLOW, "bleibt zurück")
	var stood := jack.global_position
	_player.global_position += Vector3(1.0, 0, 0)
	await _seconds(2.0)
	check(jack.global_position.distance_to(stood) < 0.05, "zappelt bei jedem Schritt mit")
	_player.global_position = FREE + Vector3(5, 0, -4)
	await _seconds(1.5)
	check(jack.pilot != null, "fährt nicht mit")
	await _tap(KEY_T)
	await _seconds(3.0)
	check(jack.pilot == null and not _game.summon.follows, "lässt sich nicht abschalten")
	var saved := _game.to_save()
	await _restart(saved)
	check(_game.summon.jack == _vehicle("Ameise") and not _game.summon.follows, "Spielstand vergisst die Ameise oder die Wahl")
	saved.erase("call")
	await _restart(saved)
	check(_game.summon.follows, "alter Spielstand lädt nicht")


## Mit leeren Händen steht er schon bei der nächsten Ware, bevor man dort ist.
func test_handling_jack_drives_ahead_to_the_next_good() -> void:
	await _start()
	var jack := _far_jack(Vector3(0, 0, 2), 0.0)
	_order({&"aepfel": 6, &"gurken": 8})
	_game.progress.owned[&"ruf"] = 3
	await _stand(Vector3(-1.5, 0, 2))
	var step := Guide.next_step(_game)
	check(step.good == &"gurken" and jack.load_point().distance_to(step.at) > 6.0, "Aufbau: %s" % step)
	await _seconds(1.5)
	await _until_it_stands(1800)
	check(jack.load_point().distance_to(step.at) < Balance.CALL_FOLLOW, "steht %.1f m daneben" % jack.load_point().distance_to(step.at))
	check(_player.global_position.distance_to(Vector3(-1.5, 0, 2)) < 0.1, "schiebt den Spieler")


## Zwischen Regalwand und abgestelltem Ameise eingeklemmt: Wer laufen will, kommt heraus. Wer herumgehen kann, geht nicht hindurch.
func test_handling_nobody_stays_shut_in() -> void:
	await _start()
	var jack := _vehicle("Ameise")
	_put(jack, FREE, 0.0)
	await _stand(FREE + Vector3(1.6, 0, 0))
	_player.rig.yaw = PI / 2
	await _hold([KEY_W], 90)
	check(_player.global_position.x > FREE.x + 0.3, "läuft durch die Ameise: %s" % _player.global_position)
	var walls: Array[StaticBody3D] = []
	for side: Array in [[Vector3(1.7, 1, 0), Vector3(0.2, 2, 5)], [Vector3(0.9, 1, 0.5), Vector3(1.8, 2, 0.2)], [Vector3(0.9, 1, -1.0), Vector3(1.8, 2, 0.2)]]:
		var wall := StaticBody3D.new()
		wall.collision_layer = Layers.WORLD
		_game.add_child(wall)
		Geo.collider(wall, side[1], Vector3.ZERO)
		wall.global_position = FREE + side[0]
		walls.append(wall)
	await _stand(FREE + Vector3(1.0, 0, -0.25))
	_player.rig.yaw = PI / 2
	await _hold([KEY_W], 150)
	check(_player.global_position.x < FREE.x - 0.5, "bleibt eingeklemmt: %s" % _player.global_position)
	await physics_frames(5)
	check(_player.get_collision_exceptions().is_empty(), "geht weiter durch Fahrzeuge")


## Hinter der Palettenreihe im Wareneingang, alle Lücken zugestellt: Wer laufen will, kommt durch die Paletten heraus.
## Ist auch nur eine Lücke offen, bleiben sie fest.
func test_handling_nobody_is_shut_in_by_pallets() -> void:
	for open: bool in [true, false]:
		await _start()
		for pallet: Pallet in get_tree().get_nodes_in_group("pallets"):
			pallet.free()
		for i in 13 if not open else 12:
			_game._add_pallet([&"aepfel", &"aepfel", &"aepfel", &"aepfel"], Transform3D(Basis.IDENTITY, Vector3(-39.9 + i * 1.1, 0, -39.9)))
		# Am offenen Ende schließt eine quer zur Nordwand ab.
		_game._add_pallet([&"aepfel", &"aepfel", &"aepfel", &"aepfel"], Transform3D(Basis.IDENTITY, Vector3(-25.7, 0, -41.0)))
		await _stand(Vector3(-30.0, 0, -40.95))
		_player.rig.yaw = PI
		await _hold([KEY_W], 150)
		check((_player.global_position.z > -39.0) == not open, "Lücke offen %s: steht bei %s" % [open, _player.global_position])
		await physics_frames(20)
		check(_player.get_collision_exceptions().is_empty(), "geht weiter durch Paletten")


## Von Festem eingebaut: Man steht danach auf freiem Boden in der Halle.
func test_handling_nobody_is_walled_in() -> void:
	await _start()
	await _stand(FREE)
	for side: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		var wall := StaticBody3D.new()
		wall.collision_layer = Layers.WORLD
		_game.add_child(wall)
		Geo.collider(wall, Vector3(1.8, 2, 0.2) if side.x == 0.0 else Vector3(0.2, 2, 1.8), Vector3.ZERO)
		wall.global_position = FREE + side * 0.8 + Vector3.UP
	_player.rig.yaw = PI / 2
	await _hold([KEY_W], 90)
	check(_player.global_position.distance_to(FREE) > 0.9, "bleibt eingebaut: %s" % _player.global_position)
	check(Hall.room_rect().has_point(Vector2(_player.global_position.x, _player.global_position.z)), "steht draußen")


## In einer engen Durchfahrt steht die Ameise: Selbst geparkt prallt man ab, auf Ruf gekommen lässt er vorbei.
func test_handling_called_jack_never_bars_a_passage() -> void:
	await _start()
	var jack := _vehicle("Ameise")
	_put(jack, FREE, 0.0)
	for side: float in [-1.0, 1.0]:
		var wall := StaticBody3D.new()
		wall.collision_layer = Layers.WORLD
		_game.add_child(wall)
		Geo.collider(wall, Vector3(9, 2, 0.4), Vector3.ZERO)
		wall.global_position = FREE + Vector3(0, 1, side * 0.65)
	for came: bool in [false, true]:
		await _stand(FREE + Vector3(1.4, 0, 0))
		_game.summon.came = jack if came else null
		_player.rig.yaw = PI / 2
		await _hold([KEY_W], 180)
		check((_player.global_position.x < FREE.x - 0.5) == came, "auf Ruf %s: steht bei %s" % [came, _player.global_position])
	await physics_frames(5)
	check(_player.get_collision_exceptions().is_empty(), "geht weiter durch die Ameise")
	# Steht ein Regal gleich dahinter, bleibt es beim Abprallen: Beim Packen lehnt man oft an der Ameise.
	var rack := StaticBody3D.new()
	rack.collision_layer = Layers.WORLD
	_game.add_child(rack)
	Geo.collider(rack, Vector3(1.2, 2, 1.0), Vector3.ZERO)
	rack.global_position = FREE + Vector3(-1.1, 1, 0)
	await _stand(FREE + Vector3(1.4, 0, 0))
	_game.summon.came = jack
	await _hold([KEY_W], 120)
	check(_player.global_position.x > FREE.x + 0.3, "läuft durch die Ameise ins Regal: %s" % _player.global_position)
	# Im offenen Raum geht man außen herum, auch um den gerufenen.
	_put(jack, Vector3(0, 0, 9), 0.0)
	await _stand(Vector3(1.4, 0, 9))
	_game.summon.came = jack
	_player.rig.yaw = PI / 2
	await _hold([KEY_W], 120)
	check(_player.global_position.x > 0.3, "läuft im Freien durch die Ameise: %s" % _player.global_position)


## Eine Ameise mit angefangener Palette, zuletzt gefahren.
func _far_jack(at := Vector3(0, 0, 9), yaw := 0.0) -> Vehicle:
	var jack := _vehicle("Ameise")
	_put(jack, at, yaw)
	if jack.load_pallet == null:
		var crates: Array[StringName] = []
		crates.resize(6)
		crates.fill(&"aepfel")
		var pallet := Pallet.create()
		pallet.crates = crates
		jack.grab(pallet)
	_game.summon.jack = jack
	return jack


func _until_it_stands(most: int) -> void:
	for i in most:
		await physics_frames(1)
		if _game.summon.state == Summon.STANDS:
			return


## Platzhalter für Zerbrochenes: So wenig genügt der Gruppe „lying“.
class Scrap extends Node3D:
	var good := &"gurken"
	var broken := true
	var count := 1

	func grip_point() -> Vector3:
		return global_position + Vector3.UP * 0.1

	func frame() -> Transform3D:
		return global_transform

	func take() -> StringName:
		count -= 1
		if count == 0:
			remove_from_group("lying")
			queue_free()
		return good


func _scrap(at: Vector3, count: int) -> Scrap:
	var scrap := Scrap.new()
	scrap.count = count
	scrap.add_to_group("lying")
	_game.add_child(scrap)
	scrap.global_position = at
	return scrap


func _bin(at: Vector3) -> Node3D:
	var bin := Node3D.new()
	bin.add_to_group("bins")
	_game.add_child(bin)
	bin.global_position = at
	return bin


## Der einzige offene Auftrag, für einen selbst.
func _order(lines: Dictionary) -> void:
	var order: Order = _game.orders[0]
	_game.orders.assign([order])
	order.helper = -1
	order.lines = lines


func _start() -> void:
	_game = add_scene("res://scenes/main.tscn")
	_player = _game.get_node("Player")
	await physics_frames(10)
	_game._order_timer = 1000.0
	_player.crew = null


func _restart(saved: Dictionary) -> void:
	_game.free()
	_game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_game._saved = saved
	add_child(_game)
	_player = _game.get_node("Player")
	await physics_frames(10)


func _stand(at: Vector3) -> void:
	for crate in _lying():
		crate.free()
	_player.global_position = at
	_player.velocity = Vector3.ZERO
	_player.rig.yaw = 0.0
	_player.rig.pitch = 0.0
	_player.reset_physics_interpolation()
	await physics_frames(2)


func _lay(at: Vector3, good := &"aepfel") -> LooseCrate:
	var crate := LooseCrate.drop(_game, good, Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.01))
	await physics_frames(2)
	return crate


func _lying() -> Array:
	return get_tree().get_nodes_in_group("lying").filter(func(node: Node) -> bool: return is_ancestor_of(node))


func _pallet(at: Vector3, good: StringName, count: int) -> Pallet:
	var crates := []
	crates.resize(count)
	crates.fill(good)
	return _game._add_pallet(crates, Transform3D(Basis.IDENTITY, at))


func _vehicle(title: String) -> Vehicle:
	if title == "Gabelstapler":
		# Im neuen Spiel kommt er erst mit Gang 1.
		_game.lend_forklift()
	return get_tree().get_nodes_in_group("vehicles").filter(func(v: Vehicle) -> bool: return is_ancestor_of(v) and v.title == title)[0]


func _put(vehicle: Vehicle, at: Vector3, yaw: float) -> void:
	vehicle.global_transform = Transform3D(Basis(Vector3.UP, yaw), at)
	vehicle.speed = 0.0
	vehicle.steer = 0.0
	vehicle.reset_physics_interpolation()


## Fährt mit der Gabel voran auf die Palette bei FREE zu, um side versetzt und um tilt Grad schräg, nur mit Gas und Bremse.
func _approach(vehicle: Vehicle, side: float, tilt: float) -> void:
	var way := signf(vehicle.load_z)
	_put(vehicle, FREE + Vector3(side, 0, -way * (absf(vehicle.load_z) + 3.0)), deg_to_rad(tilt))
	if _player.vehicle != vehicle:
		_player.enter(vehicle)
	await physics_frames(3)
	var gas := KEY_S if way > 0.0 else KEY_W
	for i in 600:
		# Langsam heran, wie man es beim Einfahren soll.
		_send(gas, absf(vehicle.speed) < 0.9)
		await physics_frames(1)
		if (vehicle.to_local(FREE).z - vehicle.load_z) * way < 0.12:
			break
	_send(gas, false)
	await _hold([KEY_SPACE], 30)


func _look_at(at: Vector3) -> void:
	var eye := _player.global_position + Vector3.UP * (_player.vehicle.eye_height if _player.vehicle else Player.EYE_HEIGHT)
	var way := at - eye
	_player.rig.yaw = wrapf(atan2(-way.x, -way.z) - (_player.vehicle.global_rotation.y if _player.vehicle else 0.0), -PI, PI)
	_player.rig.pitch = atan2(way.y, Vector2(way.x, way.z).length())


func _press(pad: bool, key: Key, button: JoyButton) -> void:
	if not pad:
		await _tap(key)
		return
	_pad(button, true)
	await physics_frames(2)
	_pad(button, false)
	await physics_frames(2)


func _tap(key: Key) -> void:
	await _hold([key], 2)
	await physics_frames(2)


func _hold(keys: Array, frames: int) -> void:
	for key: Key in keys:
		_send(key, true)
	await physics_frames(frames)
	for key: Key in keys:
		_send(key, false)


func _seconds(time: float) -> void:
	await physics_frames(roundi(time * 60))


func _send(key: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _pad(button: JoyButton, pressed: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _throw(pad: bool, frames: int) -> void:
	_pad(JOY_BUTTON_DPAD_RIGHT, true) if pad else _click(true)
	await physics_frames(frames)
	_pad(JOY_BUTTON_DPAD_RIGHT, false) if pad else _click(false)
	await physics_frames(2)


func _click(pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_RIGHT
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _until(done: Callable, most := 300) -> void:
	for i in most:
		if done.call():
			return
		await physics_frames(1)


## Der BT ist der hohe Quersitzer: Man sitzt oben, quer zur Fahrt, und steigt vorn über die Trittstufe wieder ab.
func test_handling_truck_seats_you_sideways_up_high() -> void:
	await _start()
	var truck: LongJack = _game.add_vehicle(LongJack.new(), FREE + Vector3(0, 0, -2), 0.0)
	check(truck.title == "BT" and _vehicle("Ameise") is PalletJack, "falsche Namen")
	_player.enter(truck)
	await _seconds(1.5)
	var eye := _player.rig.global_position
	check(absf(eye.y - BtModel.EYE.y) < 0.06 and eye.y > 2.4, "Augen auf %.2f m" % eye.y)
	var facing := -_player._avatar.global_basis.z
	check(absf(facing.dot(-truck.global_basis.z)) < 0.1, "sitzt nicht quer")
	check((-_player.rig.global_basis.z).dot(-truck.global_basis.z) > 0.8, "schaut nicht in Fahrtrichtung")
	_player.leave()
	await _seconds(0.3)
	check(_player.vehicle == null and truck.to_local(_player.global_position).z < BtModel.FRONT - 0.2, "steigt nicht vorn ab: %s" % truck.to_local(_player.global_position))


## Beim Zurücksetzen geht der Blick einmal zur Gabel mit und nach vorn wieder zurück. Wer selbst schaut, behält seinen Blick.
func test_handling_truck_view_follows_the_way_once() -> void:
	await _start()
	var truck: LongJack = _game.add_vehicle(LongJack.new(), FREE + Vector3(0, 0, -2), 0.0)
	_player.enter(truck)
	await _seconds(1.0)
	Input.action_press("move_back")
	await _seconds(1.2)
	check(absf(_player.rig.yaw) > 2.8, "schaut nicht zur Gabel: %.2f" % _player.rig.yaw)
	_player.look(Vector2(700, 0))
	var chosen := _player.rig.yaw
	await _seconds(0.5)
	Input.action_release("move_back")
	check(absf(angle_difference(_player.rig.yaw, chosen)) < 0.01, "nimmt einem den Blick weg")
	Input.action_press("move_forward")
	await _seconds(2.5)
	Input.action_release("move_forward")
	check(absf(_player.rig.yaw) < 0.3, "schaut nicht wieder nach vorn: %.2f" % _player.rig.yaw)
	Settings.change(&"einfahren", 0)
	Input.action_press("move_back")
	await _seconds(1.5)
	Input.action_release("move_back")
	Settings.change(&"einfahren", 1)
	check(absf(_player.rig.yaw) < 0.3, "dreht trotz ausgeschalteter Hilfe")


## Spielstände nennen die Ameise noch BT und den BT noch Großer BT.
func test_handling_old_saves_keep_both_trucks() -> void:
	await _start()
	_game.add_vehicle(LongJack.new(), FREE, 0.0)
	_game.progress.practice["BT"] = 500.0
	var saved := _game.to_save()
	var names: Array = saved.vehicles.map(func(entry: Array) -> String: return entry[0])
	check("BT" in names and "Großer BT" in names and "Ameise" not in names, "Schlüssel geändert: %s" % [names])
	await _restart(saved)
	check(_vehicle("Ameise") is PalletJack and _vehicle("Ameise") is not LongJack and _vehicle("BT") is LongJack, "vertauscht")
	check(_game.progress.practice_level(_vehicle("Ameise").key) > 1 and Vehicle.shown("BT") == "Ameise" and Vehicle.shown("Großer BT") == "BT", "Übung verloren")


## „Ameise rufen“ holt nie den BT, auch wenn man ihn zuletzt gefahren hat.
func test_handling_call_never_brings_the_truck() -> void:
	await _start()
	_game.progress.owned[&"ruf"] = 2
	var truck: LongJack = _game.add_vehicle(LongJack.new(), FREE + Vector3(0, 0, -3), 0.0)
	_player.enter(truck)
	await _seconds(0.3)
	_player.leave()
	await _tap(KEY_T)
	await _seconds(0.5)
	check(truck.pilot == null, "der BT fährt von allein")


## Wo der Rumpf hindurchpasst, stößt auch der Fahrer oben nicht an: Gänge, Tore und Rampen sind hoch genug für den BT.
func test_handling_truck_fits_wherever_its_hull_fits() -> void:
	await _start()
	var space := _player.get_world_3d().direct_space_state
	var low := PhysicsShapeQueryParameters3D.new()
	var high := PhysicsShapeQueryParameters3D.new()
	for query: PhysicsShapeQueryParameters3D in [low, high]:
		query.shape = BoxShape3D.new()
		query.collision_mask = Layers.WORLD
	(low.shape as BoxShape3D).size = Vector3(BtModel.HALF * 2.0, 1.2, BtModel.HALF * 2.0)
	(high.shape as BoxShape3D).size = Vector3(LongJack.BACKREST, BtModel.EYE.y + LongJack.HELMET - 1.35, LongJack.BACKREST)
	var free := 0
	var shut: Array[Vector3] = []
	var stores := get_tree().get_nodes_in_group("stores")
	for x in range(-40, 41):
		for z in range(-30, 61):
			var at := Vector3(x * 0.5, 0, z * 0.5)
			low.transform.origin = at + Vector3.UP * 0.75
			high.transform.origin = at + Vector3.UP * (BtModel.EYE.y + LongJack.HELMET + 1.35) / 2.0
			if space.intersect_shape(low, 1).is_empty():
				free += 1
				# Unter die Regalträger gehört nur die Gabel, dort hält der Fahrer den BT auf.
				if not space.intersect_shape(high, 1).is_empty() and not stores.any(func(store: Store) -> bool:
						var off := store.to_local(at).abs()
						return off.x < Store.LENGTH / 2.0 + 0.4 and off.z < store.depth() / 2.0 + 0.4):
					shut.append(at)
	check(free > 1000, "nur %d freie Stellen geprüft" % free)
	check(shut.is_empty(), "zu niedrig bei %s" % [shut.slice(0, 8)])


## Rückwärts gerade auf eine Palette zu, etwas daneben und ohne zu lenken: Die lange Gabel trifft trotzdem.
func test_handling_truck_fork_finds_the_pallet() -> void:
	await _start()
	for aside: float in [-0.15, 0.0, 0.15]:
		var truck: LongJack = _game.add_vehicle(LongJack.new(), Vector3(0, 0, 3), 0.0)
		var pallet := Pallet.create()
		_game.add_child(pallet)
		pallet.global_position = Vector3(aside, 0, 3.0 + truck.load_z + truck.reach + 3.5)
		_player.enter(truck)
		await _seconds(0.9)
		Input.action_press("move_back", 0.35)
		for i in 900:
			await physics_frames(1)
			if truck.pallet_in_reach() == pallet:
				break
		Input.action_release("move_back")
		check(truck.pallet_in_reach() == pallet, "Gabel verfehlt die Palette bei %.2f m Versatz" % aside)
		_player.leave()
		truck.free()
		pallet.free()


## Alle Geräte, die Paletten aufnehmen.
const LIFTERS: Array[String] = ["Ameise", "Gabelstapler", "BT"]


func _lifter(title: String) -> Vehicle:
	return _game.add_vehicle(LongJack.new(), Vector3(18, 0, 0), 0.0) if title == "BT" else _vehicle(title)


## Quer zur Palette kommt die Gabel nicht hinein, und nichts fährt hindurch.
func test_handling_nothing_drives_through_a_pallet() -> void:
	await _start()
	for title: String in LIFTERS + ["Fahrrad", "Scheuersaugmaschine"]:
		var vehicle := _lifter(title)
		for back: float in [1.0, -1.0]:
			var pallet := _pallet(FREE, &"zitronen", 20)
			pallet.rotation.y = PI / 2
			_put(vehicle, FREE + Vector3(0, 0, -back * 4.4), 0.0)
			_player.enter(vehicle)
			var worst := 0.0
			for i in 200:
				vehicle.drive(-back * 0.5, 0.0, false, 1.0 / 60.0)
				await physics_frames(1)
				for box in vehicle.contact._boxes(vehicle.global_transform):
					var hit := Shoving.overlap(box.rect, Shoving.rect_of(pallet))
					worst = maxf(worst, hit.get("depth", 0.0))
				if vehicle.has_fork:
					worst = maxf(worst, Shoving.overlap(vehicle.contact._fork_rect(vehicle.global_transform), Shoving.rect_of(pallet)).get("depth", 0.0))
			check(worst < 0.03, "%s, Richtung %d: steckt %.2f m in der Palette" % [title, back, worst])
			check(vehicle.pallet_in_reach() == null, "%s nimmt sie von der Seite" % title)
			_player.leave()
			pallet.free()
		_put(vehicle, Vector3(18, 0, 6), 0.0)


## Von vorn, gerade und tief genug hebt sie genau dort, wo die Palette liegt; zu früh nicht.
func test_handling_fork_lifts_only_when_deep_enough() -> void:
	await _start()
	for title in LIFTERS:
		var vehicle := _lifter(title)
		var way := signf(vehicle.load_z)
		_player.enter(vehicle)
		for short: float in [0.5, 0.12]:
			var pallet := _pallet(FREE, &"zitronen", 6)
			var deep := absf(vehicle.load_z) + (vehicle.reach if vehicle.reach > 0.0 else 0.0) + short
			_put(vehicle, FREE - Vector3(0.05, 0, way * (deep + 0.8)), 0.0)
			await physics_frames(2)
			for i in 200:
				if absf(vehicle.to_local(FREE).z) <= deep:
					break
				vehicle.drive(-way * 0.3, 0.0, false, 1.0 / 60.0)
			vehicle.speed = 0.0
			await physics_frames(2)
			var before := pallet.global_position
			vehicle._move_fork(1.0, 1.0 / 60.0)
			await physics_frames(2)
			check((pallet in vehicle.loads()) == (short < Balance.FORK_DEEP), "%s, %.2f m zu kurz: %s" % [title, short, vehicle.loads()])
			check(Vector2(pallet.global_position.x - before.x, pallet.global_position.z - before.z).length() < 0.01, "%s zieht sie heran" % title)
			for i in 60:
				vehicle._move_fork(-1.0, 1.0 / 60.0)
			check(vehicle.loads().is_empty() and pallet.global_position.y < 0.01, "%s setzt nicht ab" % title)
			check(Vector2(pallet.global_position.x - before.x, pallet.global_position.z - before.z).length() < 0.03, "%s rückt sie beim Absetzen" % title)
			for i in 300:
				vehicle.drive(way * 0.4, 0.0, false, 1.0 / 60.0)
			check(absf(vehicle.to_local(before).z) > deep + 0.5, "%s kommt nicht wieder heraus" % title)
			pallet.free()
		_player.leave()
		_put(vehicle, Vector3(18, 0, 6), 0.0)


## Leer geht es leicht, voll zäh, außermittig dreht sie sich, und an der Wand ist Schluss.
func test_handling_pallets_can_be_pushed() -> void:
	await _start()
	var jack := _vehicle("Ameise")
	_player.enter(jack)
	var ways: Array[float] = []
	for count: int in [0, 40]:
		var pallet := _pallet(FREE, &"zitronen", count)
		_put(jack, FREE + Vector3(0, 0, 2.2), 0.0)
		await physics_frames(2)
		Input.action_press("move_forward", 0.45)
		await physics_frames(180)
		Input.action_release("move_forward")
		ways.append(pallet.global_position.distance_to(FREE))
		check(pallet.global_position.y == 0.0 and absf(wrapf(pallet.rotation.y, -PI / 2, PI / 2)) < 0.1, "hebt ab oder dreht sich")
		pallet.free()
	check(ways[0] > ways[1] * 1.3 and ways[1] > 0.2, "leer %.2f m, voll %.2f m" % [ways[0], ways[1]])
	var aside := _pallet(FREE, &"zitronen", 4)
	_put(jack, FREE + Vector3(0.6, 0, 2.2), 0.0)
	await physics_frames(2)
	Input.action_press("move_forward", 0.45)
	await physics_frames(180)
	Input.action_release("move_forward")
	check(absf(aside.rotation.y) > 0.15, "dreht sich nicht: %.2f" % aside.rotation.y)
	aside.free()
	var stopped := _pallet(FREE, &"zitronen", 4)
	var wall := _block(FREE + Vector3(0, 0, -1.3))
	_put(jack, FREE + Vector3(0, 0, 2.2), 0.0)
	await physics_frames(2)
	Input.action_press("move_forward", 0.45)
	await physics_frames(240)
	Input.action_release("move_forward")
	check(stopped.global_position.z > FREE.z - 0.15 and jack.global_position.z > stopped.global_position.z + 1.5, "durch die Wand geschoben")
	wall.free()


## Schnell dagegen ist ein Rempler: Er stoppt und rüttelt an der Ware.
func test_handling_fast_hit_is_a_ram() -> void:
	await _start()
	var jack := _vehicle("Ameise")
	_player.enter(jack)
	_pallet(FREE, &"zitronen", 30)
	_put(jack, FREE + Vector3(0, 0, 2.6), 0.0)
	await physics_frames(2)
	var hits := [0.0]
	jack.jolted.connect(func(strength: float) -> void: hits[0] = maxf(hits[0], strength))
	jack.speed = 3.0
	for i in 60:
		jack.drive(1.0, 0.0, false, 1.0 / 60.0)
	check(hits[0] > Balance.PUSH_RAM, "kein Rempler: %.1f" % hits[0])


## Eine leere Palette schiebt man auch zu Fuß, eine volle nicht.
func test_handling_empty_pallets_can_be_pushed_on_foot() -> void:
	await _start()
	for count: int in [0, 20]:
		var pallet := _pallet(FREE, &"zitronen", count)
		await _stand(FREE + Vector3(0, 0, 1.4))
		_player.rig.yaw = 0.0
		await _hold([KEY_W], 90)
		var way := pallet.global_position.distance_to(FREE)
		check(way > 0.4 if count == 0 else way < 0.01, "%d Kisten: %.2f m" % [count, way])
		pallet.free()


## Wer sie aus ihrem Platz schiebt, macht ihn frei, und ein verstellter Platz gilt nicht als frei.
func test_handling_pushed_pallet_leaves_its_place() -> void:
	await _start()
	var store: Store = get_tree().get_nodes_in_group("racks")[0]
	var index := store.slots.find(null)
	check(index >= 0 and index < Store.PER_LEVEL, "kein Platz am Boden")
	var place := store.slot_transform(index)
	var pallet := _pallet(place.origin, &"zitronen", 2)
	pallet.global_transform = place
	store.put(pallet, index)
	await physics_frames(2)
	check(Shoving.move(pallet, place.basis.z * 0.2, 0.0) and pallet.rack == store, "ein kleiner Schubs reicht schon")
	check(Shoving.move(pallet, place.basis.z * 0.5, 0.0) and pallet.rack == null and store.slots[index] == null, "der Platz bleibt belegt")
	check(pallet.is_in_group("loose") and Shoving.is_covered(get_tree(), place), "verstellt und doch frei")
	check(Shoving.move(pallet, place.basis.z * 1.5, 0.0) and not Shoving.is_covered(get_tree(), place), "gilt noch als verstellt")


## Alte Spielstände: Paletten, die ineinander und im Fahrzeug stehen, bleiben liegen, und man kommt heraus.
func test_handling_overlapping_pallets_stay_calm() -> void:
	await _start()
	var jack := _vehicle("Ameise")
	_put(jack, FREE, 0.0)
	var heap: Array[Pallet] = [_pallet(FREE + Vector3(0.3, 0, -0.9), &"zitronen", 10), _pallet(FREE + Vector3(0.6, 0, -1.2), &"zitronen", 10)]
	var before := heap.map(func(pallet: Pallet) -> Vector3: return pallet.global_position)
	_player.enter(jack)
	await physics_frames(60)
	check(before == heap.map(func(pallet: Pallet) -> Vector3: return pallet.global_position), "Paletten bewegen sich von selbst")
	await _hold([KEY_S], 150)
	check(jack.global_position.distance_to(FREE) > 1.0, "kommt nicht heraus: %.2f m" % jack.global_position.distance_to(FREE))
	check(heap.all(func(pallet: Pallet) -> bool: return pallet.global_position.distance_to(FREE) < 3.0), "sie fliegen weg")


## Eine hohe Last nimmt die Sicht: Wer zu ihr schaut, lehnt sich daneben, ohne durch eine Wand zu geraten.
func test_handling_you_lean_out_beside_a_high_load() -> void:
	await _start()
	var jack := _vehicle("Ameise")
	_put(jack, FREE, 0.0)
	_player.enter(jack)
	_player.rig.zoom = 0.0
	for count: int in [40, 0]:
		if jack.load_pallet:
			var old := jack.load_pallet
			jack.load_pallet = null
			old.free()
		jack.grab(Pallet.create(&"zitronen", count))
		_player.rig.yaw = PI - 0.2
		await _seconds(1.0)
		check(absf(_player._lean) > 0.5 if count else absf(_player._lean) < 0.05, "%d Kisten: %.2f m zur Seite" % [count, _player._lean])
	jack.load_pallet.free()
	jack.load_pallet = null
	jack.grab(Pallet.create(&"zitronen", 40))
	var wall := _block(FREE + Vector3(signf(_player._lean), 0.8, 0))
	await _seconds(1.0)
	check(absf(_player._lean) < 0.55, "Kopf in der Wand: %.2f" % _player._lean)
	wall.free()
	_player.rig.yaw = 0.0
	await _seconds(1.0)
	check(absf(_player._lean) < 0.05, "lehnt auch beim Blick nach vorn")


## Bei einer Vollbremsung wirft sich der Rücken in der Ich-Ansicht nicht ins Bild.
func test_handling_hard_braking_keeps_the_view_clear() -> void:
	await _start()
	var jack := _vehicle("Ameise")
	_put(jack, FREE, 0.0)
	_player.enter(jack)
	_player.rig.zoom = 0.0
	await _hold([KEY_W], 60)
	_send(KEY_SPACE, true)
	var most := 0.0
	for i in 40:
		await get_tree().process_frame
		most = maxf(most, _player._avatar._rig.sway.length())
	_send(KEY_SPACE, false)
	check(most <= Avatar.FIRST_SWAY + 0.001, "schwankt um %.2f" % most)


## Abspringen bei jedem Tempo: Man steht sofort daneben, und die Ameise rollt höchstens zwei Meter weiter.
func test_handling_hop_off_while_moving() -> void:
	await _start()
	var jack := _vehicle("Ameise")
	var full := jack.max_forward
	for case: Array in [[1.0, 0.0, 1.0], [0.5, 0.0, 1.0], [-1.0, 0.0, 1.0], [1.0, 0.3, 1.0], [1.0, 0.0, 1.6]]:
		jack.max_forward = full * case[2]
		_put(jack, FREE + Vector3(0, 0, 3.0 * signf(case[0])), 0.0)
		_player.enter(jack)
		await physics_frames(2)
		jack.speed = case[0] * (jack.max_forward if case[0] > 0.0 else jack.max_reverse)
		jack.steer = case[1]
		var before := jack.global_position
		_player.interact()
		check(_player.vehicle == null, "sitzt bei %s noch drauf" % [case])
		check(_player.global_position.distance_to(before) < 2.0 and _player.velocity.length() > 0.3, "kein Schwung: %s" % _player.velocity)
		var way := 0.0
		for i in 180:
			var last := jack.global_position
			await physics_frames(1)
			way += jack.global_position.distance_to(last)
		check(way <= Balance.ROLL_MOST and jack.speed == 0.0, "%s: rollt %.2f m" % [case, way])
		check(way > (1.6 if absf(case[0]) == 1.0 else 0.3), "%s: bleibt nach %.2f m stehen" % [case, way])
		check(way < 0.8 or absf(case[0]) == 1.0, "halbes Tempo, %.2f m" % way)
	jack.max_forward = full


## Jemand steht im Weg: Sie bleibt vor ihm stehen. Der Stapler lässt erst fast im Stand hinunter.
func test_handling_rolling_jack_spares_people() -> void:
	await _start()
	var jack := _vehicle("Ameise")
	_put(jack, FREE, 0.0)
	_player.enter(jack)
	await physics_frames(2)
	jack.speed = 2.5
	_player.leave()
	_player.global_position = FREE + Vector3(0, 0, -2.4)
	_player.velocity = Vector3.ZERO
	await physics_frames(120)
	check(jack.speed == 0.0 and jack.to_local(_player.global_position).z < -1.06, "fährt jemanden um: %s" % jack.to_local(_player.global_position))
	var lift := _vehicle("Gabelstapler")
	_put(lift, FREE + Vector3(6, 0, 0), 0.0)
	_player.enter(lift)
	await physics_frames(2)
	lift.speed = 3.0
	_player.interact()
	check(_player.vehicle == lift and _player.getting_off, "springt vom Stapler")


## C halten duckt: niedriger, langsamer, und unter etwas Niedrigem steht man nicht auf.
func test_handling_crouching() -> void:
	await _start()
	for pad: bool in [false, true]:
		await _stand(FREE)
		_player.rig.yaw = 0.0
		var duck := func(down: bool) -> void:
			if pad:
				_pad(JOY_BUTTON_RIGHT_STICK, down)
			else:
				_send(KEY_C, down)
		duck.call(true)
		await _seconds(0.4)
		check(_player.crouching.state == Crouching.DUCKS and _player.get_look_angles() != null and _player._eye < 1.05, "Pad %s: Augen auf %.2f m" % [pad, _player._eye])
		check(is_equal_approx((_player._shape.shape as CapsuleShape3D).height, Balance.CROUCH_HEIGHT) and absf(_player._shape.position.y - Balance.CROUCH_HEIGHT / 2.0) < 0.08, "Kapsel bleibt groß")
		var from := _player.global_position
		await _hold([KEY_W], 60)
		var way := _player.global_position.distance_to(from)
		check(way > 1.2 and way < Balance.WALK_SPEED * 0.62, "geduckt %.2f m in einer Sekunde" % way)
		var roof := _block(_player.global_position + Vector3(0, 1.35, 0))
		await physics_frames(2)
		duck.call(false)
		await _seconds(0.4)
		check(_player.crouching.state == Crouching.DUCKS, "steht in der Decke auf")
		roof.free()
		await _seconds(0.5)
		check(_player.crouching.state == Crouching.STANDS and _player._eye > 1.55, "bleibt unten: %.2f" % _player._eye)
	Settings.change(&"ducken", 1)
	await _hold([KEY_C], 5)
	await physics_frames(10)
	check(_player.crouching.state == Crouching.DUCKS, "Umschalten hält nicht")
	await _hold([KEY_C], 5)
	await physics_frames(10)
	check(_player.crouching.state == Crouching.STANDS, "Umschalten löst nicht")


## Rennen und C: ein kurzer Rutsch, der ins Ducken übergeht, nicht schneller als weiterrennen.
func test_handling_sliding() -> void:
	await _start()
	await _run_up()
	_send(KEY_C, true)
	await physics_frames(2)
	check(_player.crouching.state == Crouching.SLIDES, "rutscht nicht")
	var from := _player.global_position
	var frames := 0
	while _player.crouching.state == Crouching.SLIDES and frames < 300:
		await physics_frames(1)
		frames += 1
	var way := _player.global_position.distance_to(from)
	check(way > 2.5 and way < 5.0, "rutscht %.2f m" % way)
	check(way / (frames / 60.0) < Balance.WALK_SPEED * Balance.SPRINT, "schneller als Rennen: %.1f m/s" % (way / (frames / 60.0)))
	check(_player.crouching.state == Crouching.DUCKS, "nach dem Rutschen nicht geduckt")
	_send(KEY_C, false)
	await physics_frames(3)
	_send(KEY_C, true)
	await physics_frames(3)
	check(_player.crouching.state != Crouching.SLIDES, "keine Pause")
	_send(KEY_C, false)
	_send(KEY_SHIFT, false)
	_send(KEY_W, false)


## An der Wand ist Schluss, mit Kisten in der Hand duckt man sich nur, und in einer Lache geht es weiter.
func test_handling_sliding_ends_where_it_should() -> void:
	await _start()
	await _run_up()
	var wall := _block(_player.global_position + Vector3(0, 0, -2.4))
	_send(KEY_C, true)
	await physics_frames(80)
	check(_player.global_position.z > wall.global_position.z + 0.8 and _player.crouching.state == Crouching.DUCKS, "durch die Wand")
	_let_go()
	wall.free()
	await _seconds(1.2)
	var ways: Array[float] = []
	for wet: bool in [false, true]:
		await _run_up()
		if wet:
			for i in 8:
				Spills.pour(_player.global_position + Vector3(0, 0, -0.8 - i * 0.7), &"wasser", 4.0)
			await physics_frames(2)
		var from := _player.global_position
		_send(KEY_C, true)
		await physics_frames(2)
		while _player.crouching.state == Crouching.SLIDES:
			await physics_frames(1)
		ways.append(_player.global_position.distance_to(from))
		_let_go()
		await _seconds(1.2)
	check(ways[1] > ways[0] * 1.15, "nass %.2f m, trocken %.2f m" % [ways[1], ways[0]])
	await _run_up()
	_player.carried.append(&"zitronen")
	_send(KEY_C, true)
	await physics_frames(3)
	check(_player.crouching.state == Crouching.DUCKS, "rutscht mit Kiste")
	_player.carried.clear()
	_let_go()


## Nimmt Anlauf nach Norden, bis volles Renntempo erreicht ist.
func _run_up() -> void:
	await _stand(FREE + Vector3(0, 0, 4))
	_player.breath = 1.0
	_player.rig.yaw = 0.0
	_send(KEY_SHIFT, true)
	_send(KEY_W, true)
	await _seconds(0.5)


func _let_go() -> void:
	for key: Key in [KEY_C, KEY_SHIFT, KEY_W]:
		_send(key, false)


## Die blaue Spur zeigt nur den Weg nach hinten: Mit dem ersten Druck nach vorn ist sie weg, nach dem Anhalten bleibt sie kurz.
func test_handling_reverse_track_leaves_with_the_forward_key() -> void:
	await _start()
	for title in LIFTERS:
		var vehicle := _lifter(title)
		_put(vehicle, FREE, 0.0)
		_player.enter(vehicle)
		await _seconds(1.0)
		await _hold([KEY_S], 40)
		check(vehicle.path.active and "ZURÜCK" in vehicle.screen.text(), "%s: keine Spur beim Rückwärtsfahren" % title)
		check(vehicle.path.visible == (title != "Gabelstapler"), "%s: Spur am Boden falsch" % title)
		vehicle.speed = -1.0
		_send(KEY_W, true)
		await physics_frames(3)
		check(vehicle.speed < 0.0 and not vehicle.path.active, "%s: rollt noch zurück, Spur bleibt trotz Vorwärtstaste" % title)
		check(not "ZURÜCK" in vehicle.screen.text(), "%s: Bildschirm zeigt noch ZURÜCK" % title)
		for i in 60:
			await physics_frames(1)
			check(not vehicle.path.active, "%s: Spur beim Vorwärtsfahren" % title)
		_send(KEY_W, false)
		_send(KEY_S, true)
		await physics_frames(3)
		check(vehicle.speed > PathHint.ROLLS and not vehicle.path.active, "%s: Spur schon beim Bremsen" % title)
		for i in 200:
			await physics_frames(1)
			if vehicle.path.active:
				break
		check(vehicle.speed <= PathHint.ROLLS and vehicle.path.active, "%s: Spur kommt nicht" % title)
		vehicle.speed = 0.0
		_send(KEY_S, false)
		await physics_frames(6)
		check(vehicle.path.active, "%s: Spur leuchtet nicht nach" % title)
		await _seconds(1.5)
		check(not vehicle.path.active, "%s: Spur geht nicht aus" % title)
		vehicle.speed = 0.0
		_player.leave()
		_put(vehicle, Vector3(18, 0, 6), 0.0)


## Wer zu Fuß arbeitet, geht um eine verschobene Palette herum, statt durch sie hindurch.
func test_handling_staff_walks_around_a_moved_pallet() -> void:
	await _start()
	var grid: WalkGrid = _game.crew._grid
	grid.scan(Hall.room_rect())
	for i in 600:
		if grid.is_usable() and not grid.is_scanning():
			break
		await physics_frames(1)
	check(grid.is_usable(), "Wegenetz wird nicht fertig")
	var from := FREE + Vector3(0, 0, 4)
	var to := FREE + Vector3(0, 0, -4)
	var closest := func(way: PackedVector3Array, at: Vector3) -> float:
		var least := INF
		for i in way.size() - 1:
			least = minf(least, Geometry3D.get_closest_point_to_segment(at, way[i], way[i + 1]).distance_to(at))
		return least
	check(closest.call(grid.path(from, to), FREE) < 0.4, "der gerade Weg ist gar nicht frei")
	var pallet := _pallet(FREE + Vector3(1.5, 0, 0), &"zitronen", 10)
	await physics_frames(2)
	check(Shoving.move(pallet, Vector3(-1.5, 0, 0), 0.0), "lässt sich nicht schieben")
	check(closest.call(grid.path(from, to), FREE) > 0.5, "läuft hindurch: %.2f m" % closest.call(grid.path(from, to), FREE))
	Shoving.move(pallet, Vector3(3.0, 0, 0), 0.0)
	check(closest.call(grid.path(from, to), FREE) < 0.4, "macht weiter einen Bogen um die leere Stelle")


## Ein voller Wareneingang lässt sich mit der Ameise ganz leeren: Immer kommt man an wenigstens eine Palette gerade heran.
func test_handling_full_inbound_can_be_emptied() -> void:
	await _start()
	var jack := _vehicle("Ameise")
	for pallet: Pallet in get_tree().get_nodes_in_group("pallets"):
		if pallet.rack == null and pallet.collision_layer != 0:
			pallet.free()
	var left: Array[Pallet] = []
	for slot in Report.INBOUND_SLOTS:
		left.append(_pallet(Hall.inbound_slot(slot), &"zitronen", 40))
	await physics_frames(2)
	while not left.is_empty():
		var got: Pallet = null
		for pallet in left:
			for half in 2:
				var at := Transform3D(Basis(Vector3.UP, pallet.global_rotation.y + PI * half), pallet.global_position)
				# Der ganze Weg vom Einfahren bis zum Heben, in Schritten rückwärts.
				if range(0, 9).all(func(i: int) -> bool:
						jack.global_transform = at.translated_local(Vector3(0, 0, -jack.load_z - i * 0.25))
						return not jack.would_hit(0.0, Vector3.ZERO)):
					got = pallet
					break
			if got:
				break
		check(got != null, "an %d Paletten kommt man nicht heran" % left.size())
		if got == null:
			return
		left.erase(got)
		got.free()
		await physics_frames(1)
