extends TestCase
## Alles nur mit dem Gamepad, über simulierte Eingaben: Jede Stelle ist erreichbar, man sieht immer, wo man steht,
## und B geht überall genau einen Schritt zurück.

const DIRECTIONS: Array[JoyButton] = [JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]

var _game: Game
var _hud: Hud
var _player: Player


func test_pad_title() -> void:
	await _start()
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	var menu := TitleMenu.new(_game, true)
	layer.add_child(menu)
	# Wie im Spiel, wo der Vorhang das Lager dahinter anhält.
	_player.in_menu = true
	await _frames(3)
	var seen := {}
	for button: JoyButton in [JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_UP]:
		seen[menu._at] = true
		check(menu._frames[0].filter(_shown).size() == 1, "Titel: nicht genau ein Rahmen bei %d" % menu._at)
		_press(button)
	check(seen.size() == menu._reach().size(), "Titel: nur %d von %d Knöpfen erreicht" % [seen.size(), menu._reach().size()])
	for i in 9:
		_press(JOY_BUTTON_DPAD_UP)
	await _push_stick(JOY_AXIS_LEFT_Y, 1.0)
	check(menu._at == 1, "Titel: Ein Druck am Stick geht %d Schritte" % menu._at)
	_press(JOY_BUTTON_A)
	check(menu._page == 1, "Titel: A öffnet die Rückfrage nicht")
	_press(JOY_BUTTON_B)
	check(menu._page == 0, "Titel: B führt nicht aus der Rückfrage")
	menu._choose(2)
	_press(JOY_BUTTON_A)
	await _frames(2)
	check(menu._settings.is_open, "Titel: A öffnet die Einstellungen nicht")
	var first := menu._settings._at
	await _push_stick(JOY_AXIS_LEFT_Y, -1.0)
	check(menu._settings._at == first - 1, "Einstellungen am Titel: Ein Druck am Stick führt von %d zu %d" % [first, menu._settings._at])
	_press(JOY_BUTTON_B)
	check(not menu._settings.is_open and menu._at == 2, "Titel: B führt nicht aus den Einstellungen")


func test_pad_pause_settings_and_controls() -> void:
	await _start()
	_press(JOY_BUTTON_B)
	await _frames(2)
	var pause := _hud._pause
	check(pause.is_open, "B öffnet die Pause nicht")
	for i in 3:
		check(pause._at == i and _rings(pause._buttons) == 1, "Pause: Knopf %d ohne Rahmen" % i)
		_press(JOY_BUTTON_DPAD_DOWN)
	pause._choose(0)
	await _push_stick(JOY_AXIS_LEFT_Y, 1.0)
	check(pause._at == 1, "Pause: Ein Druck am Stick geht %d Schritte" % pause._at)
	pause._choose(1)
	await _accept()
	check(pause._page == 1, "Pause: A öffnet die Einstellungen nicht")
	for tab in pause._tabs.size():
		check(pause._open_tab == tab, "Reiter %d nicht erreicht" % tab)
		for i in 20:
			_press(JOY_BUTTON_DPAD_UP)
		var stops := {}
		for i in 20:
			stops[pause._at] = true
			var marks := _rings(pause._buttons) + _rings(pause._tab_buttons) + pause._rows.values().filter(func(row: SettingRow) -> bool: return row.chosen and row.is_visible_in_tree()).size()
			check(marks == 1, "Einstellungen: %d Rahmen auf Reiter %d bei %d" % [marks, tab, pause._at])
			_press(JOY_BUTTON_DPAD_DOWN)
		check(stops.size() == 1 + pause._lines.size() + 2, "Einstellungen: Reiter %d hat %d Halte" % [tab, stops.size()])
		_press(JOY_BUTTON_RIGHT_SHOULDER)
	var before: int = Settings.value(&"gesamt")
	pause.show_tab(0)
	pause._choose(0)
	await _push_stick(JOY_AXIS_LEFT_X, -1.0)
	check(Settings.value(&"gesamt") == before - 5, "Regler springt mit einem Druck am Stick von %d auf %d" % [before, Settings.value(&"gesamt")])
	pause._choose(pause._lines.size())
	await _accept()
	check(pause._page == 2, "A öffnet die Steuerung nicht")
	var page := pause.controls
	check(page.device == Keymap.PAD, "Steuerung zeigt nicht das Gamepad")
	_press(JOY_BUTTON_LEFT_SHOULDER)
	check(page.device == Keymap.BOARD, "Schultertaste wechselt in der Steuerung nicht den Reiter")
	_press(JOY_BUTTON_RIGHT_SHOULDER)
	var state := func() -> Array: return [page._zone, page._column if page._zone == ControlsPage.Zone.LIST else 0, page._line if page._zone == ControlsPage.Zone.LIST else page._foot if page._zone == ControlsPage.Zone.FOOT else page.device]
	var reached := _explore(state, func() -> void:
		var marks: int = _rings(page._tabs) + _rings([page._reset, page._back])
		for lines: Array in page._columns:
			marks += lines.filter(func(line: ControlsPage.Line) -> bool: return line.chosen).size()
		check(marks == 1, "Steuerung: %d Rahmen bei %s" % [marks, state.call()]))
	var all := 4
	# Je Gerät eine eigene Liste, und beide sind über die Reiter zu erreichen.
	for device in 2:
		page.show_device(device)
		for lines: Array in page._columns:
			all += lines.size() if device == Keymap.PAD else 0
	check(reached >= all, "Steuerung: nur %d von %d Stellen erreicht" % [reached, all])
	for left: int in [1, 0]:
		_press(JOY_BUTTON_B)
		await _frames(1)
		check(pause.is_open and pause._page == left, "B führt nicht auf Seite %d" % left)
	_press(JOY_BUTTON_B)
	check(not pause.is_open, "B schließt die Pause nicht")


