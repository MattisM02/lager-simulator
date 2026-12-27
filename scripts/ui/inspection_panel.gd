class_name InspectionPanel
extends Control
## Anzeige des Prüfplatzes. Während der Schicht rechts oben die Uhr und das Prüfprotokoll,
## unten der Palettenschein unter der Lupe und nach dem Urteil der Stempel. Dazu zwei Fenster:
## das Pult mit Laufbahn und Dienstanweisung und der Bericht zum Feierabend.

## Ein Fenster ging auf oder zu: Die Figur gibt die Maus frei oder nimmt sie wieder.
signal menu_changed

const WIDTH := 380.0
const ROW := 46.0
const DESK_WIDTH := 700.0
const GOOD := Color(0.45, 0.93, 0.55)
const LESSONS: Array[String] = [
	"Vergleich Papier und Palette. Stimmt alles, gibt F die Lieferung frei.",
	"Zähl die Kisten, eine volle Lage hat vier. Stimmt eine Zeile nicht, streicht ihre Nummer sie an. Dann reklamiert R.",
	"Fliegen und braune Flecken verraten verdorbene Ware. Sieh die Kiste an, E sperrt sie. Dann R.",
]

var _game: Game
var _bay: InspectionBay
var _sounds: Sounds
var _side: VBoxContainer
var _clock: Label
var _points: Label
var _count: Label
var _streak: Label
var _express: Label
var _tempo: ProgressBar
var _goal_row: HBoxContainer
var _goal: Label
var _goal_count: Label
var _supplier: Label
var _row_box: VBoxContainer
## Zeile -> {panel, key, mark, values: [[Quelle, Wert], [Quelle, Wert]]}
var _rows := {}
var _locked: Label
var _hint: Label
var _release_key: Label
var _reject_key: Label
var _slip: PanelContainer
var _slip_title: Label
var _slip_lines: Label
var _stamp: Label
var _verdict: PanelContainer
var _verdict_title: Label
var _verdict_lines: Label
var _ring: Control
var _shade: ColorRect
var _window: PanelContainer
## Welches Fenster offen ist: &"", &"desk" oder &"report".
var _open: StringName = &""
var _primary: Button
## Der Bericht wartet, bis Laden und Planung zu sind.
var _waiting_report := {}
## Bis zu diesem Physikbild gilt das zuletzt geschlossene Fenster noch als offen.
var _release_at := 0
var _releasing := false
## Urteil über die Lieferung, die noch auf der Waage steht; leer, solange geprüft wird.
var _result := {}


func _init(game: Game, sounds: Sounds) -> void:
	_game = game
	_sounds = sounds
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE


func _ready() -> void:
	_bay = _game.bay
	_build_side()
	_build_slip()
	_build_verdict()
	_build_windows()
	_ring = Control.new()
	_ring.mouse_filter = MOUSE_FILTER_IGNORE
	_ring.draw.connect(_draw_ring)
	add_child(_ring)
	Ui.place(_ring, PRESET_CENTER, Rect2(-20, -20, 40, 40))
	_bay.shift_started.connect(_on_shift_started)
	_bay.arrived.connect(_on_arrived)
	_bay.changed.connect(_refresh_rows)
	_bay.judged.connect(_on_judged)
	_bay.scanned.connect(func(hot: bool) -> void: _sounds.play(&"alarm" if hot else &"scan"))
	_bay.shift_ended.connect(func(summary: Dictionary) -> void:
		_waiting_report = summary
		_stamp.visible = false
		_verdict.visible = false)
	_bay.desk_used.connect(open_desk)
	_side.visible = false


## Ist ein Fenster offen, das die Steuerung der Figur anhält?
## Offen gilt ein Fenster noch zwei Physikbilder nach dem Schließen: Die Taste, die es
## schließt (Leertaste, A), soll die Figur nicht auch noch springen lassen.
func is_open() -> bool:
	return _open != &"" or Engine.get_physics_frames() < _release_at


