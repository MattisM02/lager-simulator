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
## Zwischen den beiden Dreiergruppen kommt das zum üblichen Abstand dazu.
const GROUP_GAP := 8.0

## Danach hilft kein neuer Versuch.
const FINAL: Array[StringName] = [&"version", &"raus", &"ausgelastet", &"besetzt", &"oft"]

## Woher eingefügt wird. Tests setzen hier etwas Eigenes ein.
static var paste := func() -> String: return DisplayServer.clipboard_get()

var is_open := false
var page := Page.START

var _game: Game
var _cards: Array[PanelContainer] = []
var _buttons: Array[Array] = [[], [], []]
var _at := 0
var _name: LineEdit
var _digits: Array[Digit] = []
var _cells: Array[PanelContainer] = []
## Leerzeichen, wo noch keine Ziffer steht.
var _code := ""
var _cell := 0
var _status: Label
var _big: CodeSign
var _guests: VBoxContainer
## Unter dem Code: Wer kann hier beitreten?
var _reach: Label
var _note: Label
## Die Leitung riss: So lange (s) wird es noch von selbst versucht, das nächste Mal in _again.
var _tries := 0.0
var _again := 0.0


## Eine Ziffer, mittig nach dem, was man sieht, nicht nach der Zeile.
class Digit extends Control:
	var text := "":
		set(to):
			text = to
			queue_redraw()

	func _init() -> void:
		mouse_filter = MOUSE_FILTER_IGNORE

	func _draw() -> void:
		Ui.write_sign(self, text, Rect2(Vector2.ZERO, size), Ui.HERO, Ui.TEXT)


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
		if i == NetRules.CODE_LENGTH / 2:
			var gap := Control.new()
			gap.custom_minimum_size.x = GROUP_GAP
			row.add_child(gap)
		var cell := Ui.panel(row, Ui.box(Ui.RAISED, Ui.RADIUS_SMALL, 0, Ui.EDGE))
		cell.custom_minimum_size = CELL
		cell.mouse_filter = MOUSE_FILTER_STOP
		cell.gui_input.connect(func(event: InputEvent) -> void:
			if event is InputEventMouseButton and event.pressed:
				_pick_cell(i))
		var digit := Digit.new()
		cell.add_child(digit)
		_digits.append(digit)
		_cells.append(cell)
	_status = _line(rows, Ui.MUTED)
	# Immer Platz für zwei Zeilen, damit die Knöpfe darunter stehen bleiben.
	_status.custom_minimum_size.y = _status.get_line_height() * 2 + _status.get_theme_constant("line_spacing")
	_status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_button(rows, Page.JOIN, "Beitreten", _join, true)
	_button(rows, Page.JOIN, "Adresse einfügen", _join_by_address)
	_button(rows, Page.JOIN, "Zurück", _back)


func _build_host(rows: VBoxContainer) -> void:
	_big = CodeSign.new(Ui.HERO)
	rows.add_child(_big)
	_reach = _line(rows, Ui.MUTED)
	_guests = Ui.column(rows, 4)
	_button(rows, Page.HOST, "Los geht's", _go, true)
	_button(rows, Page.HOST, "Online öffnen · über Cloudflare", _go_online)
	_button(rows, Page.HOST, "Adresse kopieren", _copy_address)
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


## note: warum die letzte Runde zu Ende ging. again: Die Leitung riss, gleich noch einmal versuchen.
func open(note := "", again := false) -> void:
	is_open = true
	visible = true
	_name.text = NetSession.saved_name()
	_turn(Page.START)
	_note.text = note
	_note.visible = note != ""
	if again and NetSession.saved_seat()[0]:
		_turn(Page.JOIN)
		_tries = NetRules.RETRY_TIME
		_again = 0.0


func _process(delta: float) -> void:
	if _tries <= 0.0:
		return
	_tries -= delta
	if _is_busy():
		return
	_again -= delta
	if _again <= 0.0:
		_again = NetRules.RELAY_RETRY if NetSession.relay else NetRules.RETRY_EVERY
		_join()


func close() -> void:
	is_open = false
	visible = false
	closed.emit()


func _turn(to: Page) -> void:
	page = to
	_tries = 0.0
	for i in _cards.size():
		_cards[i].visible = i == page
	_name.release_focus()
	if page == Page.JOIN:
		_status.text = ""
		# Wer herausflog, muss den Code nicht noch einmal tippen.
		_code = NetSession.saved_seat()[0]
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
	# Versteckte Knöpfe überspringen, in der Richtung, in die es geht.
	var way := 1 if at >= _at else -1
	_at = clampi(at, 0, _buttons[page].size() - 1)
	while not _buttons[page][_at].visible:
		_at += way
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
	Firewall.look(func() -> void:
		if is_inside_tree():
			_show_round())
	_turn(Page.HOST)
	_show_round()


