extends TestCase
## Titelbild über der echten Hauptszene, gesteuert über echte Tasten.

var _game: Game
var _menu: TitleMenu


func test_title_first_start_offers_only_what_makes_sense() -> void:
	await _start(false)
	check(_labels() == ["Spielen", "Zusammen spielen", "Einstellungen", "Beenden"], "Erster Start: %s" % [_labels()])
	var entered := [0]
	_menu.entered.connect(func() -> void: entered[0] += 1)
	_tap(KEY_ENTER)
	check(entered[0] == 1, "Enter startet nicht")


func test_title_asks_before_starting_over() -> void:
	await _start(true)
	check(_labels() == ["Weiterspielen", "Neu anfangen", "Zusammen spielen", "Einstellungen", "Beenden"], "Mit Spielstand: %s" % [_labels()])
	_tap(KEY_DOWN)
	_tap(KEY_ENTER)
	check(_labels() == ["Abbrechen", "Neu anfangen"], "Fragt nicht nach: %s" % [_labels()])
	# Wer nur weiterdrückt, verliert nichts.
	check(_menu._at == 0, "Der gefährliche Knopf ist vorgewählt")
	_tap(KEY_ENTER)
	check(_labels().has("Weiterspielen"), "Abbrechen führt nicht zurück")
	check(not TitleMenu.skip, "Neu angefangen, ohne dass es jemand wollte")


func test_title_opens_the_settings_without_touching_the_game() -> void:
	await _start(true)
	for i in 3:
		_tap(KEY_DOWN)
	_tap(KEY_ENTER)
	await get_tree().process_frame
	check(_menu._settings.is_open and _menu._settings._buttons.size() == 2, "Einstellungen gehen nicht auf")
	check(not get_tree().paused, "Einstellungen fassen die Pause an")
	_tap(KEY_ESCAPE)
	check(not _menu._settings.is_open and _menu._at == 3, "Esc führt nicht zurück aufs Titelbild")


func test_title_languages_are_reached_with_keys() -> void:
	await _start(true)
	for i in 9:
		_tap(KEY_DOWN)
	check(_menu._at == 6 and _menu._frames[0][6].visible and not _menu._frames[0][4].visible, "Runter führt nicht bis zu den Sprachen: %d" % _menu._at)
	_tap(KEY_ENTER)
	check(Words.is_english(), "Enter auf English stellt nicht um")
	_tap(KEY_LEFT)
	_tap(KEY_ENTER)
	check(_menu._at == 5 and not Words.is_english(), "Links und Enter führen nicht zurück auf Deutsch")
	_tap(KEY_LEFT)
	check(_menu._at == 5, "Links springt aus den Sprachen heraus")
	_tap(KEY_UP)
	check(_menu._at == 4, "Hoch führt nicht zurück zu den Knöpfen")


func test_title_stays_inside_small_and_wide_windows() -> void:
	await _start(true)
	_game.money = 999999999
	for page in 2:
		_menu._turn(page)
		await get_tree().process_frame
		await get_tree().process_frame
		var screen := _menu.get_viewport_rect().grow(-8)
		for button: Button in _menu._buttons[page]:
			check(screen.encloses(button.get_global_rect()), "%s ragt hinaus: %s" % [button.text, button.get_global_rect()])


func _labels() -> Array:
	return _menu._buttons[_menu._page].map(func(button: Button) -> String: return button.text)


func _tap(key: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = pressed
		get_viewport().push_input(event)


func _start(begun: bool) -> void:
	_game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	(_game.get_node("Player") as Player).capture_mouse = false
	add_child(_game)
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	_menu = TitleMenu.new(_game, begun)
	layer.add_child(_menu)
	await get_tree().process_frame
	await get_tree().process_frame