## Läuft gerade eine Schicht? Dann macht der Rest der Anzeige Platz.
func is_busy() -> bool:
	return _bay.is_on_shift()


## Tastenhilfe während der Schicht: [Tasten, was sie tun]. Sonst leer.
func help_lines() -> Array:
	if not _bay.is_on_shift():
		return []
	var rows := Inspection.rows(_bay.shift.rank).size()
	var lines := [["WASD", "Gehen"], ["E", "Kiste sperren"]]
	if Pad.active:
		lines.append_array([["2", "Zeile wählen"], ["3", "Zeile anstreichen"]])
	else:
		lines.append(["1–%d" % rows, "Zeile anstreichen"])
	lines.append_array([["R", "Reklamieren"], ["F", "Freigeben"]])
	return lines


func _process(_delta: float) -> void:
	if _releasing and Engine.get_physics_frames() >= _release_at:
		_releasing = false
		menu_changed.emit()
	# Der Bericht wartet, bis man zu Fuß und ohne anderes Menü dasteht.
	if not _waiting_report.is_empty() and is_visible_in_tree() and _open == &"" and _game.player.vehicle == null:
		_show_report(_waiting_report)
		_waiting_report = {}
	var busy := _bay.is_on_shift()
	_side.visible = busy
	_ring.visible = busy and _bay.scan > 0.0
	if _ring.visible:
		_ring.queue_redraw()
	var reading: bool = busy and _bay.state == InspectionBay.State.CHECKING and _bay.aimed.get("front", false)
	if reading != _slip.visible:
		_slip.visible = reading
	if not busy:
		return
	var shift := _bay.shift
	_clock.text = shift.clock_text()
	_clock.add_theme_color_override("font_color", Ui.BAD if shift.time_left < 20.0 else Ui.TEXT)
	_points.text = "%s P" % Ui.number(shift.points)
	_count.text = "LIEFERUNG %d" % (shift.checked + int(_result.is_empty()))
	_streak.text = "Serie ×%d" % shift.streak if shift.streak > 1 else ""
	_tempo.value = Inspection.tempo(shift.clock, shift.rank) if _bay.state == InspectionBay.State.CHECKING else 0.0
	if _goal_row.visible:
		_goal_count.text = "✓" if shift.goal_done else "%d/%d" % [mini(shift.goal_have(), shift.goal_need), shift.goal_need]
		_goal_count.add_theme_color_override("font_color", GOOD if shift.goal_done else Ui.TEXT)


func _input(event: InputEvent) -> void:
	if _open == &"":
		return
	if not (event is InputEventKey or event is InputEventJoypadButton) or not event.is_pressed():
		return
	# Eine gehaltene Taste bestätigt nicht gleich das nächste Fenster mit.
	if event.is_echo():
		get_viewport().set_input_as_handled()
		return
	if event.is_action("ui_accept") or event.is_action("ui_text_submit"):
		_primary.pressed.emit()
	elif event.is_action("ui_cancel"):
		_close()
	# Solange ein Fenster offen ist, erreicht keine Taste das Lager dahinter.
	get_viewport().set_input_as_handled()