func test_pad_shop() -> void:
	await _start()
	_late()
	_press(JOY_BUTTON_START)
	await _frames(20)
	var shop := _hud._shop
	check(shop.is_open, "Start öffnet den Laden nicht")
	await _push_stick(JOY_AXIS_LEFT_X, 1.0)
	# Der Laden springt nur einmal, solange der Stick nicht gehalten wird.
	shop.choose(&"vertraege")
	await _push_stick(JOY_AXIS_LEFT_Y, 1.0)
	var once := shop.chosen()
	shop.choose(&"vertraege")
	shop.skills().tree.step(Vector2.DOWN)
	check(once == shop.chosen() and once != &"vertraege", "Laden: Ein Druck am Stick führt zu %s statt %s" % [once, shop.chosen()])
	var state := func() -> Variant: return &"umzug" if shop.move_card().chosen else shop.chosen()
	var tree := shop.skills().tree
	var reached := _explore(state, func() -> void:
		var marks := tree._knots.values().filter(func(knot: SkillTree.Knot) -> bool: return knot.picked).size()
		check(marks == 1 and shop.move_card().visible == shop.move_card().chosen, "Laden: %d Rahmen bei %s" % [marks, state.call()]))
	check(reached == Progress.UPGRADES.size() + 1, "Laden: %d von %d Ausbauten erreicht" % [reached, Progress.UPGRADES.size() + 1])
	# RT und LT blättern durch die Bereiche, je Zug einmal, und kommen wieder bei der Übersicht an.
	tree.overview(true)
	for way: int in [1, -1]:
		var areas := {}
		for i in Balance.AREAS.size() + 1:
			for pull: float in [0.7, 1.0, 0.0]:
				var event := InputEventJoypadMotion.new()
				event.axis = JOY_AXIS_TRIGGER_RIGHT if way == 1 else JOY_AXIS_TRIGGER_LEFT
				event.axis_value = pull
				Input.parse_input_event(event)
				Input.flush_buffered_events()
			if not tree.shows_all():
				areas[Progress.UPGRADES[shop.chosen()].area] = true
		check(areas.size() == Balance.AREAS.size() and tree.shows_all(), "Trigger zeigen %d Bereiche" % areas.size())
	for page: int in [Shop.HALL, Shop.STAFF, 1, 2, 3, 0]:
		_press(JOY_BUTTON_RIGHT_SHOULDER)
		check(shop._page == page, "Schultertaste führt nicht auf Seite %d" % page)
	_press(JOY_BUTTON_LEFT_SHOULDER)
	check(shop._page == 3, "Linke Schultertaste blättert nicht zurück")
	_press(JOY_BUTTON_RIGHT_SHOULDER)
	shop._ask_move(true)
	for i in 2:
		check(shop.confirm()._frames.filter(_shown).size() == 1, "Rückfrage ohne Rahmen")
		_press(JOY_BUTTON_DPAD_RIGHT)
	_press(JOY_BUTTON_B)
	check(shop.is_open and not shop.confirm().visible, "B führt nicht aus der Rückfrage")
	_press(JOY_BUTTON_B)
	check(not shop.is_open, "B schließt den Laden nicht")


