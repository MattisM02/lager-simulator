class_name StatusColumn
extends VBoxContainer
## Links oben: Kontostand, Lagerstufe, Ziel, der Weg zu den Ausbauten und die laufende Serie.
## Die Serie steht zuunterst, damit ihr Kommen und Gehen nichts verschiebt.

signal shop_wanted
## Ein Schritt zum ersten Auftrag ist geschafft.
signal stepped

const WIDTH := 300.0
## So lange steht eine Karte in der Ich-Ansicht noch da, nachdem sich auf ihr etwas getan hat.
const CALM := 6.0

## Hinter dem Startbild auch zeigen, was sonst erst mit einer Serie erscheint.
var warm := false

var _game: Game
var _shown_money := 0.0
var _money_text := ""
## Richtung, in die der Kontostand gerade läuft: färbt die Zahl.
var _trend := 0
var _money: Label
var _money_tween: Tween
var _coin: Glyph
var _rate: Label
var _level := 0
var _badge: Glyph
var _level_title: Label
var _xp_left: Label
var _xp: Meter
## Sterne aus Umzügen, neben dem Balken; ohne Sterne nicht da.
var _star: Glyph
var _stars: Label
var _goal_caption: Label
var _step := 0
var _goal_text: Label
var _goal_reward: Label
var _goal_value: Label
var _goal: Meter
var _shop: Button
var _offers: Label
var quick: QuickBuy
var _offers_tween: Tween
var _streak: PanelContainer
var _streak_factor: Label
var _streak_text: Label
var _streak_time: Meter
var _streak_seconds := -1
## Stufe, Ziel und Laden: restliche Sekunden, bis sie in der Ich-Ansicht ausblenden.
var _awake: Dictionary[Control, float] = {}
## Was auf der Karte zuletzt stand; ändert es sich, taucht sie wieder auf.
var _news: Dictionary[Control, int] = {}
## Steht für die ausgeblendete Ladenkarte auf dem Kontostand: Taste und Zahl der Angebote.
var _hint: HBoxContainer
var _hint_count: Label


func _init(game: Game) -> void:
	_game = game
	custom_minimum_size.x = WIDTH
	add_theme_constant_override("separation", Ui.GAP)
	mouse_filter = MOUSE_FILTER_IGNORE
	_build_money()
	_build_level()
	_build_goal()
	_build_shop()
	_build_streak()


func _build_money() -> void:
	var card := Ui.panel(self)
	card.custom_minimum_size.y = 78
	var line := Ui.row(card, 10)
	_coin = Glyph.new(&"muenze", 38)
	line.add_child(_coin)
	var lines := Ui.column(line, -3)
	lines.alignment = BoxContainer.ALIGNMENT_CENTER
	_money = Ui.label(lines, Ui.HERO, Ui.TEXT, Ui.BOLD)
	_rate = Ui.label(lines, Ui.SMALL, Ui.MONEY)
	var over := Control.new()
	over.mouse_filter = MOUSE_FILTER_IGNORE
	card.add_child(over)
	_hint = Ui.row(over, 5)
	Ui.key(_hint, "U")
	_hint_count = Ui.label(_hint, Ui.SMALL, Ui.ACCENT, Ui.BOLD)
	_hint.set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT, PRESET_MODE_MINSIZE)
	_hint.grow_horizontal = GROW_DIRECTION_BEGIN
	_hint.grow_vertical = GROW_DIRECTION_BEGIN
	_hint.modulate.a = 0.0


func _build_level() -> void:
	var card := Ui.panel(self)
	_awake[card] = CALM
	var line := Ui.row(card, 10)
	_badge = Glyph.new(&"stufe", 34)
	line.add_child(_badge)
	var lines := Ui.column(line, 5)
	lines.size_flags_horizontal = SIZE_EXPAND_FILL
	lines.alignment = BoxContainer.ALIGNMENT_CENTER
	var top := Ui.row(lines)
	_level_title = Ui.label(top, Ui.BODY, Ui.TEXT, Ui.BOLD)
	Ui.spring(top)
	_xp_left = Ui.label(top, Ui.SMALL, Ui.MUTED)
	var bottom := Ui.row(lines, 4)
	_xp = Meter.new(6)
	bottom.add_child(_xp)
	_star = Glyph.new(&"stern", 13)
	bottom.add_child(_star)
	_stars = Ui.label(bottom, Ui.SMALL, Ui.ACCENT, Ui.BOLD)


