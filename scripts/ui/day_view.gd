class_name DayView
extends Control
## Der Arbeitstag auf dem Bildschirm: rechts oben die Uhr, am Morgen und Abend darunter der Hinweis
## aufs Überspringen, abends die Bilanz und dazwischen eine kurze Blende.

## Bilanz auf oder zu: Solange sie offen ist, steuert niemand die Figur.
signal toggled
## In der Stufenfolge erscheint die nächste Stufe.
signal leveled
## Stufen vom gestrigen Feierabend, die niemand mehr gesehen hat.
signal missed(feast: Dictionary)

const WIDTH := 148.0
const HEIGHT := 46.0
## So weit unter dem oberen Rand beginnen die Auftragskarten. Der Platz bleibt immer frei, damit nichts springt.
const BELOW := Ui.MARGIN + HEIGHT + Ui.GAP
const FADE := 0.35
## So lange nimmt die frisch geöffnete Bilanz noch keine Taste an.
const PATIENCE := 0.35

var is_open := false

var _game: Game
var clock: PanelContainer
var _time: Label
var _name: Label
## Zeichen des besonderen Tages, sobald er angesagt ist.
var _sign: Glyph
var _part: Meter
var hint: PanelContainer
var _hold: Meter
var _hint_text: Label
var _shade: ColorRect
var _card: PanelContainer
var _title: Label
var _earned: Label
var _trend: Label
var _facts: Array[Label] = []
## Tagesziel: ob die Ansage vom Morgen aufging.
var _goal: PanelContainer
var _goal_sign: CenterContainer
var _goal_text: Label
var _goal_pay: Label
var _bet: PanelContainer
var _bet_text: Label
var _bet_pay: Label
var _veil: ColorRect
var _veil_text: Label
var _waited := 0.0
## Zuschlag für die ruhige Heimfahrt
var _ride_line: PanelContainer
var _record: PanelContainer
var _record_sign: Glyph
var _record_text: Label
var _record_pay: Label
var _ride_pay: Label
## Wer die Fahrt übersprungen hat, holt sie hier zurück.
var _again: Button
var _again_mark: Glyph
## Die Stufen des Tages, solange sie laufen.
var parade: LevelParade
## Die laufende Heimfahrt oder null.
var drive: DriveView
var _prep: RidePrep
var _count: Tween


func _init(game: Game) -> void:
	_game = game
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_build_clock()
	_build_card()
	_veil = ColorRect.new()
	_veil.color = Color(0.01, 0.012, 0.016)
	_veil.set_anchors_preset(PRESET_FULL_RECT)
	_veil.mouse_filter = MOUSE_FILTER_IGNORE
	_veil.modulate.a = 0.0
	_veil.hide()
	add_child(_veil)
	var middle := CenterContainer.new()
	middle.set_anchors_preset(PRESET_FULL_RECT)
	middle.mouse_filter = MOUSE_FILTER_IGNORE
	_veil.add_child(middle)
	_veil_text = Ui.label(middle, Ui.HERO, Ui.TEXT, Ui.BOLD)


func _ready() -> void:
	_prep = RidePrep.new(_game)
	add_child(_prep)
	_game.day.ended.connect(open)
	_game.day.leaving.connect(_ride)
	_game.day.stepped.connect(func(what: StringName) -> void:
		if what == &"umziehen":
			_blink())


func _build_clock() -> void:
	clock = Ui.panel(self, Ui.glass(8))
	Ui.place(clock, PRESET_TOP_RIGHT, Rect2(-WIDTH - Ui.MARGIN, Ui.MARGIN, WIDTH, HEIGHT))
	clock.mouse_filter = MOUSE_FILTER_IGNORE
	var lines := Ui.column(clock, 5)
	lines.alignment = BoxContainer.ALIGNMENT_CENTER
	var line := Ui.row(lines, 6)
	_sign = Glyph.new(&"stern", 16, Ui.ACCENT)
	_sign.size_flags_vertical = SIZE_SHRINK_CENTER
	line.add_child(_sign)
	_name = Ui.label(line, Ui.SMALL, Ui.MUTED)
	Ui.spring(line)
	_time = Ui.label(line, Ui.BODY, Ui.TEXT, Ui.BOLD)
	_part = Meter.new(3)
	lines.add_child(_part)
	hint = Ui.panel(self, Ui.glass(8))
	hint.mouse_filter = MOUSE_FILTER_IGNORE
	Ui.place(hint, PRESET_TOP_RIGHT, Rect2(-WIDTH - Ui.MARGIN, BELOW, WIDTH, HEIGHT))
	var rows := Ui.column(hint, 5)
	var row := Ui.row(rows, 7)
	Ui.key(row, "skip_way")
	_hint_text = Ui.label(row, Ui.SMALL, Ui.MUTED)
	_hint_text.text = "Abkürzen"
	_hold = Meter.new(3)
	rows.add_child(_hold)
	hint.hide()


