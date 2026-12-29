extends TestCase
## Heimfahrt: die Strecke für sich und wie sie in den Abend eingebaut ist.

var _game: Game
var _day: Day
var _view: DayView


func _start() -> void:
	_game = add_scene("res://scenes/main.tscn")
	_game.weather._left = INF
	await physics_frames(5)
	_day = _game.day
	_day.arrive()
	_day.changed = true
	_view = (_game.get_node("Hud") as Hud)._day
	_day.phase = Day.Phase.EVENING
	_day.minutes = Balance.DAY_END


## Fährt ganz durch. careful: bremst, wenn es enger wird; sonst immer Vollgas.
func _ride(number: int, careful: bool) -> Drive:
	var drive := Drive.new(number)
	while not drive.is_home() and drive.seconds < 200.0:
		var need := drive.need() if careful else 0.0
		drive.step(1.0 / 60.0, 0.0 if need > 1.0 else 1.0, clampf(need / Balance.DRIVE_BRAKE, 0.0, 1.0) if need > 1.0 else 0.0)
	return drive


func test_every_ride_is_short_and_a_careful_one_pays() -> void:
	var events := {}
	for number in range(1, 21):
		var calm := _ride(number, true)
		var fast := _ride(number, false)
		events[calm.event] = true
		for drive: Drive in [calm, fast]:
			check(drive.is_home() and drive.seconds > 30.0 and drive.seconds < 65.0, "Tag %d (%s) dauert %.0f s" % [number, drive.event, drive.seconds])
		check(Drive.bonus(calm.calm, 1000) > 0, "Tag %d (%s): vorsichtig, aber nur %.2f ruhig" % [number, calm.event, calm.calm])
		check(Drive.bonus(fast.calm, 1000) == 0, "Tag %d (%s): Vollgas gilt als ruhig, %.2f" % [number, fast.event, fast.calm])
	check(events.size() >= 4, "Zu wenig Abwechslung: %s" % [events.keys()])


## An der Engstelle fährt man auf der Gegenspur: Da darf niemand entgegenkommen.
func test_nobody_comes_through_the_road_works() -> void:
	var seen := 0
	for number in range(1, 40):
		var drive := Drive.new(number)
		while drive.works.y > 0.0 and not drive.is_home() and drive.seconds < 200.0:
			var need := drive.need()
			drive.step(1.0 / 30.0, 0.0 if need > 1.0 else 1.0, clampf(need / Balance.DRIVE_BRAKE, 0.0, 1.0) if need > 1.0 else 0.0)
			if drive.shift(drive.at) < -1.0:
				seen += 1
				for other in drive.others:
					check(other.way > 0 or absf(other.at - drive.at) > 5.0, "Tag %d: Gegenverkehr in der Engstelle" % number)
	check(seen > 0, "Keine Baustelle in vierzig Tagen")


func test_the_same_day_is_the_same_ride() -> void:
	var one := _ride(7, true)
	var two := _ride(7, true)
	check(one.event == two.event and is_equal_approx(one.seconds, two.seconds), "Tag 7 fährt sich zweimal verschieden")


## Jede Gelegenheit annehmen: nie länger als gut eine Minute, niemand wird gerammt, und es bleibt abwechslungsreich.
func test_choices_keep_the_ride_short_and_varied() -> void:
	var seen := {}
	var gifts := {}
	for number in range(1, 41):
		var drive := Drive.new(number)
		while not drive.is_home() and drive.seconds < 100.0:
			var offer := drive.offered()
			if offer:
				seen[offer.kind] = seen.get(offer.kind, 0) + 1
				drive.take(offer)
			var need := drive.need()
			drive.step(1.0 / 60.0, 1.0, clampf(need / Balance.DRIVE_BRAKE, 0.0, 1.0) if need > 1.0 else 0.0)
			for other in drive.others:
				if absf(drive.aside) < 1.2 and other.way > 0:
					check(absf(other.at - drive.at) > (other.length() + Drive.CAR) / 2 - 0.3, "Tag %d: Unfall bei %.0f m" % [number, drive.at])
				elif drive.aside < -1.5 and other.way < 0:
					check(absf(other.at - drive.at) > 12.0, "Tag %d: Gegenverkehr beim Überholen" % number)
		check(drive.seconds <= 65.5, "Tag %d dauert mit allem %.0f s" % [number, drive.seconds])
		check(drive.calm >= Balance.DRIVE_CALM, "Tag %d: Wer Ja sagt, verliert die Ruhe (%.2f)" % [number, drive.calm])
		if drive.found != &"":
			gifts[drive.found] = true
	for kind: StringName in Drive.CHANCES:
		check(seen.get(kind, 0) >= 4, "%s kommt in 40 Tagen nur %d-mal" % [kind, seen.get(kind, 0)])
	check(gifts.size() >= 4, "Nur %d Mitbringsel in 40 Tagen" % gifts.size())