func _show_round() -> void:
	var session := NetSession.current
	if session == null or not session.hosts:
		return
	_big.code = session.code
	_reach.text = reach_of(session)
	_reach.add_theme_color_override("font_color", Ui.MONEY if session.online == &"an" else Ui.MUTED)
	_buttons[Page.HOST][1].visible = can_go_online(session)
	if not _buttons[Page.HOST][_at].visible:
		_choose(0)
	show_people(_guests, session)


func _go_online() -> void:
	NetSession.current.go_online()


func _copy_address() -> void:
	CodeSign.copy.call(NetSession.current.way_text())
	_reach.text = "Kopiert · Nur an Freunde schicken"


static func can_go_online(session: NetSession) -> bool:
	return session.hosts and NetSession.relay != "" and session.online not in [&"sucht", &"an"]


## Wer die Runde gerade finden kann, in einer Zeile.
static func reach_of(session: NetSession) -> String:
	match session.online:
		&"an":
			return "Online · läuft über Cloudflare"
		&"sucht":
			return "Öffne online …"
		&"":
			return "Die Windows-Firewall blockiert das Spiel" if Firewall.blocked else "Nur im selben WLAN"
	return NetSession.REASONS[session.online]


## Zwei Dreiergruppen liest man leichter vor.
static func grouped(code: String) -> String:
	return code.left(3) + " " + code.right(3)


## Alle Plätze, freie blass: jeder in seiner Farbe, die Punkte untereinander, das Ganze mittig.
static func show_people(list: VBoxContainer, session: NetSession) -> void:
	list.size_flags_horizontal = SIZE_SHRINK_CENTER
	for old in list.get_children():
		list.remove_child(old)
		old.queue_free()
	var peers := session.people.keys()
	for i in NetRules.MAX_PLAYERS:
		var here := i < peers.size()
		var row := Ui.row(list, 10)
		var dot := Panel.new()
		dot.custom_minimum_size = Vector2(12, 12)
		dot.size_flags_vertical = SIZE_SHRINK_CENTER
		dot.add_theme_stylebox_override("panel", Ui.box(PlayerLook.of(peers[i]).vest if here else Color.TRANSPARENT, 6, 0,
				Color.TRANSPARENT if here else Ui.FAINT))
		row.add_child(dot)
		var who := Ui.label(row, Ui.BODY, Ui.TEXT if here else Ui.FAINT)
		if here:
			who.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		who.text = session.people[peers[i]] if here else "Freier Platz"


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


## Setzt eine Ziffer; ist es die letzte, die fehlte, oder die sechste, geht es von selbst los.
func _type(digit: String) -> void:
	if _is_busy():
		return
	var lacked := not NetSession.is_code(_code)
	_put(digit)
	if NetSession.is_code(_code) and (lacked or _cell == NetRules.CODE_LENGTH - 1):
		_pick_cell(_cell)
		_join()
	else:
		_pick_cell(_cell + 1)


func _put(digit: String) -> void:
	_code = _code.rpad(_cell)
	_code = (_code.left(_cell) + digit + _code.substr(_cell + 1)).rstrip(" ")
	_status.text = ""


func _spin(way: int) -> void:
	if _is_busy():
		return
	var old := int(_code[_cell]) if _has_digit() else 9 if way > 0 else 0
	_put(str(posmod(old + way, 10)))
	_pick_cell(_cell)


func _has_digit() -> bool:
	return _cell < _code.length() and _code[_cell] != " "


## Leert das gewählte Feld; ist es schon leer, das davor.
func _erase() -> void:
	if _is_busy():
		return
	if not _has_digit():
		_pick_cell(_cell - 1)
	_put(" ")
	_pick_cell(_cell)


func _is_busy() -> bool:
	return NetSession.current != null


## Der zweite Weg, für virtuelle Netze und Portfreigaben: Was der Host kopiert hat, steckt in der Zwischenablage.
func _join_by_address() -> void:
	if _is_busy():
		return
	var way := NetSession.read_way(paste.call())
	if way.code:
		_code = way.code
		_pick_cell(NetRules.CODE_LENGTH - 1)
	if way.ways.is_empty() or not NetSession.is_code(_code):
		_status.text = "Erst Adresse und Code vom Host kopieren"
		_status.add_theme_color_override("font_color", Ui.MUTED)
		return
	_join(way.ways)


func _join(ways: Array = []) -> void:
	if _is_busy():
		return
	if not NetSession.is_code(_code):
		_status.text = "Der Code hat sechs Ziffern"
		return
	_status.text = "Verbindung weg, versuche es wieder …" if _tries > 0.0 else "Suche …"
	_status.add_theme_color_override("font_color", Ui.MUTED)
	var session := NetSession.join(get_tree(), _code, _my_name(), null, ways)
	session.failed.connect(func(text: String) -> void:
		if text in FINAL.map(func(reason: StringName) -> String: return NetSession.REASONS[reason]):
			_tries = 0.0
		if _tries > 0.0:
			return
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
			if NetSession.read_way(paste.call()).ways:
				_join_by_address()
				return true
			for sign: String in (paste.call() as String).left(32):
				if sign >= "0" and sign <= "9" and not _is_busy():
					_type(sign)
		else:
			return false
	else:
		return false
	return true
