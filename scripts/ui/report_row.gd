class_name ReportRow
extends HBoxContainer
## Kennzahlen über der Werkzeugleiste. Alle Felder haben feste Breiten, damit nichts wandert.


## Verdienst der letzten Minuten als kleine Balken.
class Bars extends Control:
	var _values := PackedInt32Array()

	func _init() -> void:
		custom_minimum_size = Vector2(142, 30)
		mouse_filter = MOUSE_FILTER_IGNORE

	func show_values(values: PackedInt32Array) -> void:
		if values != _values:
			_values = values.duplicate()
			queue_redraw()

	func _draw() -> void:
		var step := size.x / Report.BARS
		var top := 1
		for value in _values:
			top = maxi(top, value)
		for i in Report.BARS:
			var at := i - (Report.BARS - _values.size())
			var tall := 2.0 if at < 0 else maxf(2.0, size.y * _values[at] / top)
			var color := Color(Ui.MONEY, 1.0 if i == Report.BARS - 1 else 0.6) if tall > 2.0 else Color(1, 1, 1, 0.14)
			draw_rect(Rect2(i * step, size.y - tall, step - 2.0, tall), color)


## Der Knopf neben der Lage wurde gedrückt.
signal helped(advice: Dictionary)

var advice := {}
var _help: Button
var _help_text: Label
var _game: Game
var _income: Label
var _bars := Bars.new()
var _shelf: Label
var _shelf_meter := Meter.new(5.0)
var _inbound: Label
var _inbound_meter := Meter.new(5.0)
var _staff: Label
var _advice: Label


func _init(game: Game) -> void:
	_game = game
	add_theme_constant_override("separation", 26)
	var money := Ui.row(self, 12)
	_income = _field(money, "Verdienst je Minute", 140)
	_income.add_theme_color_override("font_color", Ui.MONEY)
	_bars.size_flags_vertical = SIZE_SHRINK_END
	money.add_child(_bars)
	_shelf = _field(self, "Regalplätze", 110, _shelf_meter)
	_inbound = _field(self, "Wareneingang", 110, _inbound_meter)
	_staff = _field(self, "Personal", 120)
	_advice = _field(self, "Lage", 274)
	_advice.clip_text = true
	_help = Button.new()
	_help.focus_mode = FOCUS_NONE
	_help.custom_minimum_size = Vector2(140, 36)
	_help.size_flags_vertical = SIZE_SHRINK_CENTER
	Ui.dress(_help, true)
	_help.pressed.connect(help)
	add_child(_help)
	var line := Ui.row(_help, 7)
	line.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	var cap := Ui.key(line, "F")
	cap.add_theme_stylebox_override("normal", Ui.box(Ui.INK, 5, 0))
	cap.custom_minimum_size = Vector2(22, 20)
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_help_text = Ui.label(line, Ui.BODY, Ui.INK, Ui.BOLD)


func refresh(stock: Dictionary) -> void:
	_income.text = Ui.euro(_game.report.per_minute())
	_bars.show_values(_game.report.bars)
	var shelves := Report.shelf(_game)
	var arrivals := Report.inbound(_game)
	_show_use(_shelf, _shelf_meter, shelves)
	_show_use(_inbound, _inbound_meter, arrivals)
	var staff := _game.progress.count(&"personal")
	var rank := Crew.rank_of(_game.progress.count(&"schulung"))
	(_staff.get_parent().get_child(0) as Label).text = "PERSONAL · RANG %d" % rank if rank and staff else "PERSONAL"
	_staff.text = "%d von %d packen" % [Report.packing(_game), staff] if staff else "Noch niemand"
	advice = Report.advice(_game, stock, shelves, arrivals)
	_advice.text = advice.text
	_advice.add_theme_color_override("font_color", Ui.ACCENT if advice.urgent else Ui.TEXT)
	_help_text.text = advice.button
	# Behält seinen Platz, damit nichts wandert.
	_help.modulate.a = 1.0 if advice.action != &"" else 0.0
	_help.mouse_filter = MOUSE_FILTER_STOP if advice.action != &"" else MOUSE_FILTER_IGNORE
	_game.marks.point(advice)


## Löst, was unter "Lage" steht, oder zeigt, wo es klemmt.
func help() -> void:
	if advice.get("action", &"") != &"":
		helped.emit(advice)


func _show_use(label: Label, meter: Meter, use: Vector2i) -> void:
	label.text = "%d / %d" % [use.x, use.y]
	var share := float(use.x) / maxi(use.y, 1)
	var color := Ui.BAD if share > 0.9 else Ui.ACCENT
	if meter.color != color:
		meter.color = color
	meter.show_value(share)


func _field(parent: Node, title: String, width: float, meter: Meter = null) -> Label:
	var lines := Ui.column(parent, 3)
	lines.custom_minimum_size.x = width
	Ui.caption(lines, title)
	var value := Ui.label(lines, Ui.BODY, Ui.TEXT, Ui.BOLD)
	if meter:
		lines.add_child(meter)
	return value
