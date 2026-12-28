class_name StepRow
extends HBoxContainer
## Ein Ablauf als Reihe von Zeichen: Geschafftes ist grün, der laufende Schritt leuchtet, der Rest wartet blass.
## Der Balken hinter einem Zeichen füllt sich mit seinem Schritt.

const SIDE := 32.0

var glyphs: Array[Glyph] = []
var _bars: Array[Meter] = []


func _init(signs: Array[StringName]) -> void:
	add_theme_constant_override("separation", 6)
	mouse_filter = MOUSE_FILTER_IGNORE
	for id in signs:
		if not glyphs.is_empty():
			_bars.append(Meter.new(4, Ui.MONEY))
			add_child(_bars[-1])
		glyphs.append(Glyph.new(id, SIDE, Ui.FAINT))
		add_child(glyphs[-1])


## step: der laufende Schritt, part: wie viel davon geschafft ist.
func show_step(step: int, part: float) -> void:
	for i in glyphs.size():
		var color := Ui.MONEY if i < step else Ui.ACCENT if i == step else Ui.FAINT
		if glyphs[i].color != color:
			glyphs[i].color = color
	for i in _bars.size():
		_bars[i].show_value(1.0 if i < step else part if i == step else 0.0)
