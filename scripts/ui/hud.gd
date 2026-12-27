class_name Hud
extends CanvasLayer
## Anzeige: Geld, Aufträge, Hinweise, Fahrzeugwerte und die Werkzeugleiste der Planung.

const PANEL := Color(0.07, 0.085, 0.11, 0.86)
const ACCENT := Color(0.98, 0.7, 0.1)

var _money: Label
var _shown_money := 0.0
var _orders: RichTextLabel
var _orders_shown := []
var _pictures := {}
var _prompt: PanelContainer
var _prompt_key: Label
var _prompt_text: Label
var _toast: Label
var _toast_time := 0.0
var _gauge: Gauge
var _help: PanelContainer
var _help_rows: GridContainer
var _help_shown := []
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

	for good: StringName in Goods.CATALOG:
		var crate := MeshInstance3D.new()
		crate.mesh = Goods.crate_mesh(good)
		_pictures[good] = _picture([crate], Vector3(0.7, 1.1, 0.9))
	_money = _label(_panel(root, Control.PRESET_TOP_LEFT, Rect2(16, 16, 200, 48)), 24)
	_orders = RichTextLabel.new()
	_orders.bbcode_enabled = true
	_orders.scroll_active = false
	_orders.fit_content = true
	_orders.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel(root, Control.PRESET_TOP_RIGHT, Rect2(-296, 16, 280, 48)).add_child(_orders)

	var middle := CenterContainer.new()
	middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(middle)
	_anchor(middle, Control.PRESET_CENTER_BOTTOM, Rect2(-400, -60, 800, 44))
	_prompt = PanelContainer.new()
	_prompt.add_theme_stylebox_override("panel", style(PANEL, 7))
	_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	middle.add_child(_prompt)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 10)
	_prompt.add_child(line)
	_prompt_key = _key(line, "E", 17)
	_prompt_text = _label(line, 18)

	_toast = _label(root, 21, HORIZONTAL_ALIGNMENT_CENTER)
	_toast.add_theme_color_override("font_color", ACCENT)
	_toast.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_toast.add_theme_constant_override("outline_size", 7)
	_anchor(_toast, Control.PRESET_CENTER_TOP, Rect2(-340, 22, 680, 32))
	_gauge = Gauge.new()
	_gauge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_gauge)
	_anchor(_gauge, Control.PRESET_BOTTOM_RIGHT, Rect2(-256, -164, 240, 148))
	_help = _panel(root, Control.PRESET_BOTTOM_LEFT, Rect2(16, -56, 40, 40))
	_help.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_help.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_help_rows = GridContainer.new()
	_help_rows.columns = 2
	_help_rows.add_theme_constant_override("h_separation", 10)
	_help_rows.add_theme_constant_override("v_separation", 4)
	_help.add_child(_help_rows)
	_crosshair = ColorRect.new()
	_crosshair.color = Color(1, 1, 1, 0.75)
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_crosshair)
	_anchor(_crosshair, Control.PRESET_CENTER, Rect2(-2, -2, 4, 4))
	_build_plan(root)
	_game.message.connect(show_message)
	_shown_money = _game.money


func show_message(text: String) -> void:
	_toast.text = text
	_toast_time = 4.0


func _process(delta: float) -> void:
	var player := _game.player
	var planning := player.rig.is_plan()
	# Der Kontostand zählt sichtbar hoch oder herunter und färbt sich so lange.
	var gap := _game.money - _shown_money
	_shown_money = move_toward(_shown_money, _game.money, maxf(absf(gap) * 6.0, 40.0) * delta)
	_money.text = "%s €" % _thousands(roundi(_shown_money))
	_money.modulate = Color.WHITE if absf(gap) < 1.0 else (Color(0.55, 1.0, 0.6) if gap > 0.0 else Color(1.0, 0.7, 0.6))
	_toast_time -= delta
	_toast.modulate.a = clampf(_toast_time, 0.0, 1.0)
	_show_prompt("" if planning else player.prompt())
	_plan.visible = planning or _game.warm_up
	_crosshair.visible = not planning and player.vehicle == null and player.rig.zoom < CameraRig.THIRD_FAR + 0.02
	_show_orders()
	var shown: Vehicle = null if planning else player.vehicle
	if _game.warm_up:
		shown = get_tree().get_nodes_in_group("vehicles").filter(func(v: Vehicle) -> bool: return v.fork_max > 1.0).front()
	_gauge.show_vehicle(shown)
	_help.visible = not planning
	_show_help(_help_lines(player.vehicle))
	if planning or _game.warm_up:
		var stock := _game.stock()
		for good: StringName in _goods:
			(_goods[good] as Button).text = "%s · %d da\n20 Kisten: %d €" % [
				Goods.title(good), stock.get(good, 0), _game.delivery_price(good)]
		var planner: Planner = _game.get_node("Planner")
		for item: StringName in _tools:
			(_tools[item] as Button).set_pressed_no_signal(planner.tool == item)


