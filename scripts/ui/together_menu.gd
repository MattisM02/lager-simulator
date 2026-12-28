class_name TogetherMenu
extends Control
## „Zusammen spielen“ auf dem Titelbild: Name, hosten, beitreten mit sechs Ziffern. Beim Hosten steht der Code groß im Bild
## und darunter, wer schon da ist. Maus, Tastatur und Gamepad: Ziffern tippen oder mit den Pfeilen drehen.

## Der Gastgeber will los.
signal entered
signal closed

enum Page { START, JOIN, HOST }
const WIDTH := 420.0
const CELL := Vector2(48, 62)

var is_open := false
var page := Page.START

var _game: Game
var _cards: Array[PanelContainer] = []
var _buttons: Array[Array] = [[], [], []]
var _at := 0
var _name: LineEdit
var _digits: Array[Label] = []
var _cells: Array[PanelContainer] = []
var _code := ""
var _cell := 0
var _status: Label
var _big: Label
var _guests: VBoxContainer
var _note: Label


func _init(game: Game) -> void:
	_game = game
	visible = false
	process_mode = PROCESS_MODE_ALWAYS
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.03, 0.05, 0.6)
	shade.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(shade)
	shade.set_anchors_preset(PRESET_FULL_RECT)
	var middle := CenterContainer.new()
	middle.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(middle)
	middle.set_anchors_preset(PRESET_FULL_RECT)
	var columns: Array[VBoxContainer] = []
	for title: String in ["Zusammen spielen", "Code eingeben", "Dein Code"]:
		_cards.append(Ui.panel(middle, Ui.box(Ui.SOLID, Ui.RADIUS, 28, Ui.EDGE)))
		_cards[-1].custom_minimum_size.x = WIDTH
		columns.append(Ui.column(_cards[-1], 12))
		var head := Ui.label(columns[-1], Ui.HEADLINE, Ui.TEXT, Ui.BOLD)
		head.text = title
		head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_build_start(columns[Page.START])
	_build_join(columns[Page.JOIN])
	_build_host(columns[Page.HOST])


func _build_start(rows: VBoxContainer) -> void:
	_note = _line(rows, Ui.BAD)
	var row := Ui.row(rows, 12)
	Ui.label(row, Ui.BODY, Ui.MUTED).text = "Name"
	_name = LineEdit.new()
	_name.max_length = NetRules.NAME_LENGTH
	_name.custom_minimum_size.y = 40
	_name.size_flags_horizontal = SIZE_EXPAND_FILL
	_name.add_theme_font_size_override("font_size", Ui.BODY)
	_name.add_theme_color_override("font_color", Ui.TEXT)
	_name.add_theme_stylebox_override("normal", Ui.box(Ui.RAISED, Ui.RADIUS_SMALL, 10, Ui.EDGE))
	_name.add_theme_stylebox_override("focus", Ui.box(Ui.RAISED, Ui.RADIUS_SMALL, 10, Ui.ACCENT))
	_name.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	row.add_child(_name)
	_button(rows, Page.START, "Hosten", _host, true)
	_button(rows, Page.START, "Beitreten", _turn.bind(Page.JOIN))
	_button(rows, Page.START, "Zurück", close)


func _build_join(rows: VBoxContainer) -> void:
	var row := Ui.row(rows, 8)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	for i in NetRules.CODE_LENGTH:
		var cell := Ui.panel(row, Ui.box(Ui.RAISED, Ui.RADIUS_SMALL, 0, Ui.EDGE))
		cell.custom_minimum_size = CELL
		cell.mouse_filter = MOUSE_FILTER_STOP
		cell.gui_input.connect(func(event: InputEvent) -> void:
			if event is InputEventMouseButton and event.pressed:
				_pick_cell(i))
		var digit := Ui.label(cell, Ui.HERO, Ui.TEXT, Ui.BOLD)
		digit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		digit.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_digits.append(digit)
		_cells.append(cell)
	_status = _line(rows, Ui.MUTED)
	_button(rows, Page.JOIN, "Beitreten", _join, true)
	_button(rows, Page.JOIN, "Zurück", _back)


