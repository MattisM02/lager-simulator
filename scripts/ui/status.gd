class_name StatusColumn
extends VBoxContainer
## Links oben: Kontostand mit Lagerstufe, der Weg zu den Ausbauten, das Ziel und die laufende Serie.
## Je Karte nur eine Aussage; was ein Balken zeigt, steht nicht noch einmal daneben.
## Die Serie steht zuunterst, damit ihr Kommen und Gehen nichts verschiebt.

signal shop_wanted
## Ein Schritt zum ersten Auftrag ist geschafft.
signal stepped


## Ein Punkt für jede Lagerstufe, die heute schon verdient ist und am Feierabend kommt.
class LevelDots extends Control:
	const MOST := 5
	const DOT := 6.0
	const APART := 8.0
	var count := 0
	## So hell leuchtet der neueste gerade auf, 0 bis 1.
	var glow := 0.0:
		set(value):
			glow = value
			queue_redraw()
	var _tween: Tween

	func _init() -> void:
		custom_minimum_size = Vector2(APART * MOST, DOT)
		size = custom_minimum_size
		mouse_filter = MOUSE_FILTER_IGNORE
		hide()

	func show_count(value: int, wait := 0.0) -> void:
		var more := value > count
		count = value
		visible = count > 0
		if _tween:
			_tween.kill()
		glow = 0.0
		if more and count <= MOST and is_visible_in_tree():
			_tween = create_tween()
			_tween.tween_interval(wait)
			_tween.tween_property(self, "glow", 1.0, 0.12)
			_tween.tween_property(self, "glow", 0.0, 0.7)
		queue_redraw()

	func _draw() -> void:
		var shown := mini(count, MOST)
		for i in shown:
			var at := size / 2 + Vector2(i - (shown - 1) / 2.0, 0) * APART
			if i == shown - 1 and glow > 0.0:
				draw_circle(at, DOT * (0.5 + glow), Color(Ui.ACCENT, 0.35 * glow), true, -1.0, true)
			draw_circle(at, DOT / 2, Ui.ACCENT.lerp(Color.WHITE, glow * 0.7), true, -1.0, true)


const MONEY_HEIGHT := 63.0
const WIDTH := 300.0
## Beide Gesichter der Zielkarte sind gleich hoch, damit darunter nichts rückt.
const GOAL_HEIGHT := 42.0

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
var _xp: Meter
var _dots: LevelDots
## Sterne aus Umzügen, neben dem Einkommen; ohne Sterne nicht da.
var _star: Glyph
## Hält Einkommen und Sterne als zwei Angaben auseinander.
var _between: Control
var _stars: Label
var _step := 0
var _goal_text: Label
var _goal_value: Label
var _goal: Meter
var _goal_lines: VBoxContainer
## Beim ersten Auftrag steht hier statt des Ziels sein Ablauf in Zeichen.
var _first: StepRow
## Der Laden ist für den ersten Auftrag einmal weggeräumt.
var _led := false
var _shop: Button
var _goal_card: PanelContainer
var _offers: Label
var quick: QuickBuy
var _offers_tween: Tween
var _streak: PanelContainer
var _streak_factor: Label
var _streak_text: Label
var _streak_time: Meter
var _streak_seconds := -1
## Geld, Ziel und Laden: restliche Sekunden, bis sie beim Spielen zurücktreten. Wie weit, steht in Rest.
var _awake: Dictionary[Control, float] = {}
## Was auf der Karte zuletzt stand; ändert es sich, taucht sie wieder auf.
var _news: Dictionary[Control, int] = {}
var _money_card: PanelContainer
var _offers_seen := 0
## Was auf der Ladenkarte steht, solange B nichts kauft.
var _shop_line: HBoxContainer


func _init(game: Game) -> void:
	_game = game
	custom_minimum_size.x = WIDTH
	add_theme_constant_override("separation", Ui.GAP)
	mouse_filter = MOUSE_FILTER_IGNORE
	_build_money()
	_build_goal()
	_build_shop()
	_build_streak()


