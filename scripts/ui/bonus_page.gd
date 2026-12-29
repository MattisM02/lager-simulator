class_name BonusPage
extends VBoxContainer
## Die dritte Seite im Laden: woraus der Verdienst besteht und wie man mehr davon bekommt.


class Line extends PanelContainer:
	var value: Label
	var how: Label
	var meter: Meter
	var _tile: PanelContainer
	var _title: Label

	func _init(icon: StringName, title: String, color: Color) -> void:
		size_flags_horizontal = SIZE_EXPAND_FILL
		size_flags_vertical = SIZE_EXPAND_FILL
		add_theme_stylebox_override("panel", Ui.box(Ui.RAISED, Ui.RADIUS, 9, Ui.EDGE))
		var body := Ui.row(self, 12)
		_tile = Ui.panel(body, Ui.box(Color(Ui.ACCENT, 0.14), 10, 7))
		_tile.size_flags_vertical = SIZE_SHRINK_CENTER
		_tile.add_child(Glyph.new(icon, 28))
		var lines := Ui.column(body, 4)
		lines.size_flags_horizontal = SIZE_EXPAND_FILL
		lines.alignment = BoxContainer.ALIGNMENT_CENTER
		var top := Ui.row(lines)
		_title = Ui.label(top, Ui.BODY, Ui.TEXT, Ui.BOLD)
		_title.text = title
		Ui.spring(top)
		value = Ui.label(top, Ui.BODY, color, Ui.BOLD)
		meter = Meter.new(5)
		lines.add_child(meter)
		how = Ui.label(lines, Ui.SMALL, Ui.MUTED)


	## Was noch nichts bringt, tritt zurück: kein ×1,00, kein leerer Balken. Wie man es bekommt, bleibt stehen.
	func show_bonus(factor: String, text: String, part: float) -> void:
		var idle := factor == BonusPage.times(1.0)
		value.text = "" if idle else factor
		how.text = text
		meter.show_value(part)
		meter.modulate.a = 1.0 if part > 0.0 else 0.0
		Ui.tint(_title, Ui.MUTED if idle else Ui.TEXT)
		_tile.modulate.a = Ui.WAITING if idle else 1.0


var _total: Label
var _lines := {}
var _shown := []


func _init() -> void:
	add_theme_constant_override("separation", 12)
	visible = false
	var top := Ui.row(self, 10)
	_total = Ui.label(top, Ui.TITLE, Ui.MONEY, Ui.BOLD)
	Ui.label(top, Ui.BODY, Ui.MUTED).text = "auf den Grundlohn, bei jedem Auftrag. Alle Boni nehmen sich gegenseitig mal."
	var sides := Ui.row(self, 12)
	sides.size_flags_vertical = SIZE_EXPAND_FILL
	var always := _side(sides, "Immer, auch fürs Personal")
	_add(always, &"level", &"stufe", "Lagerstufe", Ui.MONEY)
	_add(always, &"deals", &"vertraege", "Bessere Verträge", Ui.MONEY)
	_add(always, &"tiers", &"ziel", "Meilensteine", Ui.MONEY)
	_add(always, &"rows", &"hydraulik", "Volle Reihen", Ui.MONEY)
	_add(always, &"stars", &"stern", "Umzugssterne", Ui.MONEY)
	var more := _side(sides, "Obendrauf, je nach Auftrag")
	_add(more, &"goods", &"auftraege", "Warenkunde", Ui.ACCENT)
	_add(more, &"practice", &"antrieb", "Fahrpraxis", Ui.ACCENT)
	_add(more, &"streak", &"serie", "Serie", Ui.ACCENT)
	_add(more, &"haste", &"schuhe", "Schnell gepackt", Ui.ACCENT)
	_add(more, &"clean", &"haken", "Saubere Fahrt", Ui.ACCENT)


func _side(parent: Node, title: String) -> VBoxContainer:
	var side := Ui.column(parent, 8)
	side.size_flags_horizontal = SIZE_EXPAND_FILL
	Ui.caption(side, title)
	return side


func _add(side: Node, id: StringName, icon: StringName, title: String, color: Color) -> void:
	var line := Line.new(icon, title, color)
	side.add_child(line)
	_lines[id] = line


static func times(factor: float) -> String:
	return "×" + (Ui.number(roundi(factor)) if factor >= 100.0 else Words.decimal(factor, 2))


## Auf der ersten Stufe gibt es noch nichts, also steht sie auch nicht da.
func _with_level(what: String, level: int, how: String) -> String:
	return tr(how) if level <= 1 else tr("%s Stufe %d. %s") % [what, level, tr(how)]


func refresh(progress: Progress) -> void:
	var parts := progress.income_parts()
	var now := [Words.is_english(), parts.hash(), progress.sold.hash(), progress.practice.hash(), progress.streak]
	if now == _shown:
		return
	_shown = now
	var total := progress.income_factor()
	_total.text = times(total)
	var left := int(Progress.UPGRADES[&"vertraege"].max) - progress.count(&"vertraege")
	var hints := {
		&"level": tr("Mit jeder Stufe +%d %%") % roundi(Progress.LEVEL_BONUS * 100.0),
		&"deals": tr("Unter Ausbauten, noch %d-mal") % left if left > 0 else "Voll ausgebaut",
		&"tiers": tr("Jede geschaffte Stufe +%d %%") % roundi(Progress.TIER_BONUS * 100.0),
		&"rows": tr("Je %d Stück Seite an Seite +%s") % [RackRows.GROUP, RackRows.percent(1)],
		&"stars": tr("Jeder Stern +%d %%, ab Lagerstufe %d umziehen") % [roundi(Progress.STAR_BONUS * 100.0), Progress.MOVE_LEVEL],
	}
	for id: StringName in parts:
		# Der Balken zeigt, welchen Teil des Ganzen dieser Bonus trägt.
		(_lines[id] as Line).show_bonus(times(parts[id]), hints[id], log(parts[id]) / log(total) if total > 1.001 else 0.0)
	var good: StringName = Goods.CATALOG.keys()[0]
	for each: StringName in progress.sold:
		if progress.sold.get(each, 0) > progress.sold.get(good, 0):
			good = each
	_lines[&"goods"].show_bonus(times(progress.good_factor(good)), _with_level(Goods.title(good), progress.good_level(good), "Jede verkaufte Kiste zählt"),
			progress.good_part(good))
	var title := "BT"
	for each: String in progress.practice:
		if progress.practice[each] > progress.practice.get(title, 0.0):
			title = each
	_lines[&"practice"].show_bonus(times(progress.practice_factor(title)), _with_level(tr(Vehicle.shown(title)), progress.practice_level(title), "Mit Palette fahren"),
			progress.practice_part(title))
	_lines[&"streak"].show_bonus(times(progress.streak_factor()), "Selbst verladen, bis ×2 ohne lange Pause",
			progress.streak_factor() - 1.0)
	_lines[&"haste"].show_bonus(tr("bis %s") % times(Progress.HASTE[0].factor), "Nah an deiner Bestzeit bleiben", 0.0)
	_lines[&"clean"].show_bonus(times(Progress.CLEAN_FACTOR), tr("%d m fahren, ohne anzustoßen") % roundi(Progress.CLEAN_WAY), 0.0)
