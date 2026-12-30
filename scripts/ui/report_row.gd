class_name ReportRow
extends HBoxContainer
## Eine Zeile über der Werkzeugleiste: Verdienst, Platz und was als Nächstes hilft.
## Alles steht als Zeichen mit Zahl da; was es heißt, sagen die Maus und F1.
## Alle Felder haben feste Breiten, damit nichts wandert.

## Der Knopf neben der Lage wurde gedrückt.
signal helped(advice: Dictionary)

var chain := FlowChain.new()

var advice := {}
## „Fehlendes bestellen“: Zeichen, wie viele Paletten, was es kostet. Reicht es nicht für alle, steht da, für wie viele.
var missing := Button.new()
## Siehe Supply.basket().
var basket := {"goods": [], "price": 0, "want": 0}
## Was fehlt: Ware -> Paletten. Steht als Bild mit Zahl neben dem Knopf, bei nur einer Sorte mit Namen.
var lacking := {}
## So viele Sorten zeigt die Zeile, der Rest ist eine Zahl.
const KINDS := 3
var _kinds: Array[TextureRect] = []
var _counts: Array[Label] = []
var _missing_text: Label
var _missing_price: Label
var _missing_sign: Glyph
var _help: Button
var _help_text: Label
var _game: Game
var _income: Label
var _advice: Label
var _place: Control
## Der Rat kurz: Zeichen oder Bild der Ware und eine Zahl.
var _brief: HBoxContainer
var _sign: Glyph
var _picture: TextureRect
var _note: Label
var _pictures: Dictionary
## Zeichen und Wort, wenn nicht alles Fehlende bestellt werden kann, siehe Supply.basket().
const CAPS := {&"platz": [&"fach", "Kein Platz"], &"geld": [&"muenze", "Zu wenig Geld"]}
var _cap_sign: Glyph
var _cap: Label
var _missing_cap: Glyph
var _help_price: Label


func _init(game: Game, pictures: Dictionary) -> void:
	_game = game
	_pictures = pictures
	add_theme_constant_override("separation", 26)
	_income = _field(&"muenze", "Verdienst je Minute", 96)
	Ui.tint(_income, Ui.MONEY)
	add_child(chain)
	var place := Control.new()
	place.size_flags_horizontal = SIZE_EXPAND_FILL
	_place = place
	add_child(place)
	_brief = Ui.row(place, 8)
	_brief.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_brief.alignment = BoxContainer.ALIGNMENT_END
	_brief.mouse_filter = MOUSE_FILTER_STOP
	_sign = Glyph.new(&"", 24)
	_brief.add_child(_sign)
	_picture = TextureRect.new()
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_picture.custom_minimum_size = Vector2(28, 28)
	_picture.mouse_filter = MOUSE_FILTER_IGNORE
	_brief.add_child(_picture)
	_cap_sign = Glyph.new(&"fach", 22, Ui.BAD)
	_brief.add_child(_cap_sign)
	_cap = Ui.label(_brief, Ui.BODY, Ui.BAD, Ui.BOLD)
	for i in KINDS:
		var picture: TextureRect = _picture.duplicate()
		_brief.add_child(picture)
		_kinds.append(picture)
		_counts.append(Ui.label(_brief, Ui.TITLE, Ui.ACCENT, Ui.BOLD))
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
	_missing_cap = Glyph.new(&"fach", 18, Ui.BAD)
	cart.add_child(_missing_cap)
	_show_missing()
	_help = Button.new()
	_help.focus_mode = FOCUS_NONE
	# Breit genug für „Bestellen“ samt Preis, damit der Knopf nie wandert.
	_help.custom_minimum_size = Vector2(210, 36)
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
	_help_price = Ui.label(line, Ui.BODY, Ui.INK)


func _notification(what: int) -> void:
	# Beträge sind fertig gesetzt und übersetzen sich nicht von selbst.
	if what == NOTIFICATION_TRANSLATION_CHANGED and _note and advice:
		refresh(_game.stock(), _advice.visible)


