class_name FlowChain
extends HBoxContainer
## Der Weg der Ware als Kette: Annahme, Bereitstellplatz, Reserve, Greifplatz, Packen, Versand, Abgabe.
## Je Station ein Zeichen, eine Zahl und ein Balken, wie voll sie ist. Die Station, die gerade alles aufhält, ist rot gefüllt.
## Woher die Zahlen kommen, steht in look().

## Eine Station wurde angeklickt, siehe look().
signal chosen(station: Dictionary)

enum {CALM, TIGHT, STUCK}

const NAMES := {&"annahme": "Annahme", &"bereit": "Sonstige ab", &"reserve": "Reserve", &"greifplatz": "Greifplätze",
		&"packen": "Aufträge", &"versand": "Versand", &"abgabe": "Abgabe"}
const SIGNS := {&"annahme": &"abstellen", &"bereit": &"bereit", &"reserve": &"reserve", &"greifplatz": &"greifplatz",
		&"packen": &"auftraege", &"versand": &"palette", &"abgabe": &"unterwegs"}
const WIDE := 60.0
const TALL := 36.0

var _links: Dictionary[StringName, Link] = {}


## Eine Station. Der Strich davor führt von der vorigen hierher.
class Link extends Button:
	var station := {}
	var stops := false
	var first := false
	var _sign: Glyph

	func _init(id: StringName) -> void:
		focus_mode = FOCUS_NONE
		custom_minimum_size = Vector2(WIDE, TALL)
		mouse_default_cursor_shape = CURSOR_POINTING_HAND
		tooltip_text = NAMES.get(id, "")
		for state: String in ["normal", "hover", "pressed", "disabled"]:
			add_theme_stylebox_override(state, StyleBoxEmpty.new())
		_sign = Glyph.new(SIGNS.get(id, id), 22)
		_sign.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(_sign)

	func show_station(to: Dictionary, stuck: bool, leads: bool) -> void:
		var now := [to, stuck, leads]
		if now == [station, stops, first]:
			return
		station = to.duplicate()
		stops = stuck
		first = leads
		queue_redraw()

	func _color() -> Color:
		return Ui.INK if stops else Ui.ACCENT if station.get("state", CALM) != CALM else Ui.TEXT

	func _draw() -> void:
		if station.is_empty():
			return
		var seat := Rect2(9, 0, size.x - 9, size.y)
		if not first:
			var middle := size.y / 2
			draw_polyline(PackedVector2Array([Vector2(0, middle - 4), Vector2(4, middle), Vector2(0, middle + 4)]), Ui.MUTED, 1.6, true)
		var fill := Ui.BAD if stops else Color(1, 1, 1, 0.16 if button_pressed or get_draw_mode() == DRAW_PRESSED else 0.09 if is_hovered() else 0.0)
		draw_style_box(Ui.box(fill, 6, 0, Ui.ACCENT if not stops and station.state != CALM else Color.TRANSPARENT), seat)
		# Zeichen und Zahl stehen zusammen in der Mitte.
		var text := str(station.amount)
		var face := Ui.font(Ui.BOLD)
		var wide := Ui.width(text, Ui.BODY, face)
		var left := seat.position.x + (seat.size.x - 22 - 5 - wide) / 2
		var high := 24.0
		_sign.position = Vector2(roundf(left), 4)
		_sign.color = _color()
		Ui.write(self, text, Rect2(left + 27, 4, wide + 2, high - 2), HORIZONTAL_ALIGNMENT_LEFT, Ui.BODY, _color(), face)
		if station.most > 0:
			var track := Rect2(seat.position.x + 6, high + 5, seat.size.x - 12, 3)
			draw_rect(track, Color(_color(), 0.22))
			track.size.x *= clampf(float(station.amount) / station.most, 0.0, 1.0)
			draw_rect(track, _color())


func _init() -> void:
	add_theme_constant_override("separation", 3)
	size_flags_vertical = SIZE_SHRINK_CENTER
	mouse_filter = MOUSE_FILTER_IGNORE


## Ein Teil des Spiels, den es nicht in jedem Stand gibt: als Feld oder als Kind dieses Namens.
static func part(game: Game, called: String) -> Object:
	var there: Variant = game.get(called)
	return there if there else game.get_node_or_null(called)


## {stations: [{id, amount, most, state, at, remedy}], stops: id der Station, die alles aufhält}. Führt das Spiel Buch über
## seinen Warenfluss, gilt das; sonst reicht, was Lage und Aufträge hergeben.
static func look(game: Game) -> Dictionary:
	var flow := part(game, "flow")
	if flow:
		return {"stations": flow.stations(), "stops": flow.bottleneck()}
	var arrivals := Report.inbound(game)
	var shelves := Report.shelf(game)
	var waiting := game.orders.filter(func(order: Order) -> bool: return order.helper < 0).size()
	return {"stops": &"", "stations": [
		{"id": &"annahme", "amount": arrivals.x, "most": arrivals.y, "state": _tight(arrivals), "at": Vector3.INF, "remedy": &""},
		{"id": &"reserve", "amount": shelves.x, "most": shelves.y, "state": _tight(shelves), "at": Vector3.INF, "remedy": &""},
		{"id": &"packen", "amount": waiting, "most": 0, "state": CALM, "at": Vector3.INF, "remedy": &""}]}


static func _tight(use: Vector2i) -> int:
	return TIGHT if use.x > use.y * ReportRow.TIGHT else CALM


func refresh(now: Dictionary) -> void:
	var seen: Array[StringName] = []
	for station: Dictionary in now.stations:
		var id: StringName = station.id
		if not _links.has(id):
			_links[id] = Link.new(id)
			_links[id].pressed.connect(func() -> void: chosen.emit(_links[id].station))
			add_child(_links[id])
		move_child(_links[id], seen.size())
		_links[id].show_station(station, id == now.stops, seen.is_empty())
		_links[id].visible = true
		seen.append(id)
	for id: StringName in _links:
		if id not in seen:
			_links[id].visible = false


func links() -> Array[Link]:
	var result: Array[Link] = []
	for link: Link in get_children():
		if link.visible:
			result.append(link)
	return result
