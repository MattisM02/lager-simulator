class_name PlanBar
extends PanelContainer
## Werkzeugleiste der Planung: bauen, Fahrzeuge kaufen, Ware bestellen. Was zu teuer ist,
## sieht gedämpft aus, lässt sich aber anklicken - dann sagt das Spiel, was fehlt.

## Bleibt nach allen Aufträgen weniger als eine halbe Palette übrig, wird die Ware knapp.
## So viele Waren stehen nebeneinander; die übrigen auf weiteren Seiten. Jede behält ihren Platz.
const PER_PAGE := 4
const TILE := Vector2(114, 90)
const UNDO := "Strg+Z"
const HINTS := [["WASD", "Verschieben"], ["Q  E", "Drehen"], ["R", "Objekt drehen"], [UNDO, "Rückgängig"],
		["Rechtsklick", "Abbrechen"], ["Mausrad", "Zoom bis Luftbild"], ["Tab", "Zurück ins Lager"], ["F1", "Weniger"]]
const PAD_HINTS := [["LS", "Verschieben"], ["RS", "Zeiger"], ["A", "Klicken"], ["B", "Abbrechen"], ["←  →", "Drehen"], ["↓  ↑", "Kacheln"],
		["RB", "Objekt drehen"], ["X", "Rückgängig"], ["LT  RT", "Zoom"], ["View", "Zurück ins Lager"]]

## Ohne F1 stehen nur die Tasten da, die gerade nützen: beim Umschauen oder mit einem Werkzeug.
const LOOK_HINTS := [["WASD", "Verschieben"], [UNDO, "Rückgängig"], ["Tab", "Zurück"], ["F1", "Mehr"]]
const TOOL_HINTS := [["R", "Drehen"], [UNDO, "Rückgängig"], ["Rechtsklick", "Weglegen"]]
const PAD_LOOK_HINTS := [["LS", "Verschieben"], ["RS", "Zeiger"], ["View", "Zurück"]]
const PAD_TOOL_HINTS := [["A", "Setzen"], ["RB", "Drehen"], ["B", "Weglegen"]]


