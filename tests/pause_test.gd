extends TestCase
## Pause und Einstellungen in der echten Hauptszene, gesteuert über echte Tasten.

const FILE := "user://test_einstellungen.cfg"

var _game: Game
var _pause: PauseMenu


func test_escape_stops_and_resumes_the_warehouse() -> void:
	await _start()
	var before := _game.player.global_position
	_tap(KEY_ESCAPE)
	await _frames(3)
	check(_pause.is_open and get_tree().paused, "Esc hält das Spiel nicht an")
	check(_game.player.in_menu, "Maus bleibt gefangen")
	var left := _game._order_timer
	_key(KEY_W, true)
	await _frames(30)
	_key(KEY_W, false)
	check(_game._order_timer == left, "Zeit läuft in der Pause weiter")
	check(_game.player.global_position.is_equal_approx(before), "Figur läuft in der Pause")
	_tap(KEY_ESCAPE)
	await _frames(3)
	check(not _pause.is_open and not get_tree().paused and not _game.player.in_menu, "Esc setzt nicht fort")
	check(_game._order_timer < left, "Zeit steht nach der Pause")


func test_pause_stands_alone_and_brings_everything_back() -> void:
	await _start()
	await _frames(10)
	var hud: Hud = _game.get_node("Hud")
	var before := hud._root.get_children().filter(func(part: CanvasItem) -> bool: return part.visible)
	check(hud._status in before and hud._orders in before, "Anzeigen fehlen schon vorher")
	_tap(KEY_ESCAPE)
	await _frames(3)
	var during := hud._root.get_children().filter(func(part: CanvasItem) -> bool: return part.visible)
	check(during == [_pause], "In der Pause noch zu sehen: %s" % [during])
	_tap(KEY_ESCAPE)
	await _frames(3)
	check(before.filter(func(part: CanvasItem) -> bool: return part != _pause).all(func(part: CanvasItem) -> bool: return part.visible), "Nach der Pause fehlt etwas")


func test_space_resumes_without_a_jump() -> void:
	await _start()
	_tap(KEY_ESCAPE)
	await _frames(3)
	_key(KEY_SPACE, true)
	var highest := 0.0
	for i in 20:
		await get_tree().physics_frame
		highest = maxf(highest, _game.player.velocity.y)
	_key(KEY_SPACE, false)
	check(not _pause.is_open, "Leertaste drückt nicht auf Weiter")
	check(highest < 0.5, "Figur springt nach der Pause")


func test_escape_puts_the_tool_away_first() -> void:
	await _start()
	_game.player.rig.toggle_plan()
	await _frames(4)
	var planner: Planner = _game.get_node("Planner")
	planner.select(&"regal")
	_tap(KEY_ESCAPE)
	await _frames(2)
	check(planner.tool == &"" and not _pause.is_open, "Esc legt das Werkzeug nicht weg")
	_tap(KEY_ESCAPE)
	await _frames(2)
	check(not _pause.is_open and not _game.player.rig.is_plan(), "zweites Esc führt nicht in die Halle")
	_tap(KEY_ESCAPE)
	await _frames(2)
	check(_pause.is_open, "drittes Esc macht keine Pause")


func test_escape_only_closes_the_shop() -> void:
	await _start()
	var hud: Hud = _game.get_node("Hud")
	hud.toggle_shop()
	await _frames(4)
	_tap(KEY_ESCAPE)
	await _frames(4)
	check(not hud._shop.is_open and not _pause.is_open, "Esc im Laden öffnet die Pause")