func test_pad_planning() -> void:
	await _start()
	var bar := _hud._plan
	var planner: Planner = _game.get_node("Planner")
	var pad: Pad = _game.find_children("*", "Pad", true, false)[0]
	for goal: int in [0, 5]:
		_game.progress.goal = goal
		_press(JOY_BUTTON_BACK)
		await _wait(120)
		check(_player.rig.is_plan(), "View öffnet die Planung nicht")
		var there := bar.tiles().filter(func(tile: Control) -> bool: return tile.is_visible_in_tree())
		var reached := {}
		# Die Leiste merkt sich die letzte Kachel, also erst ganz nach links.
		for i in there.size() + 1:
			_press(JOY_BUTTON_DPAD_DOWN if i == 0 else JOY_BUTTON_DPAD_LEFT)
			await _frames(1)
		for i in there.size():
			await _frames(3)
			var under := there.filter(func(tile: Control) -> bool: return tile.get_global_rect().has_point(get_viewport().get_mouse_position()))
			check(under.size() == 1, "Planung, Ziel %d: Schritt %d liegt auf %d Kacheln" % [goal, i, under.size()])
			if under:
				check(under[0] == pad._tile, "Planung, Ziel %d: Schritt %d zeigt auf eine andere Kachel, als er meint" % [goal, i])
				reached[under[0]] = true
			_press(JOY_BUTTON_DPAD_RIGHT)
		check(reached.size() == there.size(), "Planung, Ziel %d: %d von %d Kacheln erreicht" % [goal, reached.size(), there.size()])
		_press(JOY_BUTTON_DPAD_UP)
		await _frames(1)
		check(not bar.get_global_rect().has_point(get_viewport().get_mouse_position()), "Hoch führt nicht zurück in die Halle")
		planner.select(&"regal")
		await _frames(2)
		var caps := bar._pad_work.find_children("*", "KeyCap", true, false).map(func(shown: KeyCap) -> String: return shown.text)
		check(bar._pad_work.visible and caps[0] == "A" and caps[-1] == "B", "Tasten für das Werkzeug: %s" % [caps])
		_press(JOY_BUTTON_B)
		await _frames(3)
		check(planner.tool == &"" and _player.rig.zoom_target >= CameraRig.PLAN, "B legt nicht erst das Werkzeug weg")
		_press(JOY_BUTTON_B)
		await _wait(120)
		check(not _player.rig.is_plan() and not _hud._pause.is_open, "B führt nicht aus der Planung")


## Solange eine Ansicht den ganzen Schirm braucht, öffnen Start und View dahinter nichts.
func test_pad_opens_nothing_behind_a_menu() -> void:
	await _start()
	_player.in_menu = true
	for button: JoyButton in [JOY_BUTTON_START, JOY_BUTTON_BACK]:
		_press(button)
		await _wait(30)
	check(not _hud._shop.is_open, "Der Laden geht hinter der Ansicht auf")
	check(not _player.rig.is_plan(), "Die Planung geht hinter der Ansicht auf")


func _shown(frame: Control) -> bool:
	return frame.is_visible_in_tree()


func _rings(buttons: Array) -> int:
	return buttons.filter(func(button: Button) -> bool: return (button.get_meta(&"ring") as Panel).is_visible_in_tree()).size()


## Läuft mit dem Steuerkreuz alles ab, was sich erreichen lässt. Gibt zurück, wie viele Stellen es sind.
func _explore(state: Callable, look: Callable) -> int:
	var seen := {}
	var known: Dictionary = {}
	for i in 1200:
		var here: Variant = state.call()
		if not seen.has(here):
			seen[here] = true
			look.call()
		# Bevorzugt eine Richtung, die hier noch niemand probiert hat, sonst die am seltensten genommene.
		var tried: Dictionary = known.get_or_add(here, {})
		var way: JoyButton = DIRECTIONS[0]
		for each in DIRECTIONS:
			if tried.get(each, 0) < tried.get(way, 0):
				way = each
		tried[way] = tried.get(way, 0) + 1
		_press(way)
	return seen.size()


func _late() -> void:
	_game.progress.goal = 6
	_game.progress.level = Progress.MOVE_LEVEL + 5
	_game.money = 50


func _start() -> void:
	_game = add_scene("res://scenes/main.tscn")
	_player = _game.get_node("Player")
	_player.capture_mouse = false
	_hud = _game.get_node("Hud")
	await _frames(5)


func _press(button: JoyButton) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()


## A wirkt in der Pause erst nach zwei Schritten der Physik.
func _accept() -> void:
	_press(JOY_BUTTON_A)
	for i in 4:
		await get_tree().physics_frame
	await _frames(3)


## Wie eine echte Hand: Der Stick wandert über viele Zwischenwerte hinaus und wieder zurück.
func _push_stick(axis: JoyAxis, to: float) -> void:
	for part: float in [0.2, 0.45, 0.6, 0.75, 0.9, 1.0, 0.95, 1.0, 0.7, 0.55, 0.3, 0.0]:
		var event := InputEventJoypadMotion.new()
		event.axis = axis
		event.axis_value = to * part
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await _frames(1)


func _wait(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func clean_up() -> void:
	Pad.active = false
	Settings.close()
	await super()


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame
