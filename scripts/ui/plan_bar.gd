class_name PlanBar
extends PanelContainer
## Werkzeugleiste der Planung: bauen, Fahrzeuge kaufen, Ware bestellen. Was zu teuer ist,
## sieht gedämpft aus, lässt sich aber anklicken - dann sagt das Spiel, was fehlt.

## Bleibt nach allen Aufträgen weniger als eine halbe Palette übrig, wird die Ware knapp.
## So viele Waren sind mindestens zu sehen; die übrigen rollt das Mausrad herbei. Jede behält ihren Platz.
const LEAST := 3
## Oben ein Streifen für Stufe und Vorrat, darunter das Bild: So liegt auch eine dreistellige Zahl nie auf der Ware.
const HEAD := 18.0
const TILE := Vector2(114, 90 + HEAD)
## Waren sind flacher: Bild links, daneben Name, Preis und Bestand.
const GOOD := Vector2(139, 51)
const UNDO := "Strg+Z"
## Tasten stehen nur da, solange man etwas in der Hand hat.
const TOOL_HINTS := [["turn_object", "Drehen"], [UNDO, "Rückgängig"], ["Rechtsklick", "Weglegen"]]
## Tasten der Vorgabe wie überall: Am Gamepad heißen sie A und B.
const PAD_TOOL_HINTS := [["Enter", "Setzen"], ["turn_object", "Drehen"], ["Esc", "Weglegen"]]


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
	var _urgency := Color.TRANSPARENT
	## Zifferntaste, die dasselbe tut wie ein Klick.
	var _cap: KeyCap
	var _flash: Tween
	var _flat := false
	var _back := ""

	func _init(title: String, picture: Texture2D, action: Callable, toggles := false, flat_shape := false) -> void:
		_flat = flat_shape
		toggle_mode = toggles
		focus_mode = FOCUS_NONE
		custom_minimum_size = GOOD if _flat else TILE
		mouse_default_cursor_shape = CURSOR_POINTING_HAND
		pressed.connect(action)
		add_theme_stylebox_override("hover", Ui.box(Color(1, 1, 1, 0.13), Ui.RADIUS_SMALL, 4, Color(Ui.ACCENT, 0.8)))
		var lines := Ui.column(self, 0)
		lines.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 4)
		if _flat:
			lines.offset_left = 41
			lines.offset_right = 0
			lines.alignment = BoxContainer.ALIGNMENT_CENTER
		else:
			lines.offset_top = 4 + HEAD
		_picture = TextureRect.new()
		_picture.texture = picture
		_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_picture.size_flags_vertical = SIZE_EXPAND_FILL
		_picture.mouse_filter = MOUSE_FILTER_IGNORE
		if _flat:
			add_child(_picture)
			_picture.position = Vector2(3, 7)
			_picture.size = Vector2(36, 37)
		else:
			lines.add_child(_picture)
		_title = Ui.label(lines, Ui.SMALL, Ui.TEXT, Ui.BOLD)
		_name = title
		_sub = Ui.label(lines, Ui.SMALL)
		for line: Label in [_title, _sub]:
			line.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if _flat else HORIZONTAL_ALIGNMENT_CENTER
			line.clip_text = true
		_write(_title, title, Ui.SMALL)
		_badge = Ui.label(self, Ui.TINY, Ui.MUTED, Ui.BOLD)
		_badge.grow_horizontal = GROW_DIRECTION_BEGIN
		_badge.grow_vertical = GROW_DIRECTION_BEGIN if _flat else GROW_DIRECTION_END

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
		_countdown.position = Vector2(8, size.y - (4 if _flat else 5))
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
		_way.position = Vector2(8, size.y - (4 if _flat else 5))
		_way.size = Vector2((size.x - 16) * part, 3)
		# Beim Zurücknehmen läuft hier die Uhr.
		_way.visible = shown and (_countdown == null or _countdown.size.x < 1.0)

	func show_sub(text: String) -> void:
		_write(_sub, text, Ui.SMALL)

	## Lange Namen enden mit Punkten; die Kachel bleibt, wie sie ist.
	func _write(label: Label, text: String, size: int) -> void:
		if label.text == text:
			return
		label.text = text
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		label.add_theme_font_size_override("font_size", size)

	func show_badge(text: String, color: Color) -> void:
		if text == _badge.text and color == _urgency:
			return
		_badge.text = text
		if color != _urgency:
			_urgency = color
			Ui.tint(_badge, Ui.INK if color == Ui.BAD else color)
			_badge.add_theme_stylebox_override("normal", Ui.flag(color))
		# Genau so groß wie die Zahl, damit sie in ihrem Rahmen mittig steht.
		_badge.set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT if _flat else PRESET_TOP_RIGHT, PRESET_MODE_MINSIZE, 6 if _flat else 8)

	## Zu teuer: roter Preis, blasses Bild.
	func show_dear(dear: bool) -> void:
		if dear == _dear:
			return
		_dear = dear
		_tint_sub()
		_tint_title()
		_picture.modulate = Color(1, 1, 1, 0.45) if dear else Color.WHITE

	## Gefragte Ware: goldener Rahmen und das Mehrfache hinter dem Namen.
	func show_hot(hot: bool) -> void:
		if hot == _hot:
			return
		_hot = hot
		_tell()
		_tint_title()
		if hot:
			add_theme_stylebox_override("normal", Ui.box(Color(Ui.ACCENT, 0.16), Ui.RADIUS_SMALL, 4, Ui.ACCENT))
		else:
			remove_theme_stylebox_override("normal")

	## Solange man noch zurücknehmen kann, steht unter der Maus, womit, und was es wieder gibt.
	func show_way_back(how: String) -> void:
		_back = how
		_tell()
		show_sub(("+%s" if how else "%s") % Ui.euro(price))
		_tint_sub()

	func _tint_sub() -> void:
		Ui.tint(_sub, Ui.MONEY if _back else Ui.BAD if _dear else Ui.TEXT)

	func _tell() -> void:
		_write(_title, _back if _back else "%s %s" % [tr(_name), Ui.times(Game.DEMAND_FACTOR)] if _hot else _name, Ui.SMALL)

	func _notification(what: int) -> void:
		if what == NOTIFICATION_TRANSLATION_CHANGED and _title:
			_tell()
			if price > 0:
				show_sub(Ui.euro(price))

	func _tint_title() -> void:
		Ui.tint(_title, Ui.ACCENT if _hot else Ui.MUTED if _dear else Ui.TEXT)


