class_name WardrobeView
extends Control
## Am Spind: links die Plätze am Körper, in der Mitte die Figur zum Drehen, rechts die Teile für den gewählten Platz.

signal toggled

const TILE := Vector2(300, 44)
const WAITS := 0.2

var is_open := false
var slot := &"kopf"
## Zeile rechts: 0 = nichts, danach die Teile.
var picked := 0

var _game: Game
var _sounds: Sounds
var _panel: PanelContainer
var _count: Label
var _slots: VBoxContainer
var _parts: VBoxContainer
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
	Ui.spring(top)
	_count = Ui.label(top, Ui.BODY, Ui.MUTED, Ui.BOLD)
	var row := Ui.row(lines, 16)
	_slots = Ui.column(row, 6)
	_middle = MarginContainer.new()
	_middle.custom_minimum_size = Vector2(330, 460)
	row.add_child(_middle)
	_parts = Ui.column(row, 6)
	_parts.custom_minimum_size.x = TILE.x
	hide()
	game.day.locker_used.connect(open)


func open() -> void:
	is_open = true
	_waited = 0.0
	if not _game.wardrobe.fresh.is_empty():
		slot = Wearables.LIST[_game.wardrobe.fresh[-1]].slot
	_figure = FigureView.new(_game.player.gear(), _game.wardrobe.shown())
	_middle.add_child(_figure)
	_figure.look_at_slot(slot, true)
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
		_choose_slot(_step_slot(-1))
	elif event.is_action_pressed("move_right") or event.is_action_pressed("ui_right"):
		_choose_slot(_step_slot(1))
	elif event.is_action_pressed("move_forward") or event.is_action_pressed("ui_up"):
		_pick(picked - 1)
	elif event.is_action_pressed("move_back") or event.is_action_pressed("ui_down"):
		_pick(picked + 1)
	elif event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
		if _waited >= WAITS:
			wear(picked)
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
	_figure.avatar.wear(wardrobe.shown())
	_fill()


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
	picked = wrapi(line, 0, Wearables.of_slot(slot).size() + 1)
	_fill()


func _fill() -> void:
	var wardrobe := _game.wardrobe
	_count.text = "%d/%d" % [Wearables.LIST.keys().filter(wardrobe.has).size(), Wearables.LIST.size()]
	for list: Node in [_slots, _parts]:
		for old in list.get_children():
			list.remove_child(old)
			old.queue_free()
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
	for i in ids.size() + 1:
		var button := _tile(_parts, i == picked, wear.bind(i))
		var line: HBoxContainer = button.get_child(0)
		var id: StringName = ids[i - 1] if i else &""
		var there := i == 0 or wardrobe.has(id)
		Ui.label(line, Ui.BODY, Ui.TEXT if there else Ui.FAINT).text = "Nichts" if i == 0 else Wearables.LIST[id].name as String if there else "Noch nicht gefunden"
		Ui.spring(line)
		if i == 0 and not wardrobe.worn.has(slot) or i and wardrobe.is_worn(id):
			line.add_child(Glyph.new(&"haken", 17, Ui.MONEY))
		if i:
			line.add_child(TierMark.new(Wearables.LIST[id].tier))
			button.tooltip_text = Wearables.TIERS[Wearables.LIST[id].tier].name
		# Die Taste steht am Knopf, den sie drückt; ihr Platz bleibt sonst leer, damit nichts wandert.
		Ui.key(line, "E").modulate.a = 1.0 if i == picked and there else 0.0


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
