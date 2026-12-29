extends TestCase
## Kleine Vorfälle am Tag und die Mittagspause.

var _game: Game
var _day: Day
var _incidents: Incidents


func _start() -> void:
	_game = add_scene("res://scenes/main.tscn")
	_game.weather._left = INF
	await physics_frames(5)
	_day = _game.day
	_incidents = _day.incidents
	_day.arrive()
	_day.open_shift(&"normal", &"tempo")
	await physics_frames(2)


func _stand(id: StringName) -> void:
	var player := _game.player
	player.global_position = _incidents.place(id) + Vector3(0.3, 0.02, 0)


## Startet einen bestimmten Vorfall sofort.
func _begin(id: StringName) -> void:
	_incidents.today = id
	_incidents.step = -1
	_day.minutes = Incidents.starts(_day.number) + 1.0
	await physics_frames(3)


func test_every_day_brings_something_else_and_the_note_is_right() -> void:
	for staff: int in [0, 3]:
		var seen := {}
		for number in range(2, 30):
			var id := Incidents.pick(number, staff)
			check(id != Incidents.pick(number + 1, staff), "Tag %d und %d gleich: %s" % [number, number + 1, id])
			check(staff > 0 or not Incidents.LIST[id].has("staff"), "%s ohne Personal" % id)
			seen[id] = true
		check(seen.size() >= Incidents.LIST.size() - (1 if staff == 0 else 0), "Nur %d Vorfälle in vier Wochen" % seen.size())
	check(Incidents.pick(1, 0) == &"", "Am ersten Tag lenkt schon etwas ab")
	await _start()
	var note := _incidents.tomorrow
	_day.number += 1
	_incidents.begin(_day.number)
	check(_incidents.today == note, "Der Zettel hat %s versprochen, es kam %s" % [note, _incidents.today])


func test_every_errand_can_be_done_with_one_key() -> void:
	await _start()
	for id: StringName in Incidents.LIST:
		if Incidents.LIST[id].has("staff"):
			continue
		await _begin(id)
		check(_incidents.step == 0, "%s beginnt nicht" % id)
		var money := _game.money
		_incidents.active = {}
		for stage: Array in Incidents.LIST[id].steps:
			_stand(stage[0])
			check(_day.offer() == stage[1], "%s bietet „%s“ statt „%s“" % [id, _day.offer(), stage[1]])
			_day.use()
		check(_incidents.step == Incidents.DONE, "%s ist nicht fertig" % id)
		check(_incidents.active.has(id) or _game.money > money, "%s bringt nichts" % id)


func test_an_advantage_ends_and_ignoring_costs_nothing() -> void:
	await _start()
	await _begin(&"besuch")
	var before := _game.progress.variety.effect(&"pay")
	_stand(&"empfang")
	_day.use()
	check(is_equal_approx(_game.progress.variety.effect(&"pay"), before * 1.1), "Der Besuch wirkt nicht")
	_day.minutes += Balance.INCIDENT_LASTS + 1.0
	await physics_frames(2)
	check(is_equal_approx(_game.progress.variety.effect(&"pay"), before), "Der Besuch wirkt ewig")
	var money := _game.money
	await _begin(&"lkw")
	_day.minutes += Balance.INCIDENT_WAITS + 1.0
	await physics_frames(2)
	check(not _incidents.is_open() and _game.money == money and _incidents._figure == null, "Wer nicht hingeht, wird bestraft oder der Fahrer bleibt stehen")


func test_lunch_is_once_a_day_and_short() -> void:
	await _start()
	_incidents.today = &""
	_stand(&"theke")
	check(not _day.offer().begins_with("E  Essen"), "Essen gibt es schon morgens")
	_day.minutes = Balance.DAY_LUNCH.x + 1.0
	check(_day.offer().contains(Pinboard.dish(_day.number)), "Die Theke bietet „%s“" % _day.offer())
	_day.use()
	check(_incidents.active.has(&"mittag") and not _game.progress.variety.moment.is_empty(), "Das Essen bringt nichts")
	check(not _day.offer().begins_with("E  Essen"), "Zweimal Mittag")


func test_the_day_and_its_choices_survive_a_save() -> void:
	await _start()
	await _begin(&"kaffee")
	_incidents.advance()
	_day.rides = false
	_day.gifts.assign([&"eis"])
	var data: Dictionary = bytes_to_var(var_to_bytes(_day.to_save()))
	_day.rides = true
	_day.gifts.clear()
	_incidents.from_save({})
	_day.from_save(data)
	check(_incidents.today == &"kaffee" and _incidents.step == 1, "Der angefangene Vorfall ist weg")
	check(not _day.rides and _day.gifts == ([&"eis"] as Array[StringName]), "Fahrt oder Mitbringsel vergessen")
	_day.from_save({"number": 4})
	check(_day.rides and _day.gifts.is_empty() and not _incidents.is_open(), "Ein älterer Stand lädt nicht sauber")


func test_incidents_guests_have_a_body_and_look_different() -> void:
	var seen := {}
	for id: StringName in Incidents.LIST:
		check(Incidents.LIST[id].has("person") == Incidents.GUESTS.has(id), "Wer kommt bei %s?" % id)
		for look: Dictionary in Incidents.GUESTS.get(id, []):
			for part: String in [look.body + "_body", look.head + "_head"]:
				check(ResourceLoader.exists(Avatar.FOLDER + "parts/%s.res" % part), "%s fehlt" % part)
			check(not seen.has(look.jacket), "Zwei Gäste tragen dieselbe Jacke")
			seen[look.jacket] = true


## Tag der offenen Tür: Nach dem ersten Vorfall kommt mittags noch jemand von draußen, an anderen Tagen nicht.
func test_incidents_come_twice_on_the_open_day() -> void:
	await _start()
	for day: StringName in [&"normal", &"offen"]:
		_game.progress.variety.begin_day(5, day)
		_incidents.begin(5)
		_incidents.today = &"post"
		_day.minutes = _incidents.times()[0] + 1.0
		await physics_frames(3)
		check(_incidents.is_open(), "%s: Der erste Vorfall kommt nicht" % day)
		while _incidents.is_open():
			_incidents.advance()
		_day.minutes = 13 * 60.0 + 1.0
		await physics_frames(3)
		check(_incidents.is_open() == (day == &"offen"), "%s: zweiter Vorfall %s" % [day, _incidents.today])
	check(_incidents.today == &"besuch", "Es kommt niemand von draußen: %s" % _incidents.today)
	_day.minutes = 14 * 60.0 + 50.0
	await physics_frames(3)
	check(not _incidents.is_open() and _incidents.turn == 1, "Es hört nicht auf")


## An den Tagen 2 bis 7 ist immer etwas Neues dabei, Markttag heißt mehr gefragte Ware.
func test_incidents_first_week_keeps_bringing_new_days() -> void:
	var variety := Variety.new()
	variety.start(3)
	for number in range(2, 8):
		check(int(Variety.DAYS[variety.offers(number)[0]].after) == number, "Tag %d bringt nichts Neues" % number)
	variety.begin_day(4, &"markt")
	check(variety.effect(&"demand") > 2.0, "Am Markttag ist nicht mehr gefragt")