## Mehr Kacheln als diese und die Waren gibt es erst nach dem ersten Auftrag.

## Die Waren liegen in zwei Reihen, gezählt wird spaltenweise: Was vorn steht, ist ohne Blättern zu sehen.
class Shelf extends Container:
	const ROWS := 2
	const GAP := 6.0

	static func columns(count: int) -> int:
		return ceili(count / float(ROWS))

	func _get_minimum_size() -> Vector2:
		return Vector2(columns(get_child_count()) * (GOOD.x + GAP) - GAP, ROWS * (GOOD.y + GAP) - GAP)

	func _notification(what: int) -> void:
		if what == NOTIFICATION_SORT_CHILDREN:
			for i in get_child_count():
				fit_child_in_rect(get_child(i), Rect2(Vector2(i / ROWS, i % ROWS) * (GOOD + Vector2.ONE * GAP), GOOD))


## Pfeil neben den Waren, so hoch wie beide Reihen. Am Ende ist er weg, sein Platz bleibt.
class Arrow extends Button:
	const WIDE := 24.0
	const AIR := 4.0
	var _way := 1
	var _glide: Glide

	func _init(way: int, glide: Glide) -> void:
		_way = way
		_glide = glide
		focus_mode = FOCUS_NONE
		custom_minimum_size.x = WIDE
		mouse_default_cursor_shape = CURSOR_POINTING_HAND
		button_down.connect(func() -> void: glide.press(way, page()))
		button_up.connect(glide.release)

	## Eine Seite, und wo Platz ist, bleibt eine Spalte zum Wiedererkennen stehen.
	func page() -> int:
		var shown := roundi((_glide.get_parent() as Control).size.x / _glide.step)
		return mini(shown, maxi(shown - 1, 3))

	func more() -> bool:
		return _glide.goal() < _glide.far() - 1.0 if _way > 0 else _glide.goal() > 1.0

	func _process(delta: float) -> void:
		modulate.a = move_toward(modulate.a, 1.0 if more() else 0.0, delta * 8.0)

	func _draw() -> void:
		var tip := size / 2 + Vector2(_way * 4.5, 0)
		draw_polyline([tip + Vector2(-_way * 9, -10), tip, tip + Vector2(-_way * 9, 10)], Ui.TEXT, 2.5, true)


const FIRST_TOOLS: Array[StringName] = [&"boden", &"regal", &"bt"]
## So lange wartet die Halle auf den zweiten Druck.
const ASK_TIME := 3.0

