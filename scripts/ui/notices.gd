class_name Notices
extends VBoxContainer
## Oben in der Bildmitte: Meldungen als Stapel, der sich abarbeitet, und darüber die
## Feiern für Stufenaufstieg und erreichtes Ziel. Immer nur eine Feier auf einmal.

const WIDTH := 600.0
const MOST := 3
const TOAST_TIME := 3.4
const BANNER_TIME := 4.2

var _toasts: Array[PanelContainer] = []
var _waiting: Array[String] = []
## Der Laden ist offen: Feiern warten, statt seine Kopfzeile zu verdecken.
var hold := false:
	set(value):
		if value == hold:
			return
		hold = value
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
## Feiern, die noch warten: {glyph, number, caption, title, detail, reward}
var _banners: Array[Dictionary] = []


func _init() -> void:
	add_theme_constant_override("separation", 6)
	mouse_filter = MOUSE_FILTER_IGNORE


func toasts() -> Array[PanelContainer]:
	return _toasts


func banner() -> PanelContainer:
	return _banner


func show_message(text: String) -> void:
	for toast in _toasts:
		if (toast.get_meta(&"text") as String) == text:
			_run(toast)
			return
	if _toasts.size() < MOST:
		_add_toast(text)
	elif text not in _waiting:
		_waiting.append(text)


func show_level(level: int) -> void:
	var fresh: PackedStringArray = []
	for id: StringName in Progress.UPGRADES:
		if Progress.UPGRADES[id].level == level and not Progress.UPGRADES[id].has("after"):
			fresh.append(Progress.UPGRADES[id].name)
	# Mehrere Stufen auf einmal: eine Feier für alle.
	if not _banners.is_empty() and _banners.back().glyph == &"stufe":
		fresh = PackedStringArray(_banners.pop_back().fresh) + fresh
	_queue({
		"glyph": &"stufe", "number": str(level), "caption": "Aufgestiegen", "title": "Lagerstufe %d" % level,
		"detail": "Neu im Laden: %s" % ", ".join(fresh) if not fresh.is_empty() else "Jeder Auftrag bringt jetzt mehr ein.",
		"reward": "", "fresh": fresh,
	})


func show_fitting(fitting: Dictionary) -> void:
	var next := Fittings.after(fitting.level)
	_queue({"glyph": &"stern", "number": "", "caption": "Neu in der Halle", "title": fitting.name,
			"detail": "Die nächste Ausstattung kommt auf Stufe %d." % next.level if not next.is_empty() else "Deine Halle ist komplett.",
			"reward": ""})


func show_goal(goal: Dictionary) -> void:
	_queue({"glyph": &"haken", "number": "", "caption": "Aufgabe geschafft" if goal.has("task") else "Ziel erreicht", "title": goal.text,
			"detail": "", "reward": "+" + Ui.euro(goal.reward)})


func show_milestone(id: StringName, tier: int) -> void:
	_queue({"glyph": &"stern", "number": "", "caption": "Meilenstein · Stufe %d" % tier,
			"title": "%s: %s" % [Progress.MILESTONES[id].name, Ui.short(Progress.tier_target(id, tier - 1))],
			"detail": "", "reward": "+%d %% Erlös" % roundi(Progress.TIER_BONUS * 100.0)})


func show_arrival(progress: Progress) -> void:
	_queue({"glyph": &"stern", "number": "", "caption": "Willkommen am neuen Standort", "title": Site.title(progress.site),
			"detail": "Deine %d Sterne zahlen sich ab jetzt bei jedem Auftrag aus." % progress.stars if progress.stars != 1
			else "Dein Stern zahlt sich ab jetzt bei jedem Auftrag aus.",
			"reward": Site.star_gain(progress.stars) + " Erlös"})


func show_rush(order: Order) -> void:
	_queue({"glyph": &"antrieb", "number": "", "caption": "Eilauftrag", "title": "Auftrag #%d zu WA %d" % [order.number, order.lane + 1],
			"detail": "Verlade ihn selbst, bevor die Zeit abläuft.", "reward": "×2"})


func _add_toast(text: String) -> void:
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
	if label.get_minimum_size().x > WIDTH - 60.0:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size.x = WIDTH - 60.0
	_toasts.append(toast)
	toast.modulate.a = 0.0
	_run(toast)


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
		if not _waiting.is_empty():
			_add_toast(_waiting.pop_front()))


func _queue(entry: Dictionary) -> void:
	_banners.append(entry)
	if _banner == null and not hold:
		_next_banner()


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
	var glyph := Glyph.new(entry.glyph, 52 if entry.glyph == &"stufe" else 34)
	glyph.text = entry.number
	line.add_child(glyph)
	var lines := Ui.column(line, 0)
	lines.alignment = BoxContainer.ALIGNMENT_CENTER
	Ui.caption(lines, entry.caption, Ui.ACCENT)
	Ui.label(lines, Ui.TITLE, Ui.TEXT, Ui.BOLD).text = entry.title
	if entry.detail != "":
		var detail := Ui.label(lines, Ui.SMALL, Ui.MUTED)
		detail.text = entry.detail
		if detail.get_minimum_size().x > 380.0:
			detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			detail.custom_minimum_size.x = 380.0
	if entry.reward != "":
		Ui.label(line, Ui.HEADLINE, Ui.MONEY, Ui.BOLD).text = entry.reward
	_banner.pivot_offset = _banner.get_combined_minimum_size() / 2
	var tween := _banner.create_tween()
	_banner_tween = tween
	tween.tween_property(_banner, "scale", Vector2.ONE, 0.28).from(Vector2(0.7, 0.7)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(_banner, "modulate:a", 1.0, 0.15).from(0.0)
	tween.tween_interval(BANNER_TIME)
	tween.tween_property(_banner, "modulate:a", 0.0, 0.35)
	tween.tween_callback(_banner.queue_free)
	tween.tween_callback(_next_banner)
