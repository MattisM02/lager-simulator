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
	await physics_frames(roundi(LevelParade.PATIENCE * 60) + 3)
	_view.parade.press()
	await physics_frames(2)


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
	_day._go_home(false)
	check(progress.level == 4 and progress.due_levels() == 0 and progress.is_unlocked(&"tor"), "Am Auto Stufe %d" % progress.level)
	check(Goods.listed().size() > listed, "Kein neues Sortiment")
	check(_day.feast.steps.map(func(step: Dictionary) -> int: return step.level) == [2, 3, 4], "Gefeiert wird %s" % [_day.feast])
	check(progress.news.has(&"tor") and not progress.news.has(&"schuhe"), "Neu markiert: %s" % [progress.news])
	check(HallPage.states_of(progress)[&"obst"].fresh and not HallPage.states_of(progress)[&"kuehle"].fresh, "Der neue Bereich trägt keinen Stern")
	check(StaffPage.posts_of(_game).any(func(post: Dictionary) -> bool: return post.id == &"kommi_hand" and post.fresh), "Die neue Stelle trägt keinen Stern")


func test_levels_play_before_the_balance_without_a_ride() -> void:
	await _start()
	_earn_levels(6)
	_day.phase = Day.Phase.EVENING
	_day._go_home(false)
	await physics_frames(2)
	check(_view.is_open and _view.parade != null and not _view._card.visible, "Die Stufen kommen nicht vor der Bilanz")
	_view.proceed()
	check(_view.parade._at == 0, "Der Druck vom Einsteigen überspringt schon")
	await _press()
	check(_view.parade != null and _view.parade._caption.text == "Neu ab morgen" and _view.parade._badge.text == "7" and _view.parade._title.text == "Lagerstufe 1 → 7", "Einmal drücken zeigt nicht die Zusammenfassung")
	check(_view.parade._signs.get_child_count() <= LevelParade.MOST_SIGNS + 1, "Zu viele Zeichen")
	await _press()
	check(_view.parade == null and _view._card.visible and _day.feast.is_empty(), "Danach steht die Bilanz nicht da")


func test_levels_play_in_the_car_before_it_moves() -> void:
	await _start()
	_earn_levels(2)
	_day.phase = Day.Phase.EVENING
	_day._go_home()
	await physics_frames(10)
	var ride := _view.drive
	check(ride != null and _view.parade != null, "Keine Stufen im Auto")
	ride.pedals = Vector2(1, 0)
	await physics_frames(20)
	check(ride._drive.seconds == 0.0, "Der Wagen fährt während der Feier")
	Input.action_press(&"skip_way")
	await physics_frames(roundi(Balance.DAY_SKIP * 60) + 30)
	check(_view.drive == ride and ride.skipping == 0.0, "Derselbe Druck kürzt auch die Fahrt ab")
	Input.action_release(&"skip_way")
	await _press()
	await physics_frames(20)
	check(_view.parade == null and ride._drive.seconds > 0.0, "Nach der Feier fährt er nicht los")


func test_levels_run_on_without_a_press_and_quicker_when_many() -> void:
	check(LevelParade.pace(1) <= 2.0 and LevelParade.pace(12) < LevelParade.pace(3), "Tempo falsch")
	var parade := LevelParade.new({"steps": [{"level": 2, "signs": [&"tragen"]}, {"level": 3, "signs": []}]})
	add_child(parade)
	var over := [false]
	parade.finished.connect(func() -> void: over[0] = true)
	for i in 4:
		parade._process(LevelParade.REST)
	check(over[0], "Ohne Druck bleibt sie stehen")


func test_levels_count_goal_bet_and_not_the_ride() -> void:
	await _start()
	var progress := _game.progress
	_earn_levels(1)
	progress.add_xp(-60)
	_day._before[&"earned"] = progress.stat(&"earned") - 1000
	_day.focus = &"sorgfalt"
	_day.goal = 0
	_day.phase = Day.Phase.EVENING
	_day._go_home()
	check(progress.level == 2, "Der Zuschlag fürs Tagesziel zählt nicht mehr für heute: Stufe %d" % progress.level)
	progress.xp = progress.xp_needed() - 1
	var results: Array[Dictionary] = []
	_day.ended.connect(func(result: Dictionary) -> void: results.append(result))
	_day.come_home(1.0)
	check(results[0].goal.bonus > 0 and results[0].has("ride"), "Der Bilanz fehlt etwas: %s" % [results])
	check(progress.level == 2 and progress.due_levels() == 1, "Die Fahrt hebt die Stufe noch am selben Abend")
	_day.go_on()
	check(progress.level == 2 and progress.due_levels() == 1, "Der Morgen verschluckt oder verschenkt eine Stufe")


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
	# In der Fahrt beendet: Die Stufen gelten, die Feier kommt am Morgen nach.
	await _start()
	_earn_levels(2)
	_day.phase = Day.Phase.EVENING
	_day._go_home()
	var left := _game.to_save()
	_game.free()
	await _start(left)
	check(_game.progress.level == 3 and _day.phase == Day.Phase.MORNING, "Nach der Fahrt Stufe %d" % _game.progress.level)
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
	_day._go_home(false)
	await physics_frames(60)
	check(progress.level == Balance.MOVE_START_LEVEL and _view.parade == null, "Eine Feier ohne Stufe")
	check(_view.is_open and _view._card.visible and is_equal_approx(_view._shade.modulate.a, 1.0), "Keine Bilanz am ersten Abend")
	check(_view._earned.text == "+" + Ui.euro(0) and not _view._trend.visible, "Bilanz: %s" % _view._earned.text)
	_day.go_on()
	check(_day.phase == Day.Phase.MORNING, "Kein nächster Morgen")