class Tile extends Button:
	var price := 0
	var _picture: TextureRect
	var _title: Label
	var _sub: Label
	var _badge: Label
	var _dear := false
	var _hot := false
	## Warenkunde: Stufe der Sorte und Weg zur nächsten, nur unter der Maus.
	var _rank: Glyph
	var _way: ColorRect
	var _name := ""
	## Läuft ab, solange man noch zurücknehmen kann.
	var _countdown: ColorRect
	## Zifferntaste, die dasselbe tut wie ein Klick.
	var _cap: Label
	var _flash: Tween

	func _init(title: String, picture: Texture2D, action: Callable, toggles := false) -> void:
		toggle_mode = toggles
		focus_mode = FOCUS_NONE
		custom_minimum_size = TILE
		mouse_default_cursor_shape = CURSOR_POINTING_HAND
		pressed.connect(action)
		add_theme_stylebox_override("hover", Ui.box(Color(1, 1, 1, 0.13), Ui.RADIUS_SMALL, 4, Color(Ui.ACCENT, 0.8)))
		var lines := Ui.column(self, 0)
		lines.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 6)
		_picture = TextureRect.new()
		_picture.texture = picture
		_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_picture.size_flags_vertical = SIZE_EXPAND_FILL
		_picture.mouse_filter = MOUSE_FILTER_IGNORE
		lines.add_child(_picture)
		_title = Ui.label(lines, Ui.SMALL, Ui.TEXT, Ui.BOLD)
		_title.text = title
		_name = title
		_sub = Ui.label(lines, Ui.SMALL - 1)
		for line: Label in [_title, _sub]:
			line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			line.clip_text = true
		_badge = Ui.label(self, Ui.TINY, Ui.MUTED, Ui.BOLD)
		_badge.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT, PRESET_MODE_MINSIZE, 5)
		_badge.grow_horizontal = GROW_DIRECTION_BEGIN

	func show_key(text: String) -> void:
		_cap = Ui.key(self, text, Ui.TINY)
		_cap.set_anchors_and_offsets_preset(PRESET_TOP_LEFT, PRESET_MODE_MINSIZE, 5)

	func show_cap(shown: bool) -> void:
		if _cap:
			_cap.visible = shown

	## Wie ein Klick, mit kurzem Aufleuchten, weil der Zeiger woanders ist.
	func push() -> void:
		pressed.emit()
		if _flash:
			_flash.kill()
		self_modulate = Color(3.0, 2.4, 1.2)
		_flash = create_tween()
		_flash.tween_property(self, "self_modulate", Color.WHITE, 0.3)

	func show_countdown(part: float) -> void:
		if _countdown == null:
			_countdown = ColorRect.new()
			_countdown.color = Ui.ACCENT
			_countdown.mouse_filter = MOUSE_FILTER_IGNORE
			add_child(_countdown)
		_countdown.position = Vector2(8, size.y - 5)
		_countdown.size = Vector2((size.x - 16) * part, 3)

	func show_rank(shown: bool, level: int, part: float) -> void:
		if _rank == null:
			_rank = Glyph.new(&"stufe", 19)
			_rank.position = Vector2(6, 6)
			_rank.size = Vector2(19, 19)
			_rank.tooltip_text = "Warenkunde"
			add_child(_rank)
			_way = ColorRect.new()
			_way.color = Color(Ui.MONEY, 0.8)
			_way.mouse_filter = MOUSE_FILTER_IGNORE
			add_child(_way)
		_rank.text = str(level)
		_rank.visible = shown
		_way.position = Vector2(8, size.y - 5)
		_way.size = Vector2((size.x - 16) * part, 3)
		# Beim Zurücknehmen läuft hier die Uhr.
		_way.visible = shown and (_countdown == null or _countdown.size.x < 1.0)

	func show_sub(text: String) -> void:
		_sub.text = text

	func show_badge(text: String, color: Color) -> void:
		_badge.text = text
		Ui.tint(_badge, color)

	## Zu teuer: roter Preis, blasses Bild.
	func show_dear(dear: bool) -> void:
		if dear == _dear:
			return
		_dear = dear
		Ui.tint(_sub, Ui.BAD if dear else Ui.TEXT)
		_tint_title()
		_picture.modulate = Color(1, 1, 1, 0.45) if dear else Color.WHITE

	## Gefragte Ware: goldener Rahmen und das Mehrfache hinter dem Namen.
	func show_hot(hot: bool) -> void:
		if hot == _hot:
			return
		_hot = hot
		_title.text = "%s %s" % [_name, Ui.times(Game.DEMAND_FACTOR)] if hot else _name
		_tint_title()
		if hot:
			add_theme_stylebox_override("normal", Ui.box(Color(Ui.ACCENT, 0.16), Ui.RADIUS_SMALL, 4, Ui.ACCENT))
		else:
			remove_theme_stylebox_override("normal")

	func _tint_title() -> void:
		Ui.tint(_title, Ui.ACCENT if _hot else Ui.MUTED if _dear else Ui.TEXT)


## Mehr Kacheln als diese und die Waren gibt es erst nach dem ersten Auftrag.
const FIRST_TOOLS: Array[StringName] = [&"boden", &"regal", &"bt"]
## So lange wartet die Halle auf den zweiten Druck.
const ASK_TIME := 3.0

var _game: Game
var _tools := {}
var _goods := {}
var _pictures: Pictures
var _supply: HBoxContainer
var _pager: Control
var _page_text: Label
var _page := 0
var _hall: Tile
## Läuft nach dem ersten Druck auf die Halle: Erst der zweite baut.
var _hall_ask: SceneTreeTimer
var _row: HBoxContainer
var _report: ReportRow
## Schwebt über der Leiste: Tasten oder was die Kachel unter der Maus bringt. So bleibt die Leiste flach.
var strip: PanelContainer
## F1: alle Tasten, dazu die Ziffern auf den Kacheln.
var full := false
var _hints: HBoxContainer
var _look: HBoxContainer
var _work: HBoxContainer
var _pad_look: HBoxContainer
var _pad_work: HBoxContainer
var _pad_hints: HBoxContainer
var _undo_hints: Array[Control] = []
## Zeigt die Maus auf eine Kachel, steht hier statt der Tasten, was der Kauf bringt.
var _info: HBoxContainer
var _info_gain: Label
var _info_text: Label
var _pointed: Tile


