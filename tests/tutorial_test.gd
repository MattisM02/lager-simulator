extends TestCase
## Der Rundgang mit Matze: Er führt, wartet, drängelt und hält nie auf. Den ganzen Weg spielt tools/play_tutorial.gd.

var _game: Game
var _player: Player
var _day: Day
var _tour: Tutorial


func test_tutorial_leads_from_the_stairs_to_the_first_pay() -> void:
	await _start()
	check(_id() == &"empfang" and _tour.matze.position.distance_to(Tutorial.LANDING) < 0.1, "Matze wartet nicht an der Treppe")
	await physics_frames(20)
	check(_tour.matze.is_talking(), "Matze begrüßt niemanden")
	await _stand(Tutorial.LANDING + Vector3(0.6, 0, 1.2))
	await _until(func() -> bool: return _id() == &"kantine")
	check(_id() == &"kantine", "Nach der Begrüßung geht es nicht weiter: %s" % _id())
	await _stand(Vector3(Entrance.HALLWAY, 0, Entrance.CANTEEN_DOOR + 1.0))
	await _until(func() -> bool: return _id() == &"umkleide")
	check(_id() == &"umkleide", "An der Kantine geht es nicht vorbei: %s" % _id())
	_day.changed = true
	await physics_frames(3)
	check(_id() == &"uhr", "Umgezogen, aber: %s" % _id())
	_day._stamp()
	await physics_frames(3)
	check(_day.is_working() and _day.focus == Balance.TUTORIAL_FOCUS, "Statt der Ansage beginnt die Schicht nicht")
	check(_id() == &"wareneingang" and _day.way().text == "Wareneingang", "Nach dem Stempeln: %s, %s" % [_id(), _day.way()])
	await _stand(Tutorial.STEPS[4].way)
	_tour.matze.stand_at(Tutorial.STEPS[4].at)
	await _until(func() -> bool: return _id() == &"ameise")
	var jack: PalletJack = _tour._jacks()[0]
	_player.enter(jack)
	await physics_frames(3)
	check(_id() == &"palette", "Auf der Ameise: %s" % _id())
	var begun: Pallet = Guide._started(_player, _game.orders)
	check(begun != null and begun.global_position.distance_to(jack.global_position) < 3.5, "Keine fast fertige Palette hinter der Ameise")
	jack.grab(begun)
	await physics_frames(3)
	check(_id() == &"packen", "Mit Palette: %s" % _id())
	var order := Order.best_for(_game.orders, begun)
	for good: StringName in order.lines:
		while begun.contents().get(good, 0) < order.lines[good]:
			begun.add_crate(good)
	await physics_frames(3)
	check(_id() == &"verladen", "Fertig gepackt: %s" % _id())
	_game.paid.emit(100, Vector3.ZERO, true)
	await physics_frames(3)
	check(_id() == &"fertig", "Nach dem Lohn: %s" % _id())
	await _until(func() -> bool: return not _tour.is_on(), 1500)
	check(not _tour.is_on() and _tour.visits and Settings.value(&"rundgang") == 1, "Der Rundgang endet nicht")
	check(_tour.matze.goal() == Tutorial.SEAT, "Matze geht nicht Kaffee trinken")


func test_tutorial_waits_for_slow_ones_and_nags() -> void:
	await _start()
	await _stand(Tutorial.LANDING + Vector3(0.6, 0, 1.2))
	await _until(func() -> bool: return _id() == &"kantine")
	_day.changed = true
	# Er geht voraus, bleibt aber unterwegs stehen, wenn niemand kommt.
	await _until(func() -> bool: return _tour._holding, 900)
	check(_tour._holding, "Er läuft davon, Abstand %.1f" % _tour._gap())
	var at := _tour.matze.position
	await _until(func() -> bool: return _tour._quiet < 0.1 and _tour._patience > Balance.TUTORIAL_PATIENCE.x, 1200)
	check(_tour._patience > Balance.TUTORIAL_PATIENCE.x and _tour.matze.is_talking(), "Er drängelt nicht")
	check(_tour.matze.position.distance_to(at) < 1.0, "Er wartet nicht")
	check(_id() == &"uhr", "Trödeln ändert den Schritt: %s" % _id())
	await _stand(_tour.matze.position + Vector3(1.5, 0, 0))
	await physics_frames(30)
	check(not _tour._holding, "Er geht nicht weiter, obwohl man da ist")