var _game: Game
var _tools := {}
var _goods := {}
var _pictures: Pictures
var _supply := Shelf.new()
var _roll := ScrollContainer.new()
var _glide := Glide.new(_roll, GOOD.x + Shelf.GAP)
var _arrows: Array[Arrow] = []
var _hall: Tile
## Läuft nach dem ersten Druck auf die Halle: Erst der zweite baut.
var _hall_ask: SceneTreeTimer
var _row: HBoxContainer
var _report: ReportRow
## Schwebt über der Leiste: die Tasten zum Werkzeug oder was die Kachel unter der Maus bringt. So bleibt die Leiste flach.
var strip: PanelContainer
## F1: Worte statt Zeichen, dazu die Ziffern auf den Kacheln.
var full := false
var _work: HBoxContainer
var _pad_work: HBoxContainer
var _undo_hints: Array[Control] = []
## Zeigt die Maus auf eine Kachel, steht hier, was der Kauf bringt.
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
	_work = _hint_row(lines, TOOL_HINTS)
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
	# Beginnt an derselben Kante wie die Zeile darüber.
	_row = Ui.row(rows, 14)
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
	var shelf := _group("Ware bestellen · je Palette")
	_roll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_roll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_arrows = [Arrow.new(-1, _glide), Arrow.new(1, _glide)]
	shelf.add_theme_constant_override("separation", int(Arrow.AIR))
	shelf.add_child(_arrows[0])
	shelf.add_child(_roll)
	shelf.add_child(_arrows[1])
	_roll.add_child(_supply)
	# Das Rad blättert auch, wenn der Zeiger knapp daneben auf der Leiste liegt.
	gui_input.connect(_glide.take)
	_add_goods()
	visibility_changed.connect(_open_needed)
	var row := in_order()
	for i in mini(row.size(), 10):
		# Bei den Waren steht dort die Stufe.
		if row[i] not in _goods.values():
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
	for good in Goods.listed():
		if _goods.has(good) or not _pictures.goods.has(good):
			continue
		var tile := Tile.new(Goods.all()[good].name, _pictures.goods[good], _game.order_goods.bind(good), false, true)
		tile.gui_input.connect(_take_back.bind(good))
		_goods[good] = tile
		_supply.add_child(tile)
		_watch(tile)
	_sort_goods()
	_fit_goods()


## So viele Spalten, wie der Rand lässt, immer ganze. Fehlt Platz, stehen die Pfeile daneben.
func _fit_goods() -> void:
	if not is_inside_tree():
		return
	var all := Shelf.columns(_goods.size())
	var others := 0.0
	for group: Control in _row.get_children():
		if not group.is_ancestor_of(_supply):
			others += group.get_combined_minimum_size().x + _row.get_theme_constant("separation")
	var free := get_parent_area_size().x - 2 * Ui.MARGIN - get_theme_stylebox("panel").get_minimum_size().x - others + Shelf.GAP
	var fits := int(free / _glide.step) >= all
	for arrow in _arrows:
		arrow.visible = not fits
	if not fits:
		free -= 2 * (Arrow.WIDE + Arrow.AIR)
	var wide := clampi(int(free / _glide.step), mini(all, LEAST), maxi(all, 1)) * _glide.step - Shelf.GAP
	if not is_equal_approx(wide, _roll.custom_minimum_size.x):
		_roll.custom_minimum_size.x = wide


## Vorn liegt, was gebraucht wird: wohin der Wegweiser schickt, was Aufträgen fehlt, was gefragt ist, dann was knapp ist.
## Nur beim Öffnen und wenn Neues dazukommt, damit unter dem Zeiger nichts wandert.
func _sort_goods() -> void:
	var there := _game.stock()
	var wanted := {}
	for order in _game.orders:
		for good: StringName in order.lines:
			wanted[good] = wanted.get(good, 0) + order.lines[good]
	var step := Guide.next_step(_game) if _game.player else {}
	var rank := func(good: StringName) -> int:
		var have: int = there.get(good, 0) + _game.crates_coming(good)
		if step.get("note", "") == "bestellen" and step.good == good:
			return 0
		return 1 if have < wanted.get(good, 0) else 2 if good == _game.demand else 3 if have == 0 else 4 if wanted.has(good) else 5
	var line := _goods.keys()
	var place := {}
	for i in line.size():
		place[line[i]] = rank.call(line[i]) * 1000 + i
	line.sort_custom(func(one: StringName, other: StringName) -> bool: return place[one] < place[other])
	for i in line.size():
		_supply.move_child(_goods[line[i]], i)


func _open_needed() -> void:
	if is_visible_in_tree():
		_sort_goods()
		_glide.jump(0)


## Holt eine Ware ins Bild. Wahr, wenn sich dafür etwas bewegt hat.
func bring(tile: Control) -> bool:
	var before := _glide.at()
	if tile in _goods.values():
		_glide.jump(clampf(_glide.goal(), tile.position.x + tile.size.x - _roll.size.x, tile.position.x))
	return _glide.at() != before


func show_good(good: StringName) -> void:
	# Neue Kacheln haben erst nach dem nächsten Bild ihren Platz.
	await get_tree().process_frame
	bring(_goods[good])


