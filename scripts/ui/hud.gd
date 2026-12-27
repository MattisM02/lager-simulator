class_name Hud
extends CanvasLayer
## Anzeige: Geld, Aufträge, Hinweise, Fahrzeugwerte und die Werkzeugleiste der Planung.

const PANEL := Color(0.07, 0.085, 0.11, 0.86)
const ACCENT := Color(0.98, 0.7, 0.1)

var _money: Label
var _orders: RichTextLabel
var _prompt: Label
var _toast: Label
var _toast_time := 0.0
var _gauge: Label
var _help: Label
var _plan: Control
var _goods := {}
var _tools := {}
var _crosshair: ColorRect

@onready var _game: Game = get_parent()


func _ready() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_money = _label(_panel(root, Control.PRESET_TOP_LEFT, Rect2(16, 16, 250, 48)), 24)
	_orders = RichTextLabel.new()
	_orders.bbcode_enabled = true
	_orders.scroll_active = false
	_orders.fit_content = true
	_orders.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel(root, Control.PRESET_TOP_RIGHT, Rect2(-296, 16, 280, 48)).add_child(_orders)

	_prompt = _label(root, 20, HORIZONTAL_ALIGNMENT_CENTER)
	_anchor(_prompt, Control.PRESET_CENTER_BOTTOM, Rect2(-400, -128, 800, 32))
	_toast = _label(root, 21, HORIZONTAL_ALIGNMENT_CENTER)
	_toast.add_theme_color_override("font_color", ACCENT)
	_anchor(_toast, Control.PRESET_CENTER_TOP, Rect2(-340, 22, 680, 32))
	for label: Label in [_prompt, _toast]:
		label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
		label.add_theme_constant_override("outline_size", 7)
	_gauge = _label(root, 24, HORIZONTAL_ALIGNMENT_RIGHT)
	_gauge.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_gauge.add_theme_constant_override("outline_size", 7)
	_anchor(_gauge, Control.PRESET_BOTTOM_RIGHT, Rect2(-316, -96, 300, 64))
	_help = _label(root, 14)
	_help.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	_help.add_theme_constant_override("outline_size", 5)
	_help.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_anchor(_help, Control.PRESET_BOTTOM_LEFT, Rect2(16, -156, 420, 140))
	_crosshair = ColorRect.new()
	_crosshair.color = Color(1, 1, 1, 0.75)
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_crosshair)
	_anchor(_crosshair, Control.PRESET_CENTER, Rect2(-2, -2, 4, 4))
	_build_plan(root)
	_game.message.connect(show_message)


func show_message(text: String) -> void:
	_toast.text = text
	_toast_time = 4.0


func _process(delta: float) -> void:
	var player := _game.player
	var planning := player.rig.is_plan()
	_money.text = "%s €" % _thousands(_game.money)
	_toast_time -= delta
	_toast.modulate.a = clampf(_toast_time, 0.0, 1.0)
	_prompt.text = "" if planning else player.prompt()
	_plan.visible = planning
	_crosshair.visible = not planning and player.vehicle == null and player.rig.zoom < CameraRig.THIRD_FAR + 0.02
	_orders.text = _orders_text()
	_gauge.text = ""
	if player.vehicle and not planning:
		_gauge.text = "%.0f km/h" % (absf(player.vehicle.speed) * 3.6)
		if player.vehicle.fork_max > 1.0:
			_gauge.text += "\nGabel %.1f m" % player.vehicle.fork_height
	_help.text = "" if planning else _help_text(player.vehicle)
	if planning:
		var stock := _game.stock()
		for good: StringName in _goods:
			(_goods[good] as Button).text = "%s · %d da\n20 Kisten: %d €" % [
				Goods.title(good), stock.get(good, 0), Game.delivery_price(good)]
		var planner: Planner = _game.get_node("Planner")
		for item: StringName in _tools:
			(_tools[item] as Button).set_pressed_no_signal(planner.tool == item)


