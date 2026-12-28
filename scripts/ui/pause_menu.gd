class_name PauseMenu
extends Control
## Pause mit den Einstellungen. Das Lager steht still, der Spielstand ist beim Öffnen gesichert.
## Maus, Tastatur und Gamepad bedienen dieselbe Liste: Zeilen, darunter die beiden Knöpfe.

signal opened
signal closed

const WIDTH := 588.0

var is_open := false

var _game: Game
## Vom Titelbild aus: nur die Einstellungen. Das Lager steht dort ohnehin und hat nichts zu sichern.
var _plain := false
var _rows: Dictionary[StringName, SettingRow] = {}
var _order: Array[StringName] = []
var _buttons: Array[Button] = []
var _frames: Array[Panel] = []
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
	var card := Ui.panel(middle, Ui.box(Ui.SOLID, Ui.RADIUS, 24, Ui.EDGE))
	card.custom_minimum_size.x = WIDTH
	var lines := Ui.column(card, 2)
	var head := Ui.row(lines)
	Ui.label(head, Ui.HEADLINE, Ui.TEXT, Ui.BOLD).text = "Einstellungen" if plain else "Pause"
	Ui.spring(head)
	var hint := Ui.label(head, Ui.SMALL, Ui.MUTED)
	hint.text = "F11 Vollbild   ·   F12 Foto ohne Anzeigen"
	hint.size_flags_vertical = SIZE_SHRINK_CENTER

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

	var space := Control.new()
	space.custom_minimum_size.y = 14
	lines.add_child(space)
	var foot := Ui.row(lines, 16)
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	_button(foot, "Zurück" if plain else "Weiter", close)
	if not plain:
		_button(foot, "Speichern und beenden", _quit)
	Ui.dress(_buttons[0], true)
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
	_choose(_order.size())
	if not _plain:
		_game.store_now()
		get_tree().paused = true
	opened.emit()


func close() -> void:
	if not is_open:
		return
	is_open = false
	visible = false
	Settings.save()
	if not _plain:
		get_tree().paused = false
	closed.emit()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.is_pressed() and not event.is_echo() and event.keycode == KEY_F11:
		_set_value(&"vollbild", 1 - Settings.value(&"vollbild"))
		if not is_open:
			Settings.save()
		get_viewport().set_input_as_handled()
		return
	if not is_open:
		return
	if event.is_action_pressed("ui_cancel"):
		close()
	elif event.is_action_pressed("ui_accept"):
		_press()
	elif event.is_action_pressed("ui_up", true):
		# Von beiden Knöpfen aus geht es zur letzten Zeile.
		_choose(mini(_at, _order.size()) - 1)
	elif event.is_action_pressed("ui_down", true):
		_choose(_at + 1 if _at < _order.size() else _at)
	elif event.is_action_pressed("ui_left", true):
		_step(-1)
	elif event.is_action_pressed("ui_right", true):
		_step(1)
	else:
		return
	get_viewport().set_input_as_handled()


func _choose(at: int) -> void:
	_at = clampi(at, 0, _order.size() + _buttons.size() - 1)
	for i in _order.size():
		_rows[_order[i]].chosen = i == _at
	for i in _buttons.size():
		_frames[i].visible = i == _at - _order.size()


func _step(way: int) -> void:
	if _at < _order.size():
		_rows[_order[_at]].nudge(way)
	else:
		_choose(maxi(_at + way, _order.size()))


func _press() -> void:
	if _at < _order.size():
		return
	# Die Leertaste springt auch. Erst wenn dieser Druck verarbeitet ist, läuft das Spiel weiter.
	var button := _buttons[_at - _order.size()]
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


func _button(parent: Control, text: String, action: Callable) -> void:
	var result := Button.new()
	result.text = text
	result.focus_mode = FOCUS_NONE
	result.custom_minimum_size = Vector2(250, 44)
	result.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	result.pressed.connect(action)
	parent.add_child(result)
	var at := _buttons.size()
	result.mouse_entered.connect(func() -> void: _choose(_order.size() + at))
	_buttons.append(result)
	_frames.append(Ui.ring(result))
