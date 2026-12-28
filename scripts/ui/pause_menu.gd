class_name PauseMenu
extends Control
## Pause: drei Knöpfe, die Regler erst hinter „Einstellungen“. Das Lager steht still, der Spielstand ist beim Öffnen gesichert.
## Maus, Tastatur und Gamepad bedienen dieselbe Liste: erst die Zeilen der Seite, darunter ihre Knöpfe.

signal opened
signal closed

const WIDTH := 588.0
const BUTTON := 250.0

var is_open := false

var _game: Game
## Vom Titelbild aus: nur die Einstellungen. Das Lager steht dort ohnehin und hat nichts zu sichern.
var _plain := false
var _rows: Dictionary[StringName, SettingRow] = {}
var _order: Array[StringName] = []
## Seite 0 sind die drei Knöpfe, Seite 1 die Einstellungen, Seite 2 die Steuerung.
var _page := 0
var _cards: Array[PanelContainer] = []
var _page_buttons: Array[Array] = [[], [], []]
var controls := ControlsPage.new()
## Zeilen und Knöpfe der offenen Seite.
var _lines: Array[StringName]:
	get:
		return _order if _page == 1 else [] as Array[StringName]
var _buttons: Array:
	get:
		return _page_buttons[_page]
## Erst die Zeilen, dann die Knöpfe.
var _at := 0
var _sample := AudioStreamPlayer.new()


func _init(game: Game, plain := false) -> void:
	_game = game
	_plain = plain
	visible = false
	process_mode = PROCESS_MODE_ALWAYS
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	# Nur leicht abgedunkelt: Das Sichtfeld ändert sich beim Ziehen sichtbar mit.
	shade.color = Color(0.02, 0.03, 0.05, 0.6 if plain else 0.42)
	shade.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(shade)
	shade.set_anchors_preset(PRESET_FULL_RECT)
	var middle := CenterContainer.new()
	middle.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(middle)
	middle.set_anchors_preset(PRESET_FULL_RECT)
	for i in 3:
		_cards.append(Ui.panel(middle, Ui.box(Ui.SOLID, Ui.RADIUS, 24, Ui.EDGE)))
	var main := Ui.column(_cards[0], 12)
	Ui.label(main, Ui.HEADLINE, Ui.TEXT, Ui.BOLD).text = "Pause"
	_button(main, 0, "Weiter", close)
	_button(main, 0, "Einstellungen", _turn.bind(1))
	_button(main, 0, "Beenden", _quit)
	_cards[1].custom_minimum_size.x = WIDTH
	var lines := Ui.column(_cards[1], 2)
	Ui.label(lines, Ui.HEADLINE, Ui.TEXT, Ui.BOLD).text = "Einstellungen"
	_section(lines, "Ton")
	_add(lines, &"gesamt", SettingRow.slider("Gesamt", 0, 100, 5, " %"))
	_add(lines, &"welt", SettingRow.slider("Lager und Fahrzeuge", 0, 100, 5, " %"))
	_add(lines, &"oberflaeche", SettingRow.slider("Münzen und Menüs", 0, 100, 5, " %"))
	_section(lines, "Umsehen")
	_add(lines, &"maus", SettingRow.slider("Empfindlichkeit", 20, 300, 10, " %"))
	_add(lines, &"umkehren", SettingRow.choice("Hoch und runter", ["Normal", "Umgekehrt"]))
	_section(lines, "Bild")
	_add(lines, &"sichtfeld", SettingRow.slider("Sichtfeld", 60, 100, 1, "°"))
	_add(lines, &"grafik", SettingRow.choice("Grafik", ["Auto", "Hoch", "Mittel", "Niedrig"], Settings.AUTO))
	_add(lines, &"vollbild", SettingRow.choice("Anzeige", ["Fenster", "Vollbild"]))
	_section(lines, "Hilfen")
	_add(lines, &"zielhilfe", SettingRow.choice("Greifen", ["Genau zielen", "Großzügig"]))
	_add(lines, &"einfahren", SettingRow.choice("In Paletten einfahren", ["Allein", "Lenkhilfe"]))
	_add(lines, &"tasten", SettingRow.choice("Rennen, mehr Kisten", ["Halten", "Antippen"]))
	_add(lines, &"bewegung", SettingRow.choice("Bild beim Bewegen", ["Ruhig", "Lebendig"]))

	var space := Control.new()
	space.custom_minimum_size.y = 14
	lines.add_child(space)
	var foot := Ui.row(lines, 16)
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	_button(foot, 1, "Steuerung", _turn.bind(2))
	_button(foot, 1, "Zurück", _back)
	Ui.dress(_page_buttons[0][0], true)
	Ui.dress(_page_buttons[1][1], true)
	_cards[2].add_child(controls)
	controls.left.connect(_back)
	add_child(_sample)


func _exit_tree() -> void:
	if is_open and not _plain:
		get_tree().paused = false


