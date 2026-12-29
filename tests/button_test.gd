extends TestCase
## Jeder Knopf: Zeiger darüber, gedrückt und gewählt sehen anders aus, die Schrift bleibt lesbar, und nichts rückt.

const STATES := {"normal": "font_color", "hover": "font_hover_color", "pressed": "font_pressed_color"}
## Darunter liest man es im kurzen Augenblick des Drückens nicht mehr.
const READABLE := 3.0

var _game: Game


func test_buttons_show_every_state_and_never_move() -> void:
	_game = add_scene("res://scenes/main.tscn")
	(_game.get_node("Player") as Player).capture_mouse = false
	for i in 5:
		await get_tree().process_frame
	var hud: Hud = _game.get_node("Hud")
	hud._pause.open()
	hud._pause.controls.open()
	var seen := 0
	for button: Button in hud.find_children("*", "Button", true, false):
		if button.mouse_filter == Control.MOUSE_FILTER_IGNORE:
			continue
		seen += 1
		_check_states(button)
	hud._pause.close()
	var title := TitleMenu.new(_game, true)
	add_child(title)
	for button: Button in title._buttons[0] + title._buttons[1] + title._languages:
		seen += 1
		_check_states(button)
	title.free()
	check(seen > 30, "Nur %d Knöpfe gefunden" % seen)


func _check_states(button: Button) -> void:
	var name := "%s „%s“" % [button.get_parent().get_class(), button.text]
	var boxes := {}
	for state: String in STATES:
		boxes[state] = button.get_theme_stylebox(state) as StyleBoxFlat
		var box: StyleBoxFlat = boxes[state]
		var normal: StyleBoxFlat = boxes["normal"]
		for sides: Array in [[SIDE_LEFT, SIDE_RIGHT], [SIDE_TOP, SIDE_BOTTOM]]:
			check(is_equal_approx(box.get_margin(sides[0]) - box.get_margin(sides[1]), normal.get_margin(sides[0]) - normal.get_margin(sides[1])),
					"%s rückt bei %s" % [name, state])
		if button.text:
			var ground := Ui.SOLID.blend(box.bg_color)
			var ink := ground.blend(button.get_theme_color(STATES[state]))
			check(_contrast(ground, ink) >= READABLE, "%s bei %s kaum lesbar: %.1f" % [name, state, _contrast(ground, ink)])
	check(_differ(boxes.normal, boxes.hover), "%s zeigt den Zeiger nicht" % name)
	check(_differ(boxes.normal, boxes.pressed) and _differ(boxes.hover, boxes.pressed), "%s zeigt den Druck nicht" % name)
	check(button.disabled or button.mouse_default_cursor_shape == Control.CURSOR_POINTING_HAND, "%s ohne Hand" % name)


func _differ(one: StyleBoxFlat, other: StyleBoxFlat) -> bool:
	return one.bg_color != other.bg_color or one.border_color != other.border_color


func _contrast(one: Color, other: Color) -> float:
	var a := one.srgb_to_linear().get_luminance()
	var b := other.srgb_to_linear().get_luminance()
	return (maxf(a, b) + 0.05) / (minf(a, b) + 0.05)