## Wer ihm davonläuft und alles schon kann, wird nicht aufgehalten.
func test_tutorial_follows_whoever_runs_ahead() -> void:
	await _start()
	_day.changed = true
	_day._stamp()
	await _stand(Vector3(5.5, 0, 4.0))
	_player.enter(_tour._jacks()[0])
	await physics_frames(3)
	check(_id() == &"palette", "Vorgelaufen, aber: %s" % _id())
	await _until(func() -> bool: return _tour.matze.position.x < Hall.EAST, 1500)
	check(_tour.matze.position.x < Hall.EAST, "Matze kommt nicht nach, steht bei %s" % _tour.matze.position)


## Die erste Palette steht genau hinter der Gabel: gerade zurück und anheben, sonst nichts.
func test_tutorial_first_pallet_takes_one_straight_drive() -> void:
	await _start()
	_day.changed = true
	_day._stamp()
	await _stand(Vector3(5.5, 0, 4.0))
	_player.enter(_tour._jacks()[0])
	await physics_frames(3)
	Input.action_press("move_back", 0.6)
	await _until(func() -> bool: return _id() != &"palette", 900)
	Input.action_release("move_back")
	check(_id() == &"anheben", "Geradeaus geht es nicht hinein: %s, %s" % [_id(), _player.vehicle.fork_task()])
	Input.action_press("fork_up")
	await _until(func() -> bool: return _id() == &"packen", 300)
	Input.action_release("fork_up")
	check(_id() == &"packen", "Sie hebt nicht an: %s" % _id())


## Mit dem Gerät zum Mitgehen passt „Aufsteigen“ nicht.
func test_tutorial_names_the_first_vehicle_right() -> void:
	await _start()
	check(_tour._words(&"ameise") == &"ameise", "Falscher Satz zur Ameise")
	_tour._jacks()[0].title = Tutorial.HAND_JACK
	check(_tour._words(&"ameise") == &"handameise", "Falscher Satz zur Hand-Ameise")
	check(_tour._words(&"palette") == &"palette", "Falscher Satz zur Palette")


## Kommen Mitspieler dazu, ist er weg, ohne als gesehen zu gelten, und der Tag geht normal weiter.
func test_tutorial_makes_way_for_guests() -> void:
	await _start()
	_tour.stand_down()
	await physics_frames(5)
	check(not _tour.is_on() and _tour.matze == null, "Matze ist noch da")
	check(Settings.value(&"rundgang") == 0, "Der Rundgang gilt als gesehen")
	_tour.repeat()
	check(not _tour.is_on(), "Mit anderen lässt er sich starten")
	_day.changed = true
	_day._stamp()
	check(_day.phase == Day.Phase.MEETING, "Die Ansage fehlt")


func test_tutorial_can_be_skipped() -> void:
	await _start()
	check(_day.can_skip(), "Kein Hinweis zum Überspringen")
	Input.action_press(&"skip_way")
	await physics_frames(roundi(Balance.DAY_SKIP * 60.0) + 60)
	check(not _tour.is_on() and _day.phase == Day.Phase.MORNING, "Derselbe Druck kürzt gleich den ganzen Weg ab, oder gar nichts")
	Input.action_release(&"skip_way")
	check(Settings.value(&"rundgang") == 1, "Er kommt beim nächsten Mal wieder")
	check(not _tour.replaces_meeting(), "Ohne Rundgang fehlt die Ansage")
	_day.changed = true
	_day._stamp()
	check(_day.phase == Day.Phase.MEETING, "Ohne Rundgang fehlt die Ansage")


func test_tutorial_goes_on_after_loading() -> void:
	await _start()
	_day.changed = true
	_day._stamp()
	await physics_frames(3)
	var saved := _day.to_save()
	_tour.step = -1
	_day.from_save(saved)
	_day.resume()
	await physics_frames(5)
	check(_id() == &"wareneingang" and _tour.matze.position.distance_to(Tutorial.STEPS[4].at) < 0.5, "Geladen: %s" % _id())
	# Ältere Stände wissen nichts von ihm.
	saved.erase("tour")
	_day.from_save(saved)
	check(not _tour.is_on() and not _tour.visits, "Ein alter Spielstand bekommt den Rundgang ungefragt")