func _init(game: Game, pictures: Pictures) -> void:
	add_to_group("plan_bar")
	_game = game
	var rows := Ui.column(self, 10)
	_report = ReportRow.new(game, pictures.goods)
	rows.add_child(_report)
	var over := Control.new()
	over.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(over)
	var look := Ui.glass(6)
	look.content_margin_left = 14
	look.content_margin_right = 14
	strip = Ui.panel(over, look)
	strip.mouse_filter = MOUSE_FILTER_IGNORE
	var lines := Ui.column(strip, 0)
	_hints = _hint_row(lines, HINTS)
	_pad_hints = _hint_row(lines, PAD_HINTS)
	_look = _hint_row(lines, LOOK_HINTS)
	_work = _hint_row(lines, TOOL_HINTS)
	_pad_look = _hint_row(lines, PAD_LOOK_HINTS)
	_pad_work = _hint_row(lines, PAD_TOOL_HINTS)
	_info = Ui.row(lines, 10)
	_info.alignment = BoxContainer.ALIGNMENT_CENTER
	_info.hide()
	_info_gain = Ui.label(_info, Ui.BODY, Ui.MONEY, Ui.BOLD)
	_info_text = Ui.label(_info, Ui.BODY)
	# Die Zeilen wechseln sich auf einem Platz ab und müssen deshalb gleich hoch sein.
	for line: Control in _lines() + [_info]:
		line.custom_minimum_size.y = 24
	strip.minimum_size_changed.connect(_place_strip)
	over.resized.connect(_place_strip)
	_row = Ui.row(rows, 14)
	_row.alignment = BoxContainer.ALIGNMENT_CENTER
	var planner: Planner = game.get_node("Planner")
	var blue := Color(0.08, 0.22, 0.85)
	var red := Color(0.9, 0.1, 0.06)
	var side := Vector3(0.9, 0.5, -0.8)

	var build := _group("Bauen")
	# Regale gibt es erst zu kaufen, wenn eine Ware hineingehört.
	if Goods.of(&"boden"):
		_tool(build, &"boden", pictures.of(pictures.floor_row(), Vector3(-0.9, 0.9, 1.0)), planner)
	if Goods.of(&"regal"):
		_tool(build, &"regal", pictures.of(pictures.rack(blue, Color(1.0, 0.35, 0.05)), side), planner)
	_tools[&"abriss"] = Tile.new("Abreißen", pictures.of(pictures.rack(red, red), side) if Goods.of(&"regal") else pictures.of(pictures.floor_row(Geo.material(red, 0.6)), Vector3(-0.9, 0.9, 1.0)), planner.select.bind(&"abriss"), true)
	_tools[&"abriss"].show_sub("½ Preis zurück")
	build.add_child(_tools[&"abriss"])
	_hall = Tile.new("Halle +10 m", pictures.of(pictures.hall(), Vector3(0.5, 0.9, 0.9)), _ask_hall)
	_hall.price = Game.EXTENSION_PRICE
	_hall.show_sub(Ui.euro(_hall.price))
	build.add_child(_hall)

	var vehicles := _group("Fahrzeuge")
	for item: StringName in Planner.ITEMS:
		if not Planner.STORES.has(item):
			_tool(vehicles, item, pictures.of(planner.model(item), side), planner)

	_pictures = pictures
	_supply = _group("Ware bestellen · je Palette")
	# Das Blättern steht neben der Überschrift: Die Leiste wird davon weder breiter noch höher.
	var pager := Control.new()
	pager.mouse_filter = MOUSE_FILTER_IGNORE
	pager.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_supply.get_parent().get_child(0).add_child(pager)
	for step: int in [-1, 1]:
		var arrow := Button.new()
		arrow.text = "‹" if step < 0 else "›"
		arrow.focus_mode = FOCUS_NONE
		arrow.add_theme_font_size_override("font_size", Ui.BODY)
		arrow.set_anchors_and_offsets_preset(PRESET_CENTER_RIGHT)
		arrow.offset_left = -84.0 if step < 0 else -26.0
		arrow.offset_right = arrow.offset_left + 26.0
		arrow.offset_top = -12.0
		arrow.offset_bottom = 12.0
		for state: String in ["normal", "hover", "pressed"]:
			arrow.add_theme_stylebox_override(state, Ui.box(Ui.RAISED if state == "normal" else Color(1, 1, 1, 0.16), 5, 0, Ui.EDGE))
		arrow.pressed.connect(turn_page.bind(step))
		pager.add_child(arrow)
	_page_text = Ui.label(pager, Ui.SMALL - 1, Ui.MUTED)
	_page_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_page_text.set_anchors_and_offsets_preset(PRESET_CENTER_RIGHT)
	_page_text.offset_left = -58.0
	_page_text.offset_right = -26.0
	_page_text.offset_top = -12.0
	_page_text.offset_bottom = 12.0
	_page_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_pager = pager
	_add_goods()
	visibility_changed.connect(_open_needed)
	var row := in_order()
	for i in mini(row.size(), 10):
		(row[i] as Tile).show_key(str((i + 1) % 10))
	# Wer die Planung mit der Maus auf einer Ware verlässt, soll sie nicht weiter suchen.
	visibility_changed.connect(point_at.bind(null))
	for tile: Tile in tiles():
		if tile not in _goods.values():
			_watch(tile)


