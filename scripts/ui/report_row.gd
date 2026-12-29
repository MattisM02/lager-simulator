class_name ReportRow
extends HBoxContainer
## Eine Zeile über der Werkzeugleiste: Verdienst, Platz und was als Nächstes hilft.
## Alles steht als Zeichen mit Zahl da; was es heißt, sagen die Maus und F1.
## Alle Felder haben feste Breiten, damit nichts wandert.

## Der Knopf neben der Lage wurde gedrückt.
signal helped(advice: Dictionary)

var advice := {}
## „Fehlendes bestellen“: Zeichen, wie viele Paletten, was es kostet. Reicht es nicht für alle, steht da, für wie viele.
var missing := Button.new()
## Siehe Supply.basket().
var basket := {"goods": [], "price": 0, "want": 0}
var _missing_text: Label
var _missing_price: Label
var _missing_sign: Glyph
var _help: Button
var _help_text: Label
var _game: Game
var _income: Label
var _shelf: Label
var _inbound: Label
var _advice: Label
## Der Rat kurz: Zeichen oder Bild der Ware und eine Zahl.
var _brief: HBoxContainer
var _sign: Glyph
var _picture: TextureRect
var _note: Label
var _pictures: Dictionary


func _init(game: Game, pictures: Dictionary) -> void:
	_game = game
	_pictures = pictures
	add_theme_constant_override("separation", 26)
	_income = _field(&"muenze", "Verdienst je Minute", 96)
	Ui.tint(_income, Ui.MONEY)
	_shelf = _field(&"fach", "Belegte Lagerplätze", 62)
	_inbound = _field(&"abstellen", "Belegter Wareneingang", 62)
	var place := Control.new()
	place.size_flags_horizontal = SIZE_EXPAND_FILL
	place.custom_minimum_size.x = 274
	add_child(place)
	_brief = Ui.row(place, 8)
	_brief.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_brief.alignment = BoxContainer.ALIGNMENT_END
	_brief.mouse_filter = MOUSE_FILTER_STOP
	_sign = Glyph.new(&"", 24)
	_brief.add_child(_sign)
	_picture = TextureRect.new()
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_picture.custom_minimum_size = Vector2(28, 28)
	_picture.mouse_filter = MOUSE_FILTER_IGNORE
	_brief.add_child(_picture)
	_note = Ui.label(_brief, Ui.TITLE, Ui.TEXT, Ui.BOLD)
	_advice = Ui.label(place, Ui.BODY, Ui.TEXT, Ui.BOLD)
	_advice.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_advice.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_advice.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_advice.clip_text = true
	missing.focus_mode = FOCUS_NONE
	missing.custom_minimum_size = Vector2(190, 36)
	missing.size_flags_vertical = SIZE_SHRINK_CENTER
	Ui.dress(missing, false)
	missing.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	missing.tooltip_text = "Fehlendes bestellen"
	add_child(missing)
	var cart := Ui.row(missing, 7)
	cart.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	cart.alignment = BoxContainer.ALIGNMENT_CENTER
	_missing_sign = Glyph.new(&"einkaeufer", 20)
	cart.add_child(_missing_sign)
	_missing_text = Ui.label(cart, Ui.BODY, Ui.ACCENT, Ui.BOLD)
	_missing_price = Ui.label(cart, Ui.BODY, Ui.TEXT)
	_show_missing()
	_help = Button.new()
	_help.focus_mode = FOCUS_NONE
	_help.custom_minimum_size = Vector2(140, 36)
	_help.size_flags_vertical = SIZE_SHRINK_CENTER
	Ui.dress(_help, true)
	_help.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	_help.pressed.connect(help)
	add_child(_help)
	var line := Ui.row(_help, 7)
	line.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	var cap := Ui.key(line, "take_advice")
	cap.flat = Ui.INK
	_help_text = Ui.label(line, Ui.BODY, Ui.INK, Ui.BOLD)