func _build_host(rows: VBoxContainer) -> void:
	_big = Ui.label(rows, 60, Ui.ACCENT, Ui.BOLD)
	_big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_big.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_guests = Ui.column(rows, 4)
	_button(rows, Page.HOST, "Los geht's", _go, true)
	_button(rows, Page.HOST, "Abbrechen", _back)


func _line(parent: Control, color: Color) -> Label:
	var line := Ui.label(parent, Ui.BODY, color)
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.custom_minimum_size = Vector2(WIDTH - 60, 20)
	return line


func _button(parent: Control, on: Page, text: String, action: Callable, strong := false) -> void:
	var button := Button.new()
	button.text = text
	button.focus_mode = FOCUS_NONE
	button.custom_minimum_size.y = 46
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	button.add_theme_font_size_override("font_size", Ui.TITLE)
	Ui.dress(button, strong)
	if not strong:
		for color in Ui.FONT_COLORS:
			button.add_theme_color_override(color, Ui.TEXT)
	button.pressed.connect(action)
	parent.add_child(button)
	var at := _buttons[on].size()
	button.mouse_entered.connect(func() -> void: _choose(at))
	button.set_meta(&"ring", Ui.ring(button))
	_buttons[on].append(button)


## note: warum die letzte Runde zu Ende ging.
func open(note := "") -> void:
	is_open = true
	visible = true
	_name.text = NetSession.saved_name()
	_turn(Page.START)
	_note.text = note
	_note.visible = note != ""


func close() -> void:
	is_open = false
	visible = false
	closed.emit()


func _turn(to: Page) -> void:
	page = to
	for i in _cards.size():
		_cards[i].visible = i == page
	_name.release_focus()
	if page == Page.JOIN:
		_status.text = ""
		_code = ""
		_pick_cell(0)
	_choose(0)


func _back() -> void:
	if NetSession.current:
		NetSession.current.close()
	if page == Page.START:
		close()
	else:
		_turn(Page.START)


func _choose(at: int) -> void:
	_at = clampi(at, 0, _buttons[page].size() - 1)
	for i in _buttons[page].size():
		(_buttons[page][i].get_meta(&"ring") as Panel).visible = i == _at


func _my_name() -> String:
	NetSession.save_name(_name.text)
	return NetSession.clean_name(_name.text)


# --- Hosten ---------------------------------------------------------------------------------------


func _host() -> void:
	var session := NetSession.open(get_tree(), _my_name())
	if session.port == 0:
		session.close()
		_note.text = "Kein Anschluss ist frei"
		_note.show()
		return
	session.attach(_game)
	session.changed.connect(_show_round)
	_turn(Page.HOST)
	_show_round()


func _show_round() -> void:
	var session := NetSession.current
	if session == null or not session.hosts:
		return
	_big.text = grouped(session.code)
	show_people(_guests, session)


## Zwei Dreiergruppen liest man leichter vor.
static func grouped(code: String) -> String:
	return code.left(3) + " " + code.right(3)


## Wer dabei ist, jeder in seiner Farbe, und wie viele Plätze es gibt.
static func show_people(list: VBoxContainer, session: NetSession) -> void:
	for old in list.get_children():
		list.remove_child(old)
		old.queue_free()
	for peer: int in session.people:
		var row := Ui.row(list, 8)
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		var dot := Panel.new()
		dot.custom_minimum_size = Vector2(12, 12)
		dot.size_flags_vertical = SIZE_SHRINK_CENTER
		dot.add_theme_stylebox_override("panel", Ui.box(NetRules.COLORS[posmod(peer, NetRules.COLORS.size())], 6))
		row.add_child(dot)
		var who := Ui.label(row, Ui.BODY, Ui.TEXT)
		who.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		who.text = session.people[peer]
	var free := Ui.label(list, Ui.SMALL, Ui.MUTED)
	free.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	free.text = Words.of("%d von %d dabei") % [session.people.size(), NetRules.MAX_PLAYERS]