func _build_money() -> void:
	_money_card = Ui.panel(self)
	_awake[_money_card] = Rest.AFTER
	var rows := Ui.column(_money_card, 7)
	var line := Ui.row(rows, 10)
	# Die Karte bleibt gleich hoch. Solange nur der Betrag dasteht, sitzt er mit dem Balken zusammen in der Mitte.
	rows.custom_minimum_size.y = MONEY_HEIGHT
	rows.alignment = BoxContainer.ALIGNMENT_CENTER
	_coin = Glyph.new(&"muenze", 32)
	line.add_child(_coin)
	var lines := Ui.column(line, -3)
	lines.size_flags_horizontal = SIZE_EXPAND_FILL
	lines.alignment = BoxContainer.ALIGNMENT_CENTER
	_money = Ui.label(lines, Ui.HEADLINE, Ui.TEXT, Ui.BOLD)
	_money.add_theme_font_override("font", Ui.font(Ui.BOLD))
	var below := Ui.row(lines, 4)
	_rate = Ui.label(below, Ui.SMALL, Ui.MONEY)
	_between = Control.new()
	_between.custom_minimum_size.x = 2
	below.add_child(_between)
	_star = Glyph.new(&"stern", 13)
	below.add_child(_star)
	_stars = Ui.label(below, Ui.SMALL, Ui.ACCENT, Ui.BOLD)
	_badge = Glyph.new(&"stufe", 34)
	# Fester Platz: Kommen Punkte dazu, rückt nur das Sechseck etwas hinauf.
	var seat := Control.new()
	seat.custom_minimum_size = Vector2(34, 34)
	seat.size_flags_vertical = SIZE_SHRINK_CENTER
	seat.mouse_filter = MOUSE_FILTER_IGNORE
	line.add_child(seat)
	seat.add_child(_badge)
	_badge.size = Vector2(34, 34)
	_dots = LevelDots.new()
	_dots.position = Vector2(17, 35.5) - _dots.custom_minimum_size / 2
	seat.add_child(_dots)
	_xp = Meter.new(4)
	rows.add_child(_xp)


func _build_goal() -> void:
	_goal_card = Ui.panel(self)
	_awake[_goal_card] = Rest.AFTER
	var lines := Ui.column(_goal_card, 6)
	_goal_lines = lines
	lines.custom_minimum_size.y = GOAL_HEIGHT
	_first = StepRow.new(Guide.FIRST_STEPS)
	_first.custom_minimum_size.y = GOAL_HEIGHT
	_goal_card.add_child(_first)
	_goal_text = Ui.label(lines, Ui.BODY)
	_goal_text.clip_text = true
	_goal_text.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var bottom := Ui.row(lines, 8)
	bottom.add_child(Glyph.new(&"ziel", 14))
	_goal = Meter.new(4, Ui.MONEY)
	bottom.add_child(_goal)
	_goal_value = Ui.label(bottom, Ui.SMALL, Ui.MUTED)


func _build_shop() -> void:
	_shop = Button.new()
	_shop.focus_mode = FOCUS_NONE
	_shop.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	_shop.add_theme_stylebox_override("normal", Ui.glass())
	var push := Ui.glass(Ui.PAD, Ui.ACCENT)
	push.bg_color = Ui.GLASS.lerp(Ui.ACCENT, 0.2)
	_shop.add_theme_stylebox_override("pressed", push)
	_shop.add_theme_stylebox_override("hover", Ui.glass(Ui.PAD, Ui.ACCENT))
	_shop.pressed.connect(shop_wanted.emit)
	add_child(_shop)
	_awake[_shop] = Rest.AFTER
	var line := Ui.row(_shop, 10)
	_shop_line = line
	line.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 8)
	Ui.key(line, "U")
	var title := Ui.label(line, Ui.BODY)
	title.text = "Ausbauten"
	Ui.spring(line)
	_offers = Ui.label(line, Ui.SMALL, Ui.INK, Ui.BOLD)
	_offers.add_theme_stylebox_override("normal", Ui.box(Ui.ACCENT, 10, 0))
	_offers.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_offers.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_offers.custom_minimum_size = Vector2(30, 22)
	_offers.size_flags_vertical = SIZE_SHRINK_CENTER
	_offers.visible = false
	quick = QuickBuy.new(_game)
	_shop.add_child(quick)
	quick.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_shop.custom_minimum_size.y = 40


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
	# Über den Buchstaben ist Luft in der Zeile, unter dem Balken nicht: Der leere Abstand gleicht das aus.
	lines.add_child(Control.new())


## Holt alle Karten zurück.
func wake() -> void:
	for card in _awake:
		_awake[card] = Rest.AFTER


## Beim Laufen und Fahren blenden Ziel und Laden aus, solange sich dort nichts tut. Nichts rückt nach.
## Reicht das Geld für einen Ausbau, bleibt der Laden stehen, bis man eingearbeitet ist; beim allerersten Auftrag lenkt er noch nicht ab.
func fade(playing: bool, delta: float) -> void:
	# Wer neu ist, behält sein erstes Ziel vor Augen.
	if not playing or warm:
		wake()
		# Hinter dem Startbild war kurz alles zu sehen.
		_led = _led and not warm
	elif _game.progress.goal == 0:
		_awake[_goal_card] = Rest.AFTER
		if not _led:
			_led = true
			_awake[_shop] = 0.0
			_shop.modulate.a = 0.0
	var skilled := Rest.knows_the_job(_game.progress)
	if quick.is_holding() or _offers.visible and _game.progress.goal > 0 and not skilled:
		_awake[_shop] = Rest.AFTER
	# Ausgegeben wird nur mit Absicht: Dann zeigt sich das Konto. Was von allein hereinkommt, weckt es nicht.
	if not skilled or _trend < 0:
		_awake[_money_card] = Rest.AFTER
	var resting := {_money_card: Rest.MONEY, _goal_card: Rest.GOAL, _shop: Rest.SHOP}
	for card in _awake:
		_awake[card] = maxf(_awake[card] - delta, 0.0)
		card.modulate.a = Rest.step(card.modulate.a, _awake[card] > 0.0, resting[card], delta)


