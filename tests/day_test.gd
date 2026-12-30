extends TestCase
## Der Arbeitstag: ankommen, umziehen, stempeln, arbeiten, ausstempeln, heimfahren. Gesteuert über echte Tasten.

var _game: Game
var _player: Player
var _day: Day
var _view: DayView


func test_a_morning_leads_from_the_car_to_the_hall() -> void:
	await _start()
	_day.arrive()
	await physics_frames(5)
	check(_day.phase == Day.Phase.MORNING and not _day.changed, "Der Tag beginnt nicht am Auto")
	check(_player.global_position.distance_to(Entrance.CAR_SPOT) < 0.3, "Figur steht nicht am Auto: %s" % _player.global_position)
	check(_game.entrance.front.openness() == 0.0, "Die Tür steht schon offen")
	# Den Punkten des Wegweisers nach bis zur Eingangstür: Sie geht erst auf Tastendruck auf.
	await _follow(func() -> bool: return "Tür" in _day.offer())
	check("Tür" in _day.offer(), "An der Tür fehlt der Hinweis, steht bei %s" % _player.global_position)
	_tap(KEY_E)
	await physics_frames(30)
	check(_game.entrance.front.openness() > 0.9, "Tür geht nicht auf")
	await _follow(func() -> bool: return "Umziehen" in _day.offer())
	check("Umziehen" in _day.offer(), "Am Spind fehlt der Hinweis, steht bei %s" % _player.global_position)
	_tap(KEY_E)
	await physics_frames(roundi(Day.CHANGE_TIME * 60.0) + 10)
	check(_day.changed, "Nicht umgezogen")
	await _follow(func() -> bool: return "Einstempeln" in _day.offer())
	check("Einstempeln" in _day.offer(), "An der Uhr fehlt der Hinweis, steht bei %s" % _player.global_position)
	_tap(KEY_E)
	await physics_frames(3)
	check(_day.phase == Day.Phase.MEETING and _day.minutes >= Balance.DAY_START, "Nicht eingestempelt")
	await _walk_to(Entrance.HALL_SPOT, 0.4)
	check(_player.global_position.x < Hall.EAST, "Kein Weg ins Lager, steht bei %s" % _player.global_position)
	check(absf(_player.global_position.y) < 0.1, "Im Lager nicht auf dem Boden")
	var talk := _meeting()
	await _follow(func() -> bool: return talk.is_open)
	check(talk.is_open and _player.in_menu, "Keine Besprechung, steht bei %s" % _player.global_position)
	await physics_frames(25)
	_tap(KEY_E)
	await physics_frames(25)
	check(talk.is_open and talk._second, "Nach dem Tag fehlt die zweite Wahl")
	_tap(KEY_D)
	await physics_frames(2)
	_tap(KEY_E)
	await physics_frames(3)
	check(_day.is_working() and not talk.is_open and not _player.in_menu, "Die Schicht beginnt nicht")
	check(_day.focus == &"sorgfalt", "Falscher Schwerpunkt: %s" % _day.focus)


func test_both_changing_rooms_work() -> void:
	await _start()
	for spot: Vector3 in [Entrance.MEN_LOCKER, Entrance.WOMEN_LOCKER]:
		_day.arrive()
		await _stand(spot)
		check(_day.offer() == "E  Umziehen", "Kein Spind bei %s: %s" % [spot, _day.offer()])
		_tap(KEY_E)
		await physics_frames(roundi(Day.CHANGE_TIME * 60.0) + 10)
		check(_day.changed, "Umziehen klappt nicht bei %s" % spot)


func test_the_locker_shows_what_one_is_not_wearing() -> void:
	await _start()
	_day.arrive()
	# Die beiden Spinde stehen Rücken an Rücken: Gemeint ist immer der im eigenen Raum.
	await _stand(Vector3(Entrance.WOMEN_LOCKER.x + 0.8, 0, Entrance.MEN_SOUTH + 0.45))
	check((_day._at_hand()[1] as Callable).get_bound_arguments() == [Entrance.WOMEN_LOCKER], "Umziehen durch die Wand")
	await _stand(Entrance.MEN_LOCKER)
	var hung := func() -> Color: return _clothes()[0].get_meta("top") if _clothes().size() == 1 else Color.BLACK
	var private: Color = _player.clothes(false).top
	var work: Color = _player.clothes(true).top
	check(private != work, "Straßen- und Arbeitskleidung sehen gleich aus")
	_tap(KEY_E)
	await physics_frames(20)
	check(hung.call() == work, "Morgens hängt die Arbeitskleidung nicht im Spind")
	await physics_frames(130)
	check(_day.changed and hung.call() == private, "Nach dem Umziehen hängen die eigenen Sachen nicht im Spind")
	_day.phase = Day.Phase.EVENING
	check(_day.offer() == "E  Umziehen", "Abends kann man sich nicht umziehen: %s" % _day.offer())
	_tap(KEY_E)
	await physics_frames(20)
	check(hung.call() == private, "Abends hängen die eigenen Sachen nicht mehr da")
	await physics_frames(130)
	check(not _day.changed and hung.call() == work, "Abends bleibt die Arbeitskleidung nicht im Spind")
	check(_day.offer() == "", "Zweimal umziehen: %s" % _day.offer())


func _clothes() -> Array[Node]:
	return _game.entrance.find_children("*", "Clothes", true, false)


func test_planning_from_above_starts_only_in_the_hall() -> void:
	await _start()
	var rig := _player.rig
	var outside := {"Parkplatz": Entrance.CAR_SPOT, "Podest": Vector3(Entrance.LANDING.get_center().x, 0, Entrance.FRONT_DOOR), "Flur": Vector3(Entrance.HALLWAY, 0, 40.0),
			"Flur vor der Öffnung": Vector3(Entrance.HALLWAY, 0, Entrance.HALL_DOOR), "Lagerraum": Vector3(21.6, 0, Entrance.STORE_DOOR), "Umkleide": Entrance.MEN_LOCKER, "Kantine": Entrance.CANTEEN_TABLES[0]}
	for place: String in outside:
		await _stand(outside[place])
		rig.zoom_target = 0.0
		_player.toggle_plan()
		check(not rig.is_plan(), "%s: Taste führt in die Planung" % place)
		for i in 12:
			_player.zoom(1)
		check(not rig.is_plan() and rig.zoom_target == CameraRig.THIRD_FAR, "%s: Rad endet nicht bei der Außenansicht: %.2f" % [place, rig.zoom_target])
		check(not "Planen" in _day.offer(), "%s: Planung angeboten" % place)
	var inside := {"Halle": Vector3(0, 0, 16), "An der Öffnung": Entrance.HALL_SPOT, "Stempeluhr": Entrance.CLOCK, "Büro": Office.DESK, "Ladehof": Vector3(Hall.WEST - 6.0, Hall.YARD_Y, 16)}
	for place: String in inside:
		_player.global_position = inside[place]
		rig.zoom_target = 0.0
		for i in 12:
			_player.zoom(1)
		check(rig.is_plan(), "%s: Das Rad führt nicht in die Planung" % place)
		_player.toggle_plan()
		_player.toggle_plan()
		check(rig.is_plan(), "%s: Die Taste führt nicht in die Planung" % place)
		_player.toggle_plan()
	# Wer aus der Planung in den nächsten Morgen kommt, steht am Auto und nicht in der Luft.
	await _stand(Vector3.ZERO)
	_player.toggle_plan()
	await physics_frames(10)
	check(rig.is_plan(), "Aus der Planung gefallen, obwohl man in der Halle steht")
	_day.arrive()
	await physics_frames(3)
	check(not rig.is_plan(), "Am Parkplatz noch in der Planung")