func open() -> void:
	if is_open:
		return
	is_open = true
	visible = true
	for id in _order:
		_rows[id].value = Settings.value(id)
	_turn(1 if _plain else 0)
	if not _plain:
		_game.store_now()
		get_tree().paused = true
	opened.emit()


func _turn(page: int) -> void:
	# Zurück steht man wieder auf dem Knopf, der dorthin führte. Vorn liegt Weiter, in den Einstellungen Zurück.
	var at := 1 if page == 0 and _page == 1 and visible and not _plain or page == 1 and _page != 2 else 0
	_page = page
	if page == 2:
		controls.open()
	for i in _cards.size():
		_cards[i].visible = i == page
	_choose(_lines.size() + at)


## Eine Seite zurück; von der ersten aus geht das Spiel weiter.
func _back() -> void:
	if _page == 2:
		_turn(1)
	elif _page == 1 and not _plain:
		Settings.save()
		_turn(0)
	else:
		close()


func close() -> void:
	if not is_open:
		return
	is_open = false
	visible = false
	controls.stop()
	Settings.save()
	if not _plain:
		get_tree().paused = false
	closed.emit()


func _input(event: InputEvent) -> void:
	if is_open and _page == 2:
		if controls.take(event):
			get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.is_pressed() and not event.is_echo() and event.keycode == KEY_F11:
		_set_value(&"vollbild", 1 - Settings.value(&"vollbild"))
		if not is_open:
			Settings.save()
		get_viewport().set_input_as_handled()
		return
	if not is_open:
		return
	if event.is_action_pressed("ui_cancel"):
		_back()
	elif event.is_action_pressed("ui_accept"):
		_press()
	elif event.is_action_pressed("ui_up", true):
		_choose(_at - 1)
	elif event.is_action_pressed("ui_down", true):
		_choose(_at + 1)
	elif event.is_action_pressed("ui_left", true):
		_step(-1)
	elif event.is_action_pressed("ui_right", true):
		_step(1)
	else:
		return
	get_viewport().set_input_as_handled()


func _choose(at: int) -> void:
	_at = clampi(at, 0, _lines.size() + _buttons.size() - 1)
	for i in _order.size():
		_rows[_order[i]].chosen = _page == 1 and i == _at
	for i in _buttons.size():
		(_buttons[i].get_meta(&"ring") as Panel).visible = i == _at - _lines.size()


func _step(way: int) -> void:
	if _at < _lines.size():
		_rows[_lines[_at]].nudge(way)
	elif _page == 1:
		_choose(maxi(_at + way, _lines.size()))


func _press() -> void:
	if _at < _lines.size():
		return
	# Die Leertaste springt auch. Erst wenn dieser Druck verarbeitet ist, läuft das Spiel weiter.
	var button: Button = _buttons[_at - _lines.size()]
	for i in 2:
		await get_tree().physics_frame
	# Mitten im Physikschritt darf die Pause nicht enden, das verträgt die Physik nicht.
	await get_tree().process_frame
	if is_open:
		button.pressed.emit()


func _quit() -> void:
	Settings.save()
	get_tree().root.propagate_notification(NOTIFICATION_WM_CLOSE_REQUEST)
	get_tree().quit()


func _set_value(id: StringName, to: int) -> void:
	Settings.change(id, to)
	_rows[id].value = Settings.value(id)
	match id:
		&"grafik":
			_game.choose_quality(to)
		&"sichtfeld":
			_game.player.rig.set_view(_game.player.vehicle)
		&"gesamt", &"welt", &"oberflaeche":
			# Wer am Regler zieht, will etwas hören, auch wenn der Ton mit M aus war.
			AudioServer.set_bus_mute(0, false)
			_sample.bus = &"Welt" if id == &"welt" else &"Oberflaeche"
			_sample.stream = Noises.stream(&"crate") if id == &"welt" else Sounds.stream(&"grip")
			_sample.volume_db = -6.0 if id == &"welt" else -15.0
			_sample.play()


func _section(parent: Control, title: String) -> void:
	var space := Control.new()
	space.custom_minimum_size.y = 8
	parent.add_child(space)
	Ui.caption(parent, title)


func _add(parent: Control, id: StringName, row: SettingRow) -> void:
	parent.add_child(row)
	_rows[id] = row
	var at := _order.size()
	_order.append(id)
	row.changed.connect(func(to: int) -> void: _set_value(id, to))
	row.pointed.connect(func() -> void: _choose(at))


func _button(parent: Control, page: int, text: String, action: Callable) -> void:
	var result := Button.new()
	result.text = text
	result.focus_mode = FOCUS_NONE
	result.custom_minimum_size = Vector2(BUTTON, 44)
	result.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	result.pressed.connect(action)
	parent.add_child(result)
	var at := _page_buttons[page].size()
	result.mouse_entered.connect(func() -> void: _choose(_lines.size() + at))
	_page_buttons[page].append(result)
	result.set_meta(&"ring", Ui.ring(result))