func _build_goal() -> void:
	var card := Ui.panel(self)
	_awake[card] = CALM
	var lines := Ui.column(card, 4)
	var top := Ui.row(lines, 6)
	top.add_child(Glyph.new(&"ziel", 14))
	_goal_caption = Ui.caption(top, "Ziel", Ui.ACCENT)
	Ui.spring(top)
	_goal_reward = Ui.label(top, Ui.SMALL, Ui.MONEY, Ui.BOLD)
	_goal_text = Ui.label(lines, Ui.BODY)
	_goal_text.clip_text = true
	_goal_text.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var bottom := Ui.row(lines, 10)
	_goal = Meter.new(6, Ui.MONEY)
	bottom.add_child(_goal)
	_goal_value = Ui.label(bottom, Ui.SMALL, Ui.MUTED)


func _build_shop() -> void:
	_shop = Button.new()
	_shop.focus_mode = FOCUS_NONE
	_shop.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	_shop.add_theme_stylebox_override("normal", Ui.glass())
	_shop.add_theme_stylebox_override("pressed", Ui.glass())
	_shop.add_theme_stylebox_override("hover", Ui.glass(Ui.PAD, Ui.ACCENT))
	_shop.pressed.connect(shop_wanted.emit)
	add_child(_shop)
	_awake[_shop] = CALM
	var line := Ui.row(_shop, 10)
	line.set_anchors_and_offsets_preset(PRESET_TOP_WIDE, PRESET_MODE_MINSIZE, 12)
	line.offset_bottom = 34
	Ui.key(line, "U")
	var title := Ui.label(line, Ui.BODY, Ui.TEXT, Ui.BOLD)
	title.text = "Ausbauten"
	Ui.spring(line)
	_offers = Ui.label(line, Ui.SMALL, Ui.INK, Ui.BOLD)
	_offers.add_theme_stylebox_override("normal", Ui.box(Ui.ACCENT, 10, 0))
	_offers.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_offers.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_offers.custom_minimum_size = Vector2(96, 22)
	_offers.size_flags_vertical = SIZE_SHRINK_CENTER
	_offers.visible = false
	quick = QuickBuy.new(_game)
	_shop.add_child(quick)
	quick.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE, PRESET_MODE_MINSIZE, 6)
	_shop.custom_minimum_size.y = 104


func _build_streak() -> void:
	_streak = Ui.panel(self, Ui.glass(Ui.PAD, Color(Ui.ACCENT, 0.7)))
	_streak.visible = false
	var line := Ui.row(_streak, 10)
	line.add_child(Glyph.new(&"serie", 26))
	_streak_factor = Ui.label(line, Ui.TITLE, Ui.ACCENT, Ui.BOLD)
	_streak_factor.custom_minimum_size.x = 48
	var lines := Ui.column(line, 5)
	lines.size_flags_horizontal = SIZE_EXPAND_FILL
	lines.alignment = BoxContainer.ALIGNMENT_CENTER
	_streak_text = Ui.label(lines, Ui.SMALL, Ui.MUTED)
	_streak_time = Meter.new(5)
	lines.add_child(_streak_time)


## Holt alle Karten zurück.
func wake() -> void:
	for card in _awake:
		_awake[card] = CALM


## Beim Laufen und Fahren blenden Stufe, Ziel und Laden aus, solange sich dort nichts tut. Nichts rückt nach.
func fade(playing: bool, delta: float) -> void:
	# Wer neu ist, behält sein erstes Ziel vor Augen.
	if not playing or warm or _game.progress.goal == 0:
		wake()
	if quick.is_holding():
		_awake[_shop] = CALM
	for card in _awake:
		_awake[card] = maxf(_awake[card] - delta, 0.0)
		card.modulate.a = move_toward(card.modulate.a, 1.0 if _awake[card] > 0.0 else 0.0, delta * (5.0 if _awake[card] > 0.0 else 1.2))
	_hint.modulate.a = 1.0 - _shop.modulate.a if _offers.visible else 0.0


## Mehr Angebote, XP oder Fortschritt am Ziel: Die Karte zeigt sich wieder.
func _tell(card: Control, news: int) -> void:
	if _news.get(card, news) != news:
		_awake[card] = CALM
	_news[card] = news


## Ohne Hochzählen, etwa beim Start.
func set_money(value: int) -> void:
	_shown_money = value
	_write_money()


## Jedes Bild: Der Kontostand zählt sichtbar zum Ziel, die Zeit der Serie läuft ab.
func tick(delta: float, money: int) -> void:
	var gap := money - _shown_money
	if gap != 0.0:
		_shown_money = move_toward(_shown_money, money, maxf(absf(gap) * 6.0, 40.0) * delta)
		_write_money()
	_show_trend(0 if absf(gap) < 1.0 else signi(roundi(gap)))
	var progress := _game.progress
	var running := progress.streak > 0
	if _streak.visible != (running or warm):
		_streak.visible = running or warm
		if running:
			_pop(_streak, 1.12)
	if running:
		_streak_time.show_value(snappedf(progress.streak_left / Progress.STREAK_TIME, 0.004), false)
		if ceili(progress.streak_left) != _streak_seconds:
			_streak_seconds = ceili(progress.streak_left)
			_streak_factor.text = "×" + ("%.1f" % progress.streak_factor()).replace(".", ",")
			_streak_text.text = "Serie %d · noch %d s" % [progress.streak, _streak_seconds]


