class_name ControlsPage
extends VBoxContainer
## Steuerung: gezeichnete Tastatur mit Maus oder Gamepad, darunter alle Aktionen nach Gruppen.
## Aktion oder Taste im Bild anwählen, neue Taste drücken, fertig. Liegt dort schon etwas, tauschen beide.
## Die Pause reicht die Eingaben an take() weiter.

signal left

const WIDTH := 1068.0
const COLUMN := 205.0
const PITCH := 46.0
const KEY_HIGH := 40.0
const BOARD_HIGH := 266.0
const COLORS := {&"gehen": Color(0.45, 0.72, 1.0), &"packen": Color(0.45, 0.9, 0.55), &"gabel": Color(1.0, 0.7, 0.1),
		&"planung": Color(0.78, 0.64, 1.0), &"anzeige": Color(0.8, 0.84, 0.9)}
const TABS: Array[String] = ["Tastatur und Maus", "Gamepad"]
## Reihen der Tastatur: [Taste, Breite]. 0 ist eine Lücke.
const ROWS := [
	[[KEY_ESCAPE, 1], [0, 1], [KEY_F1, 1], [KEY_F2, 1], [KEY_F3, 1], [KEY_F4, 1], [0, 0.5], [KEY_F5, 1], [KEY_F6, 1], [KEY_F7, 1], [KEY_F8, 1], [0, 0.5], [KEY_F9, 1], [KEY_F10, 1], [KEY_F11, 1], [KEY_F12, 1]],
	[[KEY_QUOTELEFT, 1], [KEY_1, 1], [KEY_2, 1], [KEY_3, 1], [KEY_4, 1], [KEY_5, 1], [KEY_6, 1], [KEY_7, 1], [KEY_8, 1], [KEY_9, 1], [KEY_0, 1], [KEY_MINUS, 1], [KEY_EQUAL, 1], [KEY_BACKSPACE, 2],
			[0, 0.25], [KEY_INSERT, 1], [KEY_HOME, 1], [KEY_PAGEUP, 1]],
	[[KEY_TAB, 1.5], [KEY_Q, 1], [KEY_W, 1], [KEY_E, 1], [KEY_R, 1], [KEY_T, 1], [KEY_Y, 1], [KEY_U, 1], [KEY_I, 1], [KEY_O, 1], [KEY_P, 1], [KEY_BRACKETLEFT, 1], [KEY_BRACKETRIGHT, 1], [KEY_ENTER, 1.5],
			[0, 0.25], [KEY_DELETE, 1], [KEY_END, 1], [KEY_PAGEDOWN, 1]],
	[[KEY_CAPSLOCK, 1.75], [KEY_A, 1], [KEY_S, 1], [KEY_D, 1], [KEY_F, 1], [KEY_G, 1], [KEY_H, 1], [KEY_J, 1], [KEY_K, 1], [KEY_L, 1], [KEY_SEMICOLON, 1], [KEY_APOSTROPHE, 1], [KEY_BACKSLASH, 1.25]],
	[[KEY_SHIFT, 2], [KEY_SECTION, 1], [KEY_Z, 1], [KEY_X, 1], [KEY_C, 1], [KEY_V, 1], [KEY_B, 1], [KEY_N, 1], [KEY_M, 1], [KEY_COMMA, 1], [KEY_PERIOD, 1], [KEY_SLASH, 1], [KEY_SHIFT, 2],
			[0, 1.25], [KEY_UP, 1]],
	[[KEY_CTRL, 1.5], [0, 1], [KEY_ALT, 1.5], [KEY_SPACE, 6.5], [KEY_ALT, 1.5], [0, 1], [KEY_CTRL, 2],
			[0, 0.25], [KEY_LEFT, 1], [KEY_DOWN, 1], [KEY_RIGHT, 1]],
]
## Knöpfe des Gamepads: [Knopf, Mitte, Größe, rund], von der Mitte des Bildes aus.
const BUTTONS := [
	[JOY_BUTTON_LEFT_SHOULDER, Vector2(-150, -84), Vector2(104, 30), false], [JOY_BUTTON_RIGHT_SHOULDER, Vector2(150, -84), Vector2(104, 30), false],
	[JOY_BUTTON_BACK, Vector2(-38, -36), Vector2(60, 28), false], [JOY_BUTTON_START, Vector2(38, -36), Vector2(60, 28), false],
	[JOY_BUTTON_LEFT_STICK, Vector2(-150, -22), Vector2(64, 64), true], [JOY_BUTTON_RIGHT_STICK, Vector2(72, 54), Vector2(64, 64), true],
	[JOY_BUTTON_MISC1, Vector2(0, -68), Vector2(60, 24), false],
	[JOY_BUTTON_DPAD_UP, Vector2(-76, 22), Vector2(34, 34), false], [JOY_BUTTON_DPAD_DOWN, Vector2(-76, 90), Vector2(34, 34), false],
	[JOY_BUTTON_DPAD_LEFT, Vector2(-112, 56), Vector2(38, 34), false], [JOY_BUTTON_DPAD_RIGHT, Vector2(-40, 56), Vector2(38, 34), false],
	[JOY_BUTTON_Y, Vector2(150, -40), Vector2(38, 38), true], [JOY_BUTTON_A, Vector2(150, 28), Vector2(38, 38), true],
	[JOY_BUTTON_X, Vector2(114, -6), Vector2(38, 38), true], [JOY_BUTTON_B, Vector2(186, -6), Vector2(38, 38), true],
]
const CLICK_AGAIN := "Nochmal: zurücksetzen"

