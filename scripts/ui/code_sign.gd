class_name CodeSign
extends HBoxContainer
## Der Code einer Runde in zwei Dreiergruppen. Ein Klick oder Strg+C kopiert ihn, daneben erscheint kurz ein Haken.

const SHOWN := 1.4

## Wohin kopiert wird. Tests setzen hier etwas Eigenes ein.
static var copy := func(code: String) -> void: DisplayServer.clipboard_set(code)

var code := "":
	set(to):
		code = to
		_label.text = TogetherMenu.grouped(to)
var text: String:
	get:
		return _label.text

var _label: Label
var _tick := Glyph.new(&"haken", 22, Ui.MONEY)
var _left := 0.0


func _init(size_of_text: int) -> void:
	alignment = ALIGNMENT_CENTER
	add_theme_constant_override("separation", 8)
	mouse_filter = MOUSE_FILTER_STOP
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	size_flags_horizontal = SIZE_SHRINK_CENTER
	# Links so viel Platz wie rechts der Haken: Der Code bleibt in der Mitte.
	var even := Control.new()
	even.custom_minimum_size.x = 22
	even.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(even)
	_label = Ui.label(self, size_of_text, Ui.ACCENT, Ui.BOLD)
	_label.mouse_filter = MOUSE_FILTER_IGNORE
	_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	add_child(_tick)
	_tick.modulate.a = 0.0


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		take()
		accept_event()


func _input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed("ui_copy"):
		take()
		get_viewport().set_input_as_handled()


func take() -> void:
	copy.call(code)
	_left = SHOWN


func _process(delta: float) -> void:
	_left = maxf(_left - delta, 0.0)
	_tick.modulate.a = minf(_left * 4.0, 1.0)
