class_name SearchField
extends LineEdit
## Suchfeld mit Lupe. Tippen geht immer hinein, es braucht dafür keinen Fokus: Das Fenster reicht ihm die Tasten mit type().

signal asked(text: String)

const LONGEST := 24


class Lens extends Control:
	func _init() -> void:
		custom_minimum_size = Vector2(18, 18)
		size_flags_vertical = SIZE_SHRINK_CENTER
		mouse_filter = MOUSE_FILTER_IGNORE

	func _draw() -> void:
		draw_circle(Vector2(7.5, 7.5), 5.5, Ui.MUTED, false, 2.0, true)
		draw_line(Vector2(11.5, 11.5), Vector2(16, 16), Ui.MUTED, 2.4, true)


## Baut Rahmen und Lupe dazu und hängt alles an parent.
func _init(parent: Node) -> void:
	var box := Ui.row(Ui.panel(parent, Ui.box(Ui.RAISED, 19, 0, Ui.EDGE)), 8)
	Ui.apart(box).custom_minimum_size.x = 4
	box.add_child(Lens.new())
	placeholder_text = "Suchen"
	focus_mode = FOCUS_NONE
	mouse_filter = MOUSE_FILTER_IGNORE
	caret_force_displayed = true
	caret_blink = true
	max_length = LONGEST
	custom_minimum_size = Vector2(210, 36)
	add_theme_font_size_override("font_size", Ui.BODY)
	for state: String in ["normal", "focus", "read_only"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	add_theme_color_override("font_placeholder_color", Ui.FAINT)
	box.add_child(self)


## Gibt zurück, ob die Taste zur Suche gehört.
func type(event: InputEventKey) -> bool:
	if not event.pressed:
		return false
	if event.keycode == KEY_BACKSPACE:
		if text != "":
			ask("" if event.is_command_or_control_pressed() else text.left(-1))
		return true
	# Strg allein ist ein Befehl, Strg mit Alt ist AltGr.
	if event.unicode < 32 or event.unicode == 127 or event.ctrl_pressed != event.alt_pressed or event.meta_pressed:
		return false
	if text.length() < LONGEST and not (text == "" and event.unicode == 32):
		ask(text + String.chr(event.unicode))
	return true


func ask(for_text: String) -> void:
	text = for_text
	caret_column = for_text.length()
	asked.emit(for_text)
