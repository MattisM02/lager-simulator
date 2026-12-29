extends TestCase
## Steuerung: umbelegen, tauschen, abbrechen, zurücksetzen, merken. Alles über echte Eingaben, nichts in der Datei des Spielers.

const FILE := "user://test_steuerung.cfg"

var _game: Game
var _pause: PauseMenu
var _page: ControlsPage


func test_defaults_have_no_clash_and_every_action_shows_up() -> void:
	for device: int in [Keymap.BOARD, Keymap.PAD]:
		for action in Keymap.actions(device):
			var key := Keymap.key_of(device, action)
			check(device == Keymap.PAD or key != Keymap.NONE, "%s hat keine Taste" % action)
			check(Keymap.clashes(device, action, key).is_empty(), "%s ist ab Werk doppelt belegt" % action)
			check(key == Keymap.NONE or Keymap.refusal(device, action, key) == "", "%s liegt ab Werk auf einer festen Taste" % action)
	# Eine Aktion, die ein anderer Zweig mitbringt, steht von selbst da.
	ProjectSettings.set_setting("input/winken", {"deadzone": 0.2, "events": [_key_event(KEY_G)]})
	InputMap.add_action("winken")
	Keymap._defaults.clear()
	check(&"winken" in Keymap.actions() and Keymap.title(&"winken") == "Winken" and Keymap.key_of(Keymap.BOARD, &"winken") == KEY_G, "Neue Aktion fehlt")
	Keymap.assign(Keymap.BOARD, &"winken", KEY_J)
	check(InputMap.event_is_action(_key_event(KEY_J), "winken"), "Neue Aktion lässt sich nicht belegen")
	InputMap.erase_action("winken")
	ProjectSettings.set_setting("input/winken", null)
	Keymap._defaults.clear()


func test_a_new_key_works_at_once_and_the_hints_follow() -> void:
	await _start()
	await _open_page()
	await _choose(&"interact")
	_tap(KEY_ENTER)
	check(_page.waiting == &"interact", "Enter wartet nicht auf die neue Taste")
	_tap(KEY_G)
	check(_page.waiting == &"" and Keymap.key_of(Keymap.BOARD, &"interact") == KEY_G, "G liegt nicht auf Greifen")
	check(_label(&"interact") == "G", "Liste zeigt %s" % _label(&"interact"))
	await _leave_page()
	var hud: Hud = _game.get_node("Hud")
	var jack: Vehicle = get_tree().get_nodes_in_group("vehicles").filter(func(one: Vehicle) -> bool: return one.title == "Ameise")[0]
	_game.player.global_position = jack.global_position + jack.global_basis.z * 1.6
	_game.player.rig.yaw = jack.global_rotation.y
	await physics_frames(5)
	await _frames(3)
	check(hud._prompt.visible and hud._prompt_key.text == "G", "Hinweis zeigt „%s“" % hud._prompt_key.text)
	_tap(KEY_E)
	await physics_frames(3)
	check(_game.player.vehicle == null, "Die alte Taste gilt noch")
	_tap(KEY_G)
	await physics_frames(3)
	check(_game.player.vehicle != null, "Die neue Taste tut nichts")


func test_a_taken_key_swaps_and_says_so() -> void:
	await _start()
	await _open_page()
	_page.wait_for(&"interact")
	_tap(KEY_V)
	check(_key(&"interact") == KEY_V and _key(&"toggle_view") == KEY_E, "Kein Tausch: %s / %s" % [_label(&"interact"), _label(&"toggle_view")])
	check(_page._message.text == "Getauscht: Greifen, einsteigen V, Ansicht E", _page._message.text)
	# E dreht in der Planung weiter den Blick, dort stört es niemanden.
	check(_key(&"rotate_left") == KEY_E and _clean(Keymap.BOARD), "Belegung ist nicht sauber")


