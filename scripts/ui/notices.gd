class_name Notices
extends VBoxContainer
## Oben in der Bildmitte: Meldungen als Stapel, der sich abarbeitet, und darüber die
## Feiern für Stufenaufstieg und erreichtes Ziel. Immer nur eine Feier auf einmal.

const WIDTH := 600.0
const MOST := 3
const TOAST_TIME := 3.4
const BANNER_TIME := 4.2
## So lange nach einer Taste gilt eine Meldung als Antwort darauf, in ms.
const ANSWER_TIME := 250

var _toasts: Array[PanelContainer] = []
var _waiting: Array[String] = []
var _pressed := -ANSWER_TIME
## Ein Fenster ist offen: Feiern und Neuigkeiten warten, statt es zu verdecken.
## Nur Antworten auf die eigene Eingabe und Dringendes stehen da.
var hold := false:
	set(value):
		if value == hold:
			return
		hold = value
		_thin_out()
		while not hold and _toasts.size() < MOST and not _waiting.is_empty():
			_add_toast(_waiting.pop_front())
		if _banner:
			_banner.visible = not hold
			if hold:
				_banner_tween.pause()
			else:
				_banner_tween.play()
		elif not hold:
			_next_banner()
var _banner: PanelContainer
var _banner_tween: Tween
## Feiern, die noch warten: {glyph, number, caption, title, signs, reward}. signs: Zeichen dessen, was neu ist, wie im Laden.
var _banners: Array[Dictionary] = []


func _init() -> void:
	add_theme_constant_override("separation", 6)
	mouse_filter = MOUSE_FILTER_IGNORE


func _input(event: InputEvent) -> void:
	if event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton:
		_pressed = Time.get_ticks_msec()


func toasts() -> Array[PanelContainer]:
	return _toasts


func banner() -> PanelContainer:
	return _banner


## Wo gerade Meldungen stehen. Schilder im Lager weichen ihnen aus.
func areas() -> Array[Rect2]:
	var result: Array[Rect2] = []
	for card in _toasts + [_banner]:
		if is_instance_valid(card) and card.is_visible_in_tree():
			result.append(card.get_global_rect())
	return result


## Sprache gewechselt: Was schon dasteht oder wartet, zieht mit um.
func _notification(what: int) -> void:
	if what != NOTIFICATION_TRANSLATION_CHANGED or _toasts.is_empty() and _banner == null and _banners.is_empty():
		return
	for toast in _toasts:
		toast.set_meta(&"text", Words.turn(toast.get_meta(&"text")))
	for i in _waiting.size():
		_waiting[i] = Words.turn(_waiting[i])
	for entry in _banners:
		for part: String in ["caption", "title", "detail", "reward"]:
			if entry.has(part):
				entry[part] = Words.turn(entry[part])
	for label: Label in find_children("*", "Label", true, false):
		label.text = Words.turn(label.text)
		if label.has_meta(&"wide"):
			_wrap(label, label.get_meta(&"wide"))


## So breit darf eine Meldung sein, ohne die Karten links und rechts zu berühren.
func _room() -> float:
	return clampf(get_viewport_rect().size.x - 2.0 * (maxf(StatusColumn.WIDTH, OrderCards.WIDTH) + Ui.MARGIN + Ui.GAP) - 40.0, 200.0, WIDTH - 60.0)


## Zu lange Zeilen brechen um. Die Breite bleibt gemerkt, in der anderen Sprache kann es anders ausgehen.
func _wrap(label: Label, wide: float) -> void:
	label.set_meta(&"wide", wide)
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.custom_minimum_size.x = 0.0
	if label.get_minimum_size().x > wide:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size.x = wide


## Meldungen stehen ohne Punkt da, egal wer sie schickt.
func show_message(text: String, urgent := false) -> void:
	text = Words.of(text).trim_suffix(".")
	if hold and not urgent and Time.get_ticks_msec() - _pressed > ANSWER_TIME:
		# Nach langem Stöbern soll keine Flut kommen, nur das Neueste.
		_waiting.erase(text)
		_waiting.append(text)
		if _waiting.size() > MOST:
			_waiting.pop_front()
		return
	for toast in _toasts:
		if (toast.get_meta(&"text") as String) == text:
			toast.set_meta(&"over", hold)
			_thin_out()
			_run(toast)
			return
	if _toasts.size() < MOST or urgent:
		_add_toast(text, urgent)
	elif text not in _waiting:
		_waiting.append(text)


