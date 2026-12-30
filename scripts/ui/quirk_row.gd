class_name QuirkRow
extends HBoxContainer
## Was ein Auftrag Besonderes verlangt, eine Zeile je Besonderheit: Zeichen, Stand und der Zuschlag dafür.
## Grün heißt erfüllt, blass verspielt.

const SIDE := 18.0
const LOST := 0.4

var _sign := Glyph.new(&"folge", SIDE, Ui.TEXT)
## Stapelfolge: die Waren von unten nach oben, dazwischen kleine Pfeile.
var _goods: Array[TextureRect] = []
var _text: Label
var _meter := Meter.new(5, Ui.MONEY)
## Hält den Zuschlag am rechten Rand, wenn kein Balken bis dorthin reicht.
var _space := Control.new()
var _pay: Label


func _init() -> void:
	add_theme_constant_override("separation", 6)
	mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_sign)
	for i in Balance.ORDER_KINDS.y - 1:
		var picture := TextureRect.new()
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		picture.custom_minimum_size = Vector2(SIDE, SIDE)
		picture.size_flags_vertical = SIZE_SHRINK_CENTER
		picture.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(picture)
		_goods.append(picture)
	_text = Ui.label(self, Ui.SMALL, Ui.TEXT, Ui.BOLD)
	_meter.size_flags_horizontal = SIZE_EXPAND_FILL
	_meter.size_flags_vertical = SIZE_SHRINK_CENTER
	add_child(_meter)
	_space.size_flags_horizontal = SIZE_EXPAND_FILL
	_space.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_space)
	_pay = Ui.label(self, Ui.SMALL, Ui.MONEY, Ui.BOLD)


## pallet: die Palette, an der man für diesen Auftrag gerade packt, oder null.
func show_quirk(quirk: Quirk, order: Order, pallet: Pallet, pictures: Dictionary) -> void:
	var lost := quirk.is_lost(order, pallet)
	var met := pallet != null and quirk.is_met(order, pallet)
	_sign.id = quirk.sign_id()
	var tint := Ui.MONEY if met else Ui.TEXT
	if _sign.color != tint:
		_sign.color = tint
	modulate.a = LOST if lost else 1.0
	var best := quirk.best(pallet)
	_pay.text = Ui.times(quirk.pay(pallet))
	# Gold: So viel gibt es nur, solange man besser ist als verlangt.
	Ui.tint(_pay, Ui.ACCENT if best > quirk.grade else Ui.MONEY)
	for i in _goods.size():
		_goods[i].visible = i < quirk.goods.size()
		if _goods[i].visible:
			_goods[i].texture = pictures[quirk.goods[i]]
	_meter.visible = quirk.id == &"ruhig"
	_space.visible = not _meter.visible
	_text.visible = quirk.id in [&"paar", &"fenster"]
	Ui.tint(_text, Ui.MONEY if quirk.left > 0.0 and quirk.wait <= 0.0 else Ui.MUTED)
	match quirk.id:
		&"ruhig":
			var used := clampf(pallet.strain / quirk.step(best), 0.0, 1.0) if pallet else 0.0
			_meter.color = Ui.BAD if lost else Ui.ACCENT if used > 0.75 else Ui.MONEY
			_meter.show_value(used, false)
		&"paar":
			_text.text = Order.clock(quirk.time_left()) if quirk.left > 0.0 else "#%d" % quirk.twin
		&"fenster":
			_text.text = Order.clock(quirk.wait if quirk.wait > 0.0 else quirk.time_left())
