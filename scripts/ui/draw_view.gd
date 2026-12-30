class_name DrawView
extends Control
## An der Fundkiste: Münzen und Chancen, dann das Band, dann das Teil an der Figur. E zieht, überspringt und nimmt mit.

signal toggled

enum Step { READY, ROLLING, WON }
## So lange nimmt ein neuer Schritt noch keine Taste an.
const PATIENCE := 0.25

var is_open := false
var step := Step.READY
var id := &""

var _game: Game
var _sounds: Sounds
var _machine: LuckyMachine
var _panel: PanelContainer
var _lines: VBoxContainer
var _belt: DrawBelt
var _waited := 0.0


func _init(game: Game, sounds: Sounds) -> void:
	_game = game
	_sounds = sounds
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_panel = Ui.panel(self, Ui.glass(18))
	_panel.set_anchors_preset(PRESET_CENTER_BOTTOM)
	_panel.grow_horizontal = GROW_DIRECTION_BOTH
	_panel.grow_vertical = GROW_DIRECTION_BEGIN
	_panel.offset_top = -Ui.MARGIN * 2
	_panel.offset_bottom = -Ui.MARGIN * 2
	hide()
	game.day.machine_used.connect(open)


func open(machine: LuckyMachine) -> void:
	is_open = true
	_machine = machine
	_show_ready()
	show()
	_panel.modulate.a = 0.0
	create_tween().tween_property(_panel, "modulate:a", 1.0, 0.2)
	toggled.emit()


func close() -> void:
	if step == Step.ROLLING:
		skip()
	is_open = false
	hide()
	_clear()
	toggled.emit()


func _process(delta: float) -> void:
	_waited += delta


## Wahr, wenn die Taste hier etwas bewirkt.
func take_key(event: InputEvent) -> bool:
	if event.is_action_pressed("ui_cancel"):
		close()
	elif event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
		proceed()
	else:
		return false
	return true


func proceed() -> void:
	if _waited < PATIENCE:
		return
	match step:
		Step.READY:
			if _game.wardrobe.can_pull():
				_pull()
			else:
				close()
		Step.ROLLING:
			skip()
		Step.WON:
			_show_ready()


func skip() -> void:
	_machine.finish()
	_belt.skip()


func _pull() -> void:
	# Erst merken, dann drehen: Auch wer mittendrin ausschaltet, hat sein Teil.
	var chances := _game.wardrobe.chances()
	var could := _game.wardrobe.missing_ids()
	id = _game.wardrobe.pull(_game.rng)
	var tier: int = Wearables.LIST[id].tier
	step = Step.ROLLING
	_begin()
	_belt = DrawBelt.new(_sounds)
	_lines.add_child(_belt)
	_belt.stopped.connect(_show_won)
	_hint("Überspringen")
	_sounds.play(&"coin")
	_machine.spin(tier)
	_belt.run(id, chances, could)


func _show_ready() -> void:
	step = Step.READY
	_begin()
	var wardrobe := _game.wardrobe
	var top := Ui.row(_lines, 10)
	top.add_child(Glyph.new(&"stern", 26))
	Ui.label(top, Ui.TITLE, Ui.TEXT, Ui.BOLD).text = "Fundkiste"
	Ui.spring(top)
	top.add_child(Glyph.new(&"sternmuenze", 26))
	Ui.label(top, Ui.TITLE, Ui.TEXT, Ui.BOLD).text = str(wardrobe.coins)
	var odds := Ui.row(_lines, 12)
	var chances := wardrobe.chances()
	for tier in Wearables.TIERS.size():
		var cell := Ui.column(odds, 3)
		cell.size_flags_horizontal = SIZE_EXPAND_FILL
		cell.modulate.a = 1.0 if chances[tier] > 0.0 else Ui.WAITING
		var mark := TierMark.new(tier)
		mark.size_flags_horizontal = SIZE_SHRINK_CENTER
		mark.custom_minimum_size = Vector2(40, 16)
		cell.add_child(mark)
		mark.tooltip_text = Wearables.TIERS[tier].name
		var label := Ui.label(cell, Ui.BODY, Ui.TEXT, Ui.BOLD)
		label.text = percent(chances[tier])
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		# Was es gibt: Gefundenes im Bild, der Rest als Umriss
		var pictures := GridContainer.new()
		pictures.columns = 3
		pictures.add_theme_constant_override("h_separation", 2)
		pictures.add_theme_constant_override("v_separation", 2)
		pictures.size_flags_horizontal = SIZE_SHRINK_CENTER
		cell.add_child(pictures)
		for each in Wearables.of_tier(tier):
			pictures.add_child(PartPicture.new(each, 36, wardrobe.has(each)))
	if wardrobe.is_complete():
		_note("Alles gefunden")
	elif wardrobe.coins == 0:
		_note("Münzen gibt es für goldene Aufträge")
	_hint("Münze einwerfen" if wardrobe.can_pull() else "Schließen")