func _show_orders() -> void:
	var now := []
	for order in _game.orders:
		now.append([order.number, order.lane, _game.reward_for(order, true), order.lines.duplicate()])
	if now == _orders_shown and _orders.get_parsed_text() != "":
		return
	_orders_shown = now
	_orders.clear()
	_orders.append_text("[b]Aufträge[/b]")
	for order in _game.orders:
		_orders.append_text("\n[color=#fab31a]#%d  →  WA %d[/color]   %d €\n" % [order.number, order.lane + 1, _game.reward_for(order, true)])
		_orders.push_table(2)
		for good: StringName in order.lines:
			_orders.push_cell()
			_orders.push_font_size(14)
			_orders.add_image(_pictures[good], 26, 26, Color.WHITE, INLINE_ALIGNMENT_CENTER)
			_orders.add_text(" %d× %s  " % [order.lines[good], Goods.title(good)])
			_orders.pop()
			_orders.pop()
		_orders.pop()
	if _game.orders.is_empty():
		_orders.append_text("\nAlles verladen.")


## Bild der echten Modelle für Knöpfe und Listen, einmal gerendert.
func _picture(parts: Array[MeshInstance3D], from := Vector3(0.7, 1.0, 0.9)) -> Texture2D:
	var studio := SubViewport.new()
	studio.size = Vector2i(128, 128)
	studio.own_world_3d = true
	studio.transparent_bg = true
	studio.msaa_3d = Viewport.MSAA_4X
	studio.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(studio)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-60, 30, 0)
	light.light_energy = 1.6
	studio.add_child(light)
	var air := Environment.new()
	air.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.ambient_light_color = Color.WHITE
	air.ambient_light_energy = 0.7
	var camera := Camera3D.new()
	camera.environment = air
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	studio.add_child(camera)
	# Die Kamera rückt so, dass das Modell das Bild gerade füllt.
	var view := Basis.looking_at(-from)
	var frame := AABB()
	for part in parts:
		studio.add_child(part)
		var box := Transform3D(view.inverse(), Vector3.ZERO) * part.transform * part.get_aabb()
		frame = box if part == parts[0] else frame.merge(box)
	camera.size = maxf(frame.size.x, frame.size.y) * 1.04
	camera.transform = Transform3D(view, view * (frame.get_center() + Vector3.BACK * (frame.size.z / 2 + 1.0)))
	return studio.get_texture()


## Regal mit kräftigen Balken: Die echten wären auf dem Knopf dünner als ein Bildpunkt.
func _rack_model(posts: Color, beams: Color) -> Array[MeshInstance3D]:
	var post := Geo.material(posts, 0.6)
	var beam := Geo.material(beams, 0.6)
	var geo := Geo.new()
	for x: float in [-1.4, 1.4]:
		for z: float in [-0.6, 0.6]:
			geo.box(post, Vector3(0.24, 3.4, 0.24), Vector3(x, 1.7, z))
		for y: float in [0.5, 1.7, 2.9]:
			geo.box(post, Vector3(0.12, 0.12, 1.2), Vector3(x, y, 0))
	for y: float in [1.1, 2.4]:
		for z: float in [-0.6, 0.6]:
			geo.box(beam, Vector3(2.8, 0.24, 0.16), Vector3(0, y, z))
		geo.box(Geo.material(Color(0.6, 0.45, 0.28), 0.9), Vector3(2.6, 0.08, 1.1), Vector3(0, y + 0.12, 0))
	var part := MeshInstance3D.new()
	part.mesh = geo.mesh()
	return [part]


## Kleine Halle, an die ein neues Stück angebaut wird.
func _hall_model() -> Array[MeshInstance3D]:
	var wall := Geo.material(Color(0.85, 0.86, 0.87), 0.7)
	var stripe := Geo.material(Color(0.02, 0.07, 0.4), 0.6)
	var added := Geo.material(ACCENT, 0.6)
	var geo := Geo.new()
	geo.box(Geo.material(Color(0.45, 0.45, 0.45), 0.9), Vector3(4.8, 0.1, 3.0), Vector3(0, 0, -0.5))
	geo.box(added, Vector3(4.8, 0.1, 1.5), Vector3(0, 0, 1.85))
	for mat: Material in [wall, added]:
		var length := 3.0 if mat == wall else 1.5
		var middle := -0.5 if mat == wall else 1.85
		for side: float in [-1.0, 1.0]:
			geo.box(mat, Vector3(0.15, 1.3, length), Vector3(side * 2.4, 0.65, middle))
	geo.box(wall, Vector3(4.95, 1.3, 0.15), Vector3(0, 0.65, -2.0))
	geo.box(stripe, Vector3(4.6, 0.25, 0.02), Vector3(0, 0.45, -1.9))
	var part := MeshInstance3D.new()
	part.mesh = geo.mesh()
	return [part]