func test_same_key_may_serve_on_foot_and_in_a_vehicle() -> void:
	await _start()
	await _open_page()
	_page.wait_for(&"fork_up")
	_tap(KEY_SHIFT)
	check(_key(&"fork_up") == KEY_SHIFT and _key(&"sprint") == KEY_SHIFT, "Umschalt darf zu Fuß und an der Gabel nicht beides")
	check(_clean(Keymap.BOARD), "gilt als doppelt")


func test_no_swap_ever_leaves_a_clash() -> void:
	# Jede Aktion auf jede Taste, die irgendwo vergeben ist, in einer langen Kette.
	for device: int in [Keymap.BOARD, Keymap.PAD]:
		for action in Keymap.actions(device):
			for other in Keymap.actions(device):
				var had := Keymap.key_of(device, action)
				var key := Keymap.key_of(device, other)
				if key == Keymap.NONE:
					continue
				var result := Keymap.assign(device, action, key)
				check(result.done or result.why != "" and Keymap.key_of(device, action) == had, "%s auf %s: %s" % [action, Keymap.key_name(device, key), result])
				if not _clean(device):
					check(false, "%s auf %s lässt etwas doppelt" % [action, Keymap.key_name(device, key)])
					return


func test_escape_cancels_and_stays_the_way_out() -> void:
	await _start()
	await _open_page()
	_page.wait_for(&"jump")
	_tap(KEY_ESCAPE)
	check(_page.waiting == &"" and _key(&"jump") == KEY_SPACE and _pause._page == 2, "Esc bricht nicht ab")
	for fixed: Key in [KEY_F11, KEY_F12]:
		_page.wait_for(&"jump")
		_tap(fixed)
		check(_page.waiting == &"jump" and "fest" in _page._message.text and _key(&"jump") == KEY_SPACE, "%s lässt sich belegen" % OS.get_keycode_string(fixed))
	# In der Planung wählen Ziffern die Kacheln und die linke Maustaste klickt.
	for taken: int in [KEY_5, -MOUSE_BUTTON_LEFT]:
		check(Keymap.assign(Keymap.BOARD, &"toggle_plan", taken).why != "" and Keymap.assign(Keymap.BOARD, &"jump", taken).done, "%d in der Planung" % taken)
	_page.stop()
	_tap(KEY_ESCAPE)
	check(_pause._page == 1, "Esc führt nicht zu den Einstellungen")
	_tap(KEY_ESCAPE)
	_tap(KEY_ESCAPE)
	await _frames(3)
	check(not _pause.is_open, "Esc führt nicht hinaus")
	_tap(KEY_ESCAPE)
	await _frames(3)
	check(_pause.is_open, "Esc führt nicht mehr in die Pause")


func test_mouse_picks_keys_in_the_picture() -> void:
	await _start()
	await _open_page()
	_page._on_cap(_click(), _cap(KEY_R))
	check(_page.waiting != &"" and _key(_page.waiting) == KEY_R, "Klick auf R wählt %s" % _page.waiting)
	_page.stop()
	_page.wait_for(&"interact")
	_page._on_cap(_click(), _cap(-MOUSE_BUTTON_LEFT))
	check(_key(&"interact") == -MOUSE_BUTTON_LEFT, "Klick auf die gezeichnete Maustaste belegt sie nicht")
	_page.wait_for(&"jump")
	var side := InputEventMouseButton.new()
	side.button_index = MOUSE_BUTTON_XBUTTON1
	side.pressed = true
	Input.parse_input_event(side)
	Input.flush_buffered_events()
	check(_key(&"jump") == -MOUSE_BUTTON_XBUTTON1 and Pad.cap("Leertaste") == "Maus 4", "Seitentaste: %s" % Pad.cap("Leertaste"))
	# Daneben geklickt heißt: doch nicht.
	_page.wait_for(&"sprint")
	var beside := _click()
	beside.position = Vector2(4, 4)
	Input.parse_input_event(beside)
	Input.flush_buffered_events()
	check(_page.waiting == &"" and _key(&"sprint") == KEY_SHIFT, "Klick daneben bricht nicht ab")