enum Zone {TABS, LIST, FOOT}

var device := Keymap.BOARD
## Die Aktion, die auf ihre neue Taste wartet, sonst leer.
var waiting := &""

var _zone := Zone.LIST
var _column := 0
var _line := 0
var _foot := 1
var _tabs: Array[Button] = []
var _picture: Control
var _list: HBoxContainer
var _caps: Array[Cap] = []
var _columns: Array[Array] = []
var _message: Label
var _reset: Button
var _back: Button
var _sure := false
## Eben belegt oder gewandert: leuchtet kurz.
var _fresh: Array[StringName] = []
var _fresh_left := 0.0


## Eine Taste im Bild.
class Cap extends Control:
	const SIGN := 15.0
	var key := 0
	var text := ""
	var round_shape := false
	## Fest belegt: beschriftet, aber nicht zu ändern.
	var fixed := false
	var actions: Array[StringName] = []
	var lit := false:
		set(value):
			lit = value
			queue_redraw()
	var _over := false
	var _signs: Array[Glyph] = []

	func _init() -> void:
		mouse_entered.connect(func() -> void:
			_over = true
			queue_redraw())
		mouse_exited.connect(func() -> void:
			_over = false
			queue_redraw())

	func _has_point(at: Vector2) -> bool:
		return at.distance_to(size / 2) <= size.x / 2 if round_shape else Rect2(Vector2.ZERO, size).has_point(at)

	func show_actions(to: Array[StringName]) -> void:
		actions = to
		mouse_default_cursor_shape = CURSOR_POINTING_HAND if not to.is_empty() else CURSOR_ARROW
		for old in _signs:
			old.free()
		_signs.clear()
		for action in to:
			var id := Keymap.glyph_of(action)
			# Zweimal dasselbe Zeichen sagt nichts Neues, und mehr als zwei passen nicht.
			if id != &"" and _signs.size() < 2 and size.x >= 40.0 + 20.0 * _signs.size():
				var glyph := Glyph.new(id, SIGN, Ui.INK)
				glyph.size = Vector2(SIGN, SIGN)
				add_child(glyph)
				_signs.append(glyph)
		queue_redraw()

	func _draw() -> void:
		var radius := int(size.y / 2) if round_shape else 6
		var area := Rect2(Vector2.ZERO, size)
		var strong := not actions.is_empty()
		var high := size.y
		if strong:
			var groups: Array[StringName] = []
			for action in actions:
				if not Keymap.group(action) in groups:
					groups.append(Keymap.group(action))
			draw_style_box(Ui.box(COLORS[groups[0]].lightened(0.25 if _over else 0.0), radius), area)
			# Auf flachen Tasten rückt die Schrift über den Streifen, auf hohen ist Platz genug.
			if groups.size() > 1 and size.y < 34.0:
				high -= 7.0
			# Was die Taste anderswo noch tut, steht als Streifen in dessen Farbe am Fuß.
			for i in range(1, groups.size()):
				var part := (size.x - 12.0) / (groups.size() - 1)
				draw_style_box(Ui.box(COLORS[groups[i]], 2, 0, Ui.INK), Rect2(6.0 + (i - 1) * part, size.y - 7.0, part, 5.0))
		else:
			draw_style_box(Ui.box(Color(1, 1, 1, 0.12 if fixed else 0.055), radius, 0, Color(1, 1, 1, 0.16)), area)
		if lit:
			draw_style_box(Ui.box(Color.TRANSPARENT, radius + 3, 0, Color.WHITE, 2), area.grow(3))
		# Beschriftung und Zeichen stehen als eine Gruppe in der Mitte.
		var tint := Ui.INK if strong else Ui.MUTED if fixed else Ui.FAINT
		var letters := Ui.SMALL if text.length() > 2 else Ui.BODY
		var wide := Ui.ink(text).size.x * letters
		const GAP := 5.5
		# Gerechnet wird mit dem, was man vom Zeichen sieht. Reicht der Platz nicht, werden die Zeichen kleiner, nicht der Rand.
		var seen := 0.0
		for glyph in _signs:
			seen += glyph.seen().size.x
		var side := SIGN
		if not _signs.is_empty():
			side = minf(SIGN, (size.x - 8.0 - wide - GAP * _signs.size()) / seen)
		var at := (size.x - wide - seen * side - GAP * _signs.size()) / 2
		Ui.write_sign(self, text, Rect2(at, 0, wide, high), letters, tint)
		at += wide + GAP
		for glyph in _signs:
			var part := glyph.seen()
			glyph.custom_minimum_size = Vector2(side, side)
			glyph.size = Vector2(side, side)
			glyph.position = Vector2(at - part.position.x * side, (high - side) / 2)
			at += part.size.x * side + GAP