func _show_won() -> void:
	step = Step.WON
	_begin()
	var part: Dictionary = Wearables.LIST[id]
	var row := Ui.row(_lines, 18)
	var look := _game.wardrobe.shown()
	look.worn[part.slot] = id
	var figure := FigureView.new(_game.player.gear(), look)
	figure.custom_minimum_size = Vector2(230, 250)
	figure.look_at_slot(part.slot, true)
	row.add_child(figure)
	figure.size_flags_horizontal = SIZE_EXPAND_FILL
	var texts := Ui.column(row, 6)
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.custom_minimum_size.x = 250
	texts.add_child(PartPicture.new(id, 110))
	var head := Ui.row(texts, 9)
	var mark := TierMark.new(part.tier)
	mark.custom_minimum_size.x = 4 + 7 * int(part.tier)
	head.add_child(mark)
	Ui.label(head, Ui.BODY, Wearables.tint(id), Ui.BOLD).text = Wearables.TIERS[part.tier].name
	var title := Ui.label(texts, Ui.HEADLINE, Ui.TEXT, Ui.BOLD)
	title.text = part.name
	# Ohne feste Breite rechnet der Umbruch erst mit einem Buchstaben je Zeile, und das Fenster bleibt so hoch.
	title.custom_minimum_size.x = 290
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint("Weiter")
	_sounds.play(&"level" if part.tier >= 3 else &"goal")
	if part.tier >= 3:
		Confetti.rain(_game, _machine.global_position + Vector3.UP * 2.2, 1.0, 60)


## 27 %, kleine mit einer Stelle dahinter.
static func percent(part: float) -> String:
	var value := part * 100.0
	return "–" if part <= 0.0 else Words.of("%s %%") % (str(roundi(value)) if is_equal_approx(value, roundf(value)) or value >= 10.0 else Words.decimal(value, 1))


func _clear() -> void:
	if _lines:
		_panel.remove_child(_lines)
		_lines.queue_free()
		_lines = null
	_belt = null


func _begin() -> void:
	_clear()
	_waited = 0.0
	_lines = Ui.column(_panel, 14)
	# Gleich breit in jedem Schritt.
	_lines.custom_minimum_size.x = 560
	# Schrumpft wieder auf das, was drinsteht.
	_panel.reset_size.call_deferred()


func _note(text: String) -> void:
	var label := Ui.label(_lines, Ui.SMALL, Ui.MUTED)
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


## Der eine Knopf; seine Taste steht darauf.
func _hint(text: String) -> void:
	var button := Button.new()
	button.focus_mode = FOCUS_NONE
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	button.size_flags_horizontal = SIZE_SHRINK_CENTER
	button.custom_minimum_size = Vector2(250, 42)
	Ui.dress(button, false)
	button.pressed.connect(proceed)
	_lines.add_child(button)
	var line := Ui.row(button, 8)
	line.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	line.mouse_filter = MOUSE_FILTER_IGNORE
	Ui.key(line, "E")
	Ui.label(line, Ui.BODY, Ui.TEXT, Ui.BOLD).text = text
