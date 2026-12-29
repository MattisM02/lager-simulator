class_name MeetingView
extends Control
## Die Ansage am Morgen: erst die Karten für den Tag, dann die für den Schwerpunkt. Das Team bleibt darüber zu sehen.

signal toggled

## Höchstens so hoch wie die vollste Karte der Reihe: Darüber steht das Team.
const CARD := Vector2(226, 64)
const PAD := 13
## So lange nimmt eine neue Reihe Karten noch keine Taste an.
const PATIENCE := 0.3

var is_open := false
var ids: Array[StringName] = []
var picked := 0

var _game: Game
var _meeting: Meeting
var _panel: PanelContainer
var _title: Label
var _cards: HBoxContainer
var _rings: Array[Panel] = []
## Tasten und Wort zum Wählen; bei nur einer Karte gibt es nichts zu wählen.
var _choosing: Array[Control] = []
var _second := false
var _radio := false
var _waited := 0.0
var _say: Label
var _chips: Array[PeerChips] = []


func _init(game: Game) -> void:
	_game = game
	_meeting = game.day.meeting
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_panel = Ui.panel(self, Ui.glass(18))
	_panel.set_anchors_preset(PRESET_CENTER_BOTTOM)
	_panel.grow_horizontal = GROW_DIRECTION_BOTH
	_panel.grow_vertical = GROW_DIRECTION_BEGIN
	_panel.offset_top = -Ui.MARGIN * 2
	_panel.offset_bottom = -Ui.MARGIN * 2
	var lines := Ui.column(_panel, 14)
	_title = Ui.label(lines, Ui.TITLE, Ui.TEXT, Ui.BOLD)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cards = Ui.row(lines, 14)
	_cards.alignment = BoxContainer.ALIGNMENT_CENTER
	var hint := Ui.row(lines, 7)
	hint.alignment = BoxContainer.ALIGNMENT_CENTER
	for text: String in ["A", "D"]:
		_choosing.append(Ui.key(hint, text))
	_choosing.append(Ui.label(hint, Ui.SMALL, Ui.MUTED))
	(_choosing[2] as Label).text = "Wählen"
	_choosing.append(Ui.apart(hint))
	Ui.key(hint, "E")
	_say = Ui.label(hint, Ui.SMALL, Ui.MUTED)
	hide()
	_meeting.opened.connect(open)
	game.day.radio_used.connect(open_radio)


func open() -> void:
	is_open = true
	_second = false
	ids = Briefing.days(_game.progress.variety, _game.day.season())
	_title.text = "Was steht heute an?"
	_say.text = "Wünschen" if NetSession.is_guest() else "Ansagen"
	_fill()
	show()
	_panel.modulate.a = 0.0
	create_tween().tween_property(_panel, "modulate:a", 1.0, 0.2)
	toggled.emit()


## Über Funk: nur die Ansage, die laufende ist vorgewählt und lässt alles, wie es ist.
func open_radio() -> void:
	is_open = true
	_second = true
	_radio = true
	ids = Briefing.focuses(_game.day.number, _game.crew.members().size())
	if _game.day.focus not in ids:
		ids[-1] = _game.day.focus
	_title.text = "Neue Ansage für heute?"
	_say.text = "Wünschen" if NetSession.is_guest() and not NetSession.current.together.free else "Ansagen"
	_fill()
	_pick(ids.find(_game.day.focus))
	show()
	_panel.modulate.a = 0.0
	create_tween().tween_property(_panel, "modulate:a", 1.0, 0.2)
	toggled.emit()


func tick(delta: float) -> void:
	_waited += delta
	for i in _choosing.size():
		# Am Gamepad ist beides derselbe Stick.
		_choosing[i].visible = ids.size() > 1 and not (i == 1 and Pad.active)
	if not is_open or not NetSession.shares_day():
		return
	if _radio:
		for i in _chips.size():
			_chips[i].show_peers(PlansTogether.who(PlansTogether.RADIO, ids[i]))
		return
	var together := NetSession.current.together
	if NetSession.is_guest():
		if not _meeting.is_open:
			_shut()
			return
		if together.cards and together.cards != Array(ids):
			_second = _meeting.choice != &""
			ids.assign(together.cards)
			_title.text = "Und worauf achten wir?" if _second else "Was steht heute an?"
			_fill()
	for i in _chips.size():
		_chips[i].show_peers(together.wishes.keys().filter(func(peer: int) -> bool: return together.wishes[peer] == ids[i]))


## Tasten für Auswahl und Ansage. Wahr, wenn sie hier etwas bewirkt.
func take_key(event: InputEvent) -> bool:
	# Den Stick übersetzt Pad in einzelne Schritte; hier zählte jeder Zwischenwert.
	if event is InputEventJoypadMotion:
		return false
	if event.is_action_pressed("move_left") or event.is_action_pressed("ui_left"):
		_pick(picked - 1)
	elif event.is_action_pressed("move_right") or event.is_action_pressed("ui_right"):
		_pick(picked + 1)
	elif event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
		choose(picked)
	else:
		return false
	return true