func test_nobody_stamps_in_without_changing() -> void:
	await _start()
	_day.arrive()
	await _stand(Entrance.CLOCK)
	check(_day.offer() == "Erst umziehen", "Hinweis an der Uhr: %s" % _day.offer())
	_tap(KEY_E)
	await physics_frames(3)
	check(_day.phase == Day.Phase.MORNING, "In Straßenkleidung eingestempelt")


func test_doors_open_only_by_hand_and_never_close_on_anyone() -> void:
	await _start()
	_day.arrive()
	var door := _game.entrance.doors().filter(func(each: SwingDoor) -> bool: return is_equal_approx(each.position.z, Entrance.MEN_DOOR))[0] as SwingDoor
	var before := Vector3(Entrance.HALLWAY_EAST - 1.0, 0, Entrance.MEN_DOOR)
	await _stand(before)
	await physics_frames(40)
	check(door.openness() == 0.0, "Die Tür geht von selbst auf")
	_aim(PI / 2)
	check(not "Tür" in _day.offer(), "Tür im Rücken angeboten")
	_aim(-PI / 2)
	_player.carry([&"wasser"] as Array[StringName])
	check(_day.offer() == "E  Tür öffnen", "Mit einer Kiste in der Hand: %s" % _day.offer())
	_tap(KEY_E)
	await physics_frames(35)
	check(door.openness() == 1.0 and _player.carried.size() == 1, "Tür geht nicht auf oder Kiste weg")
	# In der Tür stehen bleiben: Sie wartet.
	await _stand(Vector3(Entrance.HALLWAY_EAST, 0, Entrance.MEN_DOOR))
	await physics_frames(200)
	check(door.openness() == 1.0, "Die Tür schließt gegen jemanden")
	await _stand(before - Vector3(1.2, 0, 0))
	await physics_frames(40)
	check(door.openness() < 1.0 and door.openness() > 0.2, "Sie fällt nicht langsam zu: %.2f" % door.openness())
	# Wer zurückkommt, hält sie auf.
	await _stand(before)
	await physics_frames(40)
	check(door.openness() == 1.0, "Sie fällt dem Zurückkehrenden zu")
	await _stand(Vector3(Entrance.HALLWAY, 0, 40.0))
	await physics_frames(200)
	check(door.openness() == 0.0, "Sie bleibt offen")
	await _stand(Vector3(Entrance.HALLWAY_EAST + 0.9, 0, Entrance.MEN_DOOR))
	_aim(PI / 2)
	check(_day.offer() == "E  Tür öffnen", "Von innen kommt man nicht heraus: %s" % _day.offer())


func test_the_crew_opens_doors_itself() -> void:
	await _start()
	var door := _game.entrance.doors().filter(func(each: SwingDoor) -> bool: return is_equal_approx(each.position.z, Entrance.MEN_DOOR))[0] as SwingDoor
	var someone := Node3D.new()
	someone.add_to_group("crew")
	_game.add_child(someone)
	someone.global_position = Vector3(Entrance.HALLWAY, 0, Entrance.MEN_DOOR)
	await physics_frames(10)
	check(door.openness() == 0.0, "Wer im Flur vorbeigeht, öffnet die Tür")
	someone.global_position.x = Entrance.HALLWAY_EAST - 1.0
	await physics_frames(35)
	check(door.openness() == 1.0, "Dem Personal bleibt die Tür zu")
	someone.free()


func test_every_room_can_be_entered() -> void:
	await _start()
	_day.arrive()
	var rooms := {"Herren": Entrance.MEN_LOCKER, "Lagerraum": Vector3(22.4, 0, Entrance.STORE_DOOR), "Damen": Entrance.WOMEN_LOCKER,
			"WC": Vector3(30.6, 0, Entrance.TOILET_DOOR), "Vorrat": Vector3(30.6, 0, Entrance.LARDER_DOOR),
			"Küche": Vector3(30.8, 0, Entrance.KITCHEN_DOOR), "Kantine": Vector3(30.8, 0, Entrance.CANTEEN_DOOR), "Büro": Office.DESK}
	for room: String in rooms:
		var to: Vector3 = rooms[room]
		await _stand(Vector3(Entrance.HALLWAY, Entrance.FLOOR + 0.02, 32.0))
		await _walk_to(to, 0.7)
		check(_player.global_position.distance_to(to) < 1.0, "%s nicht erreicht, steht bei %s" % [room, _player.global_position])
		await _walk_to(Vector3(Entrance.HALLWAY, Entrance.FLOOR, 32.0), 0.7)
		check(absf(_player.global_position.x - Entrance.HALLWAY) < 1.2, "Aus %s nicht wieder heraus, steht bei %s" % [room, _player.global_position])


func test_the_guide_never_leads_into_a_door_frame() -> void:
	await _start()
	_day.changed = true
	for from: Vector3 in [Vector3(25.0, 0.02, 21.6), Vector3(28.8, 0.02, 27.6), Vector3(19.6, 0.02, 0.2), Vector3(23.4, 0.02, 34.0), Office.LANDING, Entrance.CAR_SPOT]:
		await _stand(from)
		await _walk_to(Entrance.CLOCK, 0.7)
		check(_player.global_position.distance_to(Entrance.CLOCK) < 1.0, "Von %s nicht zur Uhr, steht bei %s" % [from, _player.global_position])
	await _walk_to(Entrance.CAR_SPOT, 0.7)
	check(_player.global_position.distance_to(Entrance.CAR_SPOT) < 1.0, "Von der Uhr nicht zum Auto, steht bei %s" % _player.global_position)
	for from: Vector3 in [Vector3(25.0, 0.02, 22.2), Vector3(25.0, 0.02, 26.8)]:
		await _stand(from)
		await _walk_to(Entrance.HALL_SPOT, 0.5)
		check(_player.global_position.distance_to(Entrance.HALL_SPOT) < 0.8, "Von %s nicht ins Lager, steht bei %s" % [from, _player.global_position])
	await _stand(Vector3(Entrance.LANDING.get_center().x, Entrance.FLOOR + 0.02, Entrance.FRONT_DOOR))
	await _walk_to(Vector3(Entrance.HALLWAY, Entrance.FLOOR, 40.0), 0.7, false)
	check(_player.global_position.x < Entrance.PORCH.position.x,
			"Die geschlossene Eingangstür hält nicht auf")