func _set_picture(button: Button, picture: Texture2D) -> void:
	button.icon = picture
	button.expand_icon = true
	button.add_theme_constant_override("icon_max_width", 44)


func _show_prompt(text: String) -> void:
	_prompt.visible = text != ""
	var parts := text.split("  ", false, 1)
	if parts.size() == 2:
		_prompt_key.text = parts[0]
		_prompt_text.text = parts[1].strip_edges()


## [Tasten, was sie tun]
func _help_lines(vehicle: Vehicle) -> Array:
	var lines := []
	if vehicle == null:
		lines = [["WASD", "Gehen"], ["E", "Benutzen"]]
	else:
		lines = [["WASD", "Fahren"], ["Leertaste", "Bremse"]]
		if vehicle.has_fork:
			lines.append(["R  F", "Gabel heben / senken"])
		if vehicle.fork_max > 1.0:
			lines.append(["1  2  3", "Gabel auf Regalebene"])
		lines.append(["E", "Absteigen"])
	lines.append_array([["V", "Ich / dritte Person"], ["Tab", "Planung von oben"], ["Mausrad", "Zoom"], ["F3", "Grafik"]])
	return lines


func _show_help(lines: Array) -> void:
	if lines == _help_shown:
		return
	_help_shown = lines
	for child in _help_rows.get_children():
		_help_rows.remove_child(child)
		child.queue_free()
	for entry: Array in lines:
		var holder := HBoxContainer.new()
		holder.alignment = BoxContainer.ALIGNMENT_END
		_help_rows.add_child(holder)
		for key: String in (entry[0] as String).split("  "):
			_key(holder, key, 12)
		_label(_help_rows, 13).text = entry[1]
	_help.reset_size()


## Tastenkappe
func _key(parent: Control, text: String, size: int) -> Label:
	var label := _label(parent, size, HORIZONTAL_ALIGNMENT_CENTER)
	label.text = text
	label.custom_minimum_size.x = size * 1.7
	label.add_theme_color_override("font_color", Color(0.1, 0.11, 0.13))
	var cap := style(Color(0.93, 0.93, 0.9), 0)
	cap.set_corner_radius_all(4)
	cap.content_margin_left = 5
	cap.content_margin_right = 5
	cap.border_width_bottom = 2
	cap.border_color = Color(0.6, 0.6, 0.58)
	label.add_theme_stylebox_override("normal", cap)
	return label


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
		_set_picture(_tools[item], _picture(
				_rack_model(Color(0.08, 0.22, 0.85), Color(1.0, 0.35, 0.05)) if item == &"regal" else planner.model(item), Vector3(0.9, 0.5, -0.8)))
	_tools[&"abriss"] = _button(row, "Regal abreißen\nhalber Preis zurück", planner.select.bind(&"abriss"), true)
	_set_picture(_tools[&"abriss"], _picture(_rack_model(Color(0.9, 0.1, 0.06), Color(0.9, 0.1, 0.06)), Vector3(0.9, 0.5, -0.8)))
	_set_picture(_button(row, "Halle +10 m\n%s €" % _thousands(Game.EXTENSION_PRICE), _game.extend_hall),
			_picture(_hall_model(), Vector3(0.5, 0.9, 0.9)))
	var order_row := HBoxContainer.new()
	order_row.add_theme_constant_override("separation", 8)
	rows.add_child(order_row)
	var caption := _label(order_row, 16)
	caption.text = "Ware bestellen"
	caption.custom_minimum_size.x = 232
	for good: StringName in Goods.CATALOG:
		var button := _button(order_row, "", _game.order_goods.bind(good))
		_set_picture(button, _pictures[good])
		_goods[good] = button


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
		button.add_theme_stylebox_override(state, style(states[state], 5))
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _panel(parent: Control, preset: Control.LayoutPreset, rect: Rect2) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", style(PANEL, 10))
	parent.add_child(panel)
	_anchor(panel, preset, rect)
	return panel


static func style(color: Color, margin: float) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(7)
	box.set_content_margin_all(margin)
	return box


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