func _orders_text() -> String:
	var text := "[b]Aufträge[/b]"
	for order in _game.orders:
		text += "\n[color=#fab31a]#%d  →  WA %d[/color]   %d €" % [order.number, order.lane + 1, order.reward]
		var lines: PackedStringArray = []
		for good: StringName in order.lines:
			lines.append("%d× %s" % [order.lines[good], Goods.title(good)])
		text += "\n" + ", ".join(lines)
	if _game.orders.is_empty():
		text += "\nAlles verladen."
	return text


func _help_text(vehicle: Vehicle) -> String:
	var view := "V  Ich / dritte Person\nTab  Planung von oben   ·   Mausrad  Zoom   ·   F3  Grafik"
	if vehicle == null:
		return "WASD  Gehen   ·   E  Benutzen\n" + view
	var text := "WASD  Fahren   ·   Leertaste  Bremse\n"
	if vehicle.has_fork:
		text += "R / F  Gabel heben / senken\n"
	if vehicle.fork_max > 1.0:
		text += "1 2 3  Gabel auf Regalebene\n"
	return text + "E  Absteigen\n" + view


func _build_plan(root: Control) -> void:
	_plan = Control.new()
	_plan.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plan.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(_plan)
	var bar := _panel(_plan, Control.PRESET_CENTER_BOTTOM, Rect2(-610, -176, 1220, 160))
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 6)
	bar.add_child(rows)
	var hint := _label(rows, 14)
	hint.text = "WASD verschieben · Q/E drehen · R Objekt drehen · Rechtsklick abbrechen · Mausrad Zoom · Tab zurück ins Lager"
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	rows.add_child(row)
	var planner: Planner = _game.get_node("Planner")
	for item: StringName in Planner.ITEMS:
		var data: Dictionary = Planner.ITEMS[item]
		_tools[item] = _button(row, "%s\n%s €" % [data.name, _thousands(data.price)], planner.select.bind(item), true)
	_tools[&"abriss"] = _button(row, "Regal abreißen\nhalber Preis zurück", planner.select.bind(&"abriss"), true)
	_button(row, "Halle +10 m\n%s €" % _thousands(Game.EXTENSION_PRICE), _game.extend_hall)
	var order_row := HBoxContainer.new()
	order_row.add_theme_constant_override("separation", 8)
	rows.add_child(order_row)
	var caption := _label(order_row, 16)
	caption.text = "Ware bestellen"
	caption.custom_minimum_size.x = 232
	for good: StringName in Goods.CATALOG:
		_goods[good] = _button(order_row, "", _game.order_goods.bind(good))


func _button(parent: Control, text: String, action: Callable, toggles := false) -> Button:
	var button := Button.new()
	button.text = text
	button.toggle_mode = toggles
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(232, 52)
	button.clip_text = true
	button.add_theme_font_size_override("font_size", 15)
	var states := {
		"normal": Color(0.17, 0.2, 0.25), "hover": Color(0.24, 0.28, 0.34),
		"pressed": Color(0.62, 0.42, 0.04), "hover_pressed": Color(0.7, 0.48, 0.06),
	}
	for state: String in states:
		button.add_theme_stylebox_override(state, _style(states[state], 5))
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _panel(parent: Control, preset: Control.LayoutPreset, rect: Rect2) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _style(PANEL, 10))
	parent.add_child(panel)
	_anchor(panel, preset, rect)
	return panel


func _style(color: Color, margin: float) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(7)
	style.set_content_margin_all(margin)
	return style


func _anchor(control: Control, preset: Control.LayoutPreset, rect: Rect2) -> void:
	control.set_anchors_preset(preset)
	control.offset_left = rect.position.x
	control.offset_top = rect.position.y
	control.offset_right = rect.end.x
	control.offset_bottom = rect.end.y


func _label(parent: Control, size: int, alignment := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", size)
	label.horizontal_alignment = alignment
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label


static func _thousands(value: int) -> String:
	var text := str(value)
	for at in range(text.length() - 3, 0, -3):
		text = text.insert(at, ".")
	return text