## worded: der Rat als ganzer Satz.
func refresh(stock: Dictionary, worded := false) -> void:
	_income.text = Ui.euro(_game.report.per_minute()) + "/min"
	var shelves := Report.shelf(_game)
	var arrivals := Report.inbound(_game)
	chain.refresh(FlowChain.look(_game))
	advice = Report.advice(_game, stock, shelves, arrivals)
	_advice.text = advice.text
	# Der Satz braucht die Breite der Kette. Gibt es nichts zu raten, bleibt sie stehen.
	worded = worded and advice.action != &""
	_advice.visible = worded
	chain.visible = not worded
	_place.custom_minimum_size.x = 340 if worded else 80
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
	var orders: bool = advice.action == &"order" and basket.want > 0
	if orders:
		_picture.visible = false
		_sign.visible = false
		# Der Preis steht auf dem Knopf.
		_note.text = ""
	_note.visible = _note.text != ""
	_cap.visible = orders and basket.cap != &""
	_cap_sign.visible = _cap.visible
	if _cap.visible:
		_cap_sign.id = CAPS[basket.cap][0]
		_cap.text = cap_text(basket)
	_show_kinds(orders)
	_help_price.visible = orders and basket.price > 0
	_help_price.text = Ui.euro(basket.price) if _help_price.visible else ""
	_show_missing()
	_help_text.text = advice.button
	# Behält seinen Platz, damit nichts wandert.
	_help.modulate.a = 1.0 if advice.action != &"" else 0.0
	_help.mouse_filter = MOUSE_FILTER_STOP if advice.action != &"" else MOUSE_FILTER_IGNORE
	_game.marks.point(advice)


## Was trotzdem geht, wenn Platz oder Geld nicht für alles reicht.
static func cap_text(from: Dictionary) -> String:
	var now: int = from.goods.size()
	if now == 0:
		return TranslationServer.translate(CAPS[from.cap][1])
	return TranslationServer.translate("Platz für %d" if from.cap == &"platz" else "Geld für %d") % now


## Was der Knopf bestellt: Bild und Paletten; geht gerade gar nichts, was fehlt. Ein Name steht nur da, wo er hineinpasst.
func _show_kinds(shown: bool) -> void:
	var goods := lacking.keys()
	var amounts := lacking
	if basket.goods:
		amounts = {}
		for good: StringName in basket.goods:
			amounts[good] = amounts.get(good, 0) + 1
		goods = amounts.keys()
	var most := KINDS if goods.size() <= KINDS else KINDS - 1
	for i in KINDS:
		var there: bool = shown and i < mini(goods.size(), most)
		_kinds[i].visible = there
		_counts[i].visible = there or shown and i == most and goods.size() > most
		if there:
			_kinds[i].texture = _pictures.get(goods[i])
			_counts[i].text = str(amounts[goods[i]])
		elif _counts[i].visible:
			_counts[i].text = "+%d" % (goods.size() - most)
	if shown and goods.size() == 1:
		var bare := _counts[0].text
		_counts[0].text = "%s  %s" % [Goods.title(goods[0]), bare]
		if _brief.get_combined_minimum_size().x > _place.size.x:
			_counts[0].text = bare
	# Wird es eng, bleibt vom Grund das Zeichen. Dann lieber eine Ware weniger als eine halbe; auf den Kacheln darunter stehen sie ohnehin.
	if _place.size.x > 1.0 and _brief.get_combined_minimum_size().x > _place.size.x:
		_cap.hide()
	for i in range(KINDS - 1, 0, -1):
		if _place.size.x > 1.0 and _counts[i].visible and _brief.get_combined_minimum_size().x > _place.size.x:
			_kinds[i].hide()
			_counts[i].hide()
	if shown:
		_brief.tooltip_text = ", ".join(goods.map(func(good: StringName) -> String: return "%s %d" % [Goods.title(good), amounts[good]]))


## Steht dasselbe schon neben F, reicht das einmal.
func _show_missing() -> void:
	var now: int = basket.goods.size()
	var all: int = basket.want
	var needed: bool = all > 0 and advice.get("action", &"") != &"order"
	missing.visible = needed
	missing.disabled = now == 0
	missing.mouse_filter = MOUSE_FILTER_STOP if needed else MOUSE_FILTER_IGNORE
	_missing_text.text = str(now if now > 0 else all)
	_missing_cap.visible = basket.get("cap", &"") != &""
	if _missing_cap.visible:
		_missing_cap.id = CAPS[basket.cap][0]
		_missing_cap.tooltip_text = CAPS[basket.cap][1]
	_missing_price.text = Ui.euro(basket.price)
	Ui.tint(_missing_price, Ui.TEXT if now == all else Ui.BAD)


## Löst, was unter "Lage" steht, oder zeigt, wo es klemmt.
func help() -> void:
	if advice.get("action", &"") != &"":
		helped.emit(advice)


## Ab so viel Belegung gilt eine Station als knapp.
const TIGHT := 0.7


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