func test_the_office_building_stays_shut_behind_glass() -> void:
	await _start()
	# Durch den Flur bis vor die Glastür kommt man, weiter nicht.
	var before := Vector3(Entrance.OFFICE_DOOR, Entrance.FLOOR, Entrance.SOUTH - 1.4)
	await _stand(Vector3(21.4, Entrance.FLOOR + 0.02, Entrance.FRONT_DOOR))
	await _walk_to(before, 0.4)
	check(_player.global_position.distance_to(before) < 0.6, "Kein Weg durch den Vorraum: %s" % _player.global_position)
	_aim(PI)
	_key(KEY_W, true)
	await physics_frames(90)
	_key(KEY_W, false)
	check(_player.global_position.z < Entrance.SOUTH + 0.1, "Durch die Glastür gelaufen: %s" % _player.global_position)


func test_a_door_leads_from_the_canteen_to_the_serving_area() -> void:
	await _start()
	await _stand(Vector3(Entrance.SERVING_DOOR, Entrance.FLOOR + 0.02, Entrance.COUNTER + 1.3))
	_aim(0.0)
	_tap(KEY_E)
	await physics_frames(20)
	_key(KEY_W, true)
	await physics_frames(60)
	_key(KEY_W, false)
	check(_player.global_position.z < Entrance.COUNTER - 0.4, "Nicht zur Ausgabe gekommen: %s" % _player.global_position)


func test_the_pinboard_shows_the_day() -> void:
	await _start()
	_game.progress.owned[&"personal"] = 3
	_day.number = 4
	await physics_frames(5)
	_day.arrive()
	var board := _game.entrance.inside().get_node("Pinboard") as Pinboard
	var plan: String = board._texts[&"schicht"][1].text
	check(board._texts[&"schicht"][0].text == "TAG 4" and _game.crew.members()[0].nickname in plan, "Schichtplan: %s" % plan)
	check("Erntetag" in board._texts[&"heute"][1].text, "Heute möglich: %s" % board._texts[&"heute"][1].text)


func test_vehicles_stay_in_the_hall() -> void:
	await _start()
	var bt: Vehicle = get_tree().get_nodes_in_group("vehicles")[0]
	bt.global_transform = Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(20.5, 0, Entrance.HALL_DOOR))
	bt.reset_physics_interpolation()
	await physics_frames(3)
	_player.global_position = bt.global_position + Vector3(0, 0, 1.2)
	_player.enter(bt)
	check(_player.vehicle == bt, "Nicht aufgestiegen")
	var from := bt.global_position
	_key(KEY_W, true)
	await physics_frames(200)
	_key(KEY_W, false)
	check(bt.global_position.distance_to(from) > 1.0, "Fahrzeug fährt gar nicht")
	check(bt.global_position.x < Hall.EAST, "Fahrzeug fährt durch die Tür: %s" % bt.global_position)


func test_work_rests_until_stamped_in() -> void:
	await _start()
	_day.arrive()
	_game._order_timer = 0.5
	var orders := _game.orders.size()
	_game.orders[0].rush = 50.0
	await physics_frames(120)
	check(_game.orders.size() == orders, "Vor der Schicht kommen Aufträge")
	check(_game.orders[0].rush == 50.0, "Fristen laufen vor der Schicht")
	_begin()
	_game._order_timer = 0.5
	await physics_frames(60)
	check(_game.orders[0].rush < 50.0, "Fristen laufen in der Schicht nicht")
	check(_game.orders.size() == orders + 1, "Nach dem Stempeln kommt kein Auftrag")


func test_no_new_orders_near_the_end_of_the_day() -> void:
	await _start()
	_day.running = true
	_day.minutes = Balance.DAY_LAST_ORDER
	_game._order_timer = 0.2
	var orders := _game.orders.size()
	await physics_frames(60)
	check(_day.is_working() and _game.orders.size() == orders, "Kurz vor Feierabend kommt noch ein Auftrag")


func test_no_parcel_round_starts_after_work() -> void:
	await _start()
	_day.running = true
	_game.progress.stats[&"shipped"] = 5
	_game.parcels._pause = 0.1
	_day.minutes = Balance.DAY_END
	await physics_frames(30)
	check(not _game.parcels.is_running(), "Nach Feierabend beginnt eine Paketrunde")
	_day.minutes = Balance.DAY_START
	await physics_frames(30)
	check(_game.parcels.is_running(), "In der Schicht beginnt keine Paketrunde")


func test_the_day_length_follows_the_balance() -> void:
	await _start()
	_day.running = true
	var from := _day.minutes
	await physics_frames(120)
	var expected := 2.0 * (Balance.DAY_END - Balance.DAY_START) / Balance.DAY_LENGTH
	check(absf(_day.minutes - from - expected) < 0.3, "Uhr geht falsch: %.2f statt %.2f" % [_day.minutes - from, expected])
	check(Balance.DAY_LENGTH >= 480.0 and Balance.DAY_LENGTH <= 720.0, "Die Schicht dauert nicht 8 bis 12 Minuten")


func test_the_day_ends_with_a_balance_and_the_next_morning() -> void:
	await _start()
	_day.arrive()
	_begin()
	_game.progress.stats[&"earned"] = _game.progress.stat(&"earned") + 640
	_game.progress.stats[&"shipped"] = _game.progress.stat(&"shipped") + 3
	await _stand(Entrance.CLOCK)
	check("ab 15:00" in _day.offer(), "Vor Feierabend: %s" % _day.offer())
	_tap(KEY_E)
	check(_day.is_working(), "Vor Feierabend ausgestempelt")
	_day.minutes = Balance.DAY_END
	await physics_frames(3)
	check(_day.offer() == "E  Ausstempeln", "Nach Feierabend: %s" % _day.offer())
	_tap(KEY_E)
	await physics_frames(3)
	check(_day.phase == Day.Phase.EVENING, "Nicht ausgestempelt")
	await _stand(Entrance.CAR_SPOT)
	check(_day.offer() == "E  Nach Hause fahren", "Am Auto: %s" % _day.offer())
	_tap(KEY_E)
	await physics_frames(3)
	check(_view.drive != null and _player.in_menu, "Keine Heimfahrt")
	# Die Strecke selbst prüft drive_test.gd, hier geht es kurz vor der Haustür weiter.
	_view.drive._drive.at = _view.drive._drive.length - 0.1
	_view.drive.pedals = Vector2(0.0, 1.0)
	await physics_frames(150)
	check(_view.is_open and _player.in_menu, "Keine Tagesbilanz")
	# 640 verdient und 2 % für die ruhige Fahrt
	check("653" in _view._earned.text and _view._facts[0].text == "3", "Bilanz stimmt nicht: %s, %s" % [_view._earned.text, _view._facts[0].text])
	_tap(KEY_E)
	await physics_frames(110)
	check(not _view.is_open and not _player.in_menu, "Bilanz bleibt stehen")
	check(_day.number == 2 and _day.phase == Day.Phase.MORNING and not _day.changed, "Kein neuer Morgen")
	check(not _view._veil.visible, "Es bleibt dunkel")


