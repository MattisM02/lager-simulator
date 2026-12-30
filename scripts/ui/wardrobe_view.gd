class_name WardrobeView
extends Control
## Am Spind: oben Teile, Gesicht oder Körper. Bei den Teilen links die Plätze am Körper, in der Mitte die Figur zum Drehen,
## rechts die Teile für den gewählten Platz. Bei Gesicht und Körper rechts eine Zeile je Einstellung aus Looks.

signal toggled

const TILE := Vector2(300, 44)
## Teile als Kacheln mit Bild, so viele nebeneinander
const CARD := Vector2(96, 112)
const ACROSS := 3
## So viele Reihen Kacheln stehen höchstens da. Hat ein Platz mehr Teile, wandern die Reihen mit der Auswahl.
const DOWN := 5
const LINE := Vector2(400, 31)
enum Page { PARTS, FACE, FORM, BODY }
const PAGES: Array[String] = ["Teile", "Gesicht", "Form", "Körper"]
## Auswahl in der Reiterzeile über der Liste.
const TABS := -1
const WAITS := 0.2

var is_open := false
var slot := &"kopf"
var page := Page.PARTS
## Zeile rechts: bei den Teilen 0 = nichts, danach die Teile; TABS = die Reiter darüber.
var picked := 0

var _game: Game
var _sounds: Sounds
var _panel: PanelContainer
var _count: Label
var _tabs: HBoxContainer
var _rng := RandomNumberGenerator.new()
var _slots: VBoxContainer
var _parts: VBoxContainer
var _grid: GridContainer
var _middle: MarginContainer
var _figure: FigureView
var _waited := 0.0


func _init(game: Game, sounds: Sounds) -> void:
	_game = game
	_sounds = sounds
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_panel = Ui.panel(self, Ui.glass(18))
	_panel.set_anchors_preset(PRESET_CENTER)
	_panel.grow_horizontal = GROW_DIRECTION_BOTH
	_panel.grow_vertical = GROW_DIRECTION_BOTH
	var lines := Ui.column(_panel, 12)
	var top := Ui.row(lines, 10)
	top.add_child(Glyph.new(&"spind", 24))
	Ui.label(top, Ui.TITLE, Ui.TEXT, Ui.BOLD).text = "Spind"
	_tabs = Ui.row(top, 6)
	Ui.spring(top)
	_count = Ui.label(top, Ui.BODY, Ui.MUTED, Ui.BOLD)
	var row := Ui.row(lines, 16)
	row.custom_minimum_size.x = 860
	_slots = Ui.column(row, 6)
	_middle = MarginContainer.new()
	_middle.custom_minimum_size = Vector2(330, 540)
	_middle.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(_middle)
	_parts = Ui.column(row, 6)
	hide()
	game.day.locker_used.connect(open)


func open() -> void:
	is_open = true
	_waited = 0.0
	if not _game.wardrobe.fresh.is_empty():
		page = Page.PARTS
		slot = Wearables.LIST[_game.wardrobe.fresh[-1]].slot
	_figure = FigureView.new(_game.player.gear(), _game.wardrobe.shown())
	_middle.add_child(_figure)
	_figure.look_at_slot(_view(), true)
	picked = 0
	if page == Page.PARTS:
		_pick_worn()
	_fill()
	show()
	_panel.modulate.a = 0.0
	create_tween().tween_property(_panel, "modulate:a", 1.0, 0.15)
	toggled.emit()


func close() -> void:
	is_open = false
	_game.wardrobe.note_seen()
	hide()
	_middle.remove_child(_figure)
	_figure.queue_free()
	_figure = null
	toggled.emit()


func _process(delta: float) -> void:
	_waited += delta


## Wahr, wenn die Taste hier etwas bewirkt.
func take_key(event: InputEvent) -> bool:
	if event is InputEventJoypadMotion:
		return false
	if event.is_action_pressed("ui_cancel"):
		close()
	elif event.is_action_pressed("move_left") or event.is_action_pressed("ui_left"):
		_sideways(-1)
	elif event.is_action_pressed("move_right") or event.is_action_pressed("ui_right"):
		_sideways(1)
	elif event.is_action_pressed("move_forward") or event.is_action_pressed("ui_up"):
		_updown(-1)
	elif event.is_action_pressed("move_back") or event.is_action_pressed("ui_down"):
		_updown(1)
	elif event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
		if _waited >= WAITS:
			_press()
	else:
		return false
	return true