## Das Pult: Laufbahn, was heute gilt, und der Knopf für die Schicht.
func open_desk() -> void:
	if _open != &"" or not is_visible_in_tree():
		return
	var career := _bay.career
	var rank := _bay.rank()
	var column := _fresh_window(&"desk", DESK_WIDTH)
	var head := Ui.row(column, 12)
	var badge := Glyph.new(&"stufe", 46)
	badge.text = str(rank)
	head.add_child(badge)
	var names := Ui.column(head, 0)
	Ui.caption(names, "Prüfplatz · Rang %d von %d" % [rank, Inspection.RANKS.size()], Ui.ACCENT)
	Ui.label(names, Ui.HEADLINE, Ui.TEXT, Ui.BOLD).text = career.title()
	_bar(column, career.rank_progress())
	var next := Ui.label(column, Ui.SMALL, Ui.MUTED)
	next.text = "Noch %s Punkte bis %s" % [Ui.number(career.points_left()), career.next_title()]
	if career.shifts > 0:
		var best := Ui.row(column, 18)
		for entry: Array in [["Schichten", Ui.number(career.shifts)], ["Beste Schicht", "%s P" % Ui.number(career.best_points)],
				["Längste Serie", str(career.best_streak)], ["Makellos", str(career.flawless)], ["Funde", "%d/%d" % [career.loot.size(), Inspection.LOOT.size()]]]:
			var cell := Ui.column(best, 0)
			Ui.caption(cell, entry[0])
			Ui.label(cell, Ui.BODY, Ui.TEXT, Ui.BOLD).text = entry[1]
	Ui.caption(column, "Dienstanweisung")
	for rule: Array in Inspection.rules(rank):
		var line := Ui.row(column, 8)
		var title := Ui.label(line, Ui.SMALL, Ui.ACCENT if rule[2] else Ui.TEXT, Ui.BOLD)
		title.text = ("NEU  " if rule[2] else "") + rule[0]
		title.custom_minimum_size.x = 150
		title.size_flags_vertical = SIZE_SHRINK_BEGIN
		_wrapped(line, rule[1], DESK_WIDTH - 158, Ui.SMALL, Ui.MUTED)
	if rank >= Inspection.SCANNER_RANK:
		Ui.caption(column, "Asservatenkammer · %d von %d" % [career.loot.size(), Inspection.LOOT.size()])
		var shelf := GridContainer.new()
		shelf.columns = 6
		shelf.add_theme_constant_override("h_separation", 6)
		shelf.add_theme_constant_override("v_separation", 6)
		column.add_child(shelf)
		for item: String in Inspection.LOOT:
			var found := item in career.loot
			var chip := Ui.panel(shelf, Ui.box(Color(Ui.ACCENT, 0.16) if found else Ui.RAISED, Ui.RADIUS_SMALL, 5, Ui.ACCENT if found else Ui.EDGE))
			chip.custom_minimum_size.x = (DESK_WIDTH - 30) / 6.0
			var name_tag := Ui.label(chip, Ui.TINY, Ui.TEXT if found else Ui.FAINT, Ui.BOLD)
			name_tag.text = item.trim_prefix("ein ") if found else "?"
			name_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if career.shifts < 2:
		Ui.caption(column, "So geht's")
		_wrapped(column, "Zeilen mit ihrer Nummer anstreichen, schlechte Kisten ansehen und mit E sperren. Dann stempeln: "
				+ "F gibt frei, R reklamiert. Jedes richtige Urteil zählt, schnelle und Serien zählen mehr.", DESK_WIDTH, Ui.SMALL, Ui.MUTED)
	if _bay.is_on_shift():
		_add_buttons(column, "Schicht beenden", _bay.end_shift, "Weiterprüfen")
	else:
		_add_buttons(column, "Schicht beginnen  ·  %s Minuten" % Shift.new().clock_text(), _bay.start_shift, "Später")
	_sounds.play(&"open")