func _watch(tile: Tile) -> void:
	tile.mouse_entered.connect(point_at.bind(tile))
	tile.mouse_exited.connect(func() -> void:
		if _pointed == tile:
			point_at(null))


## Kacheln für alles, was neu im Sortiment ist.
func _add_goods() -> void:
	var first := in_order().filter(func(tile: Tile) -> bool: return tile not in _goods.values()).size()
	for good in Goods.listed():
		if _goods.has(good) or not _pictures.goods.has(good):
			continue
		var tile := Tile.new(Goods.title(good), _pictures.goods[good], _game.order_goods.bind(good))
		tile.gui_input.connect(_take_back.bind(good))
		_goods[good] = tile
		_supply.add_child(tile)
		var key := first + (_goods.size() - 1) % PER_PAGE
		if key < 10:
			tile.show_key(str((key + 1) % 10))
		_watch(tile)
	_show_page()


func pages() -> int:
	return ceili(float(_goods.size()) / PER_PAGE)


func turn_page(step: int) -> void:
	_page = posmod(_page + step, pages())
	_show_page()


func _show_page() -> void:
	var tiles_there := _goods.values()
	for i in tiles_there.size():
		tiles_there[i].visible = i / PER_PAGE == _page
	_page_text.text = "%d/%d" % [_page + 1, pages()]
	_pager.visible = pages() > 1


## Beim Öffnen steht die Seite da, auf der einem Auftrag etwas fehlt.
func _open_needed() -> void:
	if not is_visible_in_tree():
		return
	var there := _game.stock()
	for order in _game.orders:
		for good: StringName in order.lines:
			if there.get(good, 0) + _game.crates_coming(good) < order.lines[good] and _goods.has(good):
				show_good(good)
				return


func show_good(good: StringName) -> void:
	_page = _goods.keys().find(good) / PER_PAGE
	_show_page()


func _hint_row(rows: Node, list: Array) -> HBoxContainer:
	var hints := Ui.row(rows, 6)
	hints.alignment = BoxContainer.ALIGNMENT_CENTER
	for hint: Array in list:
		for cap: String in (hint[0] as String).split("  "):
			Ui.key(hints, cap, Ui.SMALL - 1)
		var text := Ui.label(hints, Ui.SMALL, Ui.MUTED)
		text.text = hint[1] + "   "
		if hint[1] == "Rückgängig":
			_undo_hints.append_array([text, hints.get_child(-2)])
	return hints


func _lines() -> Array:
	return [_hints, _pad_hints, _look, _work, _pad_look, _pad_work]


func _place_strip() -> void:
	strip.reset_size()
	var over := strip.get_parent() as Control
	strip.position = Vector2(roundf((over.size.x - strip.size.x) / 2), -Ui.PAD - Ui.GAP - strip.size.y)


func tiles() -> Array:
	return _tools.values() + _goods.values() + [_hall]


## Von links nach rechts, wie sie auf dem Schirm stehen.
func in_order() -> Array:
	var result := []
	for group in _row.get_children():
		result.append_array(group.get_child(1).get_children().filter(func(tile: Node) -> bool: return tile is Tile and (tile not in _goods.values() or tile.visible)))
	return result


## Die Ziffernreihe wählt die Kacheln von links nach rechts, die 0 ist die zehnte.
func take_key(event: InputEvent) -> bool:
	if not event is InputEventKey or not event.is_pressed() or event.is_echo() or event.is_command_or_control_pressed() or event.alt_pressed:
		return false
	var number: int = event.physical_keycode - KEY_0
	if number < 0 or number > 9:
		return false
	var row := in_order()
	var index := posmod(number - 1, 10)
	if index < row.size():
		# Eine Kachel, die noch fehlt, behält ihre Ziffer.
		if (row[index] as Tile).visible:
			(row[index] as Tile).push()
	return true