## Eine Aktion in der Liste.
class Line extends Control:
	const HEIGHT := 27.0
	const CAP := 74.0
	var action := &""
	var key_text := ""
	var waits := false
	var clash := false
	var chosen := false
	var fresh := false

	func _init(what: StringName) -> void:
		action = what
		custom_minimum_size = Vector2(COLUMN, HEIGHT)
		mouse_default_cursor_shape = CURSOR_POINTING_HAND

	func _draw() -> void:
		if chosen:
			draw_style_box(Ui.box(Color(1, 1, 1, 0.1), Ui.RADIUS_SMALL, 0, Color(1, 1, 1, 0.5)), Rect2(Vector2.ZERO, size))
		var color: Color = COLORS[Keymap.group(action)] if action else Ui.MUTED
		var text := "…" if waits else key_text
		var wide := maxf(Ui.width(text, Ui.SMALL, Ui.sign_font()) + 12.0, 27.0)
		var cap := Rect2(4 + (CAP - 6 - wide) / 2, 3, wide, size.y - 6)
		var look := Ui.box(Color(color, 0.16), 5, 0, Color(color, 0.55))
		if waits or fresh:
			look = Ui.box(Ui.ACCENT if waits else color, 5)
		elif clash:
			look = Ui.box(Color(Ui.BAD, 0.25), 5, 0, Ui.BAD, 2)
		draw_style_box(look, cap)
		Ui.write_sign(self, text, cap, Ui.SMALL, Ui.INK if waits or fresh else Ui.TEXT)
		if clash:
			var spot := Vector2(size.x - 12, size.y / 2)
			draw_circle(spot, 8.0, Ui.BAD, true, -1.0, true)
			Ui.write_sign(self, "!", Rect2(spot - Vector2(8, 8), Vector2(16, 16)), Ui.SMALL, Ui.INK)
		Ui.write(self, Keymap.title(action) if action else tr("Seite im Laden"), Rect2(CAP + 4, 0, size.x - CAP - (26 if clash else 6), size.y), HORIZONTAL_ALIGNMENT_LEFT, Ui.SMALL, Ui.TEXT if chosen else Color(Ui.TEXT, 0.82))