func show_level(level: int, progress: Progress) -> void:
	var fresh: Array[StringName] = []
	var steps := 1
	for id: StringName in Progress.UPGRADES:
		# Mitgebrachtes ist nicht neu, Nachfolger zählen erst, wenn ihr Platz im Laden frei ist.
		if progress.needed(id) == level and progress.is_unlocked(id) and (progress.count(id) == 0 or Progress.UPGRADES[id].has("levels") and not progress.is_maxed(id)):
			fresh.append(id)
	# Mehrere Stufen auf einmal: eine Feier für alle.
	if not _banners.is_empty() and _banners.front().has("steps"):
		var before: Dictionary = _banners.pop_front()
		fresh.assign(before.signs + fresh)
		steps += before.steps
	_queue({
		"glyph": &"stufe", "number": str(level), "caption": "Neu im Laden" if fresh else "Aufgestiegen", "title": tr("Lagerstufe %d") % level,
		"signs": fresh, "reward": tr("+%d %% Erlös") % (steps * 5), "steps": steps,
	}, true)


func show_fitting(fitting: Dictionary) -> void:
	_queue({"glyph": &"stern", "number": "", "caption": "Neu in der Halle", "title": fitting.name, "reward": ""})


func show_goal(goal: Dictionary) -> void:
	_queue({"glyph": &"haken", "number": "", "caption": "Ziel erreicht", "title": goal.text,
			"reward": "+" + Ui.euro(goal.reward)})


func show_milestone(id: StringName, tier: int) -> void:
	_queue({"glyph": &"stern", "number": "", "caption": tr("Meilenstein · Stufe %d") % tier,
			"title": "%s: %s" % [tr(Progress.MILESTONES[id].name), Ui.short(Progress.tier_target(id, tier - 1))],
			"reward": tr("+%d %% Erlös") % roundi(Progress.TIER_BONUS * 100.0)})


func show_arrival(progress: Progress) -> void:
	_queue({"glyph": &"stern", "number": "", "caption": Variety.place(&"motto", "", progress.site) if Variety.place(&"motto", "", progress.site) else "Neuer Standort",
			"title": Site.title(progress.site), "detail": tr("Mitgebracht: %s") % Progress.luggage_text(progress.stars) if progress.stars else "",
			"reward": tr("%s Erlös") % Site.star_gain(progress.stars)})


func show_practice(title: String, level: int) -> void:
	_queue({"glyph": &"stufe", "number": str(level), "caption": "Fahrpraxis", "title": tr("%s: Stufe %d") % [tr(Vehicle.shown(title)), level],
			"reward": tr("+%d %% Lohn") % roundi(Progress.PRACTICE_BONUS * (level - 1) * 100.0)})


func show_good(good: StringName, level: int) -> void:
	_queue({"glyph": &"stufe", "number": str(level), "caption": "Warenkunde", "title": tr("%s: Stufe %d") % [Goods.title(good), level],
			"reward": tr("+%d %% Preis") % roundi(Progress.GOOD_BONUS * (level - 1) * 100.0)})


func show_demand(good: StringName) -> void:
	_queue({"glyph": &"serie", "number": "", "caption": "Gefragt", "title": Goods.title(good),
			"reward": Ui.times(Game.DEMAND_FACTOR)})


func _add_toast(text: String, urgent := false) -> void:
	var toast := Ui.panel(self, Ui.glass(9))
	toast.size_flags_horizontal = SIZE_SHRINK_CENTER
	toast.mouse_filter = MOUSE_FILTER_IGNORE
	toast.set_meta(&"text", text)
	var line := Ui.row(toast, 9)
	var dot := Panel.new()
	dot.add_theme_stylebox_override("panel", Ui.box(Ui.ACCENT, 3))
	dot.custom_minimum_size = Vector2(5, 18)
	dot.size_flags_vertical = SIZE_SHRINK_CENTER
	dot.mouse_filter = MOUSE_FILTER_IGNORE
	line.add_child(dot)
	var label := Ui.label(line, Ui.BODY)
	label.text = text
	# Lange Meldungen brechen um, statt über den Rand zu laufen.
	_wrap(label, _room())
	toast.set_meta(&"over", hold)
	toast.set_meta(&"urgent", urgent)
	_toasts.append(toast)
	toast.modulate.a = 0.0
	_thin_out()
	_run(toast)


