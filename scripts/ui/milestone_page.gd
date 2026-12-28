class_name MilestonePage
extends VBoxContainer
## Die zweite Seite im Laden: alle Meilensteine, wie weit der nächste ist und was sie zusammen bringen.


class Card extends PanelContainer:
	const ICONS := {&"shipped": &"auftraege", &"crates": &"tragen", &"earned": &"muenze", &"stored": &"hydraulik",
			&"precise": &"ziel", &"gripped": &"serie", &"driven": &"antrieb", &"bought": &"vertraege"}
	var id: StringName
	var _tier: Label
	var _value: Label
	var _reward: Label
	var _meter: Meter

	func _init(milestone: StringName) -> void:
		id = milestone
		size_flags_horizontal = SIZE_EXPAND_FILL
		size_flags_vertical = SIZE_EXPAND_FILL
		add_theme_stylebox_override("panel", Ui.box(Ui.RAISED, Ui.RADIUS, 12, Ui.EDGE))
		var body := Ui.row(self, 14)
		var tile := Ui.panel(body, Ui.box(Color(Ui.ACCENT, 0.14), 10, 9))
		tile.size_flags_vertical = SIZE_SHRINK_CENTER
		tile.add_child(Glyph.new(ICONS[id], 34))
		var lines := Ui.column(body, 6)
		lines.size_flags_horizontal = SIZE_EXPAND_FILL
		lines.alignment = BoxContainer.ALIGNMENT_CENTER
		var top := Ui.row(lines)
		Ui.label(top, Ui.BODY, Ui.TEXT, Ui.BOLD).text = Progress.MILESTONES[id].name
		Ui.spring(top)
		_tier = Ui.label(top, Ui.SMALL, Ui.ACCENT, Ui.BOLD)
		_meter = Meter.new(8)
		lines.add_child(_meter)
		var bottom := Ui.row(lines)
		_value = Ui.label(bottom, Ui.SMALL, Ui.MUTED)
		Ui.spring(bottom)
		_reward = Ui.label(bottom, Ui.SMALL, Ui.MONEY)

	func refresh(progress: Progress) -> void:
		var tier := progress.tier(id)
		var done := tier >= Progress.MOST_TIERS
		_tier.text = tr("Stufe %d") % tier
		_value.text = Ui.short(progress.stat(id)) if done else "%s / %s" % [Ui.short(progress.stat(id)), Ui.short(Progress.tier_target(id, tier))]
		_reward.text = "Alle Stufen geschafft" if done else tr("+%d %% Erlös") % roundi(Progress.TIER_BONUS * 100.0)
		_meter.show_value(progress.tier_part(id))


var _total: Label
var _shown := 0
var _cards: Array[Card] = []


func _init() -> void:
	add_theme_constant_override("separation", 14)
	visible = false
	var top := Ui.row(self, 10)
	_total = Ui.label(top, Ui.TITLE, Ui.MONEY, Ui.BOLD)
	var text := Ui.label(top, Ui.BODY, Ui.MUTED)
	text.text = "Zählt alles, was du und dein Personal schaffen. Bleibt auch nach einem Umzug."
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_vertical = SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	add_child(grid)
	for id: StringName in Progress.MILESTONES:
		var card := Card.new(id)
		grid.add_child(card)
		_cards.append(card)


func refresh(progress: Progress) -> void:
	var now := hash([Words.is_english(), progress.stats])
	if now == _shown:
		return
	_shown = now
	_total.text = tr("+%d %% Erlös") % roundi(progress.milestone_bonus() * 100.0)
	for card in _cards:
		card.refresh(progress)