func test_gamepad_has_its_own_keys() -> void:
	await _start()
	await _open_page()
	_press_button(JOY_BUTTON_DPAD_RIGHT)
	check(Pad.active, "Gamepad nicht erkannt")
	await _leave_page()
	await _open_page()
	check(_page.device == Keymap.PAD, "Das zuletzt benutzte Gerät liegt nicht oben")
	await _choose(&"interact")
	_press_button(JOY_BUTTON_A)
	check(_page.waiting == &"interact", "A wartet nicht auf den neuen Knopf")
	_press_button(JOY_BUTTON_Y)
	check(_key(&"interact", Keymap.PAD) == JOY_BUTTON_Y + 1 and _key(&"toggle_view", Keymap.PAD) == JOY_BUTTON_X + 1, "Kein Tausch auf dem Gamepad")
	check(_key(&"interact") == KEY_E and Pad.cap("E") == "Y", "Tastatur wandert mit oder Hinweis bleibt: %s" % Pad.cap("E"))
	_page.wait_for(&"interact")
	_press_button(JOY_BUTTON_B)
	check(_page.waiting == &"" and _key(&"interact", Keymap.PAD) == JOY_BUTTON_Y + 1, "B bricht nicht ab")
	check(Keymap.assign(Keymap.PAD, &"jump", JOY_BUTTON_B + 1).why != "", "B lässt sich belegen")
	_press_button(JOY_BUTTON_B)
	check(_pause._page == 1, "B führt nicht zurück")
	Pad.active = false


func test_reset_asks_once_and_touches_one_device() -> void:
	await _start()
	await _open_page()
	Keymap.assign(Keymap.BOARD, &"jump", KEY_J)
	Keymap.assign(Keymap.PAD, &"jump", JOY_BUTTON_Y + 1)
	_page._reset.pressed.emit()
	check(_key(&"jump") == KEY_J and _page._reset.text == ControlsPage.CLICK_AGAIN, "Setzt ohne Nachfrage zurück")
	_page._reset.pressed.emit()
	check(_key(&"jump") == KEY_SPACE and InputMap.event_is_action(_key_event(KEY_SPACE), "jump") and not InputMap.event_is_action(_key_event(KEY_J), "jump"), "Vorgabe fehlt")
	check(_key(&"jump", Keymap.PAD) == JOY_BUTTON_Y + 1, "Gamepad wurde mit zurückgesetzt")


func test_keys_survive_a_restart_and_strangers_are_ignored() -> void:
	Settings.open(FILE)
	Keymap.assign(Keymap.BOARD, &"interact", KEY_J)
	Keymap.assign(Keymap.PAD, &"jump", JOY_BUTTON_PADDLE1 + 1)
	Settings.save()
	Settings.close()
	check(_key(&"interact") == KEY_E and InputMap.event_is_action(_key_event(KEY_E), "interact"), "Ohne Datei gilt nicht die Vorgabe")
	var file := ConfigFile.new()
	file.load(FILE)
	check(file.get_section_keys(Keymap.SECTIONS[0]) == PackedStringArray(["interact"]), "Gespeichert ist mehr als die Änderung")
	file.set_value(Keymap.SECTIONS[0], "fliegen", KEY_X)
	file.set_value(Keymap.SECTIONS[0], "jump", "hoch")
	file.set_value(Keymap.SECTIONS[0], "toggle_plan", KEY_ESCAPE)
	file.save(FILE)
	Settings.open(FILE)
	check(_key(&"interact") == KEY_J and _key(&"jump", Keymap.PAD) == JOY_BUTTON_PADDLE1 + 1, "Belegung wurde nicht gemerkt")
	check(_key(&"jump") == KEY_SPACE and _key(&"toggle_plan") == KEY_TAB, "Unsinn aus der Datei gilt")
	Settings.save()
	file.load(FILE)
	check(file.has_section_key(Keymap.SECTIONS[0], "fliegen"), "Was eine andere Fassung kennt, geht verloren")


