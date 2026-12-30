class_name GoodsSheet
extends Control
## Alle Waren zum Bestellen, über der Planung. Oben steht, was fehlt, unten blass, was es erst später gibt.
## Tippen sucht, Pfeile oder Steuerkreuz wählen, Enter oder A bestellt. Auch mit tausend Waren gibt es nur Kacheln für das, was im Bild ist.

signal opened
signal closed

const LATER := -1
const REST := -2
const NAMES := {Supply.MISSING: "Fehlt", Supply.COMING: "Unterwegs", Supply.TIGHT: "Knapp", REST: "Übrige", LATER: "Später"}
const GAP := PlanBar.Shelf.GAP
## So viel größer als in der Leiste werden die Kacheln höchstens. Je weniger Waren, desto größer; bei vielen bleibt es bei 1.
const ZOOM_MOST := 1.65
const HEAD := 28.0
const WAYS := {"ui_left": Vector2i.LEFT, "ui_right": Vector2i.RIGHT, "ui_up": Vector2i.UP, "ui_down": Vector2i.DOWN}

## Von den gesperrten Waren stehen nur die der nächsten Stufen da und höchstens so viele Reihen; der Rest liegt hinter einer Kachel.
const SOON_LEVELS := 2
const SOON_LINES := 2
## Mehr Übrige als so viele Reihen stehen nach Abteilungen geordnet da.
const REST_LINES := 3
## Steht in _spots für diese Kachel.
const FOLD := &"_weitere"

var is_open := false
var _unfolded := false
var _folded: Array = []
var _cap: Label
var _cap_sign: Glyph
var field: SearchField
var _game: Game
var _bar: PlanBar
var _window: PanelContainer
var _money: Label
var _missing := Button.new()
var _missing_text: Label
var _missing_price: Label
var _none: Label
var _scroll := ScrollContainer.new()
var _glide: Glide
var _board := Control.new()
## Ware -> Platz auf der Fläche. Die Reihenfolge ist die im Bild.
var _spots: Dictionary[StringName, Vector2] = {}
var _tiles: Dictionary[StringName, PlanBar.Tile] = {}
var _heads: Array[Label] = []
## Überschrift -> Höhe, und was beim Ordnen für jede Spaltenzahl gleich bleibt.
var _titles: Dictionary[String, float] = {}
var _groups := {}
var _shelves := {}
var _found: Array = []
var _chosen := &""
var _columns := 1
var _tile := PlanBar.TILE
## Für diese Stelle beim Rollen stehen die Kacheln da, -1: neu nachsehen.
var _built_at := -1.0
## So viele Mikrosekunden je Bild dürfen neue Kacheln kosten, von oben nach unten. Schon in der Planung entstehen sie auf Vorrat,
## darum steht beim Öffnen meist alles da.
var build_time := 6000
const STOCK_TIME := 1500
## So oft, in Sekunden, wird der Vorrat neu geordnet: Mit dem Bestand wandern Waren zwischen den Gruppen.
const STOCK_EVERY := 1.0
var _stocked := 0.0
## Wofür die Anordnung gilt: Kommt eine Ware dazu oder ändert sich die Breite, ordnet sie sich neu.
var _made_for := []
var _ring := Panel.new()