func _init() -> void:
	custom_minimum_size.x = WIDTH
	add_theme_constant_override("separation", 10)
	var head := Ui.row(self, 8)
	Ui.label(head, Ui.HEADLINE, Ui.TEXT, Ui.BOLD).text = "Steuerung"
	Ui.spring(head)
	for i in TABS.size():
		var tab := Button.new()
		tab.text = TABS[i]
		tab.focus_mode = FOCUS_NONE
		tab.custom_minimum_size = Vector2(176, 34)
		tab.size_flags_vertical = SIZE_SHRINK_CENTER
		tab.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		tab.pressed.connect(show_device.bind(i))
		head.add_child(tab)
		tab.set_meta(&"ring", Ui.ring(tab))
		_tabs.append(tab)
	_picture = Control.new()
	_picture.custom_minimum_size = Vector2(WIDTH, BOARD_HIGH)
	_picture.mouse_filter = MOUSE_FILTER_IGNORE
	_picture.draw.connect(_draw_body)
	add_child(_picture)
	_list = Ui.row(self, 10)
	_list.custom_minimum_size.y = 7 * Line.HEIGHT + 24
	var foot := Ui.row(self, 12)
	_message = Ui.label(foot, Ui.BODY, Ui.TEXT)
	_message.size_flags_horizontal = SIZE_EXPAND_FILL
	_message.size_flags_vertical = SIZE_SHRINK_CENTER
	_message.clip_text = true
	_reset = _foot_button(foot, "Zurücksetzen", 200, _ask_reset)
	_back = _foot_button(foot, "Zurück", 160, func() -> void: left.emit())
	Ui.dress(_back, true)


func _foot_button(foot: Control, text: String, wide: float, action: Callable) -> Button:
	var result := Button.new()
	result.text = text
	result.focus_mode = FOCUS_NONE
	result.custom_minimum_size = Vector2(wide, 40)
	result.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	result.pressed.connect(action)
	foot.add_child(result)
	result.set_meta(&"ring", Ui.ring(result))
	return result


## Beim Aufschlagen: Das zuletzt benutzte Gerät liegt oben.
func open() -> void:
	show_device(Keymap.PAD if Pad.active else Keymap.BOARD)
	_zone = Zone.LIST
	_column = 0
	_line = 0
	_mark()


func show_device(to: int) -> void:
	stop()
	device = to
	_fresh.clear()
	_say("")
	for i in _tabs.size():
		Ui.dress_tab(_tabs[i], i == to)
	_build_picture()
	_build_list()
	refresh()


func _build_picture() -> void:
	for cap in _caps:
		cap.free()
	_caps.clear()
	if device == Keymap.PAD:
		var middle := Vector2(WIDTH / 2, BOARD_HIGH / 2 + 4)
		for entry: Array in BUTTONS:
			_add_cap(entry[0] + 1, Rect2(middle + entry[1] - entry[2] / 2, entry[2]), entry[3])
	else:
		var y := 0.0
		for row: Array in ROWS:
			var x := 0.0
			for entry: Array in row:
				if entry[0]:
					_add_cap(entry[0], Rect2(x, y, entry[1] * PITCH - 5, KEY_HIGH))
				x += entry[1] * PITCH
			y += KEY_HIGH + 5
		var mouse := _mouse_rect()
		_add_cap(-MOUSE_BUTTON_LEFT, Rect2(mouse.position + Vector2(12, 12), Vector2(50, 80)))
		_add_cap(-MOUSE_BUTTON_RIGHT, Rect2(mouse.position + Vector2(mouse.size.x - 62, 12), Vector2(50, 80)))
		_add_cap(-MOUSE_BUTTON_MIDDLE, Rect2(mouse.position + Vector2(mouse.size.x / 2 - 13, 20), Vector2(26, 58)))
		_add_cap(-MOUSE_BUTTON_XBUTTON2, Rect2(mouse.position + Vector2(-8, 104), Vector2(30, 34)))
		_add_cap(-MOUSE_BUTTON_XBUTTON1, Rect2(mouse.position + Vector2(-8, 142), Vector2(30, 34)))
	_picture.queue_redraw()


func _mouse_rect() -> Rect2:
	return Rect2(WIDTH - 172, 4, 164, 252)


func _add_cap(key: int, place: Rect2, round_shape := false) -> void:
	var cap := Cap.new()
	cap.key = key
	cap.text = {-MOUSE_BUTTON_LEFT: "", -MOUSE_BUTTON_RIGHT: "", -MOUSE_BUTTON_MIDDLE: "", -MOUSE_BUTTON_XBUTTON1: "4", -MOUSE_BUTTON_XBUTTON2: "5"}.get(key, Keymap.key_name(device, key))
	cap.round_shape = round_shape
	cap.fixed = Keymap.FIXED_BUTTONS.has(key - 1) if device == Keymap.PAD else Keymap.FIXED_KEYS.has(key)
	cap.position = place.position
	cap.size = place.size
	cap.tooltip_text = ""
	_picture.add_child(cap)
	_caps.append(cap)
	cap.gui_input.connect(_on_cap.bind(cap))
	cap.mouse_entered.connect(func() -> void:
		if waiting == &"" and not cap.actions.is_empty() and not _chosen() in cap.actions:
			_choose_action(cap.actions[0]))