## Über einem Fenster steht außer Dringendem nur die neueste Antwort, sonst verdecken sie, was man liest.
func _thin_out() -> void:
	for i in _toasts.size():
		_toasts[i].visible = not hold or _toasts[i].get_meta(&"urgent") or i == _toasts.size() - 1 and _toasts[i].get_meta(&"over")


## Blendet ein, wartet und räumt ab. Kommt dieselbe Meldung noch einmal, beginnt die Zeit von vorn.
func _run(toast: PanelContainer) -> void:
	if toast.has_meta(&"tween"):
		(toast.get_meta(&"tween") as Tween).kill()
	var tween := toast.create_tween()
	toast.set_meta(&"tween", tween)
	tween.tween_property(toast, "modulate:a", 1.0, 0.15)
	tween.tween_interval(TOAST_TIME)
	tween.tween_property(toast, "modulate:a", 0.0, 0.3)
	tween.tween_callback(func() -> void:
		_toasts.erase(toast)
		toast.queue_free()
		_thin_out()
		if not hold and not _waiting.is_empty():
			_add_toast(_waiting.pop_front()))


## first: vor alles, was noch wartet. Das erste Banner kommt erst am Ende des Bildes,
## damit der Aufstieg vor dem steht, was er mitbringt.
func _queue(entry: Dictionary, first := false) -> void:
	if first:
		_banners.push_front(entry)
	else:
		_banners.append(entry)
	(func() -> void:
		if _banner == null:
			_next_banner()).call_deferred()


func _next_banner() -> void:
	_banner = null
	if _banners.is_empty() or hold:
		return
	var entry: Dictionary = _banners.pop_front()
	_banner = Ui.panel(self, Ui.glass(14, Ui.ACCENT))
	_banner.size_flags_horizontal = SIZE_SHRINK_CENTER
	_banner.mouse_filter = MOUSE_FILTER_IGNORE
	move_child(_banner, 0)
	var line := Ui.row(_banner, 14)
	var glyph := Glyph.new(entry.glyph, 60 if entry.glyph == &"stufe" else 34)
	glyph.text = entry.number
	line.add_child(glyph)
	var lines := Ui.column(line, 0)
	lines.alignment = BoxContainer.ALIGNMENT_CENTER
	Ui.caption(lines, entry.caption, Ui.ACCENT)
	var big: bool = entry.glyph == &"stufe"
	Ui.label(lines, Ui.HEADLINE if big else Ui.TITLE, Ui.TEXT, Ui.BOLD).text = entry.title
	var signs: Array = entry.get("signs", [])
	if not signs.is_empty():
		var row := Ui.row(lines, 8)
		for id: StringName in signs:
			row.add_child(Glyph.new(id, 24, Ui.TEXT))
	if entry.get("detail", "") != "":
		var detail := Ui.label(lines, Ui.SMALL, Ui.MUTED)
		detail.text = entry.detail
		_wrap(detail, 380.0)
	if entry.reward != "":
		Ui.label(line, Ui.HEADLINE, Ui.MONEY, Ui.BOLD).text = entry.reward
	_banner.pivot_offset = _banner.get_combined_minimum_size() / 2
	var tween := _banner.create_tween()
	_banner_tween = tween
	tween.tween_property(_banner, "scale", Vector2.ONE, 0.28).from(Vector2(0.7, 0.7)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(_banner, "modulate:a", 1.0, 0.15).from(0.0)
	if big:
		# Das Abzeichen springt nach, sobald das Banner steht.
		glyph.pivot_offset = Vector2.ONE * 30.0
		tween.tween_property(glyph, "scale", Vector2.ONE * 1.3, 0.12).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tween.tween_property(glyph, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_interval(BANNER_TIME)
	tween.tween_property(_banner, "modulate:a", 0.0, 0.35)
	tween.tween_callback(_banner.queue_free)
	tween.tween_callback(_next_banner)
