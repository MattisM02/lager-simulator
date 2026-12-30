class_name MilestonePage
extends VBoxContainer
## Die zweite Seite im Laden: alle Meilensteine, wie weit der nächste ist und was sie zusammen bringen.


class Card extends PanelContainer:
	const ICONS := {&"shipped": &"auftraege", &"crates": &"tragen", &"earned": &"muenze", &"stored": &"hydraulik",
			&"precise": &"ziel", &"gripped": &"serie", &"driven": &"antrieb", &"bought": &"vertraege"}
	var id: StringName
	var _tile: PanelContainer
	var _name: Label
	var _tier: Label
	var _value: Label
	var _meter: Meter

	func _init(milestone: StringName) -> void:
		id = milestone
		size_flags_horizontal = SIZE_EXPAND_FILL
		size_flags_vertical = SIZE_EXPAND_FILL
		add_theme_stylebox_override("panel", Ui.box(Ui.RAISED, Ui.RADIUS, 12, Ui.EDGE))
		var body := Ui.row(self, 14)
		_tile = Ui.panel(body, Ui.box(Color(Ui.ACCENT, 0.14), 10, 9))
		_tile.size_flags_vertical = SIZE_SHRINK_CENTER
		_tile.add_child(Glyph.new(ICONS[id], 44))
		var lines := Ui.column(body, 8)
		lines.size_flags_horizontal = SIZE_EXPAND_FILL
		lines.alignment = BoxContainer.ALIGNMENT_CENTER
		var top := Ui.row(lines, 10)
		_name = Ui.label(top, Ui.TITLE, Ui.TEXT, Ui.BOLD)
		_name.text = Progress.MILESTONES[id].name
		_tier = Ui.label(top, Ui.BODY, Ui.ACCENT, Ui.BOLD)
		Ui.spring(top)
		_value = Ui.label(top, Ui.BODY, Ui.MUTED)
		_meter = Meter.new(12)
		lines.add_child(_meter)

	func grow(large: bool) -> void:
		_name.add_theme_font_size_override("font_size", Ui.TITLE if large else Ui.BODY)
		for label: Label in [_tier, _value]:
			label.add_theme_font_size_override("font_size", Ui.BODY if large else Ui.SMALL)

	func refresh(progress: Progress) -> void:
		var tier := progress.tier(id)
		var done := tier >= Progress.MOST_TIERS
		# Was noch nichts bringt, tritt zurück. Das Ziel daneben bleibt lesbar.
		_tier.text = "Alle Stufen geschafft" if done else tr("Stufe %d") % tier if tier > 0 else ""
		Ui.tint(_tier, Ui.MONEY if done else Ui.ACCENT)
		Ui.tint(_name, Ui.TEXT if tier > 0 else Ui.MUTED)
		_tile.modulate.a = 1.0 if tier > 0 else Ui.WAITING
		_value.text = Ui.short(progress.stat(id)) if done else "%s / %s" % [Ui.short(progress.stat(id)), Ui.short(Progress.tier_target(id, tier))]
		_meter.show_value(progress.tier_part(id))


var _total: Label
## Was eine Stufe bringt, steht einmal hier statt auf jeder Karte.
var _each: Label
var _shown := 0
var _cards: Array[Card] = []


func _init() -> void:
	add_theme_constant_override("separation", 14)
	visible = false
	var top := Ui.row(self, 10)
	_total = Ui.label(top, Ui.TITLE, Ui.MONEY, Ui.BOLD)
	_each = Ui.label(top, Ui.BODY, Ui.MUTED)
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


## In schmalen Fenstern kleinere Schrift, sonst ragt der Laden hinaus.
func grow(large: bool) -> void:
	for card in _cards:
		card.grow(large)


func refresh(progress: Progress) -> void:
	var now := hash([Words.is_english(), progress.stats, progress.milestone_bonus()])
	if now == _shown:
		return
	_shown = now
	_total.text = tr("+%d %% Erlös") % roundi(progress.milestone_bonus() * 100.0)
	_each.text = tr("Je Stufe +%d %%, auch durchs Personal") % roundi(Progress.TIER_BONUS * 100.0)
	for card in _cards:
		card.refresh(progress)
