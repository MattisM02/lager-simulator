extends TestCase
## „Zusammen spielen“ auf dem Titelbild und das Pausemenü im Mehrspieler.

const NetTest := preload("res://tests/net_test.gd")

var _game: Game
var _menu: TogetherMenu


func clean_up() -> void:
	if NetSession.current:
		NetSession.current.close()
	NetSession.notice = ""
	NetSession.lost = false
	NetSession._seat = ["", "", 0.0]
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
	check(NetSession.current == null and _menu._status.text == NetSession.REASONS[&"netz"], "Meldung: %s" % _menu._status.text)
	check(get_tree().get_nodes_in_group("player").size() == 1 and is_instance_valid(_game), "Das eigene Lager ist weg")


func test_together_says_who_can_join() -> void:
	await _start()
	_menu._host()
	var online: Button = _menu._buttons[TogetherMenu.Page.HOST][1]
	check(_menu._reach.text == "Nur im selben WLAN" and not online.visible, "Ohne Dienst: %s" % _menu._reach.text)
	NetSession.relay = "ws://127.0.0.1:9"
	NetSession.current.changed.emit()
	check(online.visible, "Kein Weg nach draußen")
	_menu._go_online()
	check(_menu._reach.text == "Öffne online …" and not online.visible, "Öffnet: %s" % _menu._reach.text)
	NetSession.current._road.closed.emit(&"ausgelastet")
	check(_menu._reach.text == NetSession.REASONS[&"ausgelastet"] and online.visible, "Ausgelastet: %s" % _menu._reach.text)
	check(NetSession.current != null and _menu.page == TogetherMenu.Page.HOST, "Die Runde ist weg")
	NetSession.relay = NetRules.RELAY


## Erst im eigenen Netz, dann beim Dienst. Kennt auch der den Code nicht, steht genau das da.
func test_together_looks_online_after_the_own_network() -> void:
	await _start()
	var service := NetTest.Service.new()
	service.refuses = "code"
	NetSession.relay = service.url
	_menu._turn(TogetherMenu.Page.JOIN)
	_menu._code = "424242"
	_menu._join()
	check(NetSession.current != null and NetSession.current._road == null, "Fragt nicht zuerst im eigenen Netz")
	for i in 400:
		service.poll()
		await physics_frames(1)
		OS.delay_msec(2)
		if NetSession.current == null:
			break
	NetSession.relay = NetRules.RELAY
	check(NetSession.current == null and _menu._status.text == NetSession.REASONS[&"code"], "Meldung: %s" % _menu._status.text)


func test_together_joins_by_pasted_address() -> void:
	await _start()
	var real := TogetherMenu.paste
	TogetherMenu.paste = func() -> String: return "hallo"
	_menu._turn(TogetherMenu.Page.JOIN)
	_menu._join_by_address()
	check(NetSession.current == null and "kopieren" in _menu._status.text, "Unsinn: %s" % _menu._status.text)
	TogetherMenu.paste = func() -> String: return "127.0.0.1:9 [::1]:9 123456"
	_menu._join_by_address()
	var session := NetSession.current
	check(session != null and session.code == "123456" and session.stage == NetSession.Stage.CONNECT and session._ways == [["::1", 9]],
			"Verbindet nicht")
	await physics_frames(int(NetRules.ADDRESS_TIME * 60) + 5)
	check(NetSession.current == session and session._ways.is_empty(), "Nimmt die zweite Adresse nicht")
	TogetherMenu.paste = real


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


## Reißt die Leitung, versucht es das Titelbild von selbst mit demselben Code, bis man selbst abwinkt.
func test_together_tries_again_after_a_lost_line() -> void:
	await _start()
	_menu.close()
	NetSession._save_seat("123456", "abc")
	_menu.open("Verbindung zum Host verloren", true)
	await physics_frames(3)
	check(_menu.page == TogetherMenu.Page.JOIN and _menu._code == "123456", "Seite %d, Code %s" % [_menu.page, _menu._code])
	check(NetSession.current != null and NetSession.current._token == "abc", "Versucht es nicht")
	NetSession.current.fail(&"code")
	check("wieder" in _menu._status.text, "Gibt auf: %s" % _menu._status.text)
	_menu._again = 0.0
	await physics_frames(3)
	check(NetSession.current != null, "Kein zweiter Versuch")
	_menu._back()
	await physics_frames(90)
	check(NetSession.current == null and _menu.page == TogetherMenu.Page.START, "Lässt sich nicht abbrechen")
	# Von Hand steht der Code noch da, bis der Platz verfallen ist.
	_menu._turn(TogetherMenu.Page.JOIN)
	check(_menu._code == "123456", "Code vergessen")
	NetSession._seat[2] -= NetRules.KEEP_SEAT + 1.0
	_menu._turn(TogetherMenu.Page.JOIN)
	check(_menu._code == "", "Alter Code: %s" % _menu._code)


## Mitten in der Schicht: aus der Pause heraus eine Runde öffnen.
func test_together_opens_a_round_from_the_pause() -> void:
	await _start()
	_menu.close()
	var pause: PauseMenu = _game.get_node("Hud")._pause
	pause.open()
	var button: Button = pause._page_buttons[0][4]
	check(button.is_visible_in_tree() and get_tree().paused, "Knopf fehlt")
	button.pressed.emit()
	await physics_frames(3)
	check(NetSession.current != null and NetSession.current.world is HostWorld and not get_tree().paused, "Keine Runde")
	check(pause._round.visible and pause._code.code == NetSession.current.code and not button.visible, "Code fehlt")
	check(pause.get_viewport_rect().encloses(pause._cards[0].get_global_rect()), "Ragt hinaus")
	pause.close()


## Zeigen: das Zeichen steht beim Ziel, mit Bild und Name, und vergeht.
func test_together_pointing_shows_a_sign() -> void:
	await _start()
	_menu.close()
	var net := NetSession.open(get_tree(), "Kolli")
	net.attach(_game)
	await physics_frames(3)
	var signs: PointSigns = _game.get_node("Hud").find_children("*", "PointSigns", true, false)[0]
	var pallet: Pallet = get_tree().get_nodes_in_group("pallets").filter(func(each: Pallet) -> bool: return not each.crates.is_empty())[0]
	net.point(pallet.global_position, pallet)
	await get_tree().process_frame
	await get_tree().process_frame
	check(signs._signs.size() == 1 and signs._signs[0].who.text == "Kolli" and signs._signs[0].picture.visible, "Kein Zeichen")
	net.clock += NetRules.POINT_TIME + 1.0
	await get_tree().process_frame
	await get_tree().process_frame
	check(signs._signs.is_empty(), "Zeichen bleibt")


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
	check(pause._round.visible and pause._page_buttons[0][3].visible, "Code fehlt")
	pause._leave_round()
	await physics_frames(2)
	check(NetSession.current == null and is_instance_valid(_game) and not get_tree().paused, "Verlassen klappt nicht")
