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
	await physics_frames(70)
	check(_day.changed, "Nicht umgezogen")
	await _follow(func() -> bool: return "Einstempeln" in _day.offer())
	check("Einstempeln" in _day.offer(), "An der Uhr fehlt der Hinweis, steht bei %s" % _player.global_position)
	_tap(KEY_E)
	await physics_frames(3)
	check(_day.is_working() and _day.minutes >= Balance.DAY_START, "Nicht eingestempelt")
	await _walk_to(Entrance.HALL_SPOT, 0.4)
	check(_player.global_position.x < Hall.EAST, "Kein Weg ins Lager, steht bei %s" % _player.global_position)
	check(absf(_player.global_position.y) < 0.1, "Im Lager nicht auf dem Boden")


func test_both_changing_rooms_work() -> void:
	await _start()
	for spot: Vector3 in [Entrance.MEN_LOCKER, Entrance.WOMEN_LOCKER]:
		_day.arrive()
		await _stand(spot)
		check(_day.offer() == "E  Umziehen", "Kein Spind bei %s: %s" % [spot, _day.offer()])
		_tap(KEY_E)
		await physics_frames(70)
		check(_day.changed, "Umziehen klappt nicht bei %s" % spot)


func test_nobody_stamps_in_without_changing() -> void:
	await _start()
	_day.arrive()
	await _stand(Entrance.CLOCK)
	check(_day.offer() == "Erst umziehen", "Hinweis an der Uhr: %s" % _day.offer())
	_tap(KEY_E)
	await physics_frames(3)
	check(_day.phase == Day.Phase.MORNING, "In Straßenkleidung eingestempelt")
	await _stand(Vector3(Entrance.WEST + 0.8, 0.02, Entrance.HALL_DOOR))
	await physics_frames(30)
	check(_game.entrance.hall_door.openness() == 0.0, "Tür zum Lager geht vor dem Stempeln auf")


func test_every_room_can_be_entered() -> void:
	await _start()
	_day.arrive()
	var rooms := {"Herren": Entrance.MEN_LOCKER, "Lagerraum": Vector3(29.5, 1, Entrance.STORE_DOOR), "Damen": Entrance.WOMEN_LOCKER,
			"WC": Vector3(35.6, 1, Entrance.TOILET_DOOR), "Vorrat": Vector3(35.6, 1, Entrance.LARDER_DOOR),
			"Küche": Vector3(35.4, 1, Entrance.KITCHEN_DOOR), "Kantine": Vector3(35.4, 1, Entrance.CANTEEN_DOOR)}
	for room: String in rooms:
		var to: Vector3 = rooms[room]
		await _stand(Vector3(32.7, Entrance.FLOOR + 0.02, 6.0))
		await _walk_to(to, 0.7)
		check(_player.global_position.distance_to(to) < 1.0, "%s nicht erreicht, steht bei %s" % [room, _player.global_position])
		await _walk_to(Vector3(32.7, Entrance.FLOOR, 6.0), 0.7)
		check(absf(_player.global_position.x - 32.7) < 1.2, "Aus %s nicht wieder heraus, steht bei %s" % [room, _player.global_position])


func test_the_guide_never_leads_into_a_door_frame() -> void:
	await _start()
	_day.changed = true
	for from: Vector3 in [Vector3(23.65, 0.02, -4.9), Vector3(23.6, 0.02, -3.0), Vector3(21.0, 0.02, 2.0)]:
		await _stand(from)
		await _walk_to(Entrance.CLOCK, 0.7)
		check(_player.global_position.distance_to(Entrance.CLOCK) < 1.0, "Von %s nicht zur Uhr, steht bei %s" % [from, _player.global_position])
	for from: Vector3 in [Vector3(25.0, 0.02, -4.7), Vector3(25.0, 0.02, -2.95)]:
		await _stand(from)
		await _walk_to(Entrance.HALL_SPOT, 0.5)
		check(_player.global_position.distance_to(Entrance.HALL_SPOT) < 0.8, "Von %s nicht ins Lager, steht bei %s" % [from, _player.global_position])
	await _stand(Vector3(31.0, Entrance.FLOOR + 0.02, 12.6))
	await _walk_to(Vector3(32.7, Entrance.FLOOR, 6.0), 0.7)
	check(_player.global_position.y < 1.2 and Vector2(_player.global_position.x, _player.global_position.z).distance_to(Vector2(31.0, 12.6)) < 2.0,
			"Die geschlossene Eingangstür hält nicht auf")


func test_the_office_building_stays_shut_behind_glass() -> void:
	await _start()
	await _stand(Vector3(32.7, Entrance.FLOOR + 0.02, 14.5))
	_aim(PI)
	_key(KEY_W, true)
	await physics_frames(90)
	_key(KEY_W, false)
	check(_player.global_position.z < Entrance.SOUTH + 0.1, "Durch die Glastür gelaufen: %s" % _player.global_position)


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
	_day._stamp()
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
	_day._stamp()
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
	await physics_frames(70)
	check(_view.is_open and _player.in_menu, "Keine Tagesbilanz")
	check("640" in _view._earned.text and _view._facts[0].text == "3", "Bilanz stimmt nicht: %s, %s" % [_view._earned.text, _view._facts[0].text])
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
	check(_day.is_working() and _day.changed, "Der Morgen lässt sich nicht überspringen")
	check(_player.global_position.distance_to(Entrance.HALL_SPOT) < 0.5, "Steht nach dem Abkürzen bei %s" % _player.global_position)
	check(not _view.hint.visible, "Hinweis bleibt während der Arbeit stehen")
	_day.minutes = Balance.DAY_END
	_day._stamp_out()
	_key(KEY_ENTER, true)
	await physics_frames(roundi(Balance.DAY_SKIP * 60) + 10)
	_key(KEY_ENTER, false)
	check(_day.phase == Day.Phase.HOME and _view.is_open, "Der Heimweg lässt sich nicht überspringen")


func test_the_day_is_saved_and_old_saves_still_load() -> void:
	await _start()
	_day.arrive()
	_day._stamp()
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
	_day._stamp()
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
	_day._stamp()
	check(variety.day == 4, "Nach dem Stempeln gilt Tag %d statt 4" % variety.day)


func _start() -> void:
	_game = add_scene("res://scenes/main.tscn")
	_player = _game.get_node("Player")
	_day = _game.day
	_view = (_game.get_node("Hud") as Hud)._day
	_game.weather._left = INF
	await physics_frames(5)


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
		await physics_frames(1)
	_key(KEY_W, false)
	await physics_frames(2)


func _walk_to(to: Vector3, near: float) -> void:
	_key(KEY_W, true)
	for i in 900:
		var way := to - _player.global_position
		if Vector2(way.x, way.z).length() < near:
			break
		_face(Entrance.route(_player.global_position, to))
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