## Gehäuse der Maus oder des Gamepads, dazu die Achsen, die fest sind.
func _draw_body() -> void:
	var shell := Color(1, 1, 1, 0.05)
	if device == Keymap.BOARD:
		var mouse := _mouse_rect()
		_picture.draw_style_box(Ui.box(shell, 44, 0, Color(1, 1, 1, 0.2)), mouse)
		_note("Bewegen", "Umsehen", Rect2(mouse.position.x + 26, mouse.position.y + 100, mouse.size.x - 40, 50), HORIZONTAL_ALIGNMENT_CENTER)
		_note("Rad", "Zoom", Rect2(mouse.position.x + 26, mouse.position.y + 148, mouse.size.x - 40, 50), HORIZONTAL_ALIGNMENT_CENTER)
		_note("Rad drücken", "Karte schieben", Rect2(mouse.position.x + 26, mouse.position.y + 196, mouse.size.x - 40, 50), HORIZONTAL_ALIGNMENT_CENTER)
		return
	var middle := Vector2(WIDTH / 2, BOARD_HIGH / 2 + 4)
	var line := Color(1, 1, 1, 0.2)
	var outline := PackedVector2Array()
	for at: Vector2 in [Vector2(0, -62), Vector2(90, -64), Vector2(178, -72), Vector2(222, -40), Vector2(246, 40), Vector2(252, 104), Vector2(222, 124), Vector2(180, 108), Vector2(140, 92), Vector2(70, 98)]:
		outline.append(at)
	for i in range(outline.size() - 1, 0, -1):
		outline.append(outline[i] * Vector2(-1, 1))
	var curve := Curve2D.new()
	for i in outline.size() + 1:
		var here := outline[i % outline.size()]
		var way := (outline[(i + 1) % outline.size()] - outline[posmod(i - 1, outline.size())]) / 6.0
		curve.add_point(middle + here, -way, way)
	var body := curve.get_baked_points()
	body.remove_at(body.size() - 1)
	_picture.draw_colored_polygon(body, Color(0.12, 0.14, 0.18))
	body.append(body[0])
	_picture.draw_polyline(body, line, 1.5, true)
	for side: float in [-1.0, 1.0]:
		var trigger := Rect2(middle + Vector2(side * 150 - 42, -130), Vector2(84, 26))
		_picture.draw_style_box(Ui.box(Color(1, 1, 1, 0.12), 6, 0, line), trigger)
		Ui.write_sign(_picture, "LT" if side < 0 else "RT", trigger, Ui.SMALL, Ui.MUTED)
	# Was fest ist, steht außen mit einem Strich zum Knopf.
	var notes := [[Vector2(-196, -117), -1, -117, "Zurück, bremsen", "Zoom"], [Vector2(-184, -22), -1, -22, "Gehen, lenken", "linker Stick"],
			[Vector2(196, -117), 1, -117, "Gas", "Zoom"], [Vector2(207, -6), 1, -6, "Pause, zurück", "immer"], [Vector2(106, 54), 1, 54, "Umsehen, Karte", "rechter Stick"]]
	for note: Array in notes:
		var end := Vector2(note[1] * 290, note[2])
		_picture.draw_line(middle + note[0], middle + end, Color(1, 1, 1, 0.28), 1.5, true)
		var box := Rect2(middle + end + Vector2(-200 if note[1] < 0 else 10, -22), Vector2(190, 44))
		_note(note[4], note[3], box, HORIZONTAL_ALIGNMENT_RIGHT if note[1] < 0 else HORIZONTAL_ALIGNMENT_LEFT)


func _note(small: String, big: String, box: Rect2, side: HorizontalAlignment) -> void:
	Ui.write(_picture, big, Rect2(box.position, Vector2(box.size.x, box.size.y / 2)), side, Ui.SMALL, Ui.TEXT, Ui.font(Ui.BOLD))
	Ui.write(_picture, small, Rect2(box.position + Vector2(0, box.size.y / 2 - 2), Vector2(box.size.x, box.size.y / 2)), side, Ui.TINY, Ui.MUTED)


