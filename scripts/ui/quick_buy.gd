class_name QuickBuy
extends Button
## Der lohnendste Ausbau, ohne den Laden zu öffnen: Wirkung, Preis und wie viel davon schon da ist.
## Taste halten kauft ihn, in jeder Ansicht; wer weiter hält, kauft gleich den nächsten.

signal bought(done: bool)

const HOLD := 0.45
## Erst ein so viel besseres Angebot verdrängt das gezeigte, sonst springt der Name hin und her.
const LEAD := 1.3
const RETHINK := 1.0

var id := &""

var _game: Game
var _held := 0.0
var _armed := false
var _rethink := 0.0
var _flash := 0.0
var _drawn := false
var _title: Label
var _effect: Label
var _price: Label
var _saved: Meter


func _init(game: Game) -> void:
	_game = game
	focus_mode = FOCUS_NONE
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	custom_minimum_size.y = 54
	pressed.connect(_buy)
	var line := Ui.row(self, 8)
	line.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 7)
	line.offset_bottom = -9
	Ui.key(line, "B")
	var lines := Ui.column(line, -3)
	lines.size_flags_horizontal = SIZE_EXPAND_FILL
	lines.alignment = BoxContainer.ALIGNMENT_CENTER
	_title = Ui.label(lines, Ui.SMALL, Ui.TEXT, Ui.BOLD)
	_effect = Ui.label(lines, Ui.SMALL, Ui.MUTED)
	for label: Label in [_title, _effect]:
		label.clip_text = true
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_price = Ui.label(line, Ui.SMALL, Ui.ACCENT, Ui.BOLD)
	_price.size_flags_vertical = SIZE_SHRINK_CENTER
	_saved = Meter.new(3.0)
	add_child(_saved)
	_saved.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE, PRESET_MODE_MINSIZE, 6)


func affordable() -> bool:
	return id != &"" and _game.money >= _game.progress.price(id)


func is_holding() -> bool:
	return _armed


## Jedes Bild. free: Die Taste gehört gerade dem Spiel und keinem Fenster.
func tick(delta: float, free: bool) -> void:
	_rethink -= delta
	if _rethink <= 0.0 and not _armed:
		_choose()
	if free and visible and Input.is_action_just_pressed("quick_buy"):
		if affordable():
			_armed = true
			_held = 0.0
		else:
			bought.emit(false)
			_game.message.emit("Für „%s“ fehlen noch %s." % [_title.text, Ui.euro(_game.progress.price(id) - _game.money)])
	if _armed and (not free or not Input.is_action_pressed("quick_buy")):
		_armed = false
	if _armed:
		_held += delta
		if _held >= HOLD:
			_held = 0.0
			# Reicht das Geld nicht für den nächsten, hört es still auf.
			_armed = _buy() and affordable()
	elif _held > 0.0:
		_held = maxf(_held - delta * 3.0, 0.0)
	_flash = move_toward(_flash, 0.0, delta * 2.5)
	if _held > 0.0 or _flash > 0.0 or _drawn:
		queue_redraw()


func _draw() -> void:
	_drawn = _held > 0.0 or _flash > 0.0
	if _held > 0.0:
		draw_style_box(Ui.box(Color(Ui.ACCENT, 0.35), Ui.RADIUS_SMALL), Rect2(Vector2.ZERO, Vector2(size.x * minf(_held / HOLD, 1.0), size.y)))
	if _flash > 0.0:
		draw_style_box(Ui.box(Color(Ui.MONEY, 0.5 * _flash), Ui.RADIUS_SMALL), Rect2(Vector2.ZERO, size))


## Zehnmal in der Sekunde.
func refresh() -> void:
	var progress := _game.progress
	if id == &"" or not progress.is_open(id):
		_choose()
	visible = id != &""
	if not visible:
		return
	var price := progress.price(id)
	var ready_now := affordable()
	_title.text = Progress.UPGRADES[id].name
	_effect.text = progress.effect(id, progress.count(id) + 1)
	_price.text = Ui.euro(price)
	_price.add_theme_color_override("font_color", Ui.ACCENT if ready_now else Ui.MUTED)
	_saved.color = Ui.MONEY if ready_now else Ui.ACCENT
	_saved.show_value(minf(float(_game.money) / price, 1.0))


func _choose() -> void:
	_rethink = RETHINK
	var progress := _game.progress
	var earning := _game.report.per_minute() / 60.0
	var best := progress.best_buy(_game.money, earning)
	if best == &"":
		# Noch nichts verdient: das Billigste.
		best = progress.cheapest()
	elif id != &"" and id != best and progress.is_open(id) and affordable() == (_game.money >= progress.price(best)) \
			and progress.payback(id, earning) < progress.payback(best, earning) * LEAD:
		return
	id = best


func _buy() -> bool:
	var what := id
	var progress := _game.progress
	var done := what != &"" and _game.buy_upgrade(what)
	bought.emit(done)
	if done:
		_flash = 1.0
		if Tuning.news(what, progress.count(what)) == "":
			_game.message.emit("%s: %s" % [Progress.UPGRADES[what].name, progress.effect(what, progress.count(what))])
		_choose()
		refresh()
	return done