## Jedes Bild: Welches Werkzeug ist gewählt?
func show_tool(tool: StringName, can_undo := false) -> void:
	for part in _undo_hints:
		part.visible = can_undo
	_info.visible = _pointed != null
	for tile: Tile in tiles():
		tile.show_cap(full and not Pad.active)
	var pad := Pad.active
	var now: Control = null if _pointed else (_pad_hints if pad else _hints) if full \
			else (_pad_work if pad else _work) if tool else _pad_look if pad else _look
	for line: Control in _lines():
		line.visible = line == now
	for item: StringName in _tools:
		(_tools[item] as Tile).set_pressed_no_signal(tool == item)


## Die Halle lässt sich nicht zurücknehmen, darum fragt die Kachel einmal nach.
func _ask_hall() -> void:
	var asked := _hall_ask != null and _hall_ask.time_left > 0.0
	_hall_ask = null
	if asked or _game.money < Game.EXTENSION_PRICE or _game.hall.is_building or _game.hall.south >= Hall.MAX_SOUTH:
		_game.extend_hall()
	else:
		_hall_ask = get_tree().create_timer(ASK_TIME, true, false, true)
	_show_ask()


func _show_ask() -> void:
	var left := _hall_ask.time_left if _hall_ask else 0.0
	_hall.show_sub("Nochmal: bauen" if left > 0.0 else Ui.euro(_hall.price))
	_hall.show_countdown(left / ASK_TIME)


func refresh() -> void:
	var stock := _game.stock()
	if _goods.size() < Goods.listed().size():
		_add_goods()
	_report.refresh(stock, full)
	_show_first_tools()
	for good: StringName in _goods:
		var tile: Tile = _goods[good]
		tile.price = _game.delivery_price(good)
		tile.show_hot(good == _game.demand)
		_show_way_back(tile, good)
		tile.show_rank(tile == _pointed, _game.progress.good_level(good), _game.progress.good_part(good))
		_show_supply(tile, good, stock.get(good, 0) + _game.player.carried.count(good))
	_show_ask()
	for tile: Tile in tiles():
		tile.show_dear(_game.money < tile.price)
	if _pointed:
		_show_info()


func _show_first_tools() -> void:
	var fresh := _game.progress.goal == 0 and not full
	for item: StringName in _tools:
		(_tools[item] as Tile).visible = not fresh or item in FIRST_TOOLS
	_hall.visible = not fresh


func point_at(tile: Tile) -> void:
	_pointed = tile
	var good: Variant = _goods.find_key(tile) if tile else null
	Store.sought = good if good else &""
	if tile:
		_show_info()


## Kurz, was der Kauf bringt; den Satz dazu gibt es mit F1.
func _show_info() -> void:
	var info := _benefit()
	_info_gain.text = info[0]
	_info_text.text = info[2] if full else info[1]
	_info_text.visible = _info_text.text != ""


