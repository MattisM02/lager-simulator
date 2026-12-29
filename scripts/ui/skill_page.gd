class_name SkillPage
extends VBoxContainer
## Der Baum der Ausbauten im Laden: oben Suche und Bereiche, unten der ausgewählte Ausbau oder der Umzug.
## Tippen geht immer in die Suche, sie braucht dafür keinen Fokus.

signal wanted(id: StringName)
signal held(id: StringName)
signal released
## Der Spieler hat etwas ausgewählt, nicht der Baum von selbst.
signal picked

const PARTNERS := {&"auftraege": "Kunden", &"personal": "Personal", &"schulung": "Schulung"}
const LONGEST := 24

var tree: SkillTree
var field: LineEdit
var _areas := {}
var _nodes := {}
var _progress: Progress
var _earning := 0.0
var _best := &""
var _tile: PanelContainer
var _icon: Glyph
var _title: Label
var _area: Label
var _effect: Label
var _before: HBoxContainer
var _needs := []
var _price: Button
var _worth: Label
var _detail: PanelContainer
var _cap: Control
var _star: Button
## Der Umzug liegt auf demselben Platz wie die Einzelheiten.
var move := MoveCard.new()


class Lens extends Control:
	func _init() -> void:
		custom_minimum_size = Vector2(18, 18)
		size_flags_vertical = SIZE_SHRINK_CENTER
		mouse_filter = MOUSE_FILTER_IGNORE

	func _draw() -> void:
		draw_circle(Vector2(7.5, 7.5), 5.5, Ui.MUTED, false, 2.0, true)
		draw_line(Vector2(11.5, 11.5), Vector2(16, 16), Ui.MUTED, 2.4, true)


## Rundes Zeichen eines Bereichs.
class Chip extends Button:
	func _init(sign_id: StringName, color: Color) -> void:
		focus_mode = FOCUS_NONE
		custom_minimum_size = Vector2(38, 38)
		mouse_default_cursor_shape = CURSOR_POINTING_HAND
		var strength := {"normal": 0.12, "hover": 0.26, "pressed": 0.4}
		for state: String in strength:
			add_theme_stylebox_override(state, Ui.box(Color(color, strength[state]), 19, 0, Color(color, 0.5)))
		if sign_id == &"":
			draw.connect(func() -> void:
				for i in 4:
					draw_circle(size / 2 + Vector2(-5 + 10 * (i % 2), -5 + 10 * (i / 2)), 3.4, color, true, -1.0, true))
			return
		var mark := Glyph.new(sign_id, 22, color)
		mark.position = Vector2(8, 8)
		mark.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(mark)


func _init(areas: Dictionary, nodes: Dictionary) -> void:
	_areas = areas
	_nodes = nodes
	add_theme_constant_override("separation", 10)
	var top := Ui.row(self, 6)
	var box := Ui.row(Ui.panel(top, Ui.box(Ui.RAISED, 19, 0, Ui.EDGE)), 8)
	Ui.apart(box).custom_minimum_size.x = 4
	box.add_child(Lens.new())
	field = LineEdit.new()
	field.placeholder_text = "Suchen"
	field.focus_mode = FOCUS_NONE
	field.mouse_filter = MOUSE_FILTER_IGNORE
	field.caret_force_displayed = true
	field.caret_blink = true
	field.max_length = LONGEST
	field.custom_minimum_size = Vector2(210, 36)
	field.add_theme_font_size_override("font_size", Ui.BODY)
	for state: String in ["normal", "focus", "read_only"]:
		field.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	field.add_theme_color_override("font_placeholder_color", Ui.FAINT)
	box.add_child(field)
	_star = Chip.new(&"stern", Ui.ACCENT)
	_star.pressed.connect(func() -> void:
		choose_move(true)
		picked.emit())
	top.add_child(_star)
	Ui.spring(top)
	_cap = Ui.key(top, "bereiche")
	tree = SkillTree.new(areas, nodes)
	var whole := Chip.new(&"", Ui.MUTED)
	whole.pressed.connect(func() -> void: tree.overview())
	top.add_child(whole)
	for area: StringName in areas:
		var chip := Chip.new(SkillTree.SIGNS[area], SkillTree.COLORS[area])
		chip.pressed.connect(go_to_area.bind(area))
		top.add_child(chip)
	tree.size_flags_vertical = SIZE_EXPAND_FILL
	tree.chosen.connect(func(_id: StringName) -> void:
		choose_move(false)
		_tell())
	tree.clicked.connect(func(_id: StringName) -> void: picked.emit())
	add_child(tree)
	_build_detail()