## Mehr Angebote, XP oder Fortschritt am Ziel: Die Karte zeigt sich wieder.
func _tell(card: Control, news: int) -> void:
	if _news.get(card, news) != news:
		_awake[card] = Rest.AFTER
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
	_shop_line.modulate.a = 1.0 - quick.modulate.a
	var progress := _game.progress
	var running := progress.streak > 0
	if _streak.visible != (running or warm):
		_streak.visible = running or warm
		if running:
			_pop(_streak, 1.12)
	if running:
		_streak_time.show_value(snappedf(progress.streak_left / progress.streak_time(), 0.004), false)
		if ceili(progress.streak_left) != _streak_seconds:
			_streak_seconds = ceili(progress.streak_left)
			_streak_factor.text = "×" + Words.decimal(progress.streak_factor())
			_streak_text.text = tr("Serie %d · noch %d s") % [progress.streak, _streak_seconds]


## Am Anfang ist "0 / 1" keine Hilfe: Die Karte führt durch den ersten Auftrag.
func _show_first_order() -> int:
	var now := Guide.first_order(_game)
	var step := int(now.x)
	_first.show_step(step, now.y)
	if step > _step:
		_pop(_first.glyphs[step], 1.4)
		stepped.emit()
	_step = maxi(_step, step)
	return hash(now)


## Zehnmal in der Sekunde: alles, was sich nur mit dem Spielstand ändert.
func refresh(offers: int) -> void:
	var progress := _game.progress
	var rate := progress.idle_income()
	_rate.visible = rate > 0.0
	_rate.text = Ui.rate(rate)
	_badge.text = str(progress.level)
	var part := progress.xp_part()
	var due := progress.due_levels()
	if progress.level == _level and due > _dots.count:
		# Heute verdient: Der Balken läuft voll, dann leuchtet daneben ein Punkt auf. Gefeiert wird am Feierabend.
		_xp.wrap_to(part)
		_dots.show_count(due, Meter.GLIDE)
	elif progress.level > _level and _level > 0:
		_xp.wrap_to(part)
		_pop(_badge, 1.5)
	else:
		_xp.show_value(part)
	_level = progress.level
	if due < _dots.count or _dots.count == 0 and due > 0:
		_dots.show_count(due)
	_badge.position.y = -5.0 if due > 0 else 0.0
	_star.visible = progress.stars > 0
	_between.visible = _rate.visible and _star.visible
	_stars.visible = progress.stars > 0
	_stars.text = str(progress.stars)
	var goal := progress.current_goal()
	_goal_text.text = goal.text
	var value := mini(progress.goal_value(), goal.target)
	_goal_value.text = "%s / %s" % [Ui.short(value), Ui.short(goal.target)]
	_first.visible = progress.goal == 0
	# Erst einstempeln, dann der erste Auftrag.
	_goal_card.visible = not (_first.visible and _game.day.is_before_work())
	_goal_lines.visible = not _first.visible
	if _first.visible:
		value = _show_first_order()
	else:
		_goal.show_value(float(value) / goal.target)
	_tell(_goal_card, hash([progress.goal, progress.fresh, value]))
	_tell(_money_card, progress.level + due)
	if progress.goal == 0:
		pass
	elif not Rest.knows_the_job(progress):
		_tell(_shop, hash([offers, quick.id if quick.affordable() else &""]))
	elif offers > _offers_seen:
		_awake[_shop] = Rest.AFTER
	_offers_seen = offers
	quick.refresh()
	if _offers.visible != (offers > 0):
		_offers.visible = offers > 0
		if _offers_tween:
			_offers_tween.kill()
		_offers.modulate.a = 1.0
		if offers > 0:
			_offers_tween = _offers.create_tween().set_loops()
			_offers_tween.tween_property(_offers, "modulate:a", 0.55, 0.7).set_trans(Tween.TRANS_SINE)
			_offers_tween.tween_property(_offers, "modulate:a", 1.0, 0.7).set_trans(Tween.TRANS_SINE)
	_offers.text = str(offers)


## Wohin Münzen fliegen. Wer selbst verdient hat, sieht sie ankommen.
func money_spot() -> Vector2:
	_awake[_money_card] = Rest.AFTER
	return _coin.get_global_rect().get_center()


## Geld ist angekommen: Münze und Zahl federn kurz.
func pop_money() -> void:
	_pop(_coin, 1.35)
	_pop(_money, 1.08)


## Beträge sehen je Sprache anders aus. Das Konto schreibt sich sonst erst neu, wenn sich der Betrag ändert.
func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and _money:
		_write_money()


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