## Zieht an, was in dieser Zeile steht. Was man schon trägt, kommt wieder weg.
func wear(line: int) -> void:
	var ids := Wearables.of_slot(slot)
	var wardrobe := _game.wardrobe
	picked = line
	if line == 0 or wardrobe.is_worn(ids[line - 1]):
		wardrobe.take_off(slot)
	elif wardrobe.has(ids[line - 1]):
		wardrobe.put_on(ids[line - 1])
	else:
		_sounds.play(&"denied")
		_fill()
		return
	_sounds.play(&"grip")
	_figure.avatar.wear(_shown())
	_fill()


func turn_to(which: Page) -> void:
	page = which
	_figure.avatar.wear(_shown())
	_figure.look_at_slot(_view())
	_sounds.play(&"pick")
	if picked != TABS:
		picked = 0
		if page == Page.PARTS:
			_pick_worn()
	_fill()


## Einstellungen dieser Seite, die letzte Zeile würfelt.
func rows() -> Array:
	if page == Page.BODY:
		return Looks.BODY.keys()
	# Auf eine Seite passen sie nicht: Farben, Haare und Bart hier, die Regler der Gesichtszüge dort.
	return Looks.FACE.keys().filter(func(id: StringName) -> bool: return (Looks.FACE[id].has("shape") or Looks.FACE[id].has("mood")) == (page == Page.FORM))


## Am Gesicht arbeitet man ohne Kopfbedeckung und Brille, sonst sieht man es nicht.
func _shown() -> Dictionary:
	var result := _game.wardrobe.shown()
	if page == Page.FACE or page == Page.FORM:
		result = result.duplicate(true)
		result.get("worn", {}).erase(&"kopf")
		result.get("worn", {}).erase(&"gesicht")
		result["look"] = Looks.change(result.get("look", {}), &"bare", 1)
	return result


func change(id: StringName, way: int) -> void:
	var look := _game.wardrobe.look
	var count := Looks.count(id, look)
	var to := Looks.chosen(id, look) + way
	var changed := Looks.change(look, id, clampi(to, 0, count - 1) if Looks.is_slider(id) else wrapi(to, 0, count))
	# Was nicht zusammenpasst, wird beim Blättern übersprungen.
	while id in [&"head", &"hairdo"] and not Looks.fits(changed):
		to += way
		changed = Looks.change(look, id, wrapi(to, 0, count))
	_restyle(changed)


func _restyle(look: Dictionary) -> void:
	_game.wardrobe.restyle(look)
	_figure.avatar.wear(_shown())
	_sounds.play(&"pick")
	_fill()


func _view() -> StringName:
	return slot if page == Page.PARTS else &"body" if page == Page.BODY else &"face"


func _sideways(way: int) -> void:
	if picked == TABS:
		turn_to(wrapi(page + way, 0, PAGES.size()) as Page)
	elif page == Page.PARTS:
		var to := picked + way
		if to >= 0 and to < Wearables.of_slot(slot).size() + 1 and to / ACROSS == picked / ACROSS:
			_pick(to)
		else:
			_choose_slot(_step_slot(way))
	elif picked < rows().size():
		change(rows()[picked], way)


func _press() -> void:
	if picked == TABS:
		_pick(0)
	elif page == Page.PARTS:
		wear(picked)
	elif picked == rows().size():
		_restyle(Looks.random(_rng))
	elif picked == rows().size() + 1:
		_restyle({})
	else:
		change(rows()[picked], 1)


## Bei den Teilen geht es innerhalb der Kacheln seitwärts, erst am Rand zum nächsten Platz am Körper.
func _updown(way: int) -> void:
	if page != Page.PARTS or picked == TABS:
		_pick(picked + way)
		return
	var count := Wearables.of_slot(slot).size() + 1
	var to := picked + way * ACROSS
	if to < 0:
		to = TABS
	elif to >= count:
		to = count - 1 if picked / ACROSS < (count - 1) / ACROSS else TABS
	_pick(to)


func _step_slot(way: int) -> StringName:
	var all := Wearables.SLOTS.keys()
	return all[wrapi(all.find(slot) + way, 0, all.size())]


func _choose_slot(which: StringName) -> void:
	slot = which
	_pick_worn()
	_figure.look_at_slot(slot)
	_sounds.play(&"pick")
	_fill()


func _pick_worn() -> void:
	picked = Wearables.of_slot(slot).find(_game.wardrobe.worn.get(slot, &"")) + 1