func test_crates_in_hand_go_back_to_the_rack_after_work() -> void:
	await _start()
	var stock := func() -> int:
		var sum := 0
		for rack: Store in get_tree().get_nodes_in_group("stores"):
			for pallet: Pallet in rack.slots:
				sum += pallet.crates.count(&"gurken") if pallet else 0
		return sum
	# Zwei Kisten aus dem Regal in die Hand, dazu eine Ware, für die nirgends Platz ist.
	for rack: Store in get_tree().get_nodes_in_group("stores"):
		for pallet: Pallet in rack.slots:
			if pallet and _player.carried.is_empty() and pallet.crates.count(&"gurken") > 3:
				_player.carry([pallet.take_crate(), pallet.take_crate()])
	check(_player.carried.size() == 2, "Keine Gurken im Regal")
	var before: int = stock.call()
	var strange := &"zitronen"
	for rack: Store in get_tree().get_nodes_in_group("stores"):
		for pallet: Pallet in rack.slots:
			while pallet and strange in pallet.crates and pallet.add_crate(strange):
				pass
	_player.carry(_player.carried + ([strange] as Array[StringName]))
	_day.running = true
	_day.minutes = Balance.DAY_END
	await _stand(Entrance.CLOCK)
	check(_day.offer() == "E  Ausstempeln", "Mit vollen Händen kein Feierabend: %s" % _day.offer())
	_tap(KEY_E)
	await physics_frames(3)
	check(_day.phase == Day.Phase.EVENING, "Nicht ausgestempelt")
	check(stock.call() == before + 2 and _player.carried == ([strange] as Array[StringName]), "Kisten verloren: Regal %d statt %d, Hand %s" % [stock.call(), before + 2, _player.carried])


func test_holding_enter_skips_the_way() -> void:
	await _start()
	_day.arrive()
	await physics_frames(5)
	check(_view.hint.visible, "Kein Hinweis aufs Abkürzen")
	_tap(KEY_ENTER)
	await physics_frames(10)
	check(_day.phase == Day.Phase.MORNING, "Ein kurzer Druck überspringt schon")
	_key(KEY_ENTER, true)
	await physics_frames(roundi(Balance.DAY_SKIP * 60) + 10)
	_key(KEY_ENTER, false)
	await physics_frames(3)
	check(_meeting().is_open and _day.changed, "Der Morgen lässt sich nicht überspringen")
	check(_player.global_position.distance_to(_day.meeting.spot()) < 0.5, "Steht nach dem Abkürzen bei %s" % _player.global_position)
	for i in 2:
		await physics_frames(25)
		_tap(KEY_ENTER)
	await physics_frames(3)
	check(_day.is_working(), "Zweimal Enter macht keine Ansage")
	check(not _view.hint.visible, "Hinweis bleibt während der Arbeit stehen")
	_day.minutes = Balance.DAY_END
	_day._stamp_out()
	_key(KEY_ENTER, true)
	await physics_frames(roundi(Balance.DAY_SKIP * 60) + 10)
	_key(KEY_ENTER, false)
	check(_day.phase == Day.Phase.HOME and _view.drive != null, "Enter führt nicht ins Auto")
	_key(KEY_ENTER, true)
	await physics_frames(roundi(Balance.DAY_SKIP * 60) + 60)
	_key(KEY_ENTER, false)
	check(_view.is_open, "Die Fahrt lässt sich nicht überspringen")
	# Das gilt auch für die nächsten Abende, bis man es in der Bilanz zurücknimmt.
	check(not _day.rides and _view._again.visible, "Das Überspringen wird nicht gemerkt")
	_view.is_open = false
	_view._shade.hide()
	_view.toggled.emit()
	_day.phase = Day.Phase.EVENING
	await physics_frames(5)
	_key(KEY_ENTER, true)
	await physics_frames(roundi(Balance.DAY_SKIP * 60) + 10)
	_key(KEY_ENTER, false)
	check(_day.phase == Day.Phase.HOME and _view.is_open and _view.drive == null, "Am nächsten Abend steht man wieder im Auto")
	_tap(KEY_W)
	await physics_frames(3)
	check(_day.rides, "In der Bilanz lässt sich die Fahrt nicht zurückholen")


func test_from_the_card_to_work_in_ten_seconds() -> void:
	await _start()
	_day.number = 2
	_day._go_home(false)
	await physics_frames(30)
	var frames := 0
	_view.proceed()
	_key(KEY_ENTER, true)
	while _day.phase != Day.Phase.MEETING and frames < 900:
		await physics_frames(1)
		frames += 1
	_key(KEY_ENTER, false)
	while not _day.is_working() and frames < 900:
		await physics_frames(20)
		_tap(KEY_ENTER)
		frames += 20
	check(frames < 600, "Von der Bilanz bis zur Arbeit %.1f s" % (frames / 60.0))
	print("  Bilanz bis Arbeit: %.1f s" % (frames / 60.0))


func test_the_day_is_saved_and_old_saves_still_load() -> void:
	await _start()
	_day.arrive()
	_begin()
	_day.number = 4
	_day.minutes = 611.0
	var data: Dictionary = bytes_to_var(var_to_bytes(_game.to_save()))
	_day.number = 1
	_day.minutes = 400.0
	_day.phase = Day.Phase.MORNING
	_game.from_save(data)
	check(_day.number == 4 and _day.minutes == 611.0 and _day.is_working(), "Tag nicht wiederhergestellt")
	data.erase("day")
	data.progress["stats"] = {&"earned": 9000}
	_game.from_save(data)
	check(_day.is_working() and _day.changed and _day.number == 1, "Alter Spielstand beginnt nicht in einer Schicht")
	check(_day._before[&"earned"] == _game.progress.stat(&"earned"), "Die erste Bilanz eines alten Spielstands zählt alles von früher mit")


func test_loading_in_the_morning_and_evening_puts_the_player_back() -> void:
	await _start()
	_day.from_save({"number": 2, "phase": Day.Phase.MORNING, "minutes": 350.0, "changed": false})
	_day.resume()
	await physics_frames(3)
	check(_player.global_position.distance_to(Entrance.CAR_SPOT) < 0.3, "Morgens nicht am Auto")
	_day.from_save({"number": 2, "phase": Day.Phase.EVENING, "minutes": 905.0, "changed": true})
	_day.resume()
	await physics_frames(3)
	check(_player.global_position.distance_to(Entrance.CLOCK) < 0.3, "Abends nicht an der Stempeluhr")
	_day.from_save({"number": 2, "phase": Day.Phase.MEETING, "minutes": 360.0, "changed": true})
	_day.resume()
	await physics_frames(3)
	check(_player.global_position.distance_to(Entrance.CLOCK) < 0.3 and not _day.is_working(), "Vor der Ansage geladen: nicht an der Uhr")
	_day.from_save({"number": 2, "phase": Day.Phase.HOME, "minutes": 905.0, "changed": true})
	_day.resume()
	check(_day.number == 3 and _day.phase == Day.Phase.MORNING, "Nach der Bilanz geladen: kein neuer Tag")