## Feierabend: Sterne, Zahlen, Lohn und was der neue Rang bringt.
func _show_report(summary: Dictionary) -> void:
	var shift: Shift = summary.shift
	var column := _fresh_window(&"report")
	Ui.caption(column, "Feierabend am Prüfplatz", Ui.ACCENT)
	var stars := Ui.row(column, 6)
	for i in Shift.STARS.size():
		stars.add_child(Glyph.new(&"stern", 44, Ui.ACCENT if i < shift.stars() else Ui.FAINT))
	Ui.spring(stars)
	var total := Ui.column(stars, 0)
	var points := Ui.label(total, Ui.HERO, Ui.TEXT, Ui.BOLD)
	points.text = "%s Punkte" % Ui.number(shift.points)
	points.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var note := Ui.label(total, Ui.SMALL, Ui.ACCENT if summary.record else Ui.MUTED)
	note.text = "Neuer Bestwert!" if summary.record else ("Makellose Schicht" if shift.is_flawless() else "")
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var numbers := Ui.row(column, 22)
	for entry: Array in [["Geprüft", shift.checked], ["Richtig", shift.right], ["Fehler gefunden", shift.found],
			["Fehlgriffe", shift.errors], ["Längste Serie", shift.best_streak]]:
		var cell := Ui.column(numbers, 0)
		Ui.caption(cell, entry[0])
		Ui.label(cell, Ui.TITLE, Ui.TEXT, Ui.BOLD).text = str(entry[1])
	if shift.goal != &"":
		var aim := Ui.row(column, 10)
		Ui.label(aim, Ui.BODY, Ui.MUTED).text = "Schichtziel: " + shift.goal_text()
		Ui.spring(aim)
		Ui.label(aim, Ui.BODY, GOOD if shift.goal_done else Ui.FAINT, Ui.BOLD).text = "+%d P" % Shift.GOAL_BONUS if shift.goal_done else "verfehlt"
	var wage := Ui.row(column, 10)
	Ui.label(wage, Ui.BODY, Ui.MUTED).text = "Lohn"
	Ui.spring(wage)
	Ui.label(wage, Ui.HEADLINE, Ui.MONEY, Ui.BOLD).text = "+" + Ui.euro(summary.pay)
	var career := _bay.career
	if summary.rank > summary.rank_before:
		Ui.caption(column, "Befördert", Ui.ACCENT)
		Ui.label(column, Ui.HEADLINE, Ui.TEXT, Ui.BOLD).text = Inspection.rank_title(summary.rank)
		for line: String in summary.news:
			_wrapped(column, "Neu: " + line, 528, Ui.SMALL, Ui.MUTED)
	elif summary.grade > summary.grade_before:
		Ui.caption(column, "Meistergrad erreicht", Ui.ACCENT)
		Ui.label(column, Ui.HEADLINE, Ui.TEXT, Ui.BOLD).text = career.title()
		_wrapped(column, "Ab jetzt stecken öfter mehrere Fehler in einer Lieferung. Dafür steigt der Lohn.", 528, Ui.SMALL, Ui.MUTED)
	else:
		_bar(column, career.rank_progress())
		var next := Ui.label(column, Ui.SMALL, Ui.MUTED)
		next.text = "Noch %s Punkte bis %s" % [Ui.number(career.points_left()), career.next_title()]
	_add_buttons(column, "Weiter", _close)
	_sounds.play(&"level" if summary.rank > summary.rank_before or summary.grade > summary.grade_before else &"goal")


func _close() -> void:
	if _open == &"":
		return
	_open = &""
	_shade.visible = false
	_window.visible = false
	_sounds.play(&"close")
	_release_at = Engine.get_physics_frames() + 2
	_releasing = true


## Leert das Fenster und öffnet es unter diesem Namen. Antwort: die Spalte für den Inhalt.
func _fresh_window(id: StringName, width := 528.0) -> VBoxContainer:
	for child in _window.get_children():
		_window.remove_child(child)
		child.queue_free()
	_open = id
	_shade.visible = true
	_window.visible = true
	menu_changed.emit()
	var column := Ui.column(_window, 12)
	column.custom_minimum_size.x = width
	return column


func _add_buttons(column: VBoxContainer, primary: String, action: Callable, other := "") -> void:
	var buttons := Ui.row(column, 10)
	buttons.alignment = BoxContainer.ALIGNMENT_END
	if other != "":
		var second := Button.new()
		second.text = other
		second.custom_minimum_size = Vector2(120, 40)
		second.focus_mode = FOCUS_NONE
		second.pressed.connect(_close)
		buttons.add_child(second)
	_primary = Button.new()
	_primary.text = primary
	_primary.custom_minimum_size = Vector2(240, 40)
	_primary.focus_mode = FOCUS_NONE
	Ui.dress(_primary, true)
	_primary.pressed.connect(func() -> void:
		_close()
		if action != _close:
			action.call())
	buttons.add_child(_primary)