func _init(game: Game, bar: PlanBar) -> void:
	_game = game
	_bar = bar
	visible = false
	set_anchors_preset(PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(0.01, 0.015, 0.03, 0.6)
	shade.set_anchors_preset(PRESET_FULL_RECT)
	shade.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.is_pressed() and event.button_index == MOUSE_BUTTON_LEFT:
			close())
	add_child(shade)
	var middle := CenterContainer.new()
	middle.set_anchors_preset(PRESET_FULL_RECT)
	middle.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(middle)
	var style := Ui.glass(Shop.EDGE)
	style.bg_color = Ui.SOLID
	_window = Ui.panel(middle, style)
	var rows := Ui.column(_window, 14)

	var head := Ui.row(rows, 12)
	field = SearchField.new(head)
	field.asked.connect(func(_text: String) -> void:
		_arrange()
		_chosen = _first()
		_glide.jump(0)
		refresh())
	Ui.spring(head)
	_cap_sign = Glyph.new(&"fach", 22, Ui.BAD)
	head.add_child(_cap_sign)
	_cap = Ui.label(head, Ui.BODY, Ui.BAD, Ui.BOLD)
	_missing.focus_mode = FOCUS_NONE
	_missing.custom_minimum_size = Vector2(290, 38)
	_missing.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	Ui.dress(_missing, true)
	_missing.pressed.connect(func() -> void: _bar.order_missing())
	head.add_child(_missing)
	var cart := Ui.row(_missing, 8)
	cart.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	cart.alignment = BoxContainer.ALIGNMENT_CENTER
	cart.add_child(Glyph.new(&"einkaeufer", 20, Ui.INK))
	_missing_text = Ui.label(cart, Ui.BODY, Ui.INK, Ui.BOLD)
	_missing_price = Ui.label(cart, Ui.BODY, Ui.INK)
	var purse := Ui.row(Ui.panel(head, Ui.box(Ui.RAISED, 18, 7, Ui.EDGE)), 8)
	purse.add_child(Glyph.new(&"muenze", 24))
	_money = Ui.label(purse, Ui.TITLE, Ui.MONEY, Ui.BOLD)
	_money.custom_minimum_size.x = 104
	_money.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var leave := Button.new()
	leave.focus_mode = FOCUS_NONE
	leave.custom_minimum_size = Vector2(56, 38)
	leave.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	leave.tooltip_text = "Schließen"
	leave.pressed.connect(close)
	head.add_child(leave)
	var keys := Ui.row(leave, 0)
	keys.set_anchors_and_offsets_preset(PRESET_CENTER)
	keys.grow_horizontal = GROW_DIRECTION_BOTH
	keys.grow_vertical = GROW_DIRECTION_BOTH
	Ui.key(keys, "Esc")

	var frame := MarginContainer.new()
	rows.add_child(frame)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	frame.add_child(_scroll)
	_glide = Glide.new(_scroll, PlanBar.TILE.y + GAP, false)
	_board.mouse_filter = MOUSE_FILTER_PASS
	_scroll.add_child(_board)
	frame.add_child(Shop.More.new(_scroll))
	_ring.add_theme_stylebox_override("panel", Ui.box(Color.TRANSPARENT, Ui.RADIUS_SMALL + 2, 0, Color.WHITE, 2))
	_ring.mouse_filter = MOUSE_FILTER_IGNORE
	_ring.z_index = 1
	_board.add_child(_ring)
	_none = Ui.label(_board, Ui.BODY, Ui.MUTED)
	_none.text = "Nichts gefunden"
	resized.connect(_fit)


func open() -> void:
	if is_open:
		return
	is_open = true
	visible = true
	field.text = ""
	_unfolded = false
	_bar.count_anew()
	_made_for = []
	_fit()
	_chosen = _first()
	_glide.jump(0)
	opened.emit()


func close() -> void:
	if not is_open:
		return
	is_open = false
	visible = false
	field.text = ""
	_unfolded = false
	closed.emit()


## Esc oder B: erst die Suche leeren, dann zurück in die Planung.
func cancel() -> void:
	if field.text:
		field.ask("")
	else:
		close()


## Zehnmal in der Sekunde, nach der Leiste: Sie rechnet Bestand gegen Bedarf.
func refresh() -> void:
	if not is_open:
		return
	if _made_for != _now():
		_arrange()
	_money.text = Ui.euro(_game.money)
	var basket: Dictionary = _bar.report_row().basket
	var now: int = basket.goods.size()
	# Behält seinen Platz, damit nichts wandert.
	_missing.modulate.a = 1.0 if basket.want > 0 else 0.0
	_missing.mouse_filter = MOUSE_FILTER_STOP if basket.want > 0 else MOUSE_FILTER_IGNORE
	_missing.disabled = now == 0
	_missing_text.text = "Fehlendes bestellen"
	_cap.visible = basket.cap != &""
	_cap_sign.visible = _cap.visible
	if _cap.visible:
		_cap_sign.id = ReportRow.CAPS[basket.cap][0]
		_cap.text = ReportRow.cap_text(basket)
	_missing_price.text = Ui.euro(basket.price)
	for good: StringName in _tiles:
		if _bar.supply.has(good):
			_bar.show_good(_tiles[good], good, good == _chosen and Pad.active or _is_under_mouse(_tiles[good]), Pad.cap("interact") if Pad.active else "Rechtsklick")


func _is_under_mouse(tile: Control) -> bool:
	return tile.visible and tile.get_global_rect().has_point(get_global_mouse_position())


## Die Kacheln wandern mit dem Rollen herein und werden erst dann gebaut.
func _process(delta: float) -> void:
	if not is_open:
		_stock_up(delta)
		return
	var from := float(_scroll.scroll_vertical)
	if from != _built_at:
		_built_at = from
		_build_around(from, build_time)
	_ring.visible = Pad.active and _spots.has(_chosen)
	if _ring.visible:
		_ring.position = _spots[_chosen] - Vector2(3, 3)
		_ring.size = _tile + Vector2(6, 6)


## Solange die Planung offen ist: Kacheln für die erste Seite, unsichtbar, in kleinen Happen.
func _stock_up(delta: float) -> void:
	if not _bar.is_visible_in_tree() or _bar.supply.is_empty() or size.x < 1.0:
		return
	_stocked -= delta
	if _stocked <= 0.0:
		_stocked = STOCK_EVERY
		_arrange()
	elif _built_at != 0.0:
		_built_at = 0.0
		_build_around(0.0, STOCK_TIME)


