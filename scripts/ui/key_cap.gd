class_name KeyCap
extends Control
## Tastenkappe neben einem Hinweis. Zeigt immer die Taste, die gerade gilt; das Zeichen sitzt mittig auf der Fläche über dem Fuß.

const FOOT := 3
const SIDE := 5

## Aktion oder Vorgabetaste, für die sie steht.
var key := "":
	set(value):
		key = value
		rename()
var text := "":
	set(value):
		if value == text:
			return
		text = value
		_measure()
## Für die Taste, die gerade etwas tut.
var strong := false:
	set(value):
		if value == strong:
			return
		strong = value
		queue_redraw()
var _letters: int


func _init(what: String, letters := Ui.SMALL, bright := false) -> void:
	_letters = letters
	strong = bright
	size_flags_vertical = SIZE_SHRINK_CENTER
	mouse_filter = MOUSE_FILTER_IGNORE
	add_to_group("keycaps")
	key = what


## Nach dem Umbelegen oder einem Wechsel zum Gamepad.
func rename() -> void:
	text = Pad.cap(key)


func _measure() -> void:
	custom_minimum_size = Vector2(maxf(roundf(_letters * 1.75), ceilf(Ui.width(text, _letters, Ui.sign_font())) + SIDE * 2), roundf(_letters * 1.2) + FOOT)
	queue_redraw()


func _draw() -> void:
	var look := Ui.box(Ui.ACCENT if strong else Color(1, 1, 1, 0.13), 5, 0, Ui.ACCENT.darkened(0.35) if strong else Color(1, 1, 1, 0.34))
	look.border_width_bottom = FOOT
	draw_style_box(look, Rect2(Vector2.ZERO, size))
	Ui.write_sign(self, text, face(), _letters, Ui.INK if strong else Ui.TEXT)


## Die Fläche, auf der das Zeichen steht.
func face() -> Rect2:
	return Rect2(0, 0, size.x, size.y - FOOT)