func _bar(parent: Node, part: float) -> void:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size.y = 8
	bar.max_value = 1.0
	bar.value = part
	bar.mouse_filter = MOUSE_FILTER_IGNORE
	bar.add_theme_stylebox_override("background", Ui.box(Ui.RAISED, 4))
	bar.add_theme_stylebox_override("fill", Ui.box(Ui.ACCENT, 4))
	parent.add_child(bar)


func _wrapped(parent: Node, text: String, width: float, size: int, color: Color) -> Label:
	var result := Ui.label(parent, size, color)
	result.text = text
	result.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	result.custom_minimum_size.x = width
	return result


func _on_shift_started() -> void:
	_result = {}
	_stamp.visible = false
	_verdict.visible = false
	_supplier.text = "Die erste Lieferung rollt an"
	_goal_row.visible = _bay.shift.goal != &""
	_goal.text = _bay.shift.goal_text()
	for child in _row_box.get_children():
		_row_box.remove_child(child)
		child.queue_free()
	_rows = {}
	var number := 0
	for id in Inspection.rows(_bay.shift.rank):
		number += 1
		_add_row(id, number)
	_refresh_rows()
	_sounds.play(&"rush")


func _on_arrived(delivery: Delivery) -> void:
	_result = {}
	_stamp.visible = false
	_verdict.visible = false
	_supplier.text = delivery.supplier
	for id: StringName in _rows:
		var wanted := Inspection.wanted(delivery, id)
		for i in 2:
			var shown: Array = _rows[id].values[i]
			(shown[0] as Label).text = (wanted[i][0] as String).to_upper() if i < wanted.size() else ""
			(shown[1] as Label).text = wanted[i][1] if i < wanted.size() else ""
	_express.visible = delivery.express
	_tempo.add_theme_stylebox_override("fill", Ui.box(Ui.BAD if delivery.express else Ui.ACCENT, 2))
	if delivery.express:
		_sounds.play(&"alarm")
	_slip_title.text = Goods.title(delivery.main_good())
	_slip_lines.text = CheckedPallet.slip_text(delivery)
	_refresh_rows()


## Anstriche, Zeiger und nach dem Urteil die Auflösung je Zeile.
func _refresh_rows() -> void:
	var rows := Inspection.rows(_bay.shift.rank) if _bay.shift else []
	var checking := _bay.state == InspectionBay.State.CHECKING
	for id: StringName in _rows:
		var row: Dictionary = _rows[id]
		var flagged := id in _bay.flags
		var mark: Label = row.mark
		var fill := Ui.RAISED
		var edge := Ui.EDGE
		mark.text = "✗" if flagged else ""
		mark.add_theme_color_override("font_color", Ui.BAD)
		if flagged:
			fill = Color(Ui.BAD, 0.2)
			edge = Ui.BAD
		if not _result.is_empty():
			if id in _result.missed_rows or id in _result.wrong_rows:
				fill = Color(Ui.BAD, 0.34)
				edge = Ui.BAD
				mark.text = "!" if id in _result.missed_rows else "?"
			elif flagged:
				fill = Color(GOOD, 0.2)
				edge = GOOD
				mark.text = "✓"
				mark.add_theme_color_override("font_color", GOOD)
		elif checking and Pad.active and rows.find(id) == _bay.cursor:
			edge = Ui.ACCENT
		(row.panel as PanelContainer).add_theme_stylebox_override("panel", Ui.box(fill, Ui.RADIUS_SMALL, 6, edge))
	var touched := not _bay.flags.is_empty() or (_bay.pallet != null and not _bay.pallet.marks.is_empty())
	_locked.text = str(_bay.pallet.marks.size()) if _bay.pallet else "0"
	_dress_key(_release_key, checking and not touched)
	_dress_key(_reject_key, checking and touched)
	var lesson := _bay.shift.checked if _bay.shift and _bay.career.shifts == 0 and _result.is_empty() else -1
	_hint.visible = lesson >= 0 and lesson < LESSONS.size()
	if _hint.visible:
		_hint.text = LESSONS[lesson]