func choose(index: int) -> void:
	if not is_open or _waited < PATIENCE:
		return
	if NetSession.is_guest() and not _radio:
		# Der Host entscheidet, Gäste zeigen, was sie gern hätten.
		NetSession.current.together.wish(ids[index])
		return
	if not _second:
		_meeting.choose_day(ids[index])
		_second = true
		ids = Briefing.focuses(_game.day.number, _game.crew.members().size())
		_title.text = "Und worauf achten wir?"
		_fill()
		return
	if _radio:
		_radio = false
		if ids[index] != _game.day.focus:
			_game.day.change_focus(ids[index])
			if not NetSession.is_guest():
				_meeting.answer(ids[index])
		_shut()
		return
	_meeting.choose_focus(ids[index])
	_game.day.open_shift(_meeting.choice, ids[index])
	_shut()


func _shut() -> void:
	is_open = false
	hide()
	toggled.emit()


func _pick(index: int) -> void:
	picked = wrapi(index, 0, ids.size())
	for i in _rings.size():
		_rings[i].visible = i == picked


func _fill() -> void:
	_waited = 0.0
	for card in _cards.get_children():
		_cards.remove_child(card)
		card.queue_free()
	_rings.clear()
	_chips.clear()
	if NetSession.shares_day() and not NetSession.is_guest():
		NetSession.current.together.cards = Array(ids)
		NetSession.current.together.wishes = {}
	var least := CARD
	for i in ids.size():
		var card := _card(i)
		_cards.add_child(card)
		least = least.max((card.get_child(0) as Control).get_combined_minimum_size())
	for card: Button in _cards.get_children():
		card.custom_minimum_size = least
	_pick(0)


func _card(index: int) -> Button:
	var id := ids[index]
	var staff := _game.crew.members().size()
	var data: Dictionary = Briefing.FOCUS[id] if _second else Variety.DAYS[id]
	var button := Button.new()
	button.focus_mode = FOCUS_NONE
	button.custom_minimum_size = CARD
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	Ui.dress(button, false)
	var frame := MarginContainer.new()
	frame.set_anchors_preset(PRESET_FULL_RECT)
	frame.mouse_filter = MOUSE_FILTER_IGNORE
	for side: String in ["left", "right", "top", "bottom"]:
		frame.add_theme_constant_override("margin_" + side, PAD)
	button.add_child(frame)
	var lines := Ui.column(frame, 3)
	lines.mouse_filter = MOUSE_FILTER_IGNORE
	var head := Ui.row(lines, 8)
	head.mouse_filter = MOUSE_FILTER_IGNORE
	if data.sign != &"":
		var sign := Glyph.new(data.sign, 22)
		sign.size_flags_vertical = SIZE_SHRINK_CENTER
		head.add_child(sign)
	Ui.label(head, Ui.BODY, Ui.TEXT, Ui.BOLD).text = data.name
	var say := Ui.label(lines, Ui.SMALL, Ui.MUTED)
	# Was die Wirkung schon sagt, steht nicht noch einmal da.
	if not _second:
		var extra := Briefing.extra(id)
		say.text = tr(extra[0]) % tr(extra[1]) if "%s" in extra[0] else tr(extra[0])
	say.visible = not say.text.is_empty()
	Ui.spring(lines)
	var effects := Briefing.lines(data.effects if _second else Briefing.day_effects(id), staff)
	for effect: Array in effects:
		Ui.label(lines, Ui.SMALL, Ui.MONEY if effect[2] else Ui.BAD, Ui.BOLD).text = "%s %s" % [effect[0], tr(effect[1])]
	if effects.is_empty() and say.text.is_empty():
		Ui.label(lines, Ui.SMALL, Ui.MUTED).text = "Alles wie immer"
	if not _second and DayRecords.has(id):
		var best: int = _game.progress.variety.records.get(id, 0)
		var record := Ui.row(lines, 5)
		record.mouse_filter = MOUSE_FILTER_IGNORE
		var medals := DayRecords.medals(id, best)
		var star := Glyph.new(&"stern", 14, Rarities.MEDALS[medals - 1].color if medals > 0 else Color(Ui.MUTED, 0.5))
		star.size_flags_vertical = SIZE_SHRINK_CENTER
		record.add_child(star)
		Ui.label(record, Ui.SMALL, Ui.MUTED).text = DayRecords.line(id, best)
	_rings.append(Ui.ring(button))
	# Auf dem oberen Rand der Karte: wer sie sich wünscht.
	var chips := PeerChips.new()
	button.add_child(chips)
	chips.set_anchors_preset(PRESET_CENTER_TOP)
	chips.grow_horizontal = GROW_DIRECTION_BOTH
	chips.grow_vertical = GROW_DIRECTION_BOTH
	_chips.append(chips)
	button.mouse_entered.connect(_pick.bind(index))
	button.pressed.connect(choose.bind(index))
	return button