func test_pause_offers_four_buttons_and_hides_the_sliders() -> void:
	await _start()
	_tap(KEY_ESCAPE)
	await _frames(3)
	check(_pause._buttons.map(func(button: Button) -> String: return button.text) == ["Weiter", "Einstellungen", "Zusammen spielen", "Beenden"], "Knöpfe: %s" % [_pause._buttons])
	check(not _pause._rows.values().any(func(row: Control) -> bool: return row.is_visible_in_tree()), "Regler schon vor dem Klick")
	var places := _button_places()
	await _open_settings()
	for id: StringName in _pause._rows:
		_pause.show_tab(_pause.tab_of(id))
		# „Stimme“ gibt es nur in einer Runde.
		var alone: bool = _pause._tabs.keys()[_pause.tab_of(id)] == PauseMenu.VOICE
		check(_pause._rows[id].is_visible_in_tree() != alone, "%s steht unter keinem Reiter" % id)
	_pause.show_tab(0)
	check(not _pause._page_buttons[0][0].is_visible_in_tree(), "beide Seiten zugleich")
	# Esc geht eine Seite zurück, erst das zweite setzt fort.
	_tap(KEY_ESCAPE)
	await _frames(3)
	check(_pause.is_open and _pause._page == 0 and _pause._at == 1, "Esc führt nicht zurück zu den Knöpfen")
	check(_button_places() == places, "Knöpfe stehen nach den Einstellungen woanders: %s statt %s" % [_button_places(), places])
	_tap(KEY_ESCAPE)
	await _frames(3)
	check(not _pause.is_open and not get_tree().paused, "zweites Esc setzt nicht fort")


func test_keys_change_settings_and_the_game_follows() -> void:
	await _start()
	_tap(KEY_ESCAPE)
	await _frames(3)
	await _open_settings()
	var places := _places()
	_walk_to(&"gesamt")
	for i in 10:
		_tap(KEY_LEFT)
	check(Settings.value(&"gesamt") == 50, "Gesamt steht auf %d" % Settings.value(&"gesamt"))
	check(is_equal_approx(db_to_linear(AudioServer.get_bus_volume_db(0)), 0.25), "Lautstärke wirkt nicht")
	_walk_to(&"sichtfeld")
	for i in 10:
		_tap(KEY_RIGHT)
	await _frames(1)
	check(is_equal_approx(_game.player.rig.camera.fov, 85.0), "Sichtfeld bleibt bei %.1f" % _game.player.rig.camera.fov)
	_walk_to(&"umkehren")
	_tap(KEY_RIGHT)
	_walk_to(&"grafik")
	for i in 3:
		_tap(KEY_RIGHT)
	check(_game._quality == Game.Quality.LOW and not _game._auto_quality, "Grafik wirkt nicht")
	await _frames(2)
	check(_places() == places, "beim Ändern verschiebt sich etwas")
	_tap(KEY_ESCAPE)
	_tap(KEY_ESCAPE)
	await _frames(3)
	var pitch := _game.player.rig.pitch
	_game.player.look(Vector2(0, 100))
	check(_game.player.rig.pitch > pitch, "Maus nach unten blickt trotz Umkehr nach unten")


func test_mouse_drags_a_slider() -> void:
	await _start()
	_tap(KEY_ESCAPE)
	await _frames(3)
	await _open_settings()
	_pause.show_tab(_pause.tab_of(&"maus"))
	await _frames(2)
	var row := _pause._rows[&"maus"]
	var part := row.part_rect()
	for step: Array in [[true, 0.0], [false, 1.0]]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = step[0]
		event.position = Vector2(part.position.x if step[0] else part.end.x, part.get_center().y)
		row._gui_input(event)
		if step[0]:
			check(Settings.value(&"maus") == 20, "links am Regler sind %d %%" % Settings.value(&"maus"))
			var motion := InputEventMouseMotion.new()
			motion.position = Vector2(part.end.x, 0)
			row._gui_input(motion)
	check(Settings.value(&"maus") == 300, "rechts am Regler sind %d %%" % Settings.value(&"maus"))


func test_menu_fits_into_the_window() -> void:
	await _start()
	_tap(KEY_ESCAPE)
	await _frames(4)
	var screen := _pause.get_global_rect()
	for page in 2:
		var card := _pause._cards[page]
		check(card.is_visible_in_tree() and screen.encloses(card.get_global_rect()), "Karte %s ragt aus %s" % [card.get_global_rect(), screen])
		if page == 0:
			await _open_settings()
	for id: StringName in _pause._rows:
		var row := _pause._rows[id]
		var room := row.size.x - SettingRow.PART - 2 * SettingRow.INSET
		check(_width(row._title, 400) <= room, "„%s“ ist zu lang" % row._title)
		for text in row._names:
			check(_width(text, Ui.BOLD) <= SettingRow.PART / row._names.size() - 8, "„%s“ ist zu lang" % text)
		if row._names.is_empty():
			check(_width("%d%s" % [row._high, row._unit], Ui.BOLD) <= SettingRow.NUMBER - 12, "Zahl von „%s“ ist zu lang" % row._title)


