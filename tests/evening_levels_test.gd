extends TestCase
## Lagerstufen gibt es erst am Feierabend, beim Gang zum Auto (Balance.LEVELS_AT_EVENING).

var _game: Game
var _day: Day
var _view: DayView


func _start(saved := {}) -> void:
	_game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_game._saved = saved
	add_child(_game)
	_game.weather._left = INF
	await physics_frames(5)
	_day = _game.day
	_view = (_game.get_node("Hud") as Hud)._day
	if saved.is_empty():
		_day.arrive()
		_day.changed = true
		_day.phase = Day.Phase.WORK
	else:
		_day.resume()


## So viel Erfahrung, dass genau so viele Stufen offen sind.
func _earn_levels(count: int) -> void:
	var progress := _game.progress
	var sum := 0
	for i in count:
		sum += progress.xp_needed(progress.level + i)
	progress.add_xp(sum - progress.xp)


func _press() -> void:
	await physics_frames(roundi(EveningView.PATIENCE * 60) + 3)
	_view.proceed()
	await physics_frames(2)


## Bis zum Auto; danach ist der Tag gebucht.
func _go_home() -> void:
	_day.phase = Day.Phase.EVENING
	_day._go_home()


func test_levels_wait_for_the_evening() -> void:
	await _start()
	var progress := _game.progress
	progress.owned[&"gang"] = 1
	Goods.shelved = true
	var listed := Goods.listed().size()
	var factor := progress.income_factor()
	_earn_levels(3)
	await physics_frames(20)
	check(progress.level == 1 and progress.due_levels() == 3 and progress.reached_level() == 4, "Stufe %d, offen %d" % [progress.level, progress.due_levels()])
	check(not progress.is_unlocked(&"tor") and Goods.listed().size() == listed and progress.income_factor() == factor, "Tagsüber wirkt eine Stufe schon")
	check(progress.is_unlocked(&"schuhe"), "Was frei war, ist gesperrt")
	check((_game.get_node("Hud") as Hud)._notices.banner() == null, "Banner mitten in der Arbeit")
	_day.phase = Day.Phase.EVENING
	_day._go_home()
	check(progress.level == 4 and progress.due_levels() == 0 and progress.is_unlocked(&"tor"), "Am Auto Stufe %d" % progress.level)
	check(Goods.listed().size() > listed, "Kein neues Sortiment")
	check(_day.feast.steps.map(func(step: Dictionary) -> int: return step.level) == [2, 3, 4], "Gefeiert wird %s" % [_day.feast])
	check(progress.news.has(&"tor") and not progress.news.has(&"schuhe"), "Neu markiert: %s" % [progress.news])
	check(HallPage.states_of(progress)[&"obst"].fresh and not HallPage.states_of(progress)[&"kuehle"].fresh, "Der neue Bereich trägt keinen Stern")
	check(StaffPage.posts_of(_game).any(func(post: Dictionary) -> bool: return post.id == &"kommi_hand" and post.fresh), "Die neue Stelle trägt keinen Stern")


func test_evening_shows_money_first_and_then_the_levels() -> void:
	await _start()
	_earn_levels(6)
	_game.progress.stats[&"earned"] += 500
	_go_home()
	var evening := _view.evening
	await physics_frames(2)
	check(_view.is_open and _game.player.in_menu and evening != null, "Kein Feierabend am Auto")
	_view.proceed()
	check(not evening.is_done, "Der Druck vom Einsteigen überspringt schon")
	for i in 600:
		if evening._money.modulate.a == 1.0:
			break
		await physics_frames(1)
	check(evening._rise.modulate.a == 0.0 and evening._badge.text == "1", "Geld und Stufe kommen zugleich")
	await _press()
	check(evening.is_done and evening._sum.text == "+" + Ui.euro(500), "Einmal Drücken zeigt nicht alles: %s" % evening._sum.text)
	check(evening._caption.text == "Neu ab morgen" and evening._badge.text == "7" and evening._title.text == "Lagerstufe 1 → 7", "Stufe: %s" % [texts_of(evening._rise)])
	check(evening._signs.get_child_count() <= EveningView.MOST_SIGNS + 1, "Zu viele Zeichen")
	check(is_equal_approx(evening._bar.shown, _game.progress.xp_part()), "Balken bei %.2f" % evening._bar.shown)
	check(_day.phase == Day.Phase.HOME, "Schon der nächste Tag")
	await _press()
	check(not _view.is_open and _day.feast.is_empty(), "Der zweite Druck geht nicht weiter")
	await physics_frames(60)
	check(_day.number == 2 and _day.phase == Day.Phase.MORNING and _view.evening == null, "Kein neuer Morgen")