func test_clock_and_order_cards_share_the_corner() -> void:
	await _start()
	await physics_frames(20)
	var hud: Hud = _game.get_node("Hud")
	check(_view.clock.visible and hud._orders.visible, "Uhr oder Aufträge fehlen")
	check(_view.clock.get_global_rect().end.y <= hud._orders.get_global_rect().position.y, "Uhr und Auftragskarten überdecken sich")
	var before := hud._orders.get_global_rect().position
	_day.arrive()
	await physics_frames(5)
	check(not hud._orders.visible, "Aufträge stehen schon vor der Schicht da")
	check(_view.clock.get_global_rect().end.y <= _view.hint.get_global_rect().position.y, "Uhr und Hinweis überdecken sich")
	_begin()
	await physics_frames(5)
	check(hud._orders.visible and hud._orders.get_global_rect().position == before, "Auftragskarten springen")


func test_the_guide_leads_out_when_the_shift_is_over() -> void:
	await _start()
	_day.running = true
	_day.minutes = Balance.DAY_END
	await physics_frames(3)
	check(Guide.next_step(_game).get("sign", &"") == &"uhr", "Wegweiser führt nicht zur Stempeluhr")
	_day._stamp_out()
	check(Guide.next_step(_game).get("sign", &"") == &"auto", "Wegweiser führt nicht zum Auto")


func test_the_announcement_picks_the_day_and_a_focus() -> void:
	await _start()
	_day.number = 14
	_day.arrive()
	_day._stamp()
	var variety := _game.progress.variety
	check(not variety.clocked, "Die besonderen Tage laufen noch nach eigener Uhr")
	_day.open_shift(&"grosskunde", &"sorgfalt")
	check(variety.today == &"grosskunde" and variety.day == 14, "Falscher Tag: %s" % variety.today)
	check(is_equal_approx(variety.effect(&"clean"), Briefing.FOCUS[&"sorgfalt"].effects[&"clean"]), "Der Schwerpunkt wirkt nicht")
	check(is_equal_approx(variety.effect(&"truck"), Variety.DAYS[&"grosskunde"].effects[&"truck"]), "Der besondere Tag wirkt nicht")
	var data: Dictionary = bytes_to_var(var_to_bytes(_game.to_save()))
	variety.focus = {}
	_day.focus = &""
	_game.from_save(data)
	_day.resume()
	check(_day.focus == &"sorgfalt" and variety.effect(&"clean") > 1.0 and not variety.clocked, "Die Ansage übersteht das Laden nicht")
	_day.arrive()
	_day.resume()
	check(variety.effect(&"clean") == 1.0, "Der Schwerpunkt von gestern gilt weiter")


func test_every_announcement_weighs_something_up() -> void:
	for id: StringName in Briefing.FOCUS:
		for staff in [0, 5]:
			if staff == 0 and Briefing.FOCUS[id].get("staff", false):
				continue
			var lines := Briefing.lines(Briefing.FOCUS[id].effects, staff)
			check(lines.any(func(line: Array) -> bool: return line[2]), "%s bringt mit %d Leuten nichts" % [id, staff])
			if staff > 0 or id != &"auffuellen":
				check(lines.any(func(line: Array) -> bool: return not line[2]), "%s kostet mit %d Leuten nichts" % [id, staff])
	check(Balance.CLEAN_FACTOR * Briefing.FOCUS[&"tempo"].effects[&"clean"] > 1.0, "Bei Tempo lohnt saubere Fahrt nicht mehr")
	for number in range(1, 90):
		var days := Briefing.days(Variety.new(), number)
		check(days.size() in [1, 2, 3] and (days.size() == 1 or &"normal" not in days), "Tag %d: %s" % [number, days])
		check(&"anlernen" not in Briefing.focuses(number, 0), "Anlernen ohne Personal")


func test_the_goal_of_the_day_pays_in_the_evening() -> void:
	await _start()
	_day.arrive()
	_begin()
	check(_day.goal == Briefing.FOCUS[&"sorgfalt"].base, "Falsches Ziel: %d" % _day.goal)
	_game.progress.stats[&"earned"] = _game.progress.stat(&"earned") + 1000
	_game.progress.stats[&"clean"] = _game.progress.stat(&"clean") + 7
	var money := _game.money
	_day._stamp_out()
	_day._go_home(false)
	check(_game.money == money + 100, "Zuschlag %d statt 100" % (_game.money - money))
	check(_view._goal.visible and "7 von 4" in _view._goal_text.text and "100" in _view._goal_pay.text, "Ziel steht nicht in der Bilanz: %s" % _view._goal_text.text)
	_day.go_on()
	_begin()
	check(_day.goal == ceili(7 * Balance.DAY_GOAL_SHARE), "Das Ziel wächst nicht mit dem Vortag: %d" % _day.goal)
	_day._stamp_out()
	_day._go_home(false)
	check(_view._goal_pay.text == "verfehlt", "Verfehlt steht nicht da")


func test_the_team_stands_in_a_circle_and_goes_to_work() -> void:
	await _start()
	_game.progress.owned[&"personal"] = 5
	await physics_frames(30)
	var members := _game.crew.members()
	check(members.size() >= 5, "Nur %d Leute" % members.size())
	_day.arrive()
	await physics_frames(90)
	check(members.all(func(member: CrewMember) -> bool: return Entrance.covers(member.position)), "Morgens ist jemand nicht im Eingang")
	_day._stamp()
	await physics_frames(60 * 40)
	var circle := _day.meeting
	for member in members:
		var out := member.position.distance_to(circle.centre)
		check(absf(out - circle.radius) < 0.4, "%s steht %.1f m von der Mitte, der Kreis hat %.1f" % [member.nickname, out, circle.radius])
		check(member.position.distance_to(circle.spot()) > 1.2, "%s steht auf dem Platz des Chefs" % member.nickname)
	for i in members.size():
		for k in i:
			check(members[i].position.distance_to(members[k].position) > 0.7, "Zwei stehen ineinander")
	# Die Ansage endet mit einem Nicken, ohne Klatschen und Jubel.
	circle.is_open = true
	circle.choose_focus(&"tempo")
	var nodded := {}
	for i in 60:
		await physics_frames(1)
		for member in members:
			check(member._avatar._cheer <= 0.0, "%s jubelt" % member.nickname)
			if member._avatar._rig.nod > 0.2:
				nodded[member] = true
	check(nodded.size() == members.size(), "Nur %d von %d nicken" % [nodded.size(), members.size()])
	_day.open_shift(&"normal", &"tempo")
	for order in _game.orders:
		order.helper = -1
	_day.minutes = Balance.DAY_LUNCH.x + 1
	_game._order_timer = INF
	_game.orders.clear()
	await physics_frames(60 * 50)
	_day.minutes = Balance.DAY_LUNCH.x + 1
	await physics_frames(10)
	check(members.any(func(member: CrewMember) -> bool: return Entrance.covers(member.position)), "Mittags sitzt niemand in der Kantine")