func _build_list() -> void:
	for old in _list.get_children():
		_list.remove_child(old)
		old.queue_free()
	_columns.clear()
	for group: StringName in Keymap.GROUPS:
		var lines: Array = []
		var column := Ui.column(_list, 0)
		column.custom_minimum_size.x = COLUMN
		Ui.caption(column, Keymap.GROUP_NAMES[group], COLORS[group]).custom_minimum_size.y = 22
		for action in Keymap.actions(device):
			if Keymap.group(action) != group:
				continue
			var line := Line.new(action)
			column.add_child(line)
			line.gui_input.connect(_on_line.bind(action))
			line.mouse_entered.connect(func() -> void:
				if waiting == &"":
					_choose_action(action))
			lines.append(line)
		_columns.append(lines)
		if group == &"anzeige":
			# Gilt nur im Laden und ist fest, steht aber da, wo man nachschlägt.
			var pages := Line.new(&"")
			pages.key_text = "LB RB" if device == Keymap.PAD else "Tab"
			pages.mouse_default_cursor_shape = CURSOR_ARROW
			column.add_child(pages)


## Beschriftung, Farben und Doppeltes nach der jetzigen Belegung.
func refresh() -> void:
	var twice := 0
	for lines in _columns:
		for line: Line in lines:
			var key := Keymap.key_of(device, line.action)
			line.key_text = Keymap.key_name(device, key)
			line.waits = waiting == line.action
			line.fresh = line.action in _fresh
			line.clash = not Keymap.clashes(device, line.action, key).is_empty()
			twice += int(line.clash)
	for cap in _caps:
		cap.show_actions(Keymap.on_key(device, cap.key))
	if twice and _message.text == "":
		_say("Doppelt belegt: !", Ui.BAD)
	_mark()


func _mark() -> void:
	var now := _chosen()
	for lines in _columns:
		for line: Line in lines:
			line.chosen = _zone == Zone.LIST and line.action == now
			line.queue_redraw()
	for cap in _caps:
		cap.lit = _zone == Zone.LIST and now in cap.actions
	for i in _tabs.size():
		(_tabs[i].get_meta(&"ring") as Panel).visible = _zone == Zone.TABS and i == device
	(_reset.get_meta(&"ring") as Panel).visible = _zone == Zone.FOOT and _foot == 0
	(_back.get_meta(&"ring") as Panel).visible = _zone == Zone.FOOT and _foot == 1


func _chosen() -> StringName:
	var lines: Array = _columns[_column] if _column < _columns.size() else []
	return lines[_line].action if _line < lines.size() else &""


func _choose_action(action: StringName) -> void:
	for i in _columns.size():
		for j in _columns[i].size():
			if (_columns[i][j] as Line).action == action:
				_zone = Zone.LIST
				_column = i
				_line = j
	_mark()


func _on_line(event: InputEvent, action: StringName) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		wait_for(action)


## Wartet eine Aktion, ist der Klick auf eine Taste im Bild dasselbe wie der Druck auf sie. Sonst wählt er, was auf ihr liegt.
func _on_cap(event: InputEvent, cap: Cap) -> void:
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	accept_event()
	if waiting != &"":
		_put(cap.key)
	elif not cap.actions.is_empty():
		# Liegt mehreres darauf, kommt mit jedem Klick das nächste dran.
		var at := cap.actions.find(_chosen())
		wait_for(cap.actions[maxi(at, 0)])


func wait_for(action: StringName) -> void:
	_choose_action(action)
	waiting = action
	Pad.listening = true
	_fresh.clear()
	_calm_reset()
	_say(tr("„%s“: neue Taste drücken   ·   %s bricht ab") % [Keymap.title(action), "B" if device == Keymap.PAD else "Esc"], Ui.ACCENT)
	refresh()


func stop() -> void:
	if waiting == &"":
		return
	waiting = &""
	Pad.listening = false
	_say("")
	refresh()


func _put(key: int) -> void:
	var action := waiting
	# Auf dem Gegenstück ist sie schon: Bei mehreren Aktionen auf einer Taste ist das kein Fehler.
	var result := Keymap.assign(device, action, key)
	if not result.done:
		_say(result.why + "   ·   " + tr("andere Taste drücken"), Ui.BAD)
		return
	stop()
	_fresh.assign([action] + result.moved)
	_fresh_left = 1.6
	if result.moved.is_empty():
		_say("%s: %s" % [Keymap.title(action), Keymap.key_name(device, key)], Ui.MONEY)
	else:
		_say(tr("Getauscht: %s") % ", ".join(([action] + result.moved).map(func(each: StringName) -> String:
			return "%s %s" % [Keymap.title(each), Keymap.key_name(device, Keymap.key_of(device, each))])), Ui.MONEY)
	Settings.save()
	refresh()


