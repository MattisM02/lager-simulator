class_name DayView
extends Control
## Der Arbeitstag auf dem Bildschirm: rechts oben die Uhr, am Morgen und Abend darunter der Hinweis
## aufs Überspringen, am Auto der Feierabend (EveningView) und dazwischen eine kurze Blende.

## Feierabend auf oder zu: Solange er offen ist, steuert niemand die Figur.
signal toggled
## Der Feierabend braucht einen Ton aus Sounds.
signal rang(id: StringName)
## Stufen vom gestrigen Feierabend, die niemand mehr gesehen hat.
signal missed(feast: Dictionary)

const WIDTH := 148.0
const HEIGHT := 46.0
## So weit unter dem oberen Rand beginnen die Auftragskarten. Der Platz bleibt immer frei, damit nichts springt.
const BELOW := Ui.MARGIN + HEIGHT + Ui.GAP
const FADE := 0.35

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
var _veil: ColorRect
var _veil_text: Label
## Geld und Stufen des Tages, solange sie zu sehen sind.
var evening: EveningView


func _init(game: Game) -> void:
	_game = game
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_build_clock()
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
	_game.day.ended.connect(open)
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


## Jedes Bild. quiet: Laden oder Planung brauchen den Platz.
func tick(quiet: bool) -> void:
	var day := _game.day
	if day.feast and not is_open and day.phase == Day.Phase.MORNING and _game.player.has_control():
		missed.emit(day.feast)
		day.feast = {}
	clock.visible = not quiet and not is_open
	hint.visible = not quiet and not is_open and day.running and day.can_skip() and _game.player.has_control() and not _veil.visible
	if hint.visible:
		# Bei der Arbeit hängen dort die Auftragskarten.
		var beside := day.is_working()
		Ui.place(hint, PRESET_TOP_RIGHT, Rect2((-WIDTH - Ui.MARGIN) - (WIDTH + Ui.GAP if beside else 0.0), Ui.MARGIN if beside else BELOW, WIDTH, HEIGHT))
		_hint_text.text = "Überspringen" if day.tour.is_on() else "Abkürzen"
		_hold.show_value(day.skipping, false)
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


func open(result: Dictionary) -> void:
	is_open = true
	evening = EveningView.new(result)
	evening.rang.connect(rang.emit)
	evening.finished.connect(_go_on)
	add_child(evening)
	# Unter der Blende in den nächsten Tag.
	move_child(evening, 0)
	toggled.emit()


func proceed() -> void:
	if is_open:
		evening.press()


func _go_on() -> void:
	_game.day.feast = {}
	is_open = false
	_veil_text.text = tr("Tag %d") % (_game.day.number + 1)
	_veil.show()
	var tween := create_tween()
	tween.tween_property(_veil, "modulate:a", 1.0, FADE)
	tween.tween_callback(func() -> void:
		evening.queue_free()
		evening = null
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