## Ein ganzer Tag: Meeting mitten im Hinweg, Angefangenes von gestern, Neue, Pause, Feierabend. Niemand springt.
func test_nobody_in_the_team_ever_jumps() -> void:
	await _start()
	_game.progress.owned[&"personal"] = 5
	await physics_frames(60)
	_day.arrive()
	await physics_frames(60)
	var crew := _game.crew
	var where := {}
	var last := [0.0]
	var worst := [0.0, ""]
	var walked := [0.0]
	var watch := func() -> void:
		for member in crew.members():
			var at := member.global_position
			if where.has(member) and (crew.is_seen(at) or crew.is_seen(where[member])):
				var step: float = at.distance_to(where[member])
				walked[0] += step
				var over: float = step - (Balance.CREW_DODGE + 0.5) * last[0]
				if over > worst[0]:
					worst.assign([over, "%s springt %.2f m bei %s, %s" % [member.nickname, step, at, Day.Phase.find_key(_day.phase)]])
			where[member] = at
		last[0] = _game.get_process_delta_time()
	_game.get_tree().process_frame.connect(watch)
	# Gestempelt und gleich losgeredet: Die Letzten sind noch auf dem Flur.
	_day._stamp()
	await _stand(Entrance.CLOCK)
	await physics_frames(60 * 6)
	check(crew.members().any(func(member: CrewMember) -> bool: return not member.is_resting()), "Alle stehen schon, der Test prüft nichts")
	_day.meeting.open()
	await physics_frames(60)
	for i in mini(3, _game.orders.size()):
		_game.orders[i].helper = i
		_game.orders[i].work = 0.45
	_day.meeting.choose_focus(&"tempo")
	_day.open_shift(&"normal", &"tempo")
	await physics_frames(60 * 25)
	check(crew.members().any(func(member: CrewMember) -> bool: return member.order != null), "Niemand arbeitet")
	_game.progress.owned[&"personal"] = 6
	await physics_frames(60 * 15)
	crew.cheer(crew.members()[0])
	_day.minutes = Balance.DAY_LUNCH.x + 1
	await physics_frames(60 * 15)
	_day.minutes = Balance.DAY_LUNCH.y + 1
	await physics_frames(60 * 15)
	_day._stamp_out()
	await physics_frames(60 * 20)
	_game.get_tree().process_frame.disconnect(watch)
	check(worst[0] < 0.02, worst[1])
	check(walked[0] > 100.0, "Das Team ist nur %.0f m gelaufen" % walked[0])


func test_the_office_board_opens_the_shop_and_the_desk_the_planning() -> void:
	await _start()
	_day.arrive()
	_begin()
	await _stand(Office.DESK)
	# Das Büro steht in der Halle: Von hier oben darf man planen.
	check(_day.offer() == "E  Planen", "Am Schreibtisch: %s" % _day.offer())
	await _stand(Office.BOARD)
	check(_day.offer() == "E  Ausbauen", "An der Tafel: %s" % _day.offer())
	_tap(KEY_E)
	await physics_frames(3)
	check((_game.get_node("Hud") as Hud)._shop.is_open, "Die Ausbauten gehen nicht auf")


func test_a_finished_pallet_at_the_wrong_gate_says_where_it_belongs() -> void:
	await _start()
	var jack: Vehicle = get_tree().get_nodes_in_group("vehicles").filter(func(vehicle: Vehicle) -> bool: return vehicle is PalletJack)[0]
	var right := _game.orders[0]
	var other := _game.orders[1]
	right.lane = 1
	other.lane = 0
	other.lines = {&"zitronen": 4}
	right.lines = {&"aepfel": 8}
	var pallet := Pallet.create()
	_game.add_child(pallet)
	for i in 8:
		pallet.add_crate(&"aepfel")
	var lane := Hall.outbound_lane(0).get_center()
	pallet.global_position = Vector3(lane.x, 0.0, lane.y)
	jack.load_pallet = pallet
	var text := _game.drop_hint(jack)
	check("#%d gehört an WA 2" % right.number in text, "Am falschen Tor steht: %s" % text)
	check(_player.unwanted, "Die Taste leuchtet, obwohl Absetzen hier nichts bringt")


## Neben dem Regal leuchtete F mit Haken: Wer dem folgte, setzte die fertige Palette ab und nahm sie wieder auf, ohne Ende.
func test_a_finished_pallet_is_not_asked_into_storage() -> void:
	await _start()
	_game.day.phase = Day.Phase.WORK
	var jack: Vehicle = get_tree().get_nodes_in_group("vehicles").filter(func(vehicle: Vehicle) -> bool: return vehicle is PalletJack)[0]
	var pallet := Pallet.create(&"aepfel", 8)
	_game.add_child(pallet)
	_player.enter(jack)
	jack.load_pallet = pallet
	# Genau vor einen freien Lagerplatz stellen.
	for store: Store in get_tree().get_nodes_in_group("stores"):
		var index := store.slots.find(null)
		if index < 0 or not store.takes(pallet):
			continue
		var slot := store.slot_transform(index)
		jack.global_basis = slot.basis.orthonormalized()
		jack.global_position += slot.origin - jack.load_point()
		jack.global_position.y = 0.0
		if jack.fork_task().do == &"store":
			break
	check(jack.fork_task().do == &"store", "Kein freier Lagerplatz in Reichweite")
	_game.set_physics_process(false)
	jack.set_physics_process(false)
	var hud: Hud = _game.get_node("Hud")
	for finished: bool in [false, true]:
		for order in _game.orders:
			order.lines = {&"aepfel": 8} if finished and order == _game.orders[0] else {&"zitronen": 4}
		hud._process(1.0 / 60.0)
		var lit: bool = hud._prompt.visible and hud._prompt_key.visible and hud._prompt_key.strong
		check(lit != finished, "Fertig %s, F leuchtet %s" % [finished, lit])
	jack.load_pallet = null
	pallet.queue_free()


## Ein Spielstand von vor dem Arbeitstag: Die besonderen Tage zählen dort weiter, wo sie standen.
func test_an_older_save_keeps_its_special_days() -> void:
	await _start()
	var variety := _game.progress.variety
	variety.day = 15
	_day.number = 1
	_day.arrive()
	check(_day.season() == 15, "Tag %d statt 15" % _day.season())
	_day.open_shift(&"ernte", &"tempo")
	check(variety.day == 15 and _day.season() == 15, "Die Ansage setzt die Tage zurück: %d" % variety.day)
	_day.number = 2
	_day.arrive()
	_day.arrive()
	check(_day.season() == 16, "Neues Laden am Morgen zählt weiter: %d" % _day.season())


# --- Hilfen -------------------------------------------------------------------------------------


## Was am Tag besonders ist, wechselt mit dem Arbeitstag und nicht mehr nach eigener Uhr.
func test_special_days_follow_the_working_day() -> void:
	await _start()
	_day.number = 4
	_day.arrive()
	var variety := _game.progress.variety
	var before := variety.day
	variety.tick(Balance.VARIETY_DAY * 2.0)
	check(variety.day == before, "Die eigene Uhr läuft neben dem Arbeitstag weiter")
	_day.changed = true
	_begin()
	check(variety.day == 4, "Nach der Ansage gilt Tag %d statt 4" % variety.day)


func _start() -> void:
	_game = add_scene("res://scenes/main.tscn")
	_player = _game.get_node("Player")
	_day = _game.day
	_view = (_game.get_node("Hud") as Hud)._day
	_game.weather._left = INF
	await physics_frames(5)


## Stempeln und Ansage auf einmal.
func _begin() -> void:
	_day._stamp()
	_day.open_shift(&"normal", &"sorgfalt")


func _meeting() -> MeetingView:
	return (_game.get_node("Hud") as Hud)._meeting