func _on_judged(result: Dictionary, gained: int) -> void:
	_result = result
	_refresh_rows()
	_slip.visible = false
	_stamp.text = "FREIGEGEBEN" if result.released else "REKLAMIERT"
	var ink := GOOD if result.released else Ui.BAD
	_stamp.add_theme_color_override("font_color", ink)
	_stamp.add_theme_stylebox_override("normal", Ui.box(Color(ink, 0.12), 8, 10, ink, 3))
	_stamp.visible = true
	# Unten auf das Blatt, über die Tasten: Dort verdeckt er keine Zeile der Auflösung.
	_stamp.pivot_offset = _stamp.size / 2.0
	_stamp.position.y = _locked.global_position.y - global_position.y - 12.0
	_stamp.scale = Vector2.ONE * 2.4
	_stamp.modulate.a = 0.0
	var slam := _stamp.create_tween().set_parallel()
	slam.tween_property(_stamp, "scale", Vector2.ONE, 0.13).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	slam.tween_property(_stamp, "modulate:a", 1.0, 0.08)
	_sounds.play(&"stamp")
	_sounds.play(&"right" if result.correct else &"wrong")
	var lines: PackedStringArray = []
	var delivery := _bay.delivery
	for row: StringName in result.missed_rows:
		lines.append("Übersehen · %s: %s" % [Inspection.CHECKS[row].title, Inspection.explain(delivery, row)])
	for row: StringName in result.wrong_rows:
		lines.append("Zu Unrecht angestrichen · %s" % Inspection.CHECKS[row].title)
	if not result.missed_crates.is_empty():
		lines.append("Übersehen · %s. Sie leuchten rot." % _crates(result.missed_crates.size(), "schlechte"))
	if not result.wrong_crates.is_empty():
		lines.append("Zu Unrecht gesperrt · %s" % _crates(result.wrong_crates.size(), "gute"))
	if result.has("new_loot"):
		lines.append("Neuer Fund für die Sammlung: %s" % result.new_loot)
	elif result.has("loot"):
		lines.append("In der Kiste steckte Schmuggelware: %s" % result.loot)
	if result.correct:
		if not result.released and _bay.shift:
			lines.append("Der Fahrer: „%s“" % Inspection.excuse(delivery, _bay.shift.rank))
		if result.found > 0:
			lines.append("%s gefunden" % ("1 Fehler" if result.found == 1 else "%d Fehler" % result.found))
		if result.get("express", false):
			lines.append("Eilsendung: Tempo zählt dreifach")
		if _bay.shift and _bay.shift.streak > 1:
			lines.append("Serie ×%d" % _bay.shift.streak)
	if result.get("goal", false):
		lines.append("Schichtziel geschafft: +%d P" % Shift.GOAL_BONUS)
		_sounds.play(&"goal")
	_verdict_title.text = "%s   %s%d P" % ["Richtig geprüft" if result.correct else "Daneben",
			"+" if gained > 0 else ("−" if gained < 0 else "±"), absi(gained)]
	_verdict_title.add_theme_color_override("font_color", GOOD if result.correct else Ui.BAD)
	_verdict_lines.text = "\n".join(lines)
	_verdict_lines.visible = not lines.is_empty()
	_verdict.visible = true
	_verdict.reset_size()


static func _crates(count: int, kind: String) -> String:
	return "1 %s Kiste" % kind if count == 1 else "%d %s Kisten" % [count, kind]


func _dress_key(key: Label, strong: bool) -> void:
	key.modulate.a = 1.0 if strong else 0.4


