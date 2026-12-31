class_name CollectionPage
extends VBoxContainer
## Die Sammlung im Laden: Stempel seltener Kunden, die Rekorde der besonderen Tage und die Doppeltage. Was noch fehlt, bleibt blass.

const COLUMNS := 6
## So viele Doppeltage passen darunter: die, denen am wenigsten fehlt.
const TWINS := 3
## So hoch wird eine Kachel höchstens, wenn noch wenig zu sehen ist, und ab dieser Höhe hat sie größere Schrift.
const HIGHEST := 100.0
const LARGE_FROM := 62.0


class Tile extends PanelContainer:
	const STAR := 13.0
	## In hohen Kacheln wachsen Name und Sterne mit.
	var _large := false
	var _name: Label
	var _below: Label
	var _stars: Array[Glyph] = []
	var _row: HBoxContainer

	func _init() -> void:
		size_flags_horizontal = SIZE_EXPAND_FILL
		add_theme_stylebox_override("panel", Ui.box(Ui.RAISED, Ui.RADIUS_SMALL, 7, Ui.EDGE))
		var lines := Ui.column(self, 1)
		lines.alignment = BoxContainer.ALIGNMENT_CENTER
		_name = Ui.label(lines, Ui.SMALL, Ui.TEXT, Ui.BOLD)
		_name.clip_text = true
		_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var row := Ui.row(lines, 2)
		_row = row
		for i in Rarities.MEDALS.size():
			_stars.append(Glyph.new(&"stern", STAR))
			_stars[i].size_flags_vertical = SIZE_SHRINK_CENTER
			row.add_child(_stars[i])
		Ui.spring(row)
		_below = Ui.label(row, Ui.SMALL, Ui.MUTED)

	## Ein Fragezeichen steht allein in der Mitte, ohne Sterne und ohne dass die Kachel schrumpft.
	func show_unknown() -> void:
		_name.custom_minimum_size.y = _name.get_line_height() + 1 + _row.get_combined_minimum_size().y
		_name.text = "?"
		_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		Ui.tint(_name, Color(Ui.MUTED, 0.3))
		_row.hide()

	func grow(high: float) -> void:
		custom_minimum_size.y = high
		var large := high >= LARGE_FROM
		if large == _large:
			return
		_large = large
		_name.add_theme_font_size_override("font_size", Ui.BODY if large else Ui.SMALL)
		for star in _stars:
			star.custom_minimum_size = Vector2.ONE * (STAR * 1.35 if large else STAR)

	func show_state(title: String, medals: int, below := "") -> void:
		_name.custom_minimum_size.y = 0
		_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		_row.show()
		_name.text = title
		Ui.tint(_name, Ui.TEXT if medals > 0 else Ui.MUTED)
		_below.text = below
		for i in _stars.size():
			_stars[i].color = Rarities.MEDALS[i].color if i < medals else Color(Ui.MUTED, 0.3)
			_stars[i].queue_redraw()


var _rare_sum: Label
var _day_sum: Label
var _rare := {}
var _days := {}
var _twins: Array[Tile] = []
var _twin_head: Control
var _twin_sum: Label
var _shown := 0


func _init() -> void:
	add_theme_constant_override("separation", 8)
	visible = false
	_rare_sum = _head("Seltene Kunden")
	var grid := _grid()
	for id: StringName in Rarities.LIST:
		_rare[id] = Tile.new()
		grid.add_child(_rare[id])
	_day_sum = _head("Tagesrekorde")
	grid = _grid()
	for id: StringName in Variety.DAYS:
		if DayRecords.has(id):
			_days[id] = Tile.new()
			grid.add_child(_days[id])
	_twin_sum = _head("Doppeltage")
	_twin_head = _twin_sum.get_parent()
	grid = _grid()
	grid.columns = TWINS
	for i in TWINS:
		_twins.append(Tile.new())
		grid.add_child(_twins[i])


