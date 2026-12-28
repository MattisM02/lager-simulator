class_name ReportRow
extends HBoxContainer
## Eine Zeile über der Werkzeugleiste: Verdienst, Platz und was als Nächstes hilft.
## Alle Felder haben feste Breiten, damit nichts wandert.

## Der Knopf neben der Lage wurde gedrückt.
signal helped(advice: Dictionary)

var advice := {}
var _help: Button
var _help_text: Label
var _game: Game
var _income: Label
var _shelf: Label
var _shelf_meter := Meter.new(5.0)
var _inbound: Label
var _inbound_meter := Meter.new(5.0)
var _advice: Label


func _init(game: Game) -> void:
	_game = game
	add_theme_constant_override("separation", 26)
	_income = _field("Je Minute", 84)
	Ui.tint(_income, Ui.MONEY)
	_shelf = _field("Regale", 54, _shelf_meter)
	_inbound = _field("Wareneingang", 54, _inbound_meter)
	_advice = Ui.label(self, Ui.BODY, Ui.TEXT, Ui.BOLD)
	_advice.size_flags_horizontal = SIZE_EXPAND_FILL
	_advice.custom_minimum_size.x = 274
	_advice.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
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
	var shelves := Report.shelf(_game)
	var arrivals := Report.inbound(_game)
	_show_use(_shelf, _shelf_meter, shelves)
	_show_use(_inbound, _inbound_meter, arrivals)
	advice = Report.advice(_game, stock, shelves, arrivals)
	_advice.text = advice.text
	Ui.tint(_advice, Ui.ACCENT if advice.urgent else Ui.TEXT)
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


## Name, Wert und Balken nebeneinander.
func _field(title: String, width: float, meter: Meter = null) -> Label:
	var line := Ui.row(self, 8)
	Ui.label(line, Ui.SMALL, Ui.MUTED).text = title
	var value := Ui.label(line, Ui.BODY, Ui.TEXT, Ui.BOLD)
	value.custom_minimum_size.x = width
	if meter:
		meter.custom_minimum_size.x = 64
		meter.size_flags_horizontal = SIZE_SHRINK_BEGIN
		meter.size_flags_vertical = SIZE_SHRINK_CENTER
		line.add_child(meter)
	return value