## worded: der Rat als ganzer Satz.
func refresh(stock: Dictionary, worded := false) -> void:
	_income.text = Ui.euro(_game.report.per_minute()) + "/min"
	var shelves := Report.shelf(_game)
	var arrivals := Report.inbound(_game)
	_show_use(_shelf, shelves)
	_show_use(_inbound, arrivals)
	advice = Report.advice(_game, stock, shelves, arrivals)
	_advice.text = advice.text
	_advice.visible = worded
	# Läuft alles, gibt es nichts zu sagen.
	_brief.visible = not worded and advice.action != &""
	_brief.tooltip_text = advice.text
	var good: StringName = advice.get("good", &"")
	_sign.visible = good == &""
	_sign.id = advice.get("sign", &"")
	_picture.visible = good != &""
	_picture.texture = _pictures.get(good)
	_note.text = advice.get("note", "")
	var tint := Ui.ACCENT if advice.urgent else Ui.TEXT
	Ui.tint(_advice, tint)
	Ui.tint(_note, tint)
	_sign.color = tint
	if advice.action == &"order" and basket.want > 0:
		var now: int = basket.goods.size()
		_picture.visible = false
		_sign.visible = true
		_sign.id = &"einkaeufer"
		_note.text = "%s  %s" % [str(now) if now == basket.want else tr("%d von %d") % [now, basket.want], Ui.euro(basket.price)]
		_sign.tooltip_text = missing.tooltip_text
	_show_missing()
	_help_text.text = advice.button
	# Behält seinen Platz, damit nichts wandert.
	_help.modulate.a = 1.0 if advice.action != &"" else 0.0
	_help.mouse_filter = MOUSE_FILTER_STOP if advice.action != &"" else MOUSE_FILTER_IGNORE
	_game.marks.point(advice)


## Steht dasselbe schon neben F, reicht das einmal.
func _show_missing() -> void:
	var now: int = basket.goods.size()
	var all: int = basket.want
	var needed: bool = all > 0 and advice.get("action", &"") != &"order"
	missing.modulate.a = 1.0 if needed else 0.0
	missing.disabled = now == 0
	missing.mouse_filter = MOUSE_FILTER_STOP if needed else MOUSE_FILTER_IGNORE
	_missing_text.text = str(all) if now == all else tr("%d von %d") % [now, all]
	_missing_price.text = Ui.euro(basket.price)
	Ui.tint(_missing_price, Ui.TEXT if now == all else Ui.BAD)


## Löst, was unter "Lage" steht, oder zeigt, wo es klemmt.
func help() -> void:
	if advice.get("action", &"") != &"":
		helped.emit(advice)


## Ab so viel Belegung wird die Zahl gelb und rot.
const TIGHT := 0.7
const FULL := 0.9


func _show_use(label: Label, use: Vector2i) -> void:
	label.text = "%d / %d" % [use.x, use.y]
	var share := float(use.x) / maxi(use.y, 1)
	var color := Ui.BAD if share > FULL else Ui.ACCENT if share > TIGHT else Ui.TEXT
	Ui.tint(label, color)
	# Dasselbe noch einmal als Form am Zeichen: umrandet heißt eng, gefüllt heißt voll.
	var seat: PanelContainer = label.get_parent().get_child(0)
	if seat.get_meta(&"color", Color.TRANSPARENT) != color:
		seat.set_meta(&"color", color)
		seat.add_theme_stylebox_override("panel", Ui.flag(color))
		(seat.get_child(0) as Glyph).color = Ui.INK if color == Ui.BAD else color


func _field(sign: StringName, title: String, width: float) -> Label:
	var line := Ui.row(self, 10)
	line.mouse_filter = MOUSE_FILTER_STOP
	line.tooltip_text = title
	var seat := Ui.panel(line, Ui.box(Color.TRANSPARENT, 5))
	seat.size_flags_vertical = SIZE_SHRINK_CENTER
	seat.mouse_filter = MOUSE_FILTER_IGNORE
	seat.add_child(Glyph.new(sign, 22))
	var value := Ui.label(line, Ui.BODY, Ui.TEXT, Ui.BOLD)
	value.custom_minimum_size.x = width
	return value
