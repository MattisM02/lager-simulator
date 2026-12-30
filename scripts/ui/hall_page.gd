class_name HallPage
extends HBoxContainer
## Die Halle als Plan im Laden: Was schon steht, ist gefüllt, was man bauen kann, trägt seinen Preis, der Rest ein Schloss.
## Ein Klick wählt einen Bereich, rechts steht, was er bringt und kostet.

signal wanted(id: StringName)
signal picked

## Je Feld: Lage in der Halle (siehe Areas), der Bereich aus Balance.ZONES und ab welcher seiner Stufen das Feld steht.
## part: was fest dazugehört, unten links im Feld.
const AREAS := {
	&"gang_1": {"at": Areas.AISLE_1, "zone": &"gang", "step": 1, "part": Areas.STAGING, "part_sign": &"bereit", "sign": &"fach", "name": "Gang 1", "gain": "Mehr Regale, mehr Aufträge", "color": Color(0.36, 0.72, 1.0)},
	&"gang_2": {"at": Areas.AISLE_2, "zone": &"gang", "step": 2, "sign": &"fach", "name": "Gang 2", "gain": "Mehr Regale, mehr Aufträge", "color": Color(0.36, 0.72, 1.0)},
	&"kuehle": {"at": Areas.COOL, "zone": &"kuehle", "sign": &"kuehle", "name": "Kühle", "gain": "Kühlware bringt mehr Geld", "color": Color(0.48, 0.9, 0.95)},
	&"obst": {"at": Areas.FRUIT, "zone": &"obst", "sign": &"obst", "name": "Obst", "gain": "Mehr Platz für Obst", "color": Color(0.45, 0.93, 0.55)},
	&"aktuell": {"at": Areas.PROMO, "zone": &"aktuell", "sign": &"palette", "name": "Aktuell", "gain": "Aktionsware steht direkt am Versand", "color": Color(0.95, 0.6, 0.86)},
	&"ladestation": {"at": Areas.CHARGING, "zone": &"ladestation", "sign": &"laden", "name": "Ladestation", "gain": "Lädt die Ameisen über Nacht", "color": Color(0.76, 0.62, 1.0)},
	&"presse": {"at": Areas.WASTE, "zone": &"presse", "sign": &"tonne", "name": "Pappresse", "gain": "Aus Pappe wird Geld", "color": Color(0.8, 0.74, 0.62)},
	&"rolltor": {"at": Rect2(Areas.COOL_DOOR - 3.5, Areas.COOL.end.y - 3.5, 7.0, 7.0), "zone": &"rolltor", "sign": &"tor", "name": "Rolltor", "gain": "Öffnet von allein", "color": Color(0.95, 0.96, 0.98)},
}
const DETAIL := 330.0

var chosen := &""
var _states := {}
var _money := 0
var _plan := Control.new()
var _spots: Dictionary[StringName, Spot] = {}
var _tile: PanelContainer
var _sign: Glyph
var _title: Label
var _gain: Label
var _steps: Label
var _price: Button