func _add_row(id: StringName, number: int) -> void:
	var panel := Ui.panel(_row_box, Ui.box(Ui.RAISED, Ui.RADIUS_SMALL, 6, Ui.EDGE))
	panel.custom_minimum_size.y = ROW
	panel.mouse_filter = MOUSE_FILTER_IGNORE
	var line := Ui.row(panel, 8)
	var key := Ui.key(line, str(number), Ui.SMALL)
	# Die Nummer der Zeile, keine Taste: Auf dem Gamepad bleibt sie eine Zahl.
	key.remove_from_group("keycaps")
	key.text = str(number)
	var title := Ui.label(line, Ui.BODY, Ui.TEXT, Ui.BOLD)
	title.text = Inspection.CHECKS[id].title
	title.custom_minimum_size.x = 84
	title.clip_text = true
	var lines := Ui.column(line, 0)
	lines.size_flags_horizontal = SIZE_EXPAND_FILL
	lines.alignment = BoxContainer.ALIGNMENT_CENTER
	var values := []
	for i in 2:
		var pair := Ui.row(lines, 6)
		var source := Ui.caption(pair, "")
		source.custom_minimum_size.x = 102
		source.clip_text = true
		var value := Ui.label(pair, Ui.SMALL, Ui.TEXT, Ui.BOLD)
		value.size_flags_horizontal = SIZE_EXPAND_FILL
		value.clip_text = true
		values.append([source, value])
	var mark := Ui.label(line, Ui.TITLE, Ui.BAD, Ui.BOLD)
	mark.custom_minimum_size.x = 18
	mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rows[id] = {"panel": panel, "key": key, "mark": mark, "values": values}


func _build_side() -> void:
	_side = Ui.column(self, Ui.GAP)
	Ui.place(_side, PRESET_TOP_RIGHT, Rect2(-WIDTH - Ui.MARGIN, Ui.MARGIN, WIDTH, 0))
	var watch := Ui.column(Ui.panel(_side), 0)
	var top := Ui.row(watch, 10)
	_clock = Ui.label(top, Ui.HERO, Ui.TEXT, Ui.BOLD)
	_clock.custom_minimum_size.x = 84
	Ui.spring(top)
	_points = Ui.label(top, Ui.TITLE, Ui.ACCENT, Ui.BOLD)
	_points.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_points.custom_minimum_size.x = 110
	var below := Ui.row(watch, 10)
	_count = Ui.caption(below, "")
	_express = Ui.caption(below, "· Eilt · Tempo ×%d" % Inspection.EXPRESS_SPEED, Ui.BAD)
	_express.visible = false
	Ui.spring(below)
	_streak = Ui.label(below, Ui.SMALL, Ui.ACCENT, Ui.BOLD)
	_streak.custom_minimum_size.x = 80
	_streak.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	# Schmilzt, solange man prüft: Was beim Stempeln noch übrig ist, gibt es als Tempo-Bonus.
	_tempo = ProgressBar.new()
	_tempo.show_percentage = false
	_tempo.custom_minimum_size.y = 4
	_tempo.max_value = 1.0
	_tempo.mouse_filter = MOUSE_FILTER_IGNORE
	_tempo.add_theme_stylebox_override("background", Ui.box(Ui.RAISED, 2))
	_tempo.add_theme_stylebox_override("fill", Ui.box(Ui.ACCENT, 2))
	watch.add_child(_tempo)
	_goal_row = Ui.row(watch, 6)
	Ui.caption(_goal_row, "Ziel", Ui.ACCENT)
	_goal = Ui.label(_goal_row, Ui.SMALL, Ui.MUTED)
	_goal.size_flags_horizontal = SIZE_EXPAND_FILL
	_goal_count = Ui.label(_goal_row, Ui.SMALL, Ui.TEXT, Ui.BOLD)
	_goal_count.custom_minimum_size.x = 34
	_goal_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_goal_row.visible = false

	var sheet := Ui.column(Ui.panel(_side), 6)
	var head := Ui.row(sheet, 8)
	Ui.caption(head, "Prüfprotokoll")
	_supplier = Ui.label(head, Ui.SMALL, Ui.MUTED)
	_supplier.size_flags_horizontal = SIZE_EXPAND_FILL
	_supplier.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_supplier.clip_text = true
	_row_box = Ui.column(sheet, 5)
	var crates := Ui.row(sheet, 8)
	Ui.key(crates, "E", Ui.SMALL)
	Ui.label(crates, Ui.SMALL, Ui.MUTED).text = "Gesperrte Kisten"
	Ui.spring(crates)
	_locked = Ui.label(crates, Ui.BODY, Ui.TEXT, Ui.BOLD)
	_locked.text = "0"
	var keys := Ui.row(sheet, 8)
	_reject_key = Ui.key(keys, "R", Ui.SMALL, true)
	Ui.label(keys, Ui.SMALL).text = "Reklamieren"
	Ui.spring(keys)
	_release_key = Ui.key(keys, "F", Ui.SMALL, true)
	Ui.label(keys, Ui.SMALL).text = "Freigeben"
	_hint = _wrapped(sheet, "", WIDTH - 2 * Ui.PAD, Ui.SMALL, Ui.ACCENT)
	_hint.visible = false

	_stamp = Ui.label(self, Ui.HERO, GOOD, Ui.BOLD)
	_stamp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stamp.rotation_degrees = -9.0
	_stamp.visible = false
	Ui.place(_stamp, PRESET_TOP_RIGHT, Rect2(-WIDTH - Ui.MARGIN + 30, 150, WIDTH - 60, 56))