func _stand(at: Vector3) -> void:
	_day._put(at, 0.0)
	await physics_frames(3)


func _aim(yaw: float) -> void:
	_player.rig.yaw = yaw


## Geht dem Wegweiser nach, bis done zutrifft oder 15 Sekunden um sind.
func _follow(done: Callable) -> void:
	_key(KEY_W, true)
	for i in 900:
		if done.call():
			break
		var step := _day.way()
		if step.is_empty():
			break
		_face(step.at)
		_open_door()
		await physics_frames(1)
	_key(KEY_W, false)
	await physics_frames(2)


## Steht eine Tür im Weg, geht sie wie bei einem Menschen auf Tastendruck auf.
func _open_door() -> void:
	if "Tür" in _day.offer():
		_tap(KEY_E)


func _walk_to(to: Vector3, near: float, by_hand := true) -> void:
	_key(KEY_W, true)
	for i in 900:
		var way := to - _player.global_position
		if Vector2(way.x, way.z).length() < near:
			break
		_face(Entrance.route(_player.global_position, to))
		if by_hand:
			_open_door()
		await physics_frames(1)
	_key(KEY_W, false)
	await physics_frames(2)


func _face(at: Vector3) -> void:
	var way := at - _player.global_position
	_aim(atan2(-way.x, -way.z))


func _tap(key: Key) -> void:
	_key(key, true)
	_key(key, false)


