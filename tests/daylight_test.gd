extends TestCase
## Licht zur Uhrzeit: klar verschieden, ohne Sprünge, billig, und ohne Uhr wie früher.


func test_daylight_without_clock_changes_nothing() -> void:
	var now := Daylight.at(Daylight.NO_CLOCK)
	check(now.sky == Vector3.ONE and now.day == 1.0 and now.sun == 1.0 and now.lamps == 0.0 and now.height == 0.0, "Ohne Uhr ist es anders: %s" % now)


func test_daylight_moves_without_jumps() -> void:
	Site.current = 0
	var last := Daylight.at(300)
	for minute in range(301, 1200):
		var now := Daylight.at(minute)
		for part: String in ["day", "sun", "lamps", "warmth"]:
			check(absf(now[part] - last[part]) < 0.03, "%s springt um %d:%02d" % [part, minute / 60, minute % 60])
		check(absf(now.turn - last.turn) < 1.0 and absf(now.height - last.height) < 1.0, "Die Sonne springt um %d:%02d" % [minute / 60, minute % 60])
		last = now
	# Morgen, Mittag, später Nachmittag und Feierabend unterscheiden sich deutlich.
	var times := [360, 720, 900, 990]
	for i in 3:
		var a := Daylight.at(times[i])
		var b := Daylight.at(times[i + 1])
		check(absf(a.day - b.day) > 0.2 and (a.sky as Vector3).distance_to(b.sky) > 0.3, "%d und %d Uhr sehen gleich aus" % [times[i] / 60, times[i + 1] / 60])


func test_daylight_stays_bright_until_the_shift_ends() -> void:
	Site.current = 0
	for minute in range(780, 901, 10):
		var now := Daylight.at(minute)
		var tint: Vector3 = now.sun_tint
		check(now.day >= 1.0 and now.lamps == 0.0 and tint.z >= 1.0, "%d:%02d ist schon Abend: %s" % [minute / 60, minute % 60, now])
	check(Daylight.at(990).sun_tint.z < 0.6, "Um 16:30 ist es nicht orange")


func test_daylight_reaches_sun_and_yard_lamps() -> void:
	var game: Game = add_scene("res://scenes/main.tscn")
	await physics_frames(3)
	var light := game.weather.daylight
	var lamps: Array[Node] = get_tree().get_nodes_in_group(Daylight.LAMPS)
	light.minutes = 720
	var noon := game.sun().rotation_degrees.x
	check(lamps.size() > 20 and lamps.all(func(lamp: Light3D) -> bool: return not lamp.visible), "Mittags brennt Hoflicht")
	light.minutes = 990
	check(lamps.all(func(lamp: Light3D) -> bool: return lamp.visible), "In der Dämmerung ist der Hof dunkel")
	check(noon < game.sun().rotation_degrees.x - 10.0, "Mittags steht die Sonne nicht höher")
	# In der Dämmerung fahren Autos und Lkw mit Licht, mittags nicht. Landschaft und Kran drehen sich nie mit.
	var beams := lamps.filter(func(lamp: Light3D) -> bool: return lamp.get_parent().name.begins_with("Headlights"))
	check(beams.size() >= 3, "Nur %d Fahrzeuge mit Scheinwerfern" % beams.size())
	check(is_equal_approx(game.environment().sky_rotation.y, Site.SKY_TURN), "Die Landschaft dreht sich mit der Sonne")
	# Ein ganzer Tag in kleinen Schritten darf fast nichts kosten.
	var began := Time.get_ticks_usec()
	for i in 1000:
		light.minutes = 360 + i * 0.6
	var each := (Time.get_ticks_usec() - began) / 1000.0
	check(each < 1000.0, "Ein Lichtschritt kostet %.0f µs" % each)
	print("Lichtschritt: %.0f µs" % each)
	light.minutes = Daylight.NO_CLOCK
	check(is_equal_approx(game.sun().light_energy, Site.value("sun_light")) or game.weather.rain > 0.0, "Ohne Uhr andere Sonne")


func test_crew_faces_are_all_different() -> void:
	var seen := {}
	for i in Crew.LOOKS.size():
		var look := Crew.outfit(i)
		seen[[look.head, look.get("hair", 0), look.get("hat", &"")]] = true
		check(look.get("hat", &"ohne") in [&"ohne", &"muetze", &"kappe"], "Unbekannte Kopfbedeckung an Person %d" % i)
		var person := Avatar.new()
		person.outfit = look
		add_child(person)
		var parts := person.find_children("*", "MeshInstance3D", true, false).filter(func(part: MeshInstance3D) -> bool: return part.visible)
		check(parts.size() <= 7, "%d Teile an einer Person" % parts.size())
		person.free()
	check(seen.size() == Crew.LOOKS.size(), "Zwei Leute sehen sich zu ähnlich")