func test_tabs_switch_without_moving_anything() -> void:
	await _start()
	_tap(KEY_ESCAPE)
	await _frames(3)
	await _open_settings()
	check(_pause._open_tab == 0 and _pause._buttons[_pause._at - _pause._lines.size()].text == "Zurück", "Zurück ist nicht vorgewählt")
	var places := _places()
	for step: Array in [[KEY_TAB, 1], [KEY_TAB, 2], [KEY_TAB, 0]]:
		_tap(step[0])
		await _frames(2)
		check(_pause._open_tab == step[1], "Tab führt zu Reiter %d statt %d" % [_pause._open_tab, step[1]])
		check(_places() == places, "Beim Wechseln springt etwas")
		check(_pause._tab_pages.filter(func(page: Control) -> bool: return page.is_visible_in_tree()).size() == 1, "mehrere Reiter zugleich")
		check(_pause._buttons[_pause._at - _pause._lines.size()].text == "Zurück", "Die Wahl springt vom Knopf")
	for button: JoyButton in [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = true
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		event = event.duplicate()
		event.pressed = false
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		check(_pause._open_tab == (2 if button == JOY_BUTTON_LEFT_SHOULDER else 0), "Schultertaste führt zu Reiter %d" % _pause._open_tab)
	Pad.active = false
	# Ganz oben wechseln die Pfeile den Reiter, ohne die Zeilen anzufassen.
	for i in 20:
		_tap(KEY_UP)
	_tap(KEY_RIGHT)
	check(_pause._at == PauseMenu.TABS and _pause._open_tab == 1 and Settings.value(&"gesamt") == 100, "Pfeile auf den Reitern")
	_tap(KEY_DOWN)
	check(_pause._rows[&"sichtfeld"].chosen, "Unter den Reitern liegt nicht die erste Zeile")


func test_settings_survive_a_restart() -> void:
	Settings.open(FILE)
	Settings.change(&"maus", 170)
	Settings.change(&"welt", 999)
	Settings.save()
	Settings.close()
	check(Settings.value(&"maus") == 100, "ohne Datei gilt nicht die Vorgabe")
	Settings.open(FILE)
	check(Settings.value(&"maus") == 170, "Maus wurde nicht gespeichert")
	check(Settings.value(&"welt") == 100, "Wert außerhalb der Grenzen")
	var broken := ConfigFile.new()
	broken.set_value(Settings.SECTION, "maus", "schnell")
	broken.set_value(Settings.SECTION, "sichtfeld", 5000)
	broken.save(FILE)
	Settings.open(FILE)
	check(Settings.value(&"maus") == 100 and Settings.value(&"sichtfeld") == 100, "kaputte Datei wird übernommen")


func test_tests_never_touch_the_players_file() -> void:
	await _start()
	check(Settings._path == "", "Einstellungen des Spielers sind geöffnet")


func clean_up() -> void:
	if FileAccess.file_exists(FILE):
		DirAccess.remove_absolute(FILE)
	await super()
	check(not get_tree().paused, "Pause bleibt nach dem Spiel hängen")


func _start() -> void:
	_game = add_scene("res://scenes/main.tscn")
	_pause = (_game.get_node("Hud") as Hud)._pause
	await _frames(5)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _open_settings() -> void:
	_tap(KEY_DOWN)
	_tap(KEY_ENTER)
	await get_tree().physics_frame
	await _frames(6)
	check(_pause._page == 1, "Einstellungen gehen nicht auf")


func _walk_to(id: StringName) -> void:
	for i in 20:
		_tap(KEY_UP)
	for i in 9:
		_tap(KEY_LEFT)
	for i in _pause.tab_of(id):
		_tap(KEY_RIGHT)
	for i in _pause._lines.find(id) + 1:
		_tap(KEY_DOWN)


func _button_places() -> Array:
	return _pause._buttons.map(func(part: Control) -> Rect2: return part.get_global_rect())


func _places() -> Array:
	return (_pause._tab_buttons + _pause._buttons + [_pause._cards[1], _pause._rows[&"gesamt"]]).map(func(part: Control) -> Rect2: return part.get_global_rect())


func _width(text: String, weight: int) -> float:
	return Ui.font(weight).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.BODY).x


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