## Am Anfang ist "0 / 1" keine Hilfe: Die Karte führt durch den ersten Auftrag.
func _show_first_order() -> int:
	var now := Guide.first_order(_game)
	_goal_caption.text = "ERSTER AUFTRAG"
	_goal_text.text = now[0]
	_goal_value.text = "Schritt %d / %d" % [now[1] + 1, Guide.FIRST_STEPS]
	_goal.show_value((now[1] + now[2]) / Guide.FIRST_STEPS)
	if now[1] > _step:
		_pop(_goal_text, 1.12)
		stepped.emit()
	_step = maxi(_step, now[1])
	return hash(now)


## Zehnmal in der Sekunde: alles, was sich nur mit dem Spielstand ändert.
func refresh(offers: int) -> void:
	var progress := _game.progress
	var rate := progress.idle_income()
	_rate.visible = rate > 0.0
	_rate.text = Ui.rate(rate) + " von allein"
	_level_title.text = "Lagerstufe %d" % progress.level
	_badge.text = str(progress.level)
	_xp_left.text = "noch %s XP" % Ui.short(progress.xp_needed() - progress.xp)
	var part := float(progress.xp) / progress.xp_needed()
	if progress.level > _level and _level > 0:
		_xp.wrap_to(part)
		_pop(_badge, 1.5)
	else:
		_xp.show_value(part)
	_level = progress.level
	_star.visible = progress.stars > 0
	_stars.visible = progress.stars > 0
	_stars.text = str(progress.stars)
	var goal := progress.current_goal()
	_goal_caption.text = "NEUSTART %d / %d" % [progress.fresh + 1, Progress.FRESH.size()] if progress.is_fresh() else "AUFGABE" if progress.has_task() else "ZIEL"
	_goal_text.text = goal.text
	_goal_reward.text = "+" + Ui.euro(goal.reward)
	var value := mini(progress.goal_value(), goal.target)
	_goal_value.text = "%s / %s" % [Ui.short(value), Ui.short(goal.target)]
	if progress.goal == 0:
		value = _show_first_order()
	else:
		_goal.show_value(float(value) / goal.target)
	_tell(_awake.keys()[0], progress.level * 1000000 + progress.xp)
	_tell(_awake.keys()[1], hash([progress.goal, progress.fresh, value]))
	_tell(_shop, hash([offers, quick.id if quick.affordable() else &""]))
	quick.refresh()
	_shop.custom_minimum_size.y = 104 if quick.visible else 44
	_hint_count.text = str(offers)
	if _offers.visible != (offers > 0):
		_offers.visible = offers > 0
		if _offers_tween:
			_offers_tween.kill()
		_offers.modulate.a = 1.0
		if offers > 0:
			_offers_tween = _offers.create_tween().set_loops()
			_offers_tween.tween_property(_offers, "modulate:a", 0.55, 0.7).set_trans(Tween.TRANS_SINE)
			_offers_tween.tween_property(_offers, "modulate:a", 1.0, 0.7).set_trans(Tween.TRANS_SINE)
	_offers.text = "%d kaufbar" % offers


## Wohin Münzen fliegen.
func money_spot() -> Vector2:
	return _coin.get_global_rect().get_center()


## Geld ist angekommen: Münze und Zahl federn kurz.
func pop_money() -> void:
	_pop(_coin, 1.35)
	_pop(_money, 1.08)


func _write_money() -> void:
	var text := Ui.euro(roundi(_shown_money))
	if text != _money_text:
		_money_text = text
		_money.text = text


func _show_trend(trend: int) -> void:
	if trend == _trend:
		return
	_trend = trend
	if _money_tween:
		_money_tween.kill()
	if trend == 0:
		_money_tween = _money.create_tween()
		_money_tween.tween_property(_money, "theme_override_colors/font_color", Ui.TEXT, 0.5)
	else:
		Ui.tint(_money, Ui.MONEY if trend > 0 else Ui.BAD)


func _pop(control: Control, peak: float) -> void:
	control.pivot_offset = control.size / 2
	var tween := control.create_tween()
	tween.tween_property(control, "scale", Vector2(peak, peak), 0.08).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(control, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