func _pick(line: int) -> void:
	var count := Wearables.of_slot(slot).size() + 1 if page == Page.PARTS else rows().size() + 2
	picked = wrapi(line, TABS, count)
	_fill()


func _fill() -> void:
	var wardrobe := _game.wardrobe
	_count.text = "%d/%d" % [Wearables.LIST.keys().filter(wardrobe.has).size(), Wearables.LIST.size()]
	for list: Node in [_tabs, _slots, _parts]:
		for old in list.get_children():
			list.remove_child(old)
			old.queue_free()
	for i in PAGES.size():
		var tab := Button.new()
		tab.text = PAGES[i]
		tab.focus_mode = FOCUS_NONE
		tab.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		Ui.dress_tab(tab, i == page)
		tab.pressed.connect(turn_to.bind(i))
		_tabs.add_child(tab)
		if i == page and picked == TABS:
			Ui.ring(tab)
	_slots.visible = page == Page.PARTS
	_parts.custom_minimum_size.x = TILE.x if page == Page.PARTS else LINE.x
	_parts.add_theme_constant_override("separation", 6 if page == Page.PARTS else 3)
	if page != Page.PARTS:
		_fill_look()
		return
	for each: StringName in Wearables.SLOTS:
		var button := _tile(_slots, each == slot, _choose_slot.bind(each))
		button.custom_minimum_size.x = 160
		var line: HBoxContainer = button.get_child(0)
		Ui.label(line, Ui.BODY, Ui.TEXT, Ui.BOLD if each == slot else 400).text = Wearables.SLOTS[each]
		Ui.spring(line)
		if wardrobe.fresh.any(func(id: StringName) -> bool: return Wearables.LIST[id].slot == each):
			line.add_child(Glyph.new(&"stern", 16))
		elif wardrobe.worn.has(each):
			line.add_child(TierMark.new(Wearables.LIST[wardrobe.worn[each]].tier))
	var ids := Wearables.of_slot(slot)
	_grid = GridContainer.new()
	_grid.columns = ACROSS
	_grid.add_theme_constant_override("h_separation", 6)
	_grid.add_theme_constant_override("v_separation", 6)
	_parts.add_child(_grid)
	var count := ids.size() + 1
	var first := 0
	if count > ACROSS * DOWN:
		first = clampi(maxi(picked, 0) / ACROSS - DOWN / 2, 0, (count - 1) / ACROSS + 1 - DOWN) * ACROSS
	var last := mini(count, first + ACROSS * DOWN)
	for i in range(first, last):
		_card(ids[i - 1] if i else &"", i)
	# Der Name nur zum gewählten; die Taste steht daneben.
	var foot := Ui.row(_parts, 8)
	foot.custom_minimum_size = Vector2(TILE.x, 34)
	var chosen: StringName = ids[picked - 1] if picked > 0 else &""
	var there := picked == 0 or picked > 0 and wardrobe.has(chosen)
	var title := Ui.label(foot, Ui.BODY, Ui.TEXT if there else Ui.MUTED, Ui.BOLD)
	title.text = "" if picked == TABS else "Nichts" if picked == 0 else Wearables.LIST[chosen].name as String if there else "Noch nicht gefunden"
	Ui.spring(foot)
	# Kleine Pfeile, wenn darüber oder darunter noch Reihen liegen.
	if first > 0:
		foot.add_child(Glyph.new(&"hoch", 14, Ui.MUTED))
	if last < count:
		foot.add_child(Glyph.new(&"runter", 14, Ui.MUTED))
	Ui.key(foot, "E").modulate.a = 1.0 if there else 0.0


## Kachel mit Bild, Strichen und Haken. Leer heißt: nichts an diesem Platz.
func _card(id: StringName, i: int) -> void:
	var wardrobe := _game.wardrobe
	var button := Button.new()
	button.focus_mode = FOCUS_NONE
	button.custom_minimum_size = CARD
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	Ui.dress(button, false)
	button.pressed.connect(wear.bind(i))
	_grid.add_child(button)
	var there := id == &"" or wardrobe.has(id)
	var picture: Control = PartPicture.new(id, 78, there) if id else Glyph.new(&"nichts", 30, Ui.MUTED)
	picture.position = (Vector2(CARD.x, 90) - picture.custom_minimum_size) / 2.0
	button.add_child(picture)
	if id:
		var mark := TierMark.new(Wearables.LIST[id].tier)
		mark.position = Vector2((CARD.x - 40) / 2.0, 92)
		mark.size = Vector2(40, 12)
		button.add_child(mark)
		button.tooltip_text = Wearables.LIST[id].name if there else ""
	if id == &"" and not wardrobe.worn.has(slot) or id and wardrobe.is_worn(id):
		var tick := Glyph.new(&"haken", 17, Ui.MONEY)
		tick.position = Vector2(CARD.x - 24, 6)
		button.add_child(tick)
	elif id in wardrobe.fresh:
		var star := Glyph.new(&"stern", 15)
		star.position = Vector2(CARD.x - 22, 6)
		button.add_child(star)
	if i == picked:
		Ui.ring(button)