func _key(key: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


## Von einem Zimmer ins andere: Der Pfeil führt durch die Flurmitte, nicht gegen die Möbel an der Wand.
func test_the_guide_leads_from_room_to_room() -> void:
	await _start()
	_day.changed = true
	var doors := [Entrance.MEN_DOOR, Entrance.WOMEN_DOOR, Entrance.TOILET_DOOR, Entrance.LARDER_DOOR, Entrance.KITCHEN_DOOR, Entrance.CANTEEN_DOOR]
	for way: Array in [[0, 4], [1, 3], [2, 0], [2, 5], [3, 4], [4, 0], [5, 1]]:
		var to := Vector3(30.7, 0, doors[way[1]])
		await _stand(Vector3(30.7, 0.02, doors[way[0]]))
		await _walk_to(to, 0.7)
		check(_player.global_position.distance_to(to) < 1.0, "Von Tür %d zu Tür %d hängen geblieben bei %s" % [way[0], way[1], _player.global_position])


## In die Kühle und hinaus zeigt der Pfeil durchs Rolltor, auch wenn das Ziel hinter der Wand liegt.
func test_the_guide_leads_through_the_shutter() -> void:
	var half := Areas.COOL_DOOR_WIDTH / 2
	for case: Array in [[Vector3(0, 0, -10), Vector3(-10, 0, -30)], [Vector3(-10, 0, -30), Vector3(0, 0, -10)]]:
		var at: Vector3 = case[0]
		for i in 800:
			var before := at
			at = at.move_toward(CoolRoom.through_door({"at": case[1]}, at).at, 0.1)
			if (before.z < CoolRoom.DOOR.z) != (at.z < CoolRoom.DOOR.z):
				check(absf(at.x - CoolRoom.DOOR.x) < half - 0.5, "Von %s durch die Wand bei %s" % [case[0], at])
		check(at.distance_to(case[1]) < 0.2, "Von %s nicht angekommen: %s" % [case[0], at])
	var near := {"at": Vector3(5, 0, 5)}
	check(CoolRoom.through_door(near, Vector3.ZERO) == near and CoolRoom.through_door({}, Vector3.ZERO) == {}, "Umweg ohne Wand dazwischen")


## Wer abends stur dem Wegweiser folgt, bleibt an keiner Ecke hängen.
func test_the_way_home_leads_from_the_hall_to_the_car() -> void:
	await _start()
	_day.arrive()
	_begin()
	_day.changed = true
	await _stand(Entrance.HALL_SPOT)
	_day.minutes = Balance.DAY_END
	_day.phase = Day.Phase.EVENING
	for i in 2:
		await _follow(func() -> bool: return "Nach Hause" in _day.offer())
	check("Nach Hause" in _day.offer(), "Keine Heimfahrt am Auto, steht bei %s" % _player.global_position)


func test_the_radio_changes_the_focus_once_and_counts_from_there() -> void:
	await _start()
	_day.arrive()
	_begin()
	_day.focus = &"tempo"
	_game.progress.stats[&"clean"] = _game.progress.stat(&"clean") + 9
	_day.minutes = (Balance.DAY_START + Balance.DAY_END) / 2.0
	await _stand(Office.RADIO + Vector3.UP * 0.02)
	check(_day.use(), "Am Funkgerät geht nichts")
	var view := (_game.get_node("Hud") as Hud)._meeting
	check(view.is_open and view.ids[view.picked] == &"tempo", "Die laufende Ansage ist nicht vorgewählt")
	view._waited = 1.0
	view.choose(view.ids.find(&"tempo"))
	check(not view.is_open and _day.can_radio(), "Wer nichts ändert, hat schon gefunkt")
	_day.use()
	view._waited = 1.0
	view.choose(view.ids.find(&"sorgfalt"))
	check(_day.focus == &"sorgfalt" and _game.progress.variety.focus == Briefing.FOCUS[&"sorgfalt"].effects, "Die neue Ansage wirkt nicht")
	check(_day.reached_goal() == 0, "Was vorher geschafft war, zählt für das neue Ziel: %d" % _day.reached_goal())
	check(_day.goal >= 1 and _day.goal <= Briefing.target(&"sorgfalt", {}), "Ziel %d" % _day.goal)
	check(not _day.can_radio(), "Zweimal am Tag gefunkt")
	var saved := _day.to_save()
	_day.radioed = false
	_day.from_save(saved)
	check(_day.radioed and _day.focus == &"sorgfalt" and _day.reached_goal() == 0, "Der Funkspruch fehlt im Spielstand")
	_day.arrive()
	check(not _day.radioed and _day.goal_from == 0, "Am nächsten Tag gilt es nicht neu")


func test_trophies_follow_the_milestones() -> void:
	await _start()
	_day.arrive()
	_begin()
	var shown: Trophies = _game.find_child("Trophies", true, false)
	check(shown != null and shown.get_child_count() == Progress.MILESTONES.size(), "Nicht für jeden Meilenstein ein Platz")
	var before := (shown.get_node("crates") as MeshInstance3D).get_aabb().size.y
	_game.progress.stats[&"crates"] = 100000
	_game.progress.check_milestones()
	await physics_frames(2)
	check((shown.get_node("crates") as MeshInstance3D).get_aabb().size.y > before + 0.05, "Nach dem Meilenstein steht nichts auf dem Sockel")
	check(Trophies.metal_of(0) == 0 and Trophies.metal_of(20) == Trophies.METALS.size() - 1, "Metall je Stufe")
	await _stand(Office.TROPHIES + Vector3(0, 0.02, -0.8))
	check(_day.use(), "Vor den Andenken geht nichts")
	await physics_frames(4)
	check((_game.get_node("Hud") as Hud)._shop._page == 1, "Es öffnen sich nicht die Meilensteine")


func test_the_day_names_the_pad_buttons() -> void:
	await _start()
	var before := Pad.active
	Pad.active = true
	check(Pad.cap("A") == "LS" and Pad.cap("Gas") == "RT" and Pad.cap("Bremse") == "LT" and Pad.cap("W") == "LS", "Am Gamepad stehen Buchstaben der Tastatur")
	Pad.active = false
	check(Pad.cap("A") == "A" and Pad.cap("Gas") == "W" and Pad.cap("Bremse") == "S", "An der Tastatur: %s %s" % [Pad.cap("A"), Pad.cap("Gas")])
	var view := (_game.get_node("Hud") as Hud)._meeting
	_day.arrive()
	_day._stamp()
	view.open()
	view.ids.assign([&"normal"])
	view.tick(0.1)
	check(view._choosing.all(func(part: Control) -> bool: return not part.visible), "Bei nur einer Karte steht „Wählen“")
	view.ids.assign([&"normal", &"ernte"])
	view.tick(0.1)
	check(view._choosing.all(func(part: Control) -> bool: return part.visible), "Bei zwei Karten fehlt der Hinweis")
	Pad.active = true
	view.tick(0.1)
	check(not view._choosing[1].visible, "Am Gamepad steht der Stick doppelt")
	view._fill()
	var event := InputEventJoypadMotion.new()
	event.axis = JOY_AXIS_LEFT_X
	event.axis_value = 0.8
	check(not view.take_key(event) and view.picked == 0, "Jeder Zwischenwert des Sticks zählt als Druck")
	Pad.active = before


func test_the_clock_makes_room_for_the_balance() -> void:
	await _start()
	_day.arrive()
	_begin()
	_view.tick(0.1, false)
	check(_view.clock.visible, "Während der Schicht fehlt die Uhr")
	_view.is_open = true
	_view.tick(0.1, false)
	check(not _view.clock.visible, "Die Uhr steht hinter der Bilanz")
	_view._show_goal({"focus": &"sorgfalt", "done": 1, "target": 4, "bonus": 0})
	var missed := (_view._goal_sign.get_child(-1) as Glyph).modulate
	_view._show_goal({"focus": &"sorgfalt", "done": 4, "target": 4, "bonus": 50})
	check(missed.a < 0.8 and (_view._goal_sign.get_child(-1) as Glyph).modulate == Color.WHITE, "Verfehlt sieht aus wie geschafft")
	_view.is_open = false


## Jede Tageskarte sagt, was sie bewirkt: „Alles wie immer“ steht nur beim normalen Tag.
func test_every_day_card_says_what_it_does() -> void:
	for id: StringName in Variety.DAYS:
		var says := Briefing.extra(id)[0] != "" or not Briefing.lines(Briefing.day_effects(id), 0).is_empty()
		check(says == (id != &"normal"), "%s sagt nicht, was los ist" % id)
	check(Ui.times(Balance.DEMAND_FACTOR) in Briefing.lines({&"demand": 2.5}, 0)[0][0], "Am Markttag fehlt, was gefragte Ware bringt")


## Auf den breitesten Karten und in der Bilanzzeile bleibt alles im Rahmen, auch groß geschrieben.
func test_cards_and_ride_choice_hold_their_text() -> void:
	await _start()
	var hud: Hud = _game.get_node("Hud")
	var view := hud._meeting
	view.open()
	hud._day._shade.show()
	hud._day._again.show()
	view.ids.assign([&"gast_hafen", &"gast_bahnhof", &"kunststueck"])
	view._fill()
	await physics_frames(3)
	for card: Button in view._cards.get_children():
		var needs := (card.get_child(0) as Control).get_combined_minimum_size()
		check(card.size.x >= needs.x and card.size.y >= needs.y, "Karte %s zu klein für %s" % [card.size, needs])
	var again := hud._day._again
	check(again.custom_minimum_size.x >= (again.get_child(0) as Control).get_combined_minimum_size().x + 19, "Die Zeile zur Heimfahrt ist zu schmal: %s für %s" % [again.custom_minimum_size, (again.get_child(0) as Control).get_combined_minimum_size()])


## Wette an der Pinnwand: freiwillig, vor dem Stempeln, abgerechnet am Abend, und sie bringt niemanden ins Minus.
func test_bet_is_free_and_never_blocks() -> void:
	await _start()
	_day.number = 1
	_day.arrive()
	check(_day.bet.id == &"", "Am ersten Tag hängt schon eine Wette")
	_day.number = 3
	_day.arrive()
	check(_day.bet.id == &"sanft", "Tag 3: %s" % _day.bet.id)
	_day.upset(&"sanft")
	check(not _day.bet.broken, "Ohne Zusage platzt sie")
	_day.changed = true
	_game.player.global_position = Entrance.PINBOARD
	check(_day.offer() == "E  Wette annehmen", _day.offer())
	_day.use()
	check(_day.bet.taken and _day.offer() == "Die Wette gilt", _day.offer())
	var hud: Hud = _game.get_node("Hud")
	hud._show_prompt("Die Wette gilt")
	var pill: StyleBox = hud._prompt.get_theme_stylebox("panel")
	check(pill.content_margin_left == pill.content_margin_right, "Auskunft ohne Taste sitzt schief")
	var kept := Bet.new()
	kept.from_save(_day.bet.to_save())
	check(kept.to_save() == _day.bet.to_save(), "Die Wette überlebt das Speichern nicht")
	_day.phase = Day.Phase.WORK
	_day._before[&"earned"] = _game.progress.stat(&"earned") - 1000
	var results: Array[Dictionary] = []
	_day.ended.connect(func(result: Dictionary) -> void: results.append(result))
	var before := _game.money
	_day.come_home()
	check(results[-1].bet.won and _game.money == before + roundi(1000 * Balance.BET_WIN), "Gewonnen: %s" % results[-1].bet)
	_day.bet.taken = true
	_day.upset(&"heil")
	check(not _day.bet.broken, "Umkippen zählt nicht bei dieser Wette")
	_day.upset(&"sanft")
	_game.money = 7
	_day._before[&"earned"] = _game.progress.stat(&"earned") - 1000
	_day.come_home()
	check(not results[-1].bet.won and results[-1].bet.pay == -7 and _game.money == 0, "Verloren: %s, Geld %d" % [results[-1].bet, _game.money])


func test_bet_on_own_orders_counts() -> void:
	var bet := Bet.new()
	bet.offer(2, 4)
	check(bet.id == &"fleiss" and bet.target == 5 and "5" in bet.text(), "%s %d" % [bet.id, bet.target])
	check(not bet.is_won(4) and bet.is_won(5) and bet.pay(0, 4) == 0, "Zählt falsch")


## Die erste Woche soll jeden Tag etwas Neues zur Wahl stellen, auch wer immer das Erste nimmt.
func test_first_week_brings_something_new_each_day() -> void:
	var variety := Variety.new()
	variety.begin_day(1, &"normal")
	for number in range(2, 6):
		var days := Briefing.days(variety, number)
		check(not variety.seen.has(days[0]), "Tag %d bringt nichts Neues: %s" % [number, days])
		variety.begin_day(number, days[0])