func _build_detail() -> void:
	_detail = Ui.panel(self, Ui.box(Ui.RAISED, Ui.RADIUS, 10, Ui.EDGE))
	var row := Ui.row(_detail, 14)
	row.custom_minimum_size.y = 56
	_tile = Ui.panel(row, Ui.box(Ui.RAISED, 10, 10))
	_tile.size_flags_vertical = SIZE_SHRINK_CENTER
	_icon = Glyph.new(&"stern", 34)
	_tile.add_child(_icon)
	var lines := Ui.column(row, 2)
	lines.size_flags_horizontal = SIZE_EXPAND_FILL
	lines.alignment = ALIGNMENT_CENTER
	var head := Ui.row(lines, 10)
	_title = Ui.label(head, Ui.TITLE, Ui.TEXT, Ui.BOLD)
	_area = Ui.label(head, Ui.SMALL, Ui.MUTED)
	_area.size_flags_vertical = SIZE_SHRINK_CENTER
	_effect = Ui.label(lines, Ui.BODY, Ui.TEXT)
	_effect.clip_text = true
	_effect.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_before = Ui.row(row, 6)
	_worth = Ui.label(row, Ui.SMALL, Ui.MUTED)
	_worth.size_flags_vertical = SIZE_SHRINK_CENTER
	_price = Button.new()
	_price.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	_price.focus_mode = FOCUS_NONE
	_price.custom_minimum_size = Vector2(170, 44)
	_price.size_flags_vertical = SIZE_SHRINK_CENTER
	_price.pressed.connect(func() -> void: wanted.emit(tree.picked))
	_price.button_down.connect(func() -> void: held.emit(tree.picked))
	_price.button_up.connect(released.emit)
	row.add_child(_price)
	move.hide()
	add_child(move)


## earning: Verdienst je Sekunde, an dem gemessen wird, was sich lohnt.
func refresh(progress: Progress, money: int, best: StringName, earning: float, moves: bool) -> void:
	_progress = progress
	_earning = earning
	_best = best
	tree.refresh(progress, money, best)
	move.refresh(progress)
	_star.visible = moves
	_tell()


func _process(_delta: float) -> void:
	_cap.visible = Pad.active


func choose_move(on: bool) -> void:
	move.chosen = on
	move.visible = on
	_detail.visible = not on


## Taste im Suchfeld. True, wenn sie dorthin gehört.
func type(event: InputEventKey) -> bool:
	if not event.pressed:
		return false
	if event.keycode == KEY_BACKSPACE:
		if field.text != "":
			_search("" if event.is_command_or_control_pressed() else field.text.left(-1))
		return true
	# Strg allein ist ein Befehl, Strg mit Alt ist AltGr.
	if event.unicode < 32 or event.unicode == 127 or event.ctrl_pressed != event.alt_pressed or event.meta_pressed:
		return false
	if field.text.length() < LONGEST and not (field.text == "" and event.unicode == 32):
		_search(field.text + String.chr(event.unicode))
	return true


func is_searching() -> bool:
	return field.text != ""


func _search(text: String) -> void:
	field.text = text
	field.caret_column = text.length()
	tree.search(text)
	if text == "":
		tree.overview()


## Der Treffer ist gewählt: Die Suche ist fertig, der Blick bleibt.
func settle() -> void:
	field.text = ""
	tree.search("")


func clear() -> void:
	_search("")


func go_to_area(area: StringName) -> void:
	if _nodes[tree.picked].area != area or move.chosen:
		tree.choose(_nodes.keys().filter(func(id: StringName) -> bool: return _nodes[id].area == area and tree.parent_of(id) == &"")[0], false)
	tree.show_area(area)
	picked.emit()


## Mit dem Gamepad von Bereich zu Bereich, vor dem ersten und nach dem letzten kommt die Übersicht.
func turn_area(way: int) -> void:
	var stops: Array = [&""] + _areas.keys()
	var at := 0 if tree.shows_all() else stops.find(_nodes[tree.picked].area)
	var next: StringName = stops[posmod(at + way, stops.size())]
	if next == &"":
		tree.overview()
	else:
		go_to_area(next)


