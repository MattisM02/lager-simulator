class_name SkillPage
extends VBoxContainer
## Der Baum der Ausbauten im Laden: oben Suche und Bereiche, unten der ausgewählte Ausbau.

signal wanted(id: StringName)

var tree: SkillTree
var field: LineEdit
var _areas := {}
var _nodes := {}
var _progress: Progress
var _tile: PanelContainer
var _icon: Glyph
var _title: Label
var _area: Label
var _effect: Label
var _before: HBoxContainer
var _price: Button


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
	field.custom_minimum_size = Vector2(210, 36)
	field.add_theme_font_size_override("font_size", Ui.BODY)
	for state: String in ["normal", "focus", "read_only"]:
		field.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	field.add_theme_color_override("font_placeholder_color", Ui.FAINT)
	field.text_changed.connect(func(text: String) -> void: tree.search(text))
	box.add_child(field)
	Ui.spring(top)
	tree = SkillTree.new(areas, nodes)
	var whole := Chip.new(&"", Ui.MUTED)
	whole.pressed.connect(func() -> void: tree.overview())
	top.add_child(whole)
	for area: StringName in areas:
		var chip := Chip.new(SkillTree.SIGNS[area], SkillTree.COLORS[area])
		chip.pressed.connect(tree.show_area.bind(area))
		top.add_child(chip)
	tree.size_flags_vertical = SIZE_EXPAND_FILL
	tree.chosen.connect(func(_id: StringName) -> void: _tell())
	add_child(tree)
	_build_detail()


func _build_detail() -> void:
	var row := Ui.row(Ui.panel(self, Ui.box(Ui.RAISED, Ui.RADIUS, 10, Ui.EDGE)), 14)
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
	_before = Ui.row(row, 6)
	_price = Button.new()
	_price.focus_mode = FOCUS_NONE
	_price.custom_minimum_size = Vector2(170, 44)
	_price.size_flags_vertical = SIZE_SHRINK_CENTER
	_price.pressed.connect(func() -> void: wanted.emit(tree.picked))
	row.add_child(_price)


func refresh(progress: Progress, money: int) -> void:
	_progress = progress
	tree.refresh(progress, money)
	_tell()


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
	_effect.text = _progress.effect(id, count) if full else UpgradeCard.change(_progress.effect(id, count) if count > 0 else "", _progress.effect(id, count + 1))
	for old in _before.get_children():
		old.queue_free()
	var rival: StringName = _progress.blocked_by(id)
	if rival != &"":
		_need(rival, tr("statt %s") % tr(_nodes[rival].name))
	for before: StringName in _progress.missing(id):
		_need(before, "%s %d" % [tr(_nodes[before].name), data.needs[before]])
	_price.disabled = state != SkillTree.Knot.State.OPEN
	Ui.dress(_price, not _price.disabled)
	var early: bool = state == SkillTree.Knot.State.LOCKED and _progress.level < _progress.needed(id)
	_price.text = "MAX" if full else tr("Ab Lagerstufe %d") % _progress.needed(id) if early else Ui.euro(_progress.price(id))


## Was noch fehlt, mit Zeichen in seiner Farbe.
func _need(id: StringName, text: String) -> void:
	var mark := Glyph.new(id, 20, SkillTree.COLORS[_nodes[id].area])
	mark.size_flags_vertical = SIZE_SHRINK_CENTER
	_before.add_child(mark)
	Ui.label(_before, Ui.SMALL, Ui.MUTED).text = text