## Was im Bild ist, kommt zuerst, dann eine Seite auf Vorrat.
func _build_around(from: float, time: int) -> void:
	var begun := Time.get_ticks_usec()
	var page := _scroll.size.y if is_open else _scroll.custom_minimum_size.y
	for ahead: float in [0.0, page]:
		for good in _spots:
			var at := _spots[good]
			if _tiles.has(good) or at.y + _tile.y + ahead <= from or at.y - ahead >= from + page:
				continue
			if Time.get_ticks_usec() - begun > time:
				_built_at = -1.0
				break
			_build(good)
	for good in _tiles:
		if _spots.has(good):
			var at := _spots[good]
			_tiles[good].visible = at.y + 2 * _tile.y > from and at.y - _tile.y < from + page
			_tiles[good].position = at


func _zoom() -> float:
	return _tile.x / PlanBar.TILE.x


func _build(good: StringName) -> void:
	if good == FOLD:
		var more := PlanBar.Tile.new(tr("+%d weitere") % _folded.size(), null, _unfold, false, _zoom())
		_tiles[good] = more
		_board.add_child(more)
		more.size = _tile
		var lock := Glyph.new(&"schloss", 18 * _zoom(), Ui.MUTED)
		lock.position = Vector2(12, (PlanBar.TILE.y - 18) / 2) * _zoom()
		more.add_child(lock)
		more.show_sub(tr("ab Stufe %d") % Goods.level_of(_folded[0]))
		return
	var tile := _bar.new_tile(good, _zoom())
	_tiles[good] = tile
	_board.add_child(tile)
	tile.size = _tile
	if _bar.supply.has(good):
		tile.pressed.connect(func() -> void: _chosen = good)
		_bar.show_good(tile, good, false, "")
	else:
		tile.close(Goods.level_of(good))


func _unfold() -> void:
	var first: StringName = _folded[0]
	_unfolded = true
	_arrange()
	_chosen = first if Pad.active else _first()
	refresh()


## Waren der nächsten Stufen; der Rest kommt nach _folded.
func _soon(goods: Array) -> Array:
	_folded = []
	if _unfolded:
		return goods
	var levels := []
	for good: StringName in goods:
		if not Goods.level_of(good) in levels:
			levels.append(Goods.level_of(good))
	var near := goods.filter(func(good: StringName) -> bool: return levels.find(Goods.level_of(good)) < SOON_LEVELS)
	# Die letzte Kachel der letzten Reihe gehört dem Rest.
	near = near.slice(0, SOON_LINES * _columns - 1)
	if goods.size() - near.size() <= 1:
		return goods
	_folded = goods.slice(near.size())
	return near + [FOLD]


func _now() -> Array:
	return [Goods.listed().hash(), _bar.supply.size(), Goods.locked().size(), _scroll.custom_minimum_size, Words.is_english()]


## Ordnet nur beim Öffnen, beim Suchen und wenn Ware dazukommt. Wer bestellt, behält die Kachel unter dem Zeiger.
func _arrange() -> void:
	_made_for = _now()
	_built_at = -1.0
	var wide := _scroll.custom_minimum_size.x - Shop.SLIDER
	if field.text:
		_found = Goods.search(field.text, Goods.listed() + Goods.locked())
	else:
		_groups = groups_of(_bar.supply, _bar.ranks())
		_shelves = by_department(_groups[REST])
	var most := maxi(int((wide + GAP) / (PlanBar.TILE.x + GAP)), 1)
	# Beim Suchen bleibt die Größe, sonst springt sie mit jedem Buchstaben.
	if field.text:
		_place(wide, mini(_columns, most))
	else:
		for columns in range(mini(ceili((wide + GAP) / (PlanBar.TILE.x * ZOOM_MOST + GAP)), most), most + 1):
			if _place(wide, columns) <= _scroll.custom_minimum_size.y:
				break
	_show_heads()
	_none.visible = _spots.is_empty()
	for good: StringName in _tiles.keys():
		if good == FOLD or not _spots.has(good) or _tiles[good].disabled == _bar.supply.has(good) or not _tiles[good].size.is_equal_approx(_tile):
			_tiles[good].queue_free()
			_tiles.erase(good)


## Verteilt alles auf so viele Spalten und sagt, wie hoch es wird.
func _place(wide: float, columns: int) -> float:
	_columns = columns
	_tile = PlanBar.TILE * ((wide + GAP) / columns - GAP) / PlanBar.TILE.x
	_spots.clear()
	_titles.clear()
	var y := 0.0
	if field.text:
		y = _lay(_found, y)
	else:
		for group: int in _groups:
			if group == REST and _groups[group].size() > REST_LINES * _columns:
				for shelf: String in _shelves:
					y = _lay_group(shelf, _shelves[shelf], y)
			elif _groups[group]:
				y = _lay_group(NAMES[group], _soon(_groups[group]) if group == LATER else _groups[group], y)
	_board.custom_minimum_size = Vector2(wide, y)
	return y