## Was die Kachel unter der Maus bringt: [Gewinn, kurz, ganzer Satz].
func _benefit() -> Array[String]:
	for good: StringName in _goods:
		if _goods[good] == _pointed:
			var cost := float(_game.delivery_price(good))
			var worth: float = Goods.sell(good) * Goods.per_pallet(good) * _game.progress.income_factor() * _game.progress.good_factor(good)
			if good == _game.demand:
				worth *= Game.DEMAND_FACTOR
			var gain := "+%s je Palette" % Ui.euro(roundi(worth - cost))
			if good == _game.demand:
				return [gain, "noch " + Order.clock(_game.demand_left),
						"Gefragt: Sie zahlt noch %s lang vierfach, und jeder neue Auftrag enthält sie." % Order.clock(_game.demand_left)]
			return [gain, "%s → %s" % [Ui.euro(roundi(cost)), Ui.euro(roundi(worth))],
					"Einkauf %s, Verkauf %s je Palette. %s" % [Ui.euro(roundi(cost)), Ui.euro(roundi(worth)), _rank_text(good)]]
	if _pointed == _hall:
		var left := roundi((Hall.MAX_SOUTH - _game.hall.south) / Hall.EXTENSION)
		if left <= 0:
			return ["", "volle Größe", "Die Halle ist schon so groß, wie es geht."]
		return ["+10 m Halle", "noch %d×" % left, "Mehr Platz für Ware. Noch %d-mal möglich." % left]
	if _pointed == _tools[&"abriss"]:
		return ["+½ Preis", "nur leere", "je Lagerplatz zurück. Er muss leer sein."]
	var kind: Variant = _tools.find_key(_pointed)
	if Planner.STORES.has(kind):
		var shelves := Report.shelf(_game, kind)
		var free := shelves.y - shelves.x
		var places := Planner.places(kind)
		return ["+%d Plätze" % places, "%d frei" % free, "%d von %d belegt%s. Je %d in einer Reihe +%s Erlös, jetzt +%s." % [shelves.x, shelves.y,
				", es wird eng" if free < places else "", RackRows.GROUP, RackRows.percent(1), RackRows.percent(_game.progress.rows)]]
	var title: String = Planner.ITEMS[_tools.find_key(_pointed)].name
	var there := get_tree().get_nodes_in_group("vehicles").filter(func(vehicle: Vehicle) -> bool: return vehicle.title == title).size()
	if title == "Großer BT":
		return ["+1 %s" % title, "3 Paletten", "Nimmt 3 Paletten auf einmal und ist schneller als der BT. Du hast %d." % there]
	return ["+1 %s" % title, "%d da" % there, "Du hast %d. Einer mehr spart dir Wege, dein Personal braucht keinen." % there]


func _rank_text(good: StringName) -> String:
	var left := _game.progress.good_left(good)
	if left == 0:
		return "Warenkunde: höchste Stufe erreicht."
	if _game.progress.good_level(good) == 1:
		return "Nach %s zahlt sie %d %% mehr." % ["1 weiteren Kiste" if left == 1 else "%d weiteren Kisten" % left, roundi(Progress.GOOD_BONUS * 100.0)]
	var next := roundi(Progress.GOOD_BONUS * _game.progress.good_level(good) * 100.0)
	return "Warenkunde +%d %%, nach %s +%d %%." % [next - roundi(Progress.GOOD_BONUS * 100.0),
			"1 weiteren Kiste" if left == 1 else Ui.short(left) + " weiteren Kisten", next]


## Eben bestellt: Statt des Preises steht auf der Kachel, wie man es zurücknimmt.
func _show_way_back(tile: Tile, good: StringName) -> void:
	var delivery := _game.open_delivery(good)
	if delivery.is_empty():
		tile.show_sub(Ui.euro(tile.price))
		tile.show_countdown(0.0)
	else:
		tile.show_sub("Zurück: B" if Pad.active else "Rechtsklick: weg")
		tile.show_countdown((delivery.timer as SceneTreeTimer).time_left / Game.DELIVERY_TIME)


func _take_back(event: InputEvent, good: StringName) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed and _game.take_back(good):
		refresh()


func report_row() -> ReportRow:
	return _report


## Vorrat gegen alle offenen Aufträge gerechnet: Was fehlt, steht rot da, was knapp wird, gelb.
func _show_supply(tile: Tile, good: StringName, there: int) -> void:
	var wanted := 0
	for order in _game.orders:
		wanted += order.lines.get(good, 0)
	var left := there - wanted
	if left < 0:
		if _game.crates_coming(good) > 0:
			tile.show_badge("kommt", Ui.ACCENT)
		else:
			tile.show_badge("−%d" % -left, Ui.BAD)
	elif _game.crates_coming(good) > 0:
		tile.show_badge("%d + %d" % [there, _game.crates_coming(good)], Ui.ACCENT)
	else:
		tile.show_badge(str(there), Ui.BAD if there == 0 else Ui.ACCENT if left < Goods.per_pallet(good) / 2 else Ui.MUTED)


func _group(title: String) -> HBoxContainer:
	var lines := Ui.column(_row, 5)
	Ui.caption(lines, title)
	return Ui.row(lines, 6)


func _tool(group: HBoxContainer, item: StringName, picture: Texture2D, planner: Planner) -> void:
	var data: Dictionary = Planner.ITEMS[item]
	var tile := Tile.new(data.name, picture, planner.select.bind(item), true)
	tile.price = data.price
	tile.show_sub(Ui.euro(tile.price))
	group.add_child(tile)
	_tools[item] = tile