## Der Palettenschein, groß genug zum Lesen, solange man auf eine Stirnseite schaut.
func _build_slip() -> void:
	var holder := CenterContainer.new()
	holder.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(holder)
	Ui.place(holder, PRESET_CENTER_BOTTOM, Rect2(-220, -196, 440, 120))
	var paper := Ui.box(Color(0.93, 0.93, 0.9, 0.97), 6, 12, Color(0, 0, 0, 0.5))
	_slip = Ui.panel(holder, paper)
	_slip.mouse_filter = MOUSE_FILTER_IGNORE
	var column := Ui.column(_slip, 2)
	Ui.caption(column, "Palettenschein", Color(0.3, 0.3, 0.34))
	_slip_title = Ui.label(column, Ui.TITLE, Ui.INK, Ui.BOLD)
	_slip_lines = Ui.label(column, Ui.BODY + 1, Ui.INK, Ui.BOLD)
	_slip_lines.custom_minimum_size.x = 250
	_slip.visible = false


## Die Auflösung nach dem Stempel, mitten im Bild unter den Meldungen.
func _build_verdict() -> void:
	var holder := CenterContainer.new()
	holder.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(holder)
	# Etwas links der Mitte: Rechts steht das Protokoll.
	Ui.place(holder, PRESET_CENTER_TOP, Rect2(-330, 150, 600, 150))
	_verdict = Ui.panel(holder)
	_verdict.mouse_filter = MOUSE_FILTER_IGNORE
	var column := Ui.column(_verdict, 4)
	_verdict_title = Ui.label(column, Ui.TITLE, GOOD, Ui.BOLD)
	_verdict_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_verdict_lines = Ui.label(column, Ui.SMALL, Ui.TEXT)
	_verdict_lines.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_verdict_lines.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_verdict_lines.custom_minimum_size.x = 520
	_verdict.visible = false


func _build_windows() -> void:
	_shade = ColorRect.new()
	_shade.color = Color(0, 0, 0, 0.5)
	_shade.set_anchors_preset(PRESET_FULL_RECT)
	_shade.visible = false
	add_child(_shade)
	var holder := CenterContainer.new()
	holder.set_anchors_preset(PRESET_FULL_RECT)
	holder.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(holder)
	_window = Ui.panel(holder, Ui.box(Ui.SOLID, Ui.RADIUS, 22, Ui.EDGE))
	_window.visible = false


## Kreis um das Fadenkreuz, der sich füllt, solange der Durchleuchter arbeitet.
func _draw_ring() -> void:
	var middle := _ring.size / 2.0
	_ring.draw_arc(middle, 15.0, 0.0, TAU, 40, Color(1, 1, 1, 0.25), 3.0, true)
	_ring.draw_arc(middle, 15.0, -PI / 2.0, -PI / 2.0 + TAU * clampf(_bay.scan, 0.0, 1.0), 40, Ui.ACCENT, 3.0, true)
