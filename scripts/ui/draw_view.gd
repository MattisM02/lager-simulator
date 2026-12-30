class_name DrawView
extends Control
## An der Fundkiste: Münzen und Chancen, dann geht die Kiste auf, das Band läuft, dann das Teil an der Figur.
## E zieht, überspringt und zieht noch einmal. Der ganze Ablauf ist einstellbar, siehe Balance.DRAW_*.

signal toggled

enum Step { READY, OPENING, ROLLING, WON }
## So lange nimmt ein neuer Schritt noch keine Taste an.
const PATIENCE := 0.25
## Nach dem Gewinn etwas länger, damit ein Tippen zu viel keine Münze kostet.
const PATIENCE_WON := 0.8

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
var _chances: Array[float] = []
var _could: Array[StringName] = []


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
	if step in [Step.OPENING, Step.ROLLING]:
		skip()
	is_open = false
	hide()
	_clear()
	_drop_belt()
	toggled.emit()


func _process(delta: float) -> void:
	_waited += delta
	if _belt:
		_belt.position.y = maxf((_panel.position.y - DrawBelt.HIGH) * 0.62, 8.0)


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
	if _waited < (PATIENCE_WON if step == Step.WON else PATIENCE):
		return
	match step:
		Step.OPENING, Step.ROLLING:
			skip()
		_:
			if _game.wardrobe.can_pull():
				_pull()
			else:
				close()


func skip() -> void:
	_machine.finish()
	if step == Step.OPENING:
		_roll(true)
	_belt.skip()


func _pull() -> void:
	# Erst merken und sichern, dann zeigen: Auch wer mittendrin ausschaltet, hat sein Teil.
	_chances = _game.wardrobe.chances()
	_could = _game.wardrobe.missing_ids()
	id = _game.wardrobe.pull(_game.rng)
	_game.save_game()
	_drop_belt()
	step = Step.OPENING
	_show_odds(_chances)
	_hint("Überspringen")
	_sounds.play(&"coin")
	if Assist.calm():
		_roll(true)
		return
	if not _machine.opened.is_connected(_roll):
		_machine.opened.connect(_roll)
	var free := (_panel.position.y if _panel.position.y > 0.0 else size.y * 0.5) / maxf(size.y, 1.0)
	_machine.open_crate(get_viewport().get_camera_3d(), Vector2(0.5, free * 0.52))


func _roll(at_once := false) -> void:
	if step != Step.OPENING:
		return
	step = Step.ROLLING
	_belt = DrawBelt.new(_sounds)
	add_child(_belt)
	_belt.stopped.connect(_show_won)
	_belt.modulate.a = 0.0
	create_tween().tween_property(_belt, "modulate:a", 1.0, 0.2)
	_belt.run(id, _chances, _could, at_once)
	if not at_once:
		_machine.put_back()


func _drop_belt() -> void:
	if _belt:
		_belt.queue_free()
		_belt = null


func _show_ready() -> void:
	step = Step.READY
	var wardrobe := _game.wardrobe
	_show_odds(wardrobe.chances())
	if wardrobe.is_complete():
		_note("Alles gefunden")
	elif wardrobe.coins == 0:
		_note("Münzen gibt es für goldene Aufträge")
	_hint("Münze einwerfen" if wardrobe.can_pull() else "Schließen")


## Kopfzeile, Chancen und alles, was es gibt. Bleibt stehen, während die Kiste aufgeht und das Band läuft.
func _show_odds(chances: Array[float]) -> void:
	_begin()
	var wardrobe := _game.wardrobe
	var top := Ui.row(_lines, 10)
	top.add_child(Glyph.new(&"stern", 26))
	Ui.label(top, Ui.TITLE, Ui.TEXT, Ui.BOLD).text = "Fundkiste"
	Ui.spring(top)
	top.add_child(Glyph.new(&"sternmuenze", 26))
	Ui.label(top, Ui.TITLE, Ui.TEXT, Ui.BOLD).text = str(wardrobe.coins)
	var odds := Ui.row(_lines, 12)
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
			# Das eben Gezogene verrät erst das Band.
			var found := wardrobe.has(each) and (step == Step.READY or each != id)
			pictures.add_child(PartPicture.new(each, 36, found, tier == Wearables.TIERS.size() - 1))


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
	var head := Ui.row(texts, 9)
	var mark := TierMark.new(part.tier)
	mark.custom_minimum_size.x = 4 + 7 * int(part.tier)
	head.add_child(mark)
	Ui.label(head, Ui.BODY, Wearables.tint(id), Ui.BOLD).text = Wearables.TIERS[part.tier].name
	var title := Ui.label(texts, Ui.TITLE, Ui.TEXT, Ui.BOLD)
	title.text = part.name
	if _game.wardrobe.can_pull():
		_hint("Noch mal öffnen")
		_hint("Schließen", "Esc", close)
	else:
		_hint("Schließen")
	_sounds.play(StringName("won_%d" % (int(part.tier) + 1)))
	if part.tier >= 3:
		Confetti.rain(_game, _machine.global_position + Vector3.UP * 2.2, 1.0, 60 if part.tier == 3 else 200)


## 27 %, kleine mit einer Stelle dahinter.
static func percent(part: float) -> String:
	var value := part * 100.0
	return "–" if part <= 0.0 else Words.of("%s %%") % (str(roundi(value)) if is_equal_approx(value, roundf(value)) or value >= 10.0 else Words.decimal(value, 1))


func _clear() -> void:
	if _lines:
		_panel.remove_child(_lines)
		_lines.queue_free()
		_lines = null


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


## Ein Knopf unten im Fenster; seine Taste steht darauf.
func _hint(text: String, key := "E", action := proceed) -> void:
	var row: HBoxContainer = _lines.get_node_or_null("Buttons")
	if row == null:
		row = Ui.row(_lines, 10)
		row.name = "Buttons"
		row.alignment = BoxContainer.ALIGNMENT_CENTER
	var button := Button.new()
	button.focus_mode = FOCUS_NONE
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	button.custom_minimum_size = Vector2(250 if key == "E" else 170, 42)
	Ui.dress(button, false)
	button.pressed.connect(action)
	row.add_child(button)
	var line := Ui.row(button, 8)
	line.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	line.mouse_filter = MOUSE_FILTER_IGNORE
	Ui.key(line, key)
	Ui.label(line, Ui.BODY, Ui.TEXT, Ui.BOLD).text = text