func _build_card() -> void:
	_shade = ColorRect.new()
	_shade.color = Color(0, 0, 0, 0.45)
	_shade.set_anchors_preset(PRESET_FULL_RECT)
	_shade.hide()
	add_child(_shade)
	var middle := CenterContainer.new()
	middle.set_anchors_preset(PRESET_FULL_RECT)
	middle.mouse_filter = MOUSE_FILTER_IGNORE
	_shade.add_child(middle)
	_card = Ui.panel(middle, Ui.glass(24))
	_card.custom_minimum_size.x = 380
	var lines := Ui.column(_card, 14)
	_title = Ui.caption(lines, "")
	var sum := Ui.column(lines, 0)
	_earned = Ui.label(sum, Ui.HERO, Ui.MONEY, Ui.BOLD)
	_trend = Ui.label(sum, Ui.SMALL, Ui.MUTED)
	var facts := Ui.row(lines, 10)
	for text: String in ["Aufträge", "Selbst", "Kisten"]:
		var box := Ui.panel(facts, Ui.box(Ui.RAISED, Ui.RADIUS_SMALL, 10))
		box.size_flags_horizontal = SIZE_EXPAND_FILL
		var cell := Ui.column(box, 0)
		_facts.append(Ui.label(cell, Ui.TITLE, Ui.TEXT, Ui.BOLD))
		Ui.label(cell, Ui.SMALL, Ui.MUTED).text = text
	_goal = Ui.panel(lines, Ui.box(Ui.RAISED, Ui.RADIUS_SMALL, 10))
	var row := Ui.row(_goal, 8)
	_goal_sign = CenterContainer.new()
	row.add_child(_goal_sign)
	_goal_text = Ui.label(row, Ui.BODY, Ui.TEXT)
	Ui.spring(row)
	_goal_pay = Ui.label(row, Ui.BODY, Ui.MONEY, Ui.BOLD)
	_record = Ui.panel(lines, Ui.box(Ui.RAISED, Ui.RADIUS_SMALL, 10))
	var best := Ui.row(_record, 8)
	_record_sign = Glyph.new(&"stern", 22)
	best.add_child(_record_sign)
	_record_text = Ui.label(best, Ui.BODY, Ui.TEXT)
	Ui.spring(best)
	_record_pay = Ui.label(best, Ui.BODY, Ui.MONEY, Ui.BOLD)
	_bet = Ui.panel(lines, Ui.box(Ui.RAISED, Ui.RADIUS_SMALL, 10))
	var wager := Ui.row(_bet, 8)
	wager.add_child(Glyph.new(&"worte", 22))
	_bet_text = Ui.label(wager, Ui.BODY, Ui.TEXT)
	Ui.spring(wager)
	_bet_pay = Ui.label(wager, Ui.BODY, Ui.MONEY, Ui.BOLD)
	_ride_line = Ui.panel(lines, Ui.box(Ui.RAISED, Ui.RADIUS_SMALL, 10))
	var ride := Ui.row(_ride_line, 8)
	ride.add_child(Glyph.new(&"auto", 22))
	Ui.label(ride, Ui.BODY, Ui.TEXT).text = "Ruhige Heimfahrt"
	Ui.spring(ride)
	_ride_pay = Ui.label(ride, Ui.BODY, Ui.MONEY, Ui.BOLD)
	_again = Button.new()
	_again.focus_mode = FOCUS_NONE
	_again.custom_minimum_size.y = 40
	_again.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	Ui.dress(_again, false)
	_again.pressed.connect(switch_ride)
	lines.add_child(_again)
	var choice := Ui.row(_again, 9)
	# So breit wie sein Inhalt, in jeder Sprache und Schriftgröße.
	choice.minimum_size_changed.connect(func() -> void: _again.custom_minimum_size.x = choice.get_combined_minimum_size().x + 20)
	choice.set_anchors_preset(PRESET_FULL_RECT)
	choice.offset_left = 10
	choice.offset_right = -10
	choice.mouse_filter = MOUSE_FILTER_IGNORE
	choice.add_child(Glyph.new(&"auto", 22))
	Ui.label(choice, Ui.BODY, Ui.TEXT).text = "Morgen selbst nach Hause fahren"
	Ui.spring(choice)
	_again_mark = Glyph.new(&"haken", 20, Ui.MONEY)
	choice.add_child(_again_mark)
	Ui.key(choice, "W")
	for part in choice.get_children():
		(part as Control).size_flags_vertical = SIZE_SHRINK_CENTER
		(part as Control).mouse_filter = MOUSE_FILTER_IGNORE
	var button := Button.new()
	button.focus_mode = FOCUS_NONE
	button.custom_minimum_size.y = 42
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	Ui.dress(button, true)
	button.text = "Nächster Tag"
	button.pressed.connect(proceed)
	lines.add_child(button)