class Spot extends Button:
	var id := &""
	var state := {}
	var dear := false
	var on := false

	func _init(area: StringName) -> void:
		id = area
		focus_mode = FOCUS_NONE
		mouse_default_cursor_shape = CURSOR_POINTING_HAND
		_dress()

	func _dress() -> void:
		var color: Color = AREAS[id].color
		var there: bool = state.get("count", 0) > 0
		var strength := {"normal": 0.0, "hover": 0.09, "pressed": 0.18, "disabled": 0.0}
		for part: String in strength:
			add_theme_stylebox_override(part, Ui.box(Color(color, strength[part] + (0.24 if there else 0.03)), 5, 0,
					Color.WHITE if on else Color(color, 0.9 if there else 0.0), 2 if on else 1))

	func _draw() -> void:
		if state.is_empty():
			return
		var look: Dictionary = AREAS[id]
		var color: Color = look.color
		var there: bool = state.count > 0
		if not there and not on:
			for side: Array in [[0, 0, 1, 0], [1, 0, 1, 1], [1, 1, 0, 1], [0, 1, 0, 0]]:
				draw_dashed_line(Vector2(side[0], side[1]) * size, Vector2(side[2], side[3]) * size, Color(color, 0.75 if state.open else 0.3), 1.4, 7.0)
		var ink := color if there or state.open else Ui.MUTED
		var small := size.y < 62 or size.x < 70
		var words: String = "" if state.count >= state.most else Ui.euro(state.price) if state.open else ""
		var lock: bool = not state.open and state.count < state.most
		# Zeichen, Name und Preis als eine Gruppe in der Mitte.
		var names := not small and Ui.width(tr(look.name), Ui.BODY, Ui.font(Ui.BOLD)) < size.x - 8
		var tall := 26.0 + (20.0 if names else 0.0) + (20.0 if (words or lock) and not small else 0.0)
		var room := size.y
		if look.has("part"):
			var one: float = size.x / look.at.size.x
			var seat := Rect2(3, size.y - 3 - look.part.size.y * one, look.part.size.x * one, look.part.size.y * one)
			draw_style_box(Ui.box(Color(Ui.ACCENT, 0.25 if there else 0.06), 3, 0, Color(Ui.ACCENT, 0.8 if there else 0.35)), seat)
			_glyph(look.part_sign, Rect2(seat.get_center() - Vector2(8, 8), Vector2(16, 16)), Ui.ACCENT if there else Ui.MUTED)
			room = seat.position.y
		if state.fresh:
			Ui.spark(self, Vector2(13, 13))
		var y := (room - tall) / 2
		_glyph(look.sign, Rect2(size.x / 2 - 12, y + 1, 24, 24), ink)
		y += 26
		if names:
			Ui.write(self, tr(look.name), Rect2(0, y, size.x, 20), HORIZONTAL_ALIGNMENT_CENTER, Ui.BODY, Ui.TEXT if there or state.open else Ui.MUTED, Ui.font(Ui.BOLD))
			y += 20
		if small:
			if lock:
				_glyph(&"schloss", Rect2(size.x - 15, size.y - 15, 12, 12), Ui.MUTED)
		elif lock:
			var text := HallPage.why(state)
			var wide := Ui.width(text, Ui.SMALL) + 17
			_glyph(&"schloss", Rect2(size.x / 2 - wide / 2, y + 3, 13, 13), Ui.MUTED)
			Ui.write(self, text, Rect2(size.x / 2 - wide / 2 + 17, y, wide, 20), HORIZONTAL_ALIGNMENT_LEFT, Ui.SMALL, Ui.MUTED)
		elif words:
			Ui.write(self, words, Rect2(0, y, size.x, 20), HORIZONTAL_ALIGNMENT_CENTER, Ui.SMALL, Ui.BAD if dear else Ui.MONEY, Ui.font(Ui.BOLD))

	func _glyph(sign_id: StringName, into: Rect2, color: Color) -> void:
		var there := get_node_or_null(NodePath(sign_id)) as Glyph
		if there == null:
			there = Glyph.new(sign_id, into.size.x)
			there.name = sign_id
			there.mouse_filter = MOUSE_FILTER_IGNORE
			add_child(there)
		there.position = into.position.round()
		there.color = color
		there.visible = true

	func show_state(to: Dictionary, too_dear: bool, picked_now: bool) -> void:
		if [to, too_dear, picked_now] == [state, dear, on]:
			return
		state = to
		dear = too_dear
		on = picked_now
		_dress()
		for sign: Glyph in get_children():
			sign.visible = false
		queue_redraw()


func _init() -> void:
	add_theme_constant_override("separation", 26)
	_plan.size_flags_horizontal = SIZE_EXPAND_FILL
	_plan.mouse_filter = MOUSE_FILTER_IGNORE
	_plan.draw.connect(_draw_hall)
	_plan.resized.connect(_seat)
	add_child(_plan)
	for id: StringName in AREAS:
		var spot := Spot.new(id)
		_spots[id] = spot
		_plan.add_child(spot)
		spot.pressed.connect(func() -> void:
			choose(id)
			picked.emit())
	var side := Ui.column(self, 14)
	side.custom_minimum_size.x = DETAIL
	side.alignment = BoxContainer.ALIGNMENT_CENTER
	_tile = Ui.panel(side, Ui.box(Ui.RAISED, 10, 16, Ui.EDGE))
	var lines := Ui.column(_tile, 8)
	var head := Ui.row(lines, 10)
	_sign = Glyph.new(&"fach", 30)
	head.add_child(_sign)
	_title = Ui.label(head, Ui.TITLE, Ui.TEXT, Ui.BOLD)
	Ui.spring(head)
	_steps = Ui.label(head, Ui.BODY, Ui.MUTED, Ui.BOLD)
	_gain = Ui.label(lines, Ui.BODY, Ui.TEXT)
	_gain.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_gain.custom_minimum_size = Vector2(DETAIL - 32, 44)
	_price = Button.new()
	_price.focus_mode = FOCUS_NONE
	_price.custom_minimum_size.y = 46
	_price.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	Ui.dress(_price, true)
	_price.pressed.connect(buy)
	lines.add_child(_price)


## Je Feld {count, most, price, level, before, open}. before: dieser Bereich fehlt noch davor.
static func states_of(progress: Progress) -> Dictionary:
	var result := {}
	for id: StringName in AREAS:
		var zone: StringName = AREAS[id].zone
		if not Balance.ZONES.has(zone):
			continue
		var count := progress.count(zone)
		var before := progress.missing(zone)
		var first: String = Balance.ZONES[before[0]].name if before and progress.level >= progress.needed(zone) else ""
		var state := {"count": count, "most": Balance.ZONES[zone].max, "price": progress.price(zone), "level": progress.needed(zone), "before": first, "open": progress.is_unlocked(zone)}
		if AREAS[id].has("step"):
			# Mehrere Felder teilen sich einen Bereich: Jedes ist eine seiner Stufen.
			var step: int = AREAS[id].step
			state.count = int(count >= step)
			state.most = 1
			if count < step - 1:
				state.open = false
				state.before = AREAS.keys()[step - 2]
		state.fresh = progress.news.has(zone) and state.open and state.count < state.most
		result[id] = state
	return result