func _hint_row(rows: Node, list: Array) -> HBoxContainer:
	var hints := Ui.row(rows, 6)
	hints.alignment = BoxContainer.ALIGNMENT_CENTER
	for hint: Array in list:
		for cap: String in (hint[0] as String).split("  "):
			Ui.key(hints, cap, Ui.SMALL)
		var text := Ui.label(hints, Ui.SMALL, Ui.MUTED)
		text.text = hint[1]
		var apart := StyleBoxEmpty.new()
		apart.content_margin_right = 11
		text.add_theme_stylebox_override("normal", apart)
		if hint[1] == "Rückgängig":
			_undo_hints.append_array([text, hints.get_child(-2)])
	return hints


func _lines() -> Array:
	return [_work, _pad_work]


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
		var tiles_there: Node = group.get_child(1) if not group.get_child(1).is_ancestor_of(_supply) else _supply
		result.append_array(tiles_there.get_children().filter(func(tile: Node) -> bool: return tile is Tile))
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
	var now: Control = null if _pointed or not tool else _pad_work if Pad.active else _work
	strip.visible = now != null or _pointed != null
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
	_fit_goods()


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
			var gain := tr("+%s je Palette") % Ui.euro(roundi(worth - cost))
			if good == _game.demand:
				return [gain, tr("noch %s") % Order.clock(_game.demand_left),
						tr("Gefragt: noch %s vierfacher Lohn, in jedem neuen Auftrag.") % Order.clock(_game.demand_left)]
			return [gain, "%s → %s" % [Ui.euro(roundi(cost)), Ui.euro(roundi(worth))],
					tr("Einkauf %s, Verkauf %s je Palette. %s") % [Ui.euro(roundi(cost)), Ui.euro(roundi(worth)), _rank_text(good)]]
	if _pointed == _hall:
		var left := roundi((Hall.MAX_SOUTH - _game.hall.south) / Hall.EXTENSION)
		if left <= 0:
			return ["", "volle Größe", "Die Halle ist schon so groß, wie es geht."]
		return ["+10 m Halle", tr("noch %d×") % left, tr("Mehr Platz für Ware. Noch %d-mal möglich.") % left]
	if _pointed == _tools[&"abriss"]:
		return ["+½ Preis", "nur leere", "je Lagerplatz zurück. Er muss leer sein."]
	var kind: Variant = _tools.find_key(_pointed)
	if Planner.STORES.has(kind):
		var shelves := Report.shelf(_game, kind)
		var free := shelves.y - shelves.x
		var places := Planner.places(kind)
		return [tr("+%d Plätze") % places, tr("%d frei") % free, tr("%d von %d belegt%s. Je %d in einer Reihe +%s Erlös, jetzt +%s.") % [shelves.x, shelves.y,
				tr(", es wird eng") if free < places else "", RackRows.GROUP, RackRows.percent(1), RackRows.percent(_game.progress.rows)]]
	var title: String = Planner.ITEMS[_tools.find_key(_pointed)].name
	var there := get_tree().get_nodes_in_group("vehicles").filter(func(vehicle: Vehicle) -> bool: return vehicle.title == title).size()
	if title == "BT":
		return ["+1 %s" % tr(title), "3 Paletten", tr("3 Paletten auf einmal, schneller als die Ameise. Du hast %d.") % there]
	return ["+1 %s" % tr(title), tr("%d da") % there, tr("Du hast %d. Dein Personal braucht nichts davon.") % there]


func _rank_text(good: StringName) -> String:
	var left := _game.progress.good_left(good)
	if left == 0:
		return "Warenkunde: höchste Stufe erreicht."
	if _game.progress.good_level(good) == 1:
		return tr("Nach %s zahlt sie %d %% mehr.") % [_more_crates(left), roundi(Progress.GOOD_BONUS * 100.0)]
	var next := roundi(Progress.GOOD_BONUS * _game.progress.good_level(good) * 100.0)
	return tr("Warenkunde +%d %%, nach %s +%d %%.") % [next - roundi(Progress.GOOD_BONUS * 100.0),
			_more_crates(left), next]


func _more_crates(count: int) -> String:
	return tr_n("%s weiteren Kiste", "%s weiteren Kisten", count) % Ui.short(count)


## Eben bestellt: Statt des Preises steht auf der Kachel, wie man es zurücknimmt.
func _show_way_back(tile: Tile, good: StringName) -> void:
	var delivery := _game.open_delivery(good)
	if delivery.is_empty():
		tile.show_way_back("")
		tile.show_countdown(0.0)
	else:
		tile.show_way_back("" if tile != _pointed else "Zurück: B" if Pad.active else "Rechtsklick")
		tile.show_countdown((delivery.timer as SceneTreeTimer).time_left / Game.DELIVERY_TIME)


func _take_back(event: InputEvent, good: StringName) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed and _game.take_back(good):
		refresh()


## Nähme die rechte Maustaste gerade eine Bestellung zurück?
func can_take_back() -> bool:
	var good: Variant = _goods.find_key(_pointed) if _pointed else null
	return good != null and not _game.open_delivery(good).is_empty()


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