func _fill_look() -> void:
	var look := _game.wardrobe.look
	var ids := rows()
	for i in ids.size():
		var id: StringName = ids[i]
		var row: Dictionary = Looks.all()[id]
		var button := _tile(_parts, i == picked, change.bind(id, 1))
		button.custom_minimum_size = LINE
		var line: HBoxContainer = button.get_child(0)
		var title := Ui.label(line, Ui.SMALL, Ui.TEXT)
		title.text = row.name
		title.custom_minimum_size.x = 145
		_arrow(line, "‹", change.bind(id, -1))
		var at := Looks.chosen(id, look)
		if row.has("from"):
			var meter := Meter.new(6)
			meter.size_flags_horizontal = SIZE_EXPAND_FILL
			meter.size_flags_vertical = SIZE_SHRINK_CENTER
			line.add_child(meter)
			meter.show_value(at / float(Looks.STEPS), false)
		else:
			var value := Ui.label(line, Ui.SMALL, Ui.TEXT, Ui.BOLD)
			value.size_flags_horizontal = SIZE_EXPAND_FILL
			value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			value.text = row.options[at] if row.has("options") else "%d/%d" % [at + 1, Looks.count(id, look)]
			if row.has("colors"):
				value.hide()
				line.add_child(_swatches(row.colors, at))
		_arrow(line, "›", change.bind(id, 1))
	for i in 2:
		var button := _tile(_parts, picked == ids.size() + i, _restyle_by.bind(i))
		button.custom_minimum_size = LINE
		var line: HBoxContainer = button.get_child(0)
		Ui.label(line, Ui.SMALL, Ui.TEXT, Ui.BOLD).text = ["Würfeln", "Zurücksetzen"][i]
		Ui.spring(line)
		Ui.key(line, "E").modulate.a = 1.0 if picked == ids.size() + i else 0.0


func _restyle_by(which: int) -> void:
	_restyle(Looks.random(_rng) if which == 0 else {})


func _arrow(line: Node, sign: String, press: Callable) -> void:
	var button := Button.new()
	button.text = sign
	button.flat = true
	button.focus_mode = FOCUS_NONE
	button.custom_minimum_size = Vector2(28, 0)
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	button.pressed.connect(press)
	line.add_child(button)


## Farbfelder nebeneinander, das gewählte ist größer und hat einen Rand. Das erste ohne Farbe heißt: wie immer.
func _swatches(colors: Array, at: int) -> Control:
	var field := Control.new()
	field.size_flags_horizontal = SIZE_EXPAND_FILL
	field.mouse_filter = MOUSE_FILTER_IGNORE
	field.draw.connect(func() -> void:
		var step := minf(field.size.x / colors.size(), 24.0)
		var start := (field.size.x - step * colors.size()) / 2.0 + step / 2.0
		for i in colors.size():
			var middle := Vector2(start + i * step, field.size.y / 2.0)
			var tint: Color = colors[i] if colors[i] is Color else Color(colors[i].x * 0.8, colors[i].y * 0.62, colors[i].z * 0.52)
			if i == at:
				field.draw_circle(middle, 10.0, Ui.TEXT, true, -1.0, true)
			if tint.a == 0.0:
				field.draw_circle(middle, 6.0, Ui.MUTED, false, 2.0, true)
			else:
				field.draw_circle(middle, 7.5, Color(tint.lightened(0.08), 1.0), true, -1.0, true))
	return field


func _tile(parent: Node, on: bool, press: Callable) -> Button:
	var button := Button.new()
	button.focus_mode = FOCUS_NONE
	button.custom_minimum_size = TILE
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	Ui.dress(button, false)
	button.pressed.connect(press)
	parent.add_child(button)
	var line := Ui.row(button, 8)
	line.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	line.offset_left = 12
	line.offset_right = -12
	line.mouse_filter = MOUSE_FILTER_IGNORE
	if on:
		Ui.ring(button)
	return button