func test_names_follow_the_keyboard_layout() -> void:
	Keymap.layout = func(key: int) -> int: return {KEY_Y: KEY_Z, KEY_Z: KEY_Y, KEY_SEMICOLON: 0xD6}.get(key, key)
	check(Keymap.key_name(Keymap.BOARD, KEY_Y) == "Z" and Keymap.key_name(Keymap.BOARD, KEY_SEMICOLON) == "Ö", "QWERTZ: %s" % Keymap.key_name(Keymap.BOARD, KEY_SEMICOLON))
	Keymap.assign(Keymap.BOARD, &"interact", KEY_Y)
	check(Pad.cap("E") == "Z", "Hinweis zeigt %s" % Pad.cap("E"))
	Keymap.assign(Keymap.BOARD, &"move_forward", KEY_UP)
	check(Pad.cap("WASD") == "↑ASD", "Gehen: %s" % Pad.cap("WASD"))


func test_page_fits_and_nothing_moves() -> void:
	await _start()
	await _open_page()
	var screen := _pause.get_global_rect()
	for device: int in [Keymap.BOARD, Keymap.PAD]:
		_page.show_device(device)
		await _frames(3)
		check(screen.encloses(_pause._cards[2].get_global_rect()), "Karte ragt aus dem Bild: %s" % _pause._cards[2].get_global_rect())
		var card := _pause._cards[2].get_global_rect()
		var places := func() -> Array: return (_page._tabs + [_page._reset, _page._back]).map(func(part: Control) -> Rect2: return part.get_global_rect())
		var before: Array = places.call()
		for lines in _page._columns:
			for line: ControlsPage.Line in lines:
				check(card.encloses(line.get_global_rect()), "%s ragt heraus" % line.action)
				check(Ui.width(Keymap.title(line.action), Ui.SMALL) <= line.size.x - ControlsPage.Line.CAP - 6, "„%s“ ist zu lang" % Keymap.title(line.action))
				check(Ui.width(line.key_text, Ui.SMALL, Ui.sign_font()) + 12 <= ControlsPage.Line.CAP, "„%s“ passt nicht auf die Kappe" % line.key_text)
		for cap in _page._caps:
			check(Rect2(Vector2(-10, 0), _page._picture.size + Vector2(10, 1)).encloses(Rect2(cap.position, cap.size)), "Taste %s außerhalb des Bildes" % cap.text)
			for other in _page._caps:
				if cap.round_shape and other.round_shape:
					check(cap == other or (cap.position + cap.size / 2).distance_to(other.position + other.size / 2) >= (cap.size.x + other.size.x) / 2, "%s liegt auf %s" % [cap.text, other.text])
					continue
				check(cap == other or not Rect2(cap.position, cap.size).intersects(Rect2(other.position, other.size)), "%s liegt auf %s" % [cap.text, other.text])
		_page.wait_for(&"toggle_help")
		await _frames(2)
		check(places.call() == before, "Beim Warten wandern die Knöpfe")
		_page._ask_reset()
		_page._ask_reset()
		await _frames(2)
		check(places.call() == before, "Beim Zurücksetzen wandern die Knöpfe")


func test_every_part_is_reached_without_a_mouse() -> void:
	await _start()
	await _open_page()
	var seen := {}
	var steps: int = _page._columns.map(func(lines: Array) -> int: return lines.size()).max() + 1
	for i in 5:
		for j in steps:
			seen[_page._chosen()] = true
			_tap(KEY_DOWN)
		check(_page._zone == ControlsPage.Zone.FOOT, "Unten kommt kein Knopf")
		for j in steps:
			_tap(KEY_UP)
		check(_page._zone == ControlsPage.Zone.TABS, "Oben kommt kein Reiter")
		_tap(KEY_DOWN)
		_tap(KEY_RIGHT)
	check(seen.size() == Keymap.actions().size(), "Nicht erreichbar: %s" % [Keymap.actions().filter(func(one: StringName) -> bool: return not seen.has(one))])
	for j in steps:
		_tap(KEY_UP)
	_tap(KEY_RIGHT)
	check(_page.device == Keymap.PAD, "Der Reiter wechselt nicht")