## Jedes Bild. quiet: Laden oder Planung brauchen den Platz.
func tick(delta: float, quiet: bool) -> void:
	_prep.tick()
	var day := _game.day
	_waited += delta
	if day.feast and parade == null and drive == null and not is_open and day.phase == Day.Phase.MORNING and _game.player.has_control():
		missed.emit(day.feast)
		day.feast = {}
	clock.visible = not quiet and drive == null and not is_open
	hint.visible = drive != null and not quiet or not quiet and not is_open and day.running and day.can_skip() \
			and _game.player.has_control() and not _veil.visible or parade != null
	if hint.visible:
		# Bei der Arbeit hängen dort die Auftragskarten.
		if drive == null:
			var beside := day.is_working()
			Ui.place(hint, PRESET_TOP_RIGHT, Rect2((-WIDTH - Ui.MARGIN) - (WIDTH + Ui.GAP if beside else 0.0), Ui.MARGIN if beside else BELOW, WIDTH, HEIGHT))
		_hint_text.text = "Überspringen" if parade or day.tour.is_on() and not drive else "Abkürzen"
		# Über der Abdunklung und hell, denn jetzt braucht man ihn.
		Ui.tint(_hint_text, Ui.TEXT if parade else Ui.MUTED)
		_hold.show_value(drive.skipping if drive else day.skipping, false)
	# Fünf-Minuten-Schritte: Eine Uhr, die jede Sekunde springt, macht nervös.
	var text := Day.clock_text(floorf(day.minutes / 5.0) * 5.0)
	if _time.text != text:
		_time.text = text
		_part.show_value(day.part())
	var sign: StringName = Variety.day_data(_game.progress.variety.today).sign
	_sign.visible = sign != &"" and day.is_working()
	if _sign.visible:
		_sign.id = sign
	var name_now := tr("Feierabend") if day.is_over() and day.is_working() else tr("Tag %d") % day.number
	if _name.text != name_now:
		_name.text = name_now
		Ui.tint(_name, Ui.ACCENT if day.is_over() and day.is_working() else Ui.MUTED)


## Von hier an fährt man selbst nach Hause, bis die Bilanz aufgeht.
func _ride(route: Drive) -> void:
	drive = DriveView.new(_game, route, _prep.take(route))
	add_child(drive)
	move_child(drive, 0)
	if _game.day.feast:
		drive.parade = _start_parade(drive)
	Ui.place(hint, PRESET_BOTTOM_RIGHT, Rect2(-WIDTH - Ui.MARGIN, -Ui.MARGIN - HEIGHT, WIDTH, HEIGHT))
	toggled.emit()
	drive.arrived.connect(func(calm: float) -> void:
		drive.queue_free()
		drive = null
		Ui.place(hint, PRESET_TOP_RIGHT, Rect2(-WIDTH - Ui.MARGIN, BELOW, WIDTH, HEIGHT))
		_game.day.come_home(calm))


## Feiert die Stufen von heute; danach sind sie abgehakt.
func _start_parade(on: Control) -> LevelParade:
	parade = LevelParade.new(_game.day.feast)
	parade.stepped.connect(leveled.emit)
	parade.finished.connect(func() -> void:
		parade.queue_free()
		parade = null
		_game.day.feast = {})
	on.add_child(parade)
	move_child(hint, -1)
	return parade


