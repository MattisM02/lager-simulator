extends TestCase
## „Zusammen spielen“ auf dem Titelbild und das Pausemenü im Mehrspieler.

var _game: Game
var _menu: TogetherMenu


func clean_up() -> void:
	if NetSession.current:
		NetSession.current.close()
	NetSession.notice = ""
	NetSession.local = false
	NetSession.name_path = NetSession.NAMES_PATH
	await super()


func _start() -> void:
	NetSession.local = true
	NetSession.name_path = ""
	_game = add_scene("res://scenes/main.tscn")
	_game.player.capture_mouse = false
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	_menu = TogetherMenu.new(_game)
	layer.add_child(_menu)
	_menu.open()
	await physics_frames(3)


func _tap(key: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.unicode = key if key >= KEY_0 and key <= KEY_9 else 0
		event.pressed = pressed
		get_viewport().push_input(event)


func test_together_hosting_shows_the_code() -> void:
	await _start()
	_tap(KEY_ENTER)
	await physics_frames(2)
	var session := NetSession.current
	check(session != null and session.hosts and session.port > 0, "Keine Runde offen")
	check(_menu.page == TogetherMenu.Page.HOST and _menu._big.text.replace(" ", "") == session.code, "Code: %s" % _menu._big.text)
	var gone := [false]
	_menu.entered.connect(func() -> void: gone[0] = true)
	_tap(KEY_ENTER)
	check(gone[0] and not _menu.visible and NetSession.current == session, "Es geht nicht los")


func test_together_going_back_closes_the_round() -> void:
	await _start()
	_tap(KEY_ENTER)
	_tap(KEY_ESCAPE)
	check(NetSession.current == null and _menu.page == TogetherMenu.Page.START and _menu.is_open, "Runde bleibt offen")
	_tap(KEY_ESCAPE)
	check(not _menu.is_open, "Menü bleibt offen")


func test_together_typing_an_unknown_code() -> void:
	await _start()
	_tap(KEY_DOWN)
	_tap(KEY_ENTER)
	check(_menu.page == TogetherMenu.Page.JOIN, "Keine Eingabe")
	_tap(KEY_1)
	_tap(KEY_2)
	_tap(KEY_BACKSPACE)
	check(_menu._code == "1", "Löschen: %s" % _menu._code)
	# Ohne Ziffernblock: mit den Pfeilen drehen, abwärts von leer ist die 9.
	_tap(KEY_DOWN)
	check(_menu._code == "19", "Drehen: %s" % _menu._code)
	_tap(KEY_UP)
	check(_menu._code == "10", "Drehen: %s" % _menu._code)
	# Mittendrin gelöscht wird das gewählte Feld, nicht das letzte.
	_tap(KEY_LEFT)
	_tap(KEY_BACKSPACE)
	check(_menu._code == " 0", "Löschen: „%s“" % _menu._code)
	_tap(KEY_1)
	_tap(KEY_RIGHT)
	for key: Key in [KEY_3, KEY_4, KEY_5]:
		_tap(key)
	check(NetSession.current == null, "Sucht zu früh")
	_tap(KEY_6)
	check(_menu._code == "103456" and NetSession.current != null, "Sucht nicht: %s" % _menu._code)
	await physics_frames(int(NetRules.FIND_TIME * 60) + 20)
	check(NetSession.current == null and _menu._status.text == NetSession.REASONS[&"code"], "Meldung: %s" % _menu._status.text)
	check(get_tree().get_nodes_in_group("player").size() == 1 and is_instance_valid(_game), "Das eigene Lager ist weg")


func test_together_code_is_copied() -> void:
	await _start()
	_menu._host()
	var got := [""]
	var real := CodeSign.copy
	CodeSign.copy = func(code: String) -> void: got[0] = code
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	_menu._big._gui_input(click)
	CodeSign.copy = real
	await physics_frames(2)
	check(got[0] == NetSession.current.code and _menu._big._tick.modulate.a > 0.5, "Kopiert: %s" % got[0])
	check(_menu._guests.get_child_count() == NetRules.MAX_PLAYERS, "Nicht alle Plätze zu sehen")


func test_together_buttons_stay_where_they_are() -> void:
	await _start()
	_menu._turn(TogetherMenu.Page.JOIN)
	await physics_frames(2)
	var at := (_menu._buttons[1][0] as Button).global_position
	for text: String in NetSession.REASONS.values() + ["Suche …", "Der Code hat sechs Ziffern"]:
		_menu._status.text = text
		await physics_frames(2)
		check((_menu._buttons[1][0] as Button).global_position == at, "Springt bei „%s“" % text)


func test_together_fits_small_windows() -> void:
	await _start()
	_menu._host()
	for i in 3:
		NetSession.current.people[i + 1] = "W".repeat(NetRules.NAME_LENGTH)
	_menu._show_round()
	for page in 3:
		_menu._turn(page)
		await physics_frames(2)
		check(_menu.get_viewport_rect().grow(-8).encloses(_menu._cards[page].get_global_rect()), "Seite %d ragt hinaus" % page)
	NetSession.current.people = {0: "Kolli"}


func test_together_pause_keeps_the_world_running() -> void:
	await _start()
	_menu.close()
	var pause: PauseMenu = _game.get_node("Hud")._pause
	pause.open()
	check(get_tree().paused and not pause._round.visible, "Allein hält die Pause an")
	pause.close()
	check(not get_tree().paused, "Pause hört nicht auf")
	NetSession.open(get_tree(), "Kolli").attach(_game)
	pause.open()
	check(not get_tree().paused and _game.player.in_menu, "Hält alle anderen an")
	check(pause._round.visible and pause._page_buttons[0][2].visible, "Code fehlt")
	pause._leave_round()
	await physics_frames(2)
	check(NetSession.current == null and is_instance_valid(_game) and not get_tree().paused, "Verlassen klappt nicht")