func _process(delta: float) -> void:
	if _fresh_left > 0.0:
		_fresh_left -= delta
		if _fresh_left <= 0.0:
			_fresh.clear()
			refresh()


func _ask_reset() -> void:
	stop()
	if not Keymap.is_changed(device):
		_say("Schon auf Vorgabe")
	elif not _sure:
		_sure = true
		_reset.text = CLICK_AGAIN
		return
	else:
		Keymap.reset(device)
		Settings.save()
		_say("Vorgabe wiederhergestellt", Ui.MONEY)
		refresh()
	_calm_reset()


func _calm_reset() -> void:
	_sure = false
	_reset.text = "Zurücksetzen"


func _say(text: String, color := Ui.MUTED) -> void:
	_message.text = text
	Ui.tint(_message, color)


## Alle Eingaben der Seite außer Klicks. Gibt zurück, ob sie verbraucht ist.
func take(event: InputEvent) -> bool:
	if waiting != &"":
		return _listen(event)
	if event.is_action_pressed("ui_cancel"):
		left.emit()
	elif event.is_action_pressed("ui_accept"):
		_press()
	elif event is InputEventJoypadButton and event.pressed and event.button_index in [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]:
		# Wie in den Einstellungen: Die Schultertasten wechseln den Reiter.
		show_device(1 - device)
	elif event.is_action_pressed("ui_up", true):
		_step(Vector2i.UP)
	elif event.is_action_pressed("ui_down", true):
		_step(Vector2i.DOWN)
	elif event.is_action_pressed("ui_left", true):
		_step(Vector2i.LEFT)
	elif event.is_action_pressed("ui_right", true):
		_step(Vector2i.RIGHT)
	else:
		return false
	return true


func _listen(event: InputEvent) -> bool:
	if event is InputEventMouseButton:
		if not event.pressed:
			return false
		if event.button_index == MOUSE_BUTTON_LEFT:
			# Auf Tasten und Zeilen reagieren diese selbst, daneben heißt: doch nicht.
			if not _hits_something(event.position):
				stop()
				return true
			return false
		if device == Keymap.PAD or Keymap.key_from(event) == Keymap.NONE:
			return false
		_put(Keymap.key_from(event))
		return true
	if not (event is InputEventKey or event is InputEventJoypadButton):
		return false
	if event.is_pressed() and not event.is_echo():
		# Esc und B brechen auf jedem Gerät ab.
		if event.is_action_pressed("ui_cancel"):
			stop()
		elif event is InputEventJoypadButton == (device == Keymap.PAD):
			_put(Keymap.key_from(event))
	return true


func _hits_something(at: Vector2) -> bool:
	var parts: Array = _caps + _tabs + [_reset, _back]
	for lines in _columns:
		parts += lines
	return parts.any(func(part: Control) -> bool: return part.get_global_rect().has_point(at))


func _press() -> void:
	match _zone:
		Zone.TABS:
			show_device(device)
		Zone.LIST:
			wait_for(_chosen())
		Zone.FOOT:
			([_reset, _back][_foot] as Button).pressed.emit()


func _step(way: Vector2i) -> void:
	if _zone != Zone.FOOT or way.x != 0:
		_calm_reset()
	match _zone:
		Zone.TABS:
			if way.x:
				show_device(clampi(device + way.x, 0, 1))
			elif way.y > 0:
				_zone = Zone.LIST
				_line = 0
		Zone.FOOT:
			if way.x:
				_foot = clampi(_foot + way.x, 0, 1)
			elif way.y < 0:
				_zone = Zone.LIST
				_line = _columns[_column].size() - 1
		Zone.LIST:
			if way.x:
				_column = clampi(_column + way.x, 0, _columns.size() - 1)
				_line = clampi(_line, 0, _columns[_column].size() - 1)
			else:
				_line += way.y
				if _line < 0:
					_line = 0
					_zone = Zone.TABS
				elif _line >= _columns[_column].size():
					_line = _columns[_column].size() - 1
					_zone = Zone.FOOT
					_foot = 1
	_mark()