func test_getting_into_the_car_shows_the_ride_and_enter_skips_it() -> void:
	await _start()
	var money := _game.money
	_day._go_home()
	await physics_frames(5)
	check(_view.drive != null and not _view.is_open, "Keine Fahrt nach dem Einsteigen")
	check(_game.player.in_menu and _game.get_viewport().disable_3d, "Das Lager läuft hinter der Fahrt weiter")
	Input.action_press(&"skip_way")
	await physics_frames(roundi(Balance.DAY_SKIP * 60) + 60)
	Input.action_release(&"skip_way")
	check(_view.is_open and _view.drive == null, "Enter führt nicht zur Bilanz")
	check(not _game.get_viewport().disable_3d, "Das Lager bleibt dunkel")
	check(_game.money == money and not _view._ride_line.visible, "Überspringen zahlt einen Zuschlag")


func test_oncoming_traffic_stays_off_the_own_driveway() -> void:
	await _start()
	_day._go_home()
	await physics_frames(3)
	var drive := _view.drive._drive
	var scene := _view.drive._scene
	var coming: Drive.Other = drive.others.filter(func(other: Drive.Other) -> bool: return other.way < 0)[0]
	var home := drive.spot(drive.length).origin
	for i in 60:
		coming.at = drive.length + 20.0 - i
		scene._show_others()
		check((scene._others[coming] as Node3D).position.distance_to(home) > 6.0, "Gegenverkehr in der Einfahrt bei %.0f" % coming.at)


func test_a_calm_ride_is_on_the_card_and_paid_once() -> void:
	await _start()
	var money := _game.money
	_day._go_home()
	await physics_frames(3)
	_view.drive.arrived.emit(1.0, 1.0)
	check(_game.money == money + Balance.DRIVE_BONUS_LEAST, "Zuschlag: %d" % (_game.money - money))
	check(_view._ride_line.visible and _view.is_open, "Der Zuschlag steht nicht in der Bilanz")
	_day.go_on()
	_day._go_home(false)
	check(not _view._ride_line.visible, "Der Zuschlag steht auch am nächsten Tag da")


## Mehrspieler: Der Gast übernimmt Tag, Uhr und Ansage und steht danach in derselben Schicht.
func test_a_guest_follows_the_day_of_the_host() -> void:
	await _start()
	_day.go_on()
	_day.changed = true
	_day.open_shift(&"", &"tempo")
	_day.minutes = 600.0
	var state := bytes_to_var(var_to_bytes(_day.shared())) as Dictionary
	_day.from_save({"number": 1, "phase": Day.Phase.MORNING, "minutes": 360.0, "changed": false})
	_day.follow(state)
	check(_day.number == state.number, "Tag %d statt %d" % [_day.number, state.number])
	check(_day.is_working() and _day.minutes == 600.0 and _day.focus == state.focus, "Gast steht bei %s" % [_day.shared()])


## Beim Losfahren steht die Welt schon: Sonst übersetzt die Grafikkarte dann alles auf einmal, und das Bild steht.
func test_the_ride_is_built_before_leaving() -> void:
	await _start()
	await physics_frames(60)
	var ahead := _view._prep._scene
	check(ahead != null and ahead._left.is_empty(), "Am Auto ist die Fahrt nicht fertig gebaut")
	_day._go_home()
	await physics_frames(2)
	check(_view.drive._scene == ahead and ahead._drive == _day._drive, "Die Fahrt wurde noch einmal gebaut")


## Wird es inzwischen dunkel, stimmt das Licht der gebauten Welt nicht mehr.
func test_a_ride_built_too_early_is_built_again() -> void:
	await _start()
	await physics_frames(60)
	var ahead := _view._prep._scene
	_day.minutes = Balance.DAY_LATEST
	_day._go_home()
	await physics_frames(2)
	check(_view.drive._scene != ahead and _view.drive._scene._dusk == 1.0, "Es wird nicht dunkel")


## Vorgebaut und erst beim Losfahren gebaut sieht die Fahrt am späten Abend gleich hell aus.
func test_the_late_ride_is_lit_the_same_when_built_ahead() -> void:
	await _start()
	_day.minutes = Balance.DAY_LATEST
	await physics_frames(60)
	var ahead := _view._prep._scene
	check(ahead != null and ahead._left.is_empty() and ahead._dusk == 1.0, "Nicht für den Abend vorgebaut")
	var fresh := DriveScene.new(_game, ahead._drive)
	add_child(fresh)
	fresh.finish()
	var lights := func(scene: DriveScene) -> Array:
		return scene.find_children("*", "Light3D", true, false).map(func(light: Light3D) -> Array: return [light.light_energy, light.light_color, light.visible])
	check(lights.call(ahead) == lights.call(fresh) and lights.call(ahead).size() > 2, "Anderes Licht: %s statt %s" % [lights.call(ahead), lights.call(fresh)])
	_day._go_home()
	await physics_frames(2)
	check(_view.drive._scene == ahead, "Der Vorbau gilt nicht")