func open(result: Dictionary) -> void:
	is_open = true
	_waited = 0.0
	_title.text = (tr("Tag %d geschafft") % result.number).to_upper()
	var amounts := [result.shipped, result.own, result.crates]
	for i in _facts.size():
		_facts[i].text = Ui.number(amounts[i])
	var before: int = result.before.get("earned", 0)
	_trend.visible = before > 0
	if before > 0:
		var change := roundi((float(result.earned) / before - 1.0) * 100.0)
		_trend.text = tr("%s%d %% zu gestern") % ["+" if change >= 0 else "−", absi(change)]
		Ui.tint(_trend, Ui.MONEY if change >= 0 else Ui.BAD)
	_show_goal(result.get("goal", {}))
	var bet: Dictionary = result.get("bet", {})
	_bet.visible = not bet.is_empty()
	if bet:
		_bet_text.text = bet.text
		_bet_pay.text = ("+" if bet.won else "") + Ui.euro(bet.pay)
		Ui.tint(_bet_pay, Ui.MONEY if bet.won else Ui.BAD)
	_show_record(result.get("record", {}))
	_ride_line.visible = result.has("ride")
	if result.has("ride"):
		_ride_pay.text = "+" + Ui.euro(result.ride)
	_again.visible = not _game.day.rides
	_again_mark.modulate.a = 0.0
	_shade.show()
	_shade.modulate.a = 0.0
	_count = create_tween()
	_count.tween_property(_shade, "modulate:a", 1.0, 0.2)
	_count.tween_method(func(value: float) -> void: _earned.text = "+" + Ui.euro(roundi(value)), 0.0, float(result.earned), 0.7).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	toggled.emit()
	if _game.day.feast:
		# Ohne Fahrt: erst die Stufen, dann die Bilanz.
		_card.hide()
		_count.pause()
		_shade.modulate.a = 1.0
		_start_parade(self).finished.connect(func() -> void:
			_waited = 0.0
			_card.show()
			_count.play())


func _show_record(record: Dictionary) -> void:
	_record.visible = not record.is_empty()
	if record.is_empty():
		return
	_record_sign.color = Rarities.MEDALS[record.medals - 1].color if record.medals > 0 else Ui.MUTED
	_record_sign.queue_redraw()
	if Variety.is_twin(record.day):
		_record_text.text = tr("Doppeltag: %d von %d Marken") % [record.value, Rarities.MEDALS.size()]
	else:
		_record_text.text = tr("Tagesrekord: %d %s") % [record.value, tr(DayRecords.COUNTS[DayRecords.counts(record.day)].unit)]
	_record_pay.text = "+" + Ui.euro(record.pay) if record.pay > 0 else ""


func _show_goal(goal: Dictionary) -> void:
	_goal.visible = not goal.is_empty()
	if goal.is_empty():
		return
	var focus: Dictionary = Briefing.FOCUS[goal.focus]
	for old in _goal_sign.get_children():
		old.queue_free()
	_goal_text.text = tr("%d von %d %s") % [goal.done, goal.target, tr(focus.unit)]
	var done: bool = goal.done >= goal.target
	# Verfehlt: grau, sonst sagt der Haken der Sorgfalt das Gegenteil vom Wort daneben.
	var sign := Glyph.new(focus.sign, 22)
	sign.modulate = Color.WHITE if done else Color(0.6, 0.6, 0.65, 0.55)
	_goal_sign.add_child(sign)
	_goal_pay.text = "+" + Ui.euro(goal.bonus) if done else tr("verfehlt")
	Ui.tint(_goal_pay, Ui.MONEY if done else Ui.BAD)


func switch_ride() -> void:
	if is_open and _again.visible and parade == null:
		_game.day.rides = not _game.day.rides
		_again_mark.modulate.a = 1.0 if _game.day.rides else 0.0


func proceed() -> void:
	if parade:
		parade.press()
		return
	if not is_open or _waited < PATIENCE:
		return
	is_open = false
	_count.kill()
	_veil_text.text = tr("Tag %d") % (_game.day.number + 1)
	_veil.show()
	var tween := create_tween()
	tween.tween_property(_veil, "modulate:a", 1.0, FADE)
	tween.tween_callback(func() -> void:
		_shade.hide()
		_game.day.go_on())
	tween.tween_interval(0.45)
	tween.tween_callback(toggled.emit)
	tween.tween_property(_veil, "modulate:a", 0.0, FADE)
	tween.tween_callback(_veil.hide)


## Beim Umziehen wird es kurz dunkel.
func _blink() -> void:
	_veil_text.text = ""
	_veil.show()
	var tween := create_tween()
	tween.tween_interval(Day.CHANGE_TIME * 0.35)
	tween.tween_property(_veil, "modulate:a", 0.94, Day.CHANGE_TIME * 0.25)
	tween.tween_property(_veil, "modulate:a", 0.0, Day.CHANGE_TIME * 0.4)
	tween.tween_callback(_veil.hide)