func _go() -> void:
	is_open = false
	visible = false
	entered.emit()


# --- Beitreten ------------------------------------------------------------------------------------


func _pick_cell(at: int) -> void:
	_cell = clampi(at, 0, NetRules.CODE_LENGTH - 1)
	for i in _cells.size():
		_digits[i].text = _code[i] if i < _code.length() else ""
		_cells[i].add_theme_stylebox_override("panel", Ui.box(Ui.RAISED, Ui.RADIUS_SMALL, 0, Ui.ACCENT if i == _cell else Ui.EDGE, 2 if i == _cell else 1))


## Setzt eine Ziffer; nach der sechsten geht es von selbst los.
func _type(digit: String) -> void:
	if _is_busy():
		return
	_put(digit)
	if _cell == NetRules.CODE_LENGTH - 1 and _code.length() == NetRules.CODE_LENGTH:
		_pick_cell(_cell)
		_join()
	else:
		_pick_cell(_cell + 1)


func _put(digit: String) -> void:
	_code = _code.rpad(_cell, "0")
	_code = _code.left(_cell) + digit + _code.substr(_cell + 1)
	_status.text = ""


func _spin(way: int) -> void:
	if _is_busy():
		return
	var old := int(_code[_cell]) if _cell < _code.length() else 9 if way > 0 else 0
	_put(str(posmod(old + way, 10)))
	_pick_cell(_cell)


func _erase() -> void:
	if _is_busy():
		return
	_code = _code.left(maxi(_code.length() - 1, 0))
	_status.text = ""
	_pick_cell(_code.length())


func _is_busy() -> bool:
	return NetSession.current != null


func _join() -> void:
	if _is_busy():
		return
	if not NetSession.is_code(_code):
		_status.text = "Der Code hat sechs Ziffern"
		return
	_status.text = "Suche …"
	_status.add_theme_color_override("font_color", Ui.MUTED)
	var session := NetSession.join(get_tree(), _code, _my_name())
	session.failed.connect(func(text: String) -> void:
		_status.text = text
		_status.add_theme_color_override("font_color", Ui.BAD)
		_pick_cell(_cell))
	session.changed.connect(func() -> void:
		if session.stage == NetSession.Stage.LOAD:
			_status.text = "Gefunden, lädt …")


func _input(event: InputEvent) -> void:
	if not is_open:
		return
	if _name.has_focus():
		if event.is_action_pressed("ui_text_submit") or event.is_action_pressed("ui_cancel"):
			_name.release_focus()
			get_viewport().set_input_as_handled()
		return
	if page == Page.JOIN and _take_digit(event):
		pass
	elif event.is_action_pressed("ui_cancel"):
		_back()
	elif event.is_action_pressed("ui_accept"):
		(_buttons[page][_at] as Button).pressed.emit()
	elif event.is_action_pressed("ui_up", true):
		_choose(_at - 1)
	elif event.is_action_pressed("ui_down", true):
		_choose(_at + 1)
	else:
		return
	get_viewport().set_input_as_handled()


func _take_digit(event: InputEvent) -> bool:
	if event.is_action_pressed("ui_left", true):
		_pick_cell(_cell - 1)
	elif event.is_action_pressed("ui_right", true):
		_pick_cell(_cell + 1)
	elif event.is_action_pressed("ui_up", true) and _at == 0:
		_spin(1)
	elif event.is_action_pressed("ui_down", true) and _at == 0:
		_spin(-1)
	elif event is InputEventKey and event.pressed:
		if event.unicode >= 48 and event.unicode <= 57:
			_type(char(event.unicode))
		elif event.keycode == KEY_BACKSPACE:
			_erase()
		elif event.is_action_pressed("ui_paste"):
			for sign in DisplayServer.clipboard_get().left(32):
				if sign >= "0" and sign <= "9" and not _is_busy():
					_type(sign)
		else:
			return false
	else:
		return false
	return true
