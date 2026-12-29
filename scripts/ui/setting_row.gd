class_name SettingRow
extends Control
## Eine Einstellung: links der Name, rechts ein Regler oder eine Reihe von Möglichkeiten.
## Alles sitzt an festen Stellen, nichts verschiebt sich beim Ändern.

signal changed(value: int)
signal pointed
## Auf den Namen geklickt.
signal tapped

const HEIGHT := 34.0
const PART := 300.0
const NUMBER := 62.0
const INSET := 12.0

var value := 0:
	set(to):
		value = to
		queue_redraw()
var chosen := false:
	set(to):
		chosen = to
		queue_redraw()

var _title := ""
var _low := 0
var _high := 100
var _step := 5
var _unit := " %"
## Leer für einen Regler.
var _names: Array[String] = []
var _dragging := false
## Viele oder lange Namen: Es steht immer nur einer da, mit Pfeilen daneben.
var _single := false
## Statt „0 %“.
var zero := ""
## Zweiter, dünner Balken unter dem Regler, 0 bis 1: der Pegel gerade.
var meter := -1.0:
	set(to):
		if to != meter:
			meter = to
			queue_redraw()


static func slider(title: String, low: int, high: int, step: int, unit: String) -> SettingRow:
	var result := SettingRow.new()
	result._title = title
	result._low = low
	result._high = high
	result._step = step
	result._unit = unit
	return result


## Der erste Name steht für den Wert `low`, die weiteren folgen.
static func choice(title: String, names: Array[String], low := 0) -> SettingRow:
	var result := SettingRow.slider(title, low, low + names.size() - 1, 1, "")
	result._names = names
	return result


static func pick(title: String, names: Array[String]) -> SettingRow:
	var result := SettingRow.choice(title, names)
	result._single = true
	return result


## Namen, die sich ändern, und Namen von Leuten: Die werden nicht übersetzt.
func rename(title: String, names: Array[String] = []) -> void:
	_title = title
	if _single:
		_names = names
		_high = maxi(names.size() - 1, 0)
	queue_redraw()


func _init() -> void:
	custom_minimum_size = Vector2(540, HEIGHT)
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	mouse_entered.connect(pointed.emit)


func nudge(way: int) -> void:
	_set_to(value + way * _step)


func value_text() -> String:
	if zero and value == 0:
		return tr(zero)
	return _names[value - _low] if not _names.is_empty() else "%d%s" % [value, tr(_unit)]


## Die Fläche rechts, auf der man zieht oder wählt.
func part_rect() -> Rect2:
	return Rect2(size.x - PART - INSET, 4, PART, size.y - 8)


func _set_to(to: int) -> void:
	to = clampi(to, _low, _high)
	if to == value:
		return
	value = to
	changed.emit(value)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_dragging = event.pressed and event.position.x >= part_rect().position.x - INSET
		if _dragging:
			_point(event.position.x)
		elif event.pressed:
			tapped.emit()
		accept_event()
	elif event is InputEventMouseMotion and _dragging and _names.is_empty():
		_point(event.position.x)
		accept_event()


func _point(x: float) -> void:
	var part := part_rect()
	if _single:
		_set_to(posmod(value + (1 if x > part.get_center().x else -1), _names.size()))
		return
	if not _names.is_empty():
		_set_to(_low + clampi(int((x - part.position.x) / part.size.x * _names.size()), 0, _names.size() - 1))
		return
	var along := clampf((x - part.position.x) / (part.size.x - NUMBER), 0.0, 1.0)
	_set_to(_low + roundi(along * (_high - _low) / _step) * _step)


func _draw() -> void:
	if chosen:
		draw_style_box(Ui.box(Color(1, 1, 1, 0.08), Ui.RADIUS_SMALL, 0, Color(1, 1, 1, 0.28)), Rect2(Vector2.ZERO, size))
	_write(_title, Rect2(INSET, 0, size.x - PART - 2 * INSET, size.y), HORIZONTAL_ALIGNMENT_LEFT, Ui.TEXT, 400)
	var part := part_rect()
	if _names.is_empty():
		var track := Rect2(part.position.x, size.y / 2 - 3, part.size.x - NUMBER, 6)
		var along := inverse_lerp(_low, _high, value)
		draw_style_box(Ui.box(Color(1, 1, 1, 0.16), 3), track)
		draw_style_box(Ui.box(Ui.ACCENT, 3), Rect2(track.position, Vector2(track.size.x * along, 6)))
		if meter >= 0.0:
			draw_style_box(Ui.box(Ui.MONEY if meter >= along else Ui.FAINT, 2), Rect2(track.position + Vector2(0, 10), Vector2(track.size.x * minf(meter, 1.0), 4)))
		draw_circle(Vector2(track.position.x + track.size.x * along, size.y / 2), 8.0, Ui.TEXT, true, -1.0, true)
		_write(value_text(), Rect2(part.end.x - NUMBER, 0, NUMBER, size.y), HORIZONTAL_ALIGNMENT_RIGHT, Ui.TEXT, Ui.BOLD)
		return
	if _single:
		draw_style_box(Ui.box(Ui.RAISED, Ui.RADIUS_SMALL, 0, Ui.EDGE), part)
		var ends := _names.size() > 1
		for left: bool in [true, false]:
			if ends:
				_write("‹" if left else "›", Rect2(part.position.x if left else part.end.x - 26, part.position.y, 26, part.size.y), HORIZONTAL_ALIGNMENT_CENTER, Ui.MUTED, Ui.BOLD)
		_write(value_text(), part.grow_individual(-26, 0, -26, 0), HORIZONTAL_ALIGNMENT_CENTER, Ui.TEXT, 400)
		return
	var width := part.size.x / _names.size()
	draw_style_box(Ui.box(Ui.RAISED, Ui.RADIUS_SMALL, 0, Ui.EDGE), part)
	for i in _names.size():
		var field := Rect2(part.position.x + i * width, part.position.y, width, part.size.y)
		var on := i == value - _low
		if on:
			draw_style_box(Ui.box(Ui.ACCENT, Ui.RADIUS_SMALL), field)
		_write(_names[i], field, HORIZONTAL_ALIGNMENT_CENTER, Ui.INK if on else Ui.MUTED, Ui.BOLD if on else 400)


func _write(text: String, into: Rect2, side: HorizontalAlignment, color: Color, weight: int) -> void:
	Ui.write(self, text, into, side, Ui.BODY, color, Ui.font(weight))