func test_tutorial_can_be_repeated_any_day() -> void:
	await _start(false)
	_day.number = 4
	_day.arrive()
	_day.changed = true
	_tour.repeat()
	await physics_frames(3)
	check(_id() == &"uhr" and not _tour.replaces_meeting(), "Am vierten Tag entfällt die Ansage: %s" % _id())
	_day._stamp()
	check(_day.phase == Day.Phase.MEETING, "Die Ansage fehlt")
	_tour.skip()
	_tour.repeat()
	check(not _tour.is_on() and _tour._wanted, "Mitten in der Ansage beginnt der Rundgang")


func test_tutorial_matze_comes_back_for_coffee() -> void:
	await _start(false)
	var there := []
	for number in range(1, 8):
		_day.number = number
		_day.arrive()
		if _tour.matze and not _tour.matze.is_queued_for_deletion():
			there.append(number)
	check(there == [3, 6], "Matze ist da an den Tagen %s" % [there])
	_day.number = 3
	_day.arrive()
	await _stand(Tutorial.SEAT + Vector3(1.6, 0, -1.6))
	await physics_frames(10)
	check(_tour.matze.is_talking(), "Er sagt nichts")


func test_tutorial_gets_cross() -> void:
	await _start()
	await _until(func() -> bool: return _tour._told and not _tour.matze.is_talking())
	_tour.hear(&"sanft")
	check(not _tour.matze.is_talking(), "Er hört durch Wände") if _tour._gap() > Balance.TUTORIAL_FAR else check(_said() in _all(&"anstoss"), "Er sagt nichts zum Anstoßen: %s" % _said())


## Er kommt von überall durch Türen, nicht durch Wände.
func test_tutorial_ways_go_through_the_doors() -> void:
	await _start()
	var ends: Array[Vector3] = []
	ends.assign(Tutorial.STEPS.map(Tutorial.place).filter(func(at: Vector3) -> bool: return at.is_finite()) + [Tutorial.SEAT])
	for from in ends:
		for to in ends:
			var way := _tour.path(from, to)
			check(way[-1].distance_to(to) < 0.1 and way.size() < 40, "Kein Weg von %s nach %s: %s" % [from, to, way])
			for i in way.size() - 1:
				for part in 20:
					var at := way[i].lerp(way[i + 1], part / 20.0)
					# In den Flur nur durch die Öffnung zur Halle oder den Vorraum, in den nur durch die Haustür.
					if absf(at.x - Entrance.WEST) < 0.3:
						check(absf(at.z - Entrance.HALL_DOOR) < Hall.EAST_OPENING.x / 2 or at.z > Entrance.PORCH.position.y, "Durch die Hallenwand bei %s" % at)
					if absf(at.x - Entrance.PORCH.position.x) < 0.2 and at.z > Entrance.PORCH.position.y:
						check(absf(at.z - Entrance.FRONT_DOOR) < 0.7, "Durch die Wand am Vorraum bei %s" % at)
					if absf(at.x - Entrance.HALLWAY_EAST) < 0.3:
						check(absf(at.z - Entrance.CANTEEN_DOOR) < 1.2, "Durch die Kantinenwand bei %s" % at)


## Mattis: „Er sagt nur, was man tun muss, und ist sonst sehr kurz angebunden.“
func test_tutorial_lines_are_a_few_words() -> void:
	for pool: StringName in MatzeLines.POOLS:
		for text: String in MatzeLines.POOLS[pool]:
			check(text.split(" ").size() <= 4 and text.ends_with("."), "Zu lang: %s" % text)
	for step in Tutorial.STEPS:
		check(MatzeLines.POOLS.has(step.id), "Kein Satz für %s" % step.id)


func _start(tour := true) -> void:
	Settings.change(&"rundgang", 0)
	_game = add_scene("res://scenes/main.tscn")
	_player = _game.get_node("Player")
	_day = _game.day
	_tour = _day.tour
	_game.weather._left = INF
	await physics_frames(5)
	if tour:
		_day.arrive()
		_tour.start()


func _id() -> StringName:
	return Tutorial.STEPS[_tour.step].id if _tour.is_on() else &""


func _said() -> String:
	return _tour.matze._speech._text.text.replace("\n", " ") if _tour.matze._speech else ""


func _all(pool: StringName) -> Array:
	return MatzeLines.POOLS[pool]


func _stand(at: Vector3) -> void:
	_day._put(at, 0.0)
	await physics_frames(3)


func _until(done: Callable, most := 700) -> void:
	for i in most:
		if done.call():
			return
		await physics_frames(1)