func _tell() -> void:
	var id := tree.picked
	if id == &"" or _progress == null:
		return
	var data: Dictionary = _nodes[id]
	var color: Color = SkillTree.COLORS[data.area]
	var count: int = _progress.count(id)
	var state := tree.state_of(id)
	var full := state == SkillTree.Knot.State.MAXED
	_tile.add_theme_stylebox_override("panel", Ui.box(Color(color, 0.16), 10, 10))
	_icon.id = id
	_icon.color = color
	_title.text = data.name
	_area.text = "%s  ·  %d / %d" % [tr(_areas[data.area].name), count, data.max]
	Ui.tint(_area, color)
	_effect.text = _progress.effect(id, count) if full else change(_progress.effect(id, count) if count > 0 else "", _progress.effect(id, count + 1))
	var needs := []
	var rival := _progress.rival(id)
	if state == SkillTree.Knot.State.BLOCKED:
		needs.append([rival, tr("%s gewählt") % tr(_nodes[rival].name)])
	else:
		for before: StringName in _progress.missing(id):
			needs.append([before, "%s %d" % [tr(_nodes[before].name), data.needs[before]]])
		if rival != &"" and count == 0 and needs.is_empty():
			needs.append([rival, "%s %s" % [tr("oder"), tr(_nodes[rival].name)]])
	_show_needs(needs)
	var open := state in [SkillTree.Knot.State.OPEN, SkillTree.Knot.State.DEAR]
	_worth.text = _worth_of(id) if open else ""
	_worth.visible = _worth.text != ""
	Ui.tint(_worth, Ui.MONEY if id == _best else Ui.MUTED)
	_price.disabled = state != SkillTree.Knot.State.OPEN
	Ui.dress(_price, not _price.disabled)
	_price.mouse_default_cursor_shape = CURSOR_ARROW if _price.disabled else CURSOR_POINTING_HAND
	var early: bool = state == SkillTree.Knot.State.LOCKED and _progress.level < _progress.needed(id)
	_price.text = "MAX" if full else "Nach dem Umzug" if state == SkillTree.Knot.State.BLOCKED \
			else tr("Ab Lagerstufe %d") % _progress.needed(id) if early else Ui.euro(_progress.price(id))


## Wann sich der Kauf bezahlt gemacht hat; leer, wenn sich das nicht beziffern lässt.
func _worth_of(id: StringName) -> String:
	var seconds := _progress.payback(id, _earning)
	if not is_finite(seconds):
		return ""
	var partner := _progress.partner(id, _earning)
	return "+ %s: %s" % [tr(PARTNERS[partner]), Ui.span(seconds)] if partner else tr("lohnt nach %s") % Ui.span(seconds)


## Was noch fehlt oder dagegen steht, mit Zeichen in seiner Farbe: [Ausbau, Text] je Eintrag.
func _show_needs(needs: Array) -> void:
	if needs == _needs:
		return
	_needs = needs
	for old in _before.get_children():
		_before.remove_child(old)
		old.queue_free()
	for need: Array in needs:
		var mark := Glyph.new(need[0], 20, SkillTree.COLORS[_nodes[need[0]].area])
		mark.size_flags_vertical = SIZE_SHRINK_CENTER
		_before.add_child(mark)
		Ui.label(_before, Ui.SMALL, Ui.MUTED).text = need[1]


## "+7 % Gehtempo" und "+14 % Gehtempo" wird "+7 % → +14 % Gehtempo". Ändert sich mehr als eine Zahl, zählt nur das Neue.
static func change(before: String, after: String) -> String:
	var old := before.split(" ")
	var new := after.split(" ")
	if before == "" or old.size() != new.size():
		return after
	var differ := range(new.size()).filter(func(i: int) -> bool: return old[i] != new[i])
	if differ.size() != 1:
		return after
	var at: int = differ[0]
	var end := at + 2 if at + 1 < new.size() and new[at + 1] in ["%", "€/s"] else at + 1
	return " ".join(old.slice(0, end)) + " → " + " ".join(new.slice(at))