## Wer nicht drückt, sieht alles in Ruhe zu Ende, und danach bleibt es stehen.
func test_evening_plays_to_the_end_and_waits() -> void:
	await _start()
	_earn_levels(2)
	_go_home()
	await physics_frames(1200)
	check(_view.evening.is_done and _view.evening._badge.text == "3" and _view.is_open, "Nach 20 s: fertig %s, Stufe %s" % [_view.evening.is_done, _view.evening._badge.text])
	check(EveningView.pace(1) <= 2.0 and EveningView.pace(12) < EveningView.pace(3), "Tempo falsch")


## Eine Taste, wie sie wirklich ankommt; echo: Sie wird noch vom Einsteigen gehalten.
func _hit(key: Key, echo := false) -> void:
	for pressed: bool in [true] if echo else [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = pressed
		event.echo = echo
		Input.parse_input_event(event)
	Input.flush_buffered_events()
	await physics_frames(2)


func test_evening_takes_real_keys_twice_and_ignores_a_held_one() -> void:
	for key: Key in [KEY_E, KEY_ENTER]:
		await _start()
		_earn_levels(3)
		_go_home()
		await physics_frames(roundi(EveningView.PATIENCE * 60) + 5)
		await _hit(key, true)
		check(not _view.evening.is_done, "Gehaltene Taste überspringt")
		await _hit(key)
		check(_view.evening.is_done and _view.is_open, "Der erste Druck zeigt nicht alles")
		await _hit(key)
		check(_view.is_open, "Ein Doppeldruck wischt die Zahlen weg")
		await physics_frames(roundi(EveningView.PATIENCE * 60) + 5)
		await _hit(key)
		check(not _view.is_open, "Der zweite Druck geht nicht weiter")
		for i in 3:
			await _hit(key)
		await physics_frames(90)
		check(_day.number == 2 and _day.phase == Day.Phase.MORNING and not _game.player.in_menu, "Tag %d, Phase %d" % [_day.number, _day.phase])
		_game.free()


## Ohne Stufe ist man schnell durch, viele Stufen werden zügiger statt länger, und jede klingt genau einmal.
func test_evening_lasts_as_long_as_it_has_to_tell() -> void:
	var lasted := {}
	for steps: int in [0, 1, 3, 12]:
		await _start()
		_earn_levels(steps)
		_game.progress.stats[&"earned"] += 800
		var rung: Array[StringName] = []
		_view.rang.connect(func(id: StringName) -> void: rung.append(id))
		_go_home()
		var frames := 0
		while not _view.evening.is_done and frames < 1800:
			await physics_frames(1)
			frames += 1
		lasted[steps] = frames / 60.0
		check(rung.count(&"level") == steps and rung.count(&"payout") == 1, "%d Stufen klingen so: %s" % [steps, rung])
		check(_view.evening._badge.text == str(1 + steps) and _game.progress.level == 1 + steps, "%d Stufen: %s" % [steps, _view.evening._badge.text])
		_game.free()
	print("  Feierabend dauert: %s" % lasted)
	check(lasted[0] < 5.0 and lasted[0] < lasted[1] and lasted[12] < 11.0, "Dauer in Sekunden: %s" % lasted)


func test_evening_starts_the_engine_after_the_door() -> void:
	await _start()
	_go_home()
	var heard: Array[StringName] = []
	for i in 90:
		for id: StringName in Balance.EVENING_SOUNDS:
			if id not in heard and _plays(id):
				heard.append(id)
				if id == &"car_start":
					check(_view.evening._look.get_shader_parameter("amount") < 0.2, "Das Bild ist schon vor dem Motor weich")
		await physics_frames(1)
	check(heard == Array(Balance.EVENING_SOUNDS.keys(), TYPE_STRING_NAME, &"", null), "Gehört: %s" % [heard])


func _plays(id: StringName) -> bool:
	return Noises._playing.any(func(player: Variant) -> bool: return is_instance_valid(player) and player.stream == Noises.stream(id))


## Der Host ist schon im nächsten Morgen, der Gast liest noch: Ihm wird nichts weggenommen und kein Tag übersprungen.
func test_evening_of_a_guest_survives_the_host_moving_on() -> void:
	await _start()
	_day.go_on()
	var state := _day.shared()
	_day.number = 1
	_day.phase = Day.Phase.WORK
	_go_home()
	state.number = 2
	state.working = false
	_day.follow(bytes_to_var(var_to_bytes(state)))
	await physics_frames(5)
	check(_view.is_open and _day.number == 2, "Offen %s, Tag %d" % [_view.is_open, _day.number])
	await _press()
	await _press()
	check(_view._veil_text.text == "Tag 2", "Die Blende sagt %s" % _view._veil_text.text)
	await physics_frames(90)
	check(_day.number == 2 and _day.phase == Day.Phase.MORNING and not _view.is_open and not _game.player.in_menu, "Tag %d, Phase %d" % [_day.number, _day.phase])


func test_evening_is_honest_about_a_bad_day() -> void:
	check(EveningView.net({"earned": 100, "wages": 300}) == -200, "Lohn fehlt")
	check(EveningView.net({"earned": 100, "bet": {"pay": -40}}) == 60 and EveningView.net({"earned": 100, "bet": {"pay": 40}}) == 100, "Wette falsch gezählt")
	check(EveningView.signed(-1200) == "−" + Ui.euro(1200) and EveningView.signed(0) == Ui.euro(0) and EveningView.signed(5) == "+" + Ui.euro(5), "Vorzeichen")
	await _start()
	_game.progress.owned[&"personal"] = 2
	var money := _game.money
	_go_home()
	var evening := _view.evening
	await _press()
	check(_game.money < money and evening._sum.text == EveningView.signed(_game.money - money), "Verlust steht als %s da, gezahlt sind %d" % [evening._sum.text, money - _game.money])
	check(evening._sum.get_theme_color("font_color") == Ui.BAD, "Verlust ist nicht rot")
	check(not evening._signs.visible and not evening._reward.visible and evening._title.text == "Lagerstufe 1", "Ohne Stufe: %s" % [texts_of(evening._rise)])


func test_levels_count_goal_and_bet() -> void:
	await _start()
	var progress := _game.progress
	_earn_levels(1)
	progress.add_xp(-60)
	_day._before[&"earned"] = progress.stat(&"earned") - 1000
	_day.focus = &"sorgfalt"
	_day.goal = 0
	_go_home()
	check(progress.level == 2, "Der Zuschlag fürs Tagesziel zählt nicht mehr für heute: Stufe %d" % progress.level)


## Ein Abend mit allem: Ziel, Wette, Lohn und zwei Stufen.
func _rich_evening() -> void:
	await _start()
	_game.progress.owned[&"personal"] = 2
	_game.money = 5000
	_earn_levels(2)
	_day._before[&"earned"] = _game.progress.stat(&"earned") - 1000
	_day.focus = &"sorgfalt"
	_day.goal = 0
	_day.bet.id = &"sanft"
	_day.bet.taken = true
	_day.phase = Day.Phase.EVENING


func _facts() -> Array:
	var progress := _game.progress
	return [_game.money, progress.level, progress.xp, progress.stat(&"earned")]


## Die große Zahl ist, was der Tag der Kasse gebracht hat, und die kleine Zeile nennt jeden Posten daraus.
func test_evening_sum_matches_the_till() -> void:
	await _rich_evening()
	var before := _game.money
	var results: Array[Dictionary] = []
	_day.ended.connect(func(result: Dictionary) -> void: results.append(result))
	_day._go_home()
	var result := results[0]
	var gain: int = result.goal.bonus + result.bet.pay + result.get("record", {}).get("pay", 0) - result.wages
	check(_game.money - before == gain, "Kasse %d, Posten %d" % [_game.money - before, gain])
	# 1000 € kamen schon während der Schicht herein.
	check(EveningView.net(result) == 1000 + gain, "Unterm Strich %d statt %d" % [EveningView.net(result), 1000 + gain])
	var texts := texts_of(_view.evening._parts)
	for amount: int in [result.goal.bonus, result.bet.pay, -result.wages]:
		check(EveningView.signed(amount) in texts, "%d fehlt in %s" % [amount, texts])


## Am Auto wird alles auf einmal gebucht. Wer danach schließt, wann auch immer, verliert nichts und bekommt nichts doppelt.
func test_evening_is_booked_once_whenever_one_quits() -> void:
	await _rich_evening()
	var before := _facts()
	_day._go_home()
	var booked := _facts()
	var number := _day.number
	var last := _day._last.duplicate()
	check(booked[0] != before[0] and booked[1] >= 3 and last.earned > 1000, "Nichts gebucht: %s, %s" % [booked, last])
	var saves := [_game.to_save()]
	await physics_frames(100)
	saves.append(_game.to_save())
	await _press()
	saves.append(_game.to_save())
	check(_facts() == booked, "Die Anzeige bucht mit: %s statt %s" % [_facts(), booked])
	_game.free()
	for i in saves.size():
		await _load_twice(bytes_to_var(var_to_bytes(saves[i])), booked, number, "Moment %d" % i)


## Laden, wieder speichern, noch einmal laden: immer derselbe Stand am nächsten Morgen.
func _load_twice(save: Dictionary, wanted: Array, number: int, what: String) -> void:
	# Jedes Laden bekommt seine eigene Kopie, wie aus der Datei.
	save = save.duplicate(true)
	for again in 2:
		await _start(save)
		check(_facts() == wanted, "%s, Laden %d: %s statt %s" % [what, again + 1, _facts(), wanted])
		check(_day.number == number + 1 and _day.phase == Day.Phase.MORNING, "%s: Tag %d, Phase %d" % [what, _day.number, _day.phase])
		check(_day._last.get(&"earned", 0) >= 1000, "%s: Die Zahlen von gestern fehlen: %s" % [what, _day._last])
		save = bytes_to_var(var_to_bytes(_game.to_save()))
		_game.free()


## Früher speicherte man auch mitten in der Heimfahrt. Was da noch fehlte, kommt beim Laden genau einmal nach.
func test_evening_saves_from_the_old_ride_are_booked_once() -> void:
	await _rich_evening()
	var number := _day.number
	# Ganz alt: Unterwegs war noch nichts gebucht. Mitbringsel und die Wahl der Fahrt entfallen still.
	_day.phase = Day.Phase.HOME
	var oldest := bytes_to_var(var_to_bytes(_game.to_save())) as Dictionary
	for id in ["settled", "feast"]:
		oldest.day.erase(id)
	oldest.day.merge({"gifts": [&"eis", &"blumen"], "rides": false})
	# Später: Ziel, Wette und Stufen beim Einsteigen, Lohn und Tageszahlen erst danach.
	_day._pay_extras({})
	# Der Lohn richtet sich nach der Stufe, auf der heute gearbeitet wurde.
	var wanted_oldest := _facts()
	wanted_oldest[0] -= _game.progress.wages_due(_game.money)
	_day._raise_levels()
	wanted_oldest[1] = _game.progress.level
	wanted_oldest[2] = _game.progress.xp
	var later := bytes_to_var(var_to_bytes(_game.to_save())) as Dictionary
	later.day.erase("settled")
	later.day.merge({"gifts": [], "rides": true})
	_game.staff.pay_wages({})
	_day._note_day()
	var wanted := _facts()
	# In der alten Bilanz war alles fertig.
	var done := bytes_to_var(var_to_bytes(_game.to_save())) as Dictionary
	done.day.erase("settled")
	var done_oldest := done.duplicate(true)
	done_oldest.day.erase("feast")
	_game.free()
	await _load_twice(oldest, wanted_oldest, number, "Mitten in der ganz alten Fahrt")
	await _load_twice(oldest, wanted_oldest, number, "Derselbe Stand noch einmal")
	await _load_twice(later, wanted, number, "Mitten in der Fahrt nach den Stufen")
	await _load_twice(done, wanted, number, "In der Bilanz")
	await _load_twice(done_oldest, wanted, number, "In der ganz alten Bilanz")


func test_levels_survive_saving_at_any_time() -> void:
	for phase: Day.Phase in [Day.Phase.WORK, Day.Phase.EVENING]:
		await _start()
		_earn_levels(2)
		_day.phase = phase
		var saved := _game.to_save()
		_game.free()
		await _start(saved)
		check(_game.progress.level == 1 and _game.progress.due_levels() == 2, "Phase %d: Stufe %d, offen %d" % [phase, _game.progress.level, _game.progress.due_levels()])
		_game.free()
	# Am Auto beendet: Die Stufen gelten, die Feier kommt am Morgen nach.
	await _start()
	_earn_levels(2)
	_day.phase = Day.Phase.EVENING
	_day._go_home()
	var left := _game.to_save()
	_game.free()
	await _start(left)
	check(_game.progress.level == 3 and _day.phase == Day.Phase.MORNING, "Nach dem Feierabend Stufe %d" % _game.progress.level)
	for i in 600:
		if _day.feast.is_empty():
			break
		await physics_frames(1)
	await physics_frames(5)
	var banner := (_game.get_node("Hud") as Hud)._notices.banner()
	check(_day.feast.is_empty() and banner != null and "Lagerstufe 3" in texts_of(banner), "Die Feier geht verloren: offen %s, Banner %s, Steuerung %s" % [_day.feast, texts_of(banner) if banner else "", _game.player.has_control()])


## Die Grenzen zwischen den Stufen haben sich geändert: Niemand verliert dabei etwas.
func test_levels_from_old_saves_stay() -> void:
	for site in 4:
		_check_old(site)


func _check_old(site: int) -> void:
	for level in [1, 2, 7, 15, 30]:
		var old := roundi(200.0 * pow(1.6, level - 1) / 10.0) * 10
		for xp: int in [0, old / 2, old - 1]:
			var progress := Progress.new()
			progress.from_save({"level": level, "xp": xp, "site": site, "owned": {}, "stats": {}})
			check(progress.level == level and progress.xp == xp and progress.reached_level() >= level, "Standort %d, alter Stand %d mit %d: Stufe %d" % [site, level, xp, progress.level])
			check(progress.xp_part() >= 0.0 and progress.xp_part() < 1.0, "Balken bei %.2f" % progress.xp_part())


func test_levels_can_come_at_once_again() -> void:
	var progress := Progress.new()
	progress.at_evening = false
	progress.add_xp(progress.xp_needed() + progress.xp_needed(2) + 5)
	check(progress.level == 3 and progress.xp == 5 and progress.due_levels() == 0, "Sofort: Stufe %d" % progress.level)


func test_levels_say_from_tomorrow_and_stay_quiet_dots() -> void:
	await _start()
	var progress := _game.progress
	var hud: Hud = _game.get_node("Hud")
	check(not Ui.is_due(4) and Ui.from_level("ab Stufe %d", 4) == "ab Stufe 4", "Ohne verdiente Stufe schon morgen")
	_earn_levels(3)
	check(Ui.is_due(4) and not Ui.is_due(1) and not Ui.is_due(5) and Ui.from_level("ab Stufe %d", 4) == "ab morgen", "Verdientes heißt nicht „ab morgen“")
	hud._status.refresh(0)
	check(hud._status._dots.visible and hud._status._dots.count == 3 and hud._status._badge.text == "1", "Punkte: %d" % hud._status._dots.count)


func test_levels_earned_today_allow_the_move() -> void:
	var progress := Progress.new()
	progress.level = Progress.MOVE_LEVEL - 1
	progress.site_earned = 100000000
	check(not progress.can_move(), "Umzug zu früh")
	progress.add_xp(progress.xp_needed())
	check(progress.level == Progress.MOVE_LEVEL - 1 and progress.can_move(), "Die heute verdiente Stufe zählt nicht für den Umzug")
	progress.move()
	check(progress.level == Balance.MOVE_START_LEVEL and progress.due_levels() == 0 and progress.news.is_empty(), "Reste nach dem Umzug")


func test_levels_grow_harder_with_every_site() -> void:
	var progress := Progress.new()
	var first := progress.xp_needed(10)
	for site in 5:
		progress.site = site
		check(absi(progress.xp_needed(10) - first * (1 + 3 * site)) <= 10 * (1 + 3 * site), "Standort %d braucht %d statt %d-mal %d" % [site, progress.xp_needed(10), 1 + 3 * site, first])


## Wer mitten am Tag mit offenen Stufen umzieht, fängt sauber an; der erste Abend hat auch ohne Stufe eine ganze Bilanz.
func test_levels_moving_in_the_middle_of_a_day() -> void:
	await _start()
	var progress := _game.progress
	progress.level = Progress.MOVE_LEVEL - 1
	progress.site_earned = 100000000
	_earn_levels(3)
	var goals: Array[Dictionary] = []
	progress.goal_reached.connect(func(goal: Dictionary) -> void: goals.append(goal))
	check(_game.move_on(), "Umzug nicht möglich")
	check(progress.level == Balance.MOVE_START_LEVEL and progress.due_levels() == 0 and _day.feast.is_empty(), "Stufe %d, offen %d" % [progress.level, progress.due_levels()])
	# So schreibt es der Umzug, und so lädt es der neue Standort.
	var moved := {"version": Game.SAVE_VERSION, "progress": progress.to_save(), "day": {"number": _day.number + 1}}
	_game.free()
	await _start(moved)
	progress = _game.progress
	await physics_frames(60)
	check(progress.level == Balance.MOVE_START_LEVEL and progress.site == 1, "Nach dem Laden Stufe %d" % progress.level)
	check(progress.fresh == 0 and goals.is_empty(), "Der Start auf Stufe %d erfüllt schon Ziele" % progress.level)
	check((_game.get_node("Hud") as Hud)._notices._banners.all(func(entry: Dictionary) -> bool: return not entry.has("steps")), "Die Startstufe wird gefeiert")
	_day.phase = Day.Phase.EVENING
	_day._go_home()
	await physics_frames(60)
	check(progress.level == Balance.MOVE_START_LEVEL and _day.feast.is_empty(), "Eine Feier ohne Stufe")
	_view.proceed()
	check(_view.is_open and _view.evening._sum.text == EveningView.signed(-_game.staff.last_wages) and not _view.evening._trend.visible, "Erster Abend: %s" % _view.evening._sum.text)
	_view.evening.free()
	_day.go_on()
	check(_day.phase == Day.Phase.MORNING, "Kein nächster Morgen")