## Warum es noch nicht geht: Stufe oder Bereich davor.
static func why(state: Dictionary) -> String:
	return TranslationServer.translate(AREAS[state.before].name if AREAS.has(state.before) else state.before) if state.before else Ui.from_level(TranslationServer.translate("Stufe %d", &"Lager"), state.level)


func refresh(states: Dictionary, money: int) -> void:
	_states = states
	_money = money
	if chosen not in states:
		# Zuerst zeigt er, was man sich gerade leisten kann.
		var ready := states.keys().filter(func(id: StringName) -> bool: return states[id].open and states[id].count < states[id].most and states[id].price <= money)
		chosen = ready[0] if ready else states.keys()[0] if states else &""
	for id in _spots:
		_spots[id].visible = states.has(id)
		if states.has(id):
			_spots[id].show_state(states[id], money < states[id].price, id == chosen)
	_tile.visible = chosen != &""
	if chosen == &"":
		return
	var state: Dictionary = states[chosen]
	_sign.id = AREAS[chosen].sign
	_sign.color = AREAS[chosen].color
	_title.text = AREAS[chosen].name
	_gain.text = AREAS[chosen].gain
	_steps.text = "%d / %d" % [state.count, state.most] if state.most > 1 and state.most < 100 else ""
	var done: bool = state.count >= state.most
	_price.text = tr("Steht") if done else Ui.euro(state.price) if state.open else why(state)
	_price.disabled = done or not state.open or money < state.price


func choose(id: StringName) -> void:
	# Ein Bereich mit mehreren Feldern: das erste, das noch fehlt.
	for tile: StringName in _states:
		if tile == id or (AREAS[tile].zone == id and _states[tile].count == 0):
			chosen = tile
			refresh(_states, _money)
			return


func buy() -> void:
	if not _price.disabled:
		wanted.emit(AREAS[chosen].zone)


## Pfeile und Steuerkreuz: zum nächsten Bereich in dieser Richtung.
func step(way: Vector2) -> void:
	var from := _middle(chosen)
	var best := &""
	var least := INF
	for id: StringName in _states:
		var off := _middle(id) - from
		if off.dot(way) > 1.0:
			var far := off.length() + absf(off.cross(way)) * 1.5
			if far < least:
				least = far
				best = id
	if best:
		choose(best)
		picked.emit()


func _middle(id: StringName) -> Vector2:
	return (AREAS[id].at as Rect2).get_center() if AREAS.has(id) else Areas.HALL.get_center()


func _scale() -> float:
	return minf(_plan.size.x / Areas.HALL.size.x, _plan.size.y / Areas.HALL.size.y)


## Ein Rechteck der Halle auf dem Plan.
func _on_plan(at: Rect2) -> Rect2:
	var one := _scale()
	return Rect2(((_plan.size - Areas.HALL.size * one) / 2).round() + (at.position - Areas.HALL.position) * one, at.size * one)


func _seat() -> void:
	for id in _spots:
		var at := _on_plan(AREAS[id].at).grow(-1.5)
		_spots[id].position = at.position
		_spots[id].size = at.size
	_plan.queue_redraw()


## Außenwand, Tore im Westen, der Eingang im Osten, Annahme, Versand und das Büro.
func _draw_hall() -> void:
	_plan.draw_style_box(Ui.box(Color(1, 1, 1, 0.03), 4, 0, Color(1, 1, 1, 0.35), 2), _on_plan(Areas.HALL).grow(2))
	for gate: float in Areas.INBOUND_GATES + Areas.OUTBOUND_GATES + Areas.COOL_GATES + ([Areas.EXPRESS_GATE, Areas.DRIVE_GATE] as Array[float]):
		var at := _on_plan(Rect2(Areas.HALL.position.x, gate - 1.7, 0, 3.4))
		_plan.draw_rect(Rect2(at.position.x - 5, at.position.y, 6, at.size.y), Color(1, 1, 1, 0.55))
	var entry := _on_plan(Rect2(Areas.HALL.end.x, Areas.ENTRY - 2.0, 0, 4))
	_plan.draw_rect(Rect2(entry.position.x - 2, entry.position.y, 6, entry.size.y), Ui.SOLID)
	for area: Rect2 in [Areas.INBOUND, Areas.OUTBOUND]:
		_plan.draw_style_box(Ui.box(Color(1, 1, 1, 0.07), 3), _on_plan(area))
	var office := _on_plan(Areas.BOSS_OFFICE)
	_plan.draw_style_box(Ui.box(Color(1, 1, 1, 0.06), 3, 0, Color(1, 1, 1, 0.3)), office)
	Ui.write(_plan, tr("Büro"), office, HORIZONTAL_ALIGNMENT_CENTER, Ui.SMALL, Ui.MUTED)