func _head(text: String) -> Label:
	var row := Ui.row(self, 10)
	Ui.label(row, Ui.BODY, Ui.TEXT, Ui.BOLD).text = text
	return Ui.label(row, Ui.BODY, Ui.MUTED)


func _grid() -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = COLUMNS
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 6)
	add_child(grid)
	return grid


## Alle Kacheln gleich hoch, so hoch der Platz reicht.
func _grow() -> void:
	var tiles := _rare.values() + _days.values() + _twins
	var shown := func(some: Array, columns: int) -> int: return ceili(some.filter(func(tile: Control) -> bool: return tile.visible).size() / float(columns))
	var rows: int = shown.call(_rare.values(), COLUMNS) + shown.call(_days.values(), COLUMNS) + shown.call(_twins, TWINS)
	var heads := 3 if _twin_head.visible else 2
	var high := (custom_minimum_size.y - heads * (_day_sum.get_line_height() + 16.0)) / maxi(rows, 1) - 6.0
	for tile: Tile in tiles:
		tile.grow(clampf(high, 0.0, HIGHEST))


func refresh(progress: Progress) -> void:
	var variety := progress.variety
	var now := hash([custom_minimum_size.y, Words.is_english(), variety.stamps, variety.records, variety.seen.size()])
	if now == _shown:
		return
	_shown = now
	var sum := 0
	for id: StringName in _rare:
		var have: int = variety.stamps.get(id, 0)
		sum += have
		(_rare[id] as Tile).show_state(tr(Rarities.name_of(id)), have)
	_rare_sum.text = "%d / %d" % [sum, _rare.size() * Rarities.MEDALS.size()]
	sum = 0
	# Unbekannte Tage füllen nur die angefangene Reihe; wie viele es noch gibt, sagt die Zahl.
	var guesses := COLUMNS - _days.keys().filter(func(id: StringName) -> bool: return variety.seen.has(id)).size() % COLUMNS
	for id: StringName in _days:
		var best: int = variety.records.get(id, 0)
		var have := DayRecords.medals(id, best)
		sum += have
		# Einen Tag, den es noch nie gab, verrät die Sammlung nicht.
		# Bei „Zu Gast: …“ reicht hier der Ort.
		if variety.seen.has(id):
			var title := tr(Variety.DAYS[id].name)
			(_days[id] as Tile).show_state(title.get_slice(": ", title.get_slice_count(": ") - 1), have, str(best) if best > 0 else "")
		else:
			(_days[id] as Tile).show_unknown()
			guesses -= 1
		(_days[id] as Tile).visible = variety.seen.has(id) or guesses >= 0
	for id: StringName in _days:
		(_days[id] as Tile).tooltip_text = Briefing.whole(id, 1) if variety.seen.has(id) else ""
	_day_sum.text = "%d / %d" % [sum, _days.size() * Rarities.MEDALS.size()]
	_show_twins(variety)
	_grow()


func _show_twins(variety: Variety) -> void:
	var met := variety.seen.keys().filter(func(id: StringName) -> bool: return Variety.is_twin(id) and Variety.is_day(id))
	var best := func(id: StringName) -> int: return variety.records.get(id, 0)
	_twin_head.visible = not met.is_empty()
	_twin_sum.text = tr("%d Marken aus %d Paaren") % [met.reduce(func(sum: int, id: StringName) -> int: return sum + best.call(id), 0), met.size()]
	# Angefangene zuerst, ganz Geschafftes zuletzt.
	var open := met.filter(func(id: StringName) -> bool: return best.call(id) < Rarities.MEDALS.size())
	open.reverse()
	open.sort_custom(func(one: StringName, other: StringName) -> bool: return best.call(one) > best.call(other))
	open.append_array(met.filter(func(id: StringName) -> bool: return id not in open))
	for i in _twins.size():
		_twins[i].visible = i < open.size()
		if _twins[i].visible:
			_twins[i].show_state(Variety.day_name(open[i]), best.call(open[i]))