func _show_heads() -> void:
	while _heads.size() < _titles.size():
		_heads.append(Ui.caption(_board, ""))
	for i in _heads.size():
		_heads[i].visible = i < _titles.size()
		if _heads[i].visible:
			_heads[i].text = _titles.keys()[i]
			_heads[i].position = Vector2(0, _titles.values()[i])


func _lay_group(title: String, goods: Array, y: float) -> float:
	_titles[title] = y
	return _lay(goods, y + HEAD) + 8.0


func _lay(goods: Array, y: float) -> float:
	for i in goods.size():
		_spots[goods[i]] = Vector2(i % _columns * (_tile.x + GAP), y + i / _columns * (_tile.y + GAP))
	return y + ceili(goods.size() / float(_columns)) * (_tile.y + GAP)


## Name der Abteilung -> Waren, in der Reihenfolge der Abteilungen; Obst zuerst.
static func by_department(goods: Array) -> Dictionary:
	var result := {}
	for department: StringName in [&""] + Packs.DEPARTMENTS:
		var here := goods.filter(func(good: StringName) -> bool: return (Packs.CATALOG[good].department if Goods.is_pack(good) else &"") == department)
		if here:
			result["Obst" if department == &"" else Packs.title_of(department)] = here
	return result


## Zustand -> Waren, das Dringende zuerst.
static func groups_of(supply: Dictionary, ranks: Dictionary) -> Dictionary:
	var result := {}
	for group: int in NAMES:
		result[group] = []
	for good in PlanBar.by_rank(ranks):
		var state: int = supply[good].state
		result[state if NAMES.has(state) else REST].append(good)
	result[LATER] = Goods.locked()
	return result


## Was das Steuerkreuz erreicht: Bestellbares und die Kachel für den Rest.
func _can_reach(good: StringName) -> bool:
	return good == FOLD or _bar.supply.has(good)


func _first() -> StringName:
	for good in _spots:
		if _can_reach(good):
			return good
	return &""


## Zur nächsten bestellbaren Ware in dieser Richtung, auch über Überschriften hinweg.
func step(way: Vector2i) -> void:
	if not _spots.has(_chosen):
		_chosen = _first()
		return
	var goods := _spots.keys().filter(_can_reach)
	if way.x:
		_chosen = goods[clampi(goods.find(_chosen) + way.x, 0, goods.size() - 1)]
	else:
		var from := _spots[_chosen]
		var best := INF
		for good: StringName in goods:
			var off: Vector2 = _spots[good] - from
			var far := absf(off.y) * 10.0 + absf(off.x)
			if off.y * way.y > 1.0 and far < best:
				best = far
				_chosen = good
	var at := _spots[_chosen].y
	_glide.jump(clampf(_glide.goal(), at + _tile.y + GAP - _scroll.size.y, maxf(at - HEAD, 0.0)))


## Gibt zurück, ob die Taste gemeint war. Alles Getippte geht in die Suche.
func take_key(event: InputEvent) -> bool:
	if not (event is InputEventKey or event is InputEventJoypadButton):
		return false
	if event.is_action_pressed("ui_cancel"):
		cancel()
		return true
	for action: String in WAYS:
		if event.is_action_pressed(action, true):
			step(WAYS[action])
			return true
	if event.is_action_pressed("ui_accept") and not (event is InputEventKey and event.keycode == KEY_SPACE):
		if _chosen == FOLD:
			_unfold()
		elif _bar.supply.has(_chosen):
			_bar.order(_chosen)
			refresh()
		return true
	if event is InputEventJoypadButton:
		if event.is_action_pressed("interact") and _game.take_back(_chosen):
			_bar.refresh()
			refresh()
		return true
	if event.keycode == KEY_TAB:
		if event.pressed and not event.echo:
			close()
		return true
	field.type(event)
	# Kein Buchstabe soll dahinter etwas auslösen; F-Tasten dürfen durch.
	return event.unicode >= 32 or event.keycode == KEY_BACKSPACE


## So groß wie der Laden, und auf jeder Größe des Bildes dieselbe Luft am Rand.
func _fit() -> void:
	if size.x < 1.0:
		return
	_scroll.custom_minimum_size = Vector2(minf(size.x - 2 * Ui.MARGIN, Shop.WIDEST) - 2 * Shop.EDGE, size.y - 2 * Ui.MARGIN - 2 * Shop.EDGE - 38 - 14)
	if is_open:
		refresh()