func clean_up() -> void:
	Keymap.layout = Callable()
	Pad.active = false
	Pad.listening = false
	if FileAccess.file_exists(FILE):
		DirAccess.remove_absolute(FILE)
	await super()


func _start() -> void:
	_game = add_scene("res://scenes/main.tscn")
	_pause = (_game.get_node("Hud") as Hud)._pause
	_page = _pause.controls
	await _frames(5)


func _open_page() -> void:
	_pause.open()
	_pause._turn(1)
	_pause._turn(2)
	await _frames(3)


func _leave_page() -> void:
	_pause.close()
	await _frames(3)


## Mit den Pfeiltasten hin, wie ein Spieler.
func _choose(action: StringName) -> void:
	for lines in _page._columns:
		for i in 9:
			_tap(KEY_UP)
		_tap(KEY_DOWN)
		for line in lines.size():
			if _page._chosen() == action:
				return
			_tap(KEY_DOWN)
		for i in 9:
			_tap(KEY_UP)
		_tap(KEY_DOWN)
		_tap(KEY_RIGHT)
	check(false, "%s nicht gefunden" % action)


func _key(action: StringName, device := Keymap.BOARD) -> int:
	return Keymap.key_of(device, action)


func _label(action: StringName) -> String:
	for lines in _page._columns:
		for line: ControlsPage.Line in lines:
			if line.action == action:
				return line.key_text
	return ""


## Drehen liegt auf R, wieder nehmen auf Q. Alte Dateien kannten nur eine Taste für beides.
func test_older_bindings_keep_their_turning_key() -> void:
	for case: Array in [[{}, KEY_R, KEY_Q], [{"turn_pack": KEY_X}, KEY_X, KEY_X], [{"sprint": KEY_R}, KEY_Q, KEY_Q], [{"sprint": KEY_X}, KEY_R, KEY_Q]]:
		var file := ConfigFile.new()
		for action: String in case[0]:
			file.set_value(Keymap.SECTIONS[Keymap.BOARD], action, case[0][action])
		for round in 2:
			Keymap.read(file)
			check(Keymap.key_of(Keymap.BOARD, &"turn_pack") == case[1], "%s: gedreht wird mit %s" % [case[0], Keymap.key_of(Keymap.BOARD, &"turn_pack")])
			check(Keymap.key_of(Keymap.BOARD, &"take_back") == case[2], "%s: genommen wird mit %s" % [case[0], Keymap.key_of(Keymap.BOARD, &"take_back")])
			check(_clean(Keymap.BOARD) and _clean(Keymap.PAD), "%s: doppelt belegt" % case[0])
			Keymap.write(file)
	Keymap.reset_all()


func _cap(key: int) -> ControlsPage.Cap:
	return _page._caps.filter(func(cap: ControlsPage.Cap) -> bool: return cap.key == key)[0]


func _clean(device: int) -> bool:
	return Keymap.actions(device).all(func(action: StringName) -> bool: return Keymap.clashes(device, action, Keymap.key_of(device, action)).is_empty())


func _click() -> InputEventMouseButton:
	var result := InputEventMouseButton.new()
	result.button_index = MOUSE_BUTTON_LEFT
	result.pressed = true
	return result


func _key_event(key: Key) -> InputEventKey:
	var result := InputEventKey.new()
	result.physical_keycode = key
	result.keycode = key
	return result


func _tap(key: Key) -> void:
	for pressed: bool in [true, false]:
		var event := _key_event(key)
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()


func _press_button(button: JoyButton) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame
