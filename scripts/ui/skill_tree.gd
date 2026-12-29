class_name SkillTree
extends Control
## Die Ausbauten als Baum: Jeder Bereich hat seine Wurzel und wächst von links nach rechts.
## Angeordnet wird allein aus den Daten (areas, nodes); Orte stehen nirgends.

signal chosen(id: StringName)

const CELL := Vector2(188, 114)
## Das Zeichen des Bereichs und der erste Ausbau, von links gezählt.
const HUB := 26.0
const FIRST := 164.0
## Luft neben und unter einem Bereich; darüber steht sein Name.
const BESIDE := 34.0
const BETWEEN := 64.0
const HEAD := 30.0
const FURTHEST := 0.2
const NEAREST := 1.25
## Weiter weg stehen keine Namen mehr an den Knoten, nur noch an den Bereichen.
const NAMES_FROM := 0.62
const DIM := 0.16
const COLORS := {
	&"mobil": Color(0.45, 0.76, 1.0), &"ameise": Color(1.0, 0.7, 0.1), &"bt": Color(1.0, 0.47, 0.36), &"stapler": Color(0.76, 0.88, 0.33),
	&"team": Color(0.78, 0.68, 1.0), &"halle": Color(0.36, 0.88, 0.82), &"geschaeft": Color(0.45, 0.93, 0.55),
}

const SIGNS := {&"geschaeft": &"vertraege", &"mobil": &"schuhe", &"ameise": &"bt", &"stapler": &"stapler", &"team": &"personal",
		&"halle": &"fluegel", &"bt": &"palette"}


## Ein Ausbau: runde Marke mit einem Ringstück je Stufe, darunter Name und Preis.
class Knot extends Control:
	enum State { LOCKED, BLOCKED, DEAR, OPEN, MAXED }
	const RADIUS := 30.0
	const MOST := 12
	var color: Color
	var state := State.LOCKED
	var count := 0
	var most := 1
	var picked := false
	var hovered := false
	var names := true
	var icon: Glyph
	var title: Label
	var below: Label
	var lock: Glyph

	func _init(sign_id: StringName, text: String, tint: Color) -> void:
		color = tint
		size = CELL
		pivot_offset = middle()
		mouse_filter = MOUSE_FILTER_IGNORE
		icon = Glyph.new(sign_id, 32, tint)
		icon.position = middle() - Vector2(16, 16)
		add_child(icon)
		title = Ui.label(self, Ui.SMALL, Ui.TEXT, Ui.BOLD)
		title.text = text
		below = Ui.label(self, Ui.SMALL, Ui.MUTED)
		for line: Label in [title, below]:
			line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			line.clip_text = true
			line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			line.size = Vector2(CELL.x - 4, 20)
		title.position = Vector2(2, RADIUS * 2 + 11)
		below.position = Vector2(2, RADIUS * 2 + 29)
		lock = Glyph.new(&"schloss", 13, Ui.MUTED)
		lock.position = middle() + Vector2(21, 21) - Vector2(6.5, 6.5)
		add_child(lock)

	static func middle() -> Vector2:
		return Vector2(CELL.x / 2, RADIUS + 4)

	func dress() -> void:
		icon.color = Ui.INK if state == State.MAXED else Color(color, 0.42) if state == State.LOCKED else Color(1, 1, 1, 0.28) if state == State.BLOCKED else color
		lock.visible = state == State.LOCKED
		title.visible = names
		below.visible = names
		Ui.tint(title, Ui.MUTED if state in [State.LOCKED, State.BLOCKED] else Ui.TEXT)
		Ui.tint(below, Ui.MONEY if state == State.OPEN else Ui.MUTED)
		queue_redraw()

	func _draw() -> void:
		var at := middle()
		if picked or hovered:
			draw_circle(at, RADIUS + 7, Color(1, 1, 1, 0.95 if picked else 0.35), false, 2.0, true)
		if state == State.OPEN:
			draw_circle(at, RADIUS + 5, Color(color, 0.2), true, -1.0, true)
		draw_circle(at, RADIUS - 1, Color(0.085, 0.1, 0.13), true, -1.0, true)
		var fill := 1.0 if state == State.MAXED else 0.32 if count > 0 else 0.0 if state in [State.LOCKED, State.BLOCKED] else 0.12
		draw_circle(at, RADIUS - 5, Color(color, fill), true, -1.0, true)
		if state == State.BLOCKED:
			# Entweder-oder, und das andere ist gekauft: durchgestrichen.
			draw_circle(at, RADIUS, Color(1, 1, 1, 0.2), false, 2.0, true)
			var slash := Vector2.ONE.normalized() * RADIUS
			draw_line(at - slash, at + slash, Color(1, 1, 1, 0.3), 2.0, true)
			return
		# Der Ring beginnt oben; viele Stufen werden zu einem durchgehenden Bogen.
		var parts := most if most <= MOST else 1
		var gap := 0.17 if parts > 1 else 0.0
		var each := TAU / parts
		for i in parts:
			var full := clampf(float(count) * parts / most - i, 0.0, 1.0)
			var from := -PI / 2 + i * each + gap / 2
			draw_arc(at, RADIUS, from, from + each - gap, 48, Color(1, 1, 1, 0.1 if state == State.LOCKED else 0.24), 4.0, true)
			if full > 0.0:
				draw_arc(at, RADIUS, from, from + (each - gap) * full, 48, color, 4.0, true)
		if state == State.LOCKED:
			draw_circle(at + Vector2(21, 21), 11.0, Color(0.085, 0.1, 0.13), true, -1.0, true)


## Alles hinter den Knoten: Stamm, Äste und die Zeichen der Bereiche.
class Wood extends Control:
	var tree: SkillTree

	func _init(whose: SkillTree) -> void:
		tree = whose
		mouse_filter = MOUSE_FILTER_IGNORE

	func _draw() -> void:
		tree._draw_wood(self)


var areas := {}
var nodes := {}
var picked := &""
var zoom := 1.0
var _look := Vector2.ZERO
var _knots: Dictionary[StringName, Knot] = {}
## Bereich -> {"hub": Vector2, "rect": Rect2}
var _bands := {}
var _titles: Dictionary[StringName, Label] = {}
var _world: Control
var _wood: Wood
var _hits: Array[StringName] = []
var _searching := false
## Ausbau -> wie weit das Licht seine Linie entlang ist.
var _pulse := {}
var _drag := false
var _moved := 0.0
var _glide: Tween


func _init(all_areas: Dictionary, all_nodes: Dictionary) -> void:
	areas = all_areas
	nodes = all_nodes
	clip_contents = true
	_world = Control.new()
	_world.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_world)
	_wood = Wood.new(self)
	_world.add_child(_wood)
	for id: StringName in nodes:
		var data: Dictionary = nodes[id]
		_knots[id] = Knot.new(id, data.name, COLORS[data.area])
		_world.add_child(_knots[id])
	_arrange()
	# Ohne Größe fiele das Holz weg, sobald sein Ursprung aus dem Bild ist.
	_wood.size = _all().end
	resized.connect(_place)


## Wer im selben Bereich davor kommt; daran hängt der Knoten.
func parent_of(id: StringName) -> StringName:
	for before: StringName in nodes[id].get("needs", {}):
		if nodes[before].area == nodes[id].area:
			return before
	return &""


## Jeder Bereich wächst von links nach rechts. Zwei Reihen von Bereichen füllen ein breites Fenster am besten.
func _arrange() -> void:
	for area: StringName in areas:
		var rows := [0]
		var spots: Dictionary[StringName, Vector2] = {}
		for id: StringName in nodes:
			if nodes[id].area == area and parent_of(id) == &"":
				_seat(id, 0, rows, spots)
		var deep := 0.0
		for id: StringName in spots:
			deep = maxf(deep, spots[id].x)
			_knots[id].position = Vector2(FIRST + spots[id].x * CELL.x, spots[id].y * CELL.y + Knot.middle().y) - Knot.middle()
		_bands[area] = {"hub": Vector2(HUB, (rows[0] - 1) * CELL.y / 2 + Knot.middle().y),
				"rect": Rect2(0, 0, FIRST + (deep + 0.5) * CELL.x, rows[0] * CELL.y)}
	var order := areas.keys()
	var split := 1
	for i in range(1, order.size()):
		if maxf(_length(order.slice(0, i)), _length(order.slice(i))) < maxf(_length(order.slice(0, split)), _length(order.slice(split))):
			split = i
	var lines := [order.slice(0, split), order.slice(split)]
	var most := maxf(_length(lines[0]), _length(lines[1]))
	var top := 0.0
	for line: Array in lines:
		# Die kürzere Reihe wird auf dieselbe Breite gezogen.
		var gap := BESIDE + (most - _length(line)) / maxf(line.size() - 1, 1)
		var high: float = line.map(func(area: StringName) -> float: return _bands[area].rect.size.y).max()
		var left := 0.0
		for area: StringName in line:
			_seat_area(area, Vector2(left, top))
			left += _bands[area].rect.size.x + gap
		top += high + BETWEEN


func _length(line: Array) -> float:
	var sum := BESIDE * (line.size() - 1)
	for area: StringName in line:
		sum += _bands[area].rect.size.x
	return sum


func _seat_area(area: StringName, at: Vector2) -> void:
	var band: Dictionary = _bands[area]
	band.hub += at
	band.rect.position += at
	for id: StringName in nodes:
		if nodes[id].area == area:
			_knots[id].position += at
	var mark := Glyph.new(SIGNS[area], 30, Ui.INK)
	mark.position = band.hub - Vector2(15, 15)
	_world.add_child(mark)
	_titles[area] = Ui.label(_world, Ui.TITLE, COLORS[area], Ui.BOLD)
	_titles[area].text = areas[area].name


## Blätter bekommen je eine Zeile, ein Vorgänger sitzt in der Mitte seiner Nachfolger.
func _seat(id: StringName, deep: int, rows: Array, spots: Dictionary[StringName, Vector2]) -> float:
	var after := nodes.keys().filter(func(other: StringName) -> bool: return parent_of(other) == id)
	var row: float = rows[0]
	if after.is_empty():
		rows[0] += 1
	else:
		var lines := after.map(func(other: StringName) -> float: return _seat(other, deep + 1, rows, spots))
		row = (lines[0] + lines[-1]) / 2
	spots[id] = Vector2(deep, row)
	return row


func refresh(progress: Progress, money: int) -> void:
	for id: StringName in nodes:
		var knot := _knots[id]
		knot.count = progress.count(id)
		knot.most = nodes[id].max
		knot.below.text = ""
		if progress.is_maxed(id):
			knot.state = Knot.State.MAXED
		elif progress.blocked_by(id) != &"":
			knot.state = Knot.State.BLOCKED
		elif not progress.is_unlocked(id):
			knot.state = Knot.State.LOCKED
			if progress.level < progress.needed(id):
				knot.below.text = tr("Stufe %d") % progress.needed(id)
		else:
			knot.state = Knot.State.OPEN if money >= progress.price(id) else Knot.State.DEAR
			knot.below.text = Ui.euro(progress.price(id))
		knot.dress()
	_wood.queue_redraw()


func state_of(id: StringName) -> Knot.State:
	return _knots[id].state


func choose(id: StringName, go := true) -> void:
	if not _knots.has(id):
		return
	if _knots.has(picked):
		_knots[picked].picked = false
		_knots[picked].dress()
	picked = id
	_knots[id].picked = true
	_knots[id].dress()
	if go:
		_go_to(id)
	chosen.emit(id)


## Zum nächsten Knoten in dieser Richtung; beim Suchen nur von Treffer zu Treffer.
func step(way: Vector2) -> void:
	var from := _spot(picked)
	var best := INF
	var next := picked
	for id: StringName in _knots:
		if _searching and not id in _hits:
			continue
		var off := _spot(id) - from
		var along := off.dot(way)
		var far := along + 3.0 * absf(off.dot(way.orthogonal()))
		if along > 10.0 and far < best:
			best = far
			next = id
	if next != picked:
		choose(next)


func _spot(id: StringName) -> Vector2:
	return _knots[id].position + Knot.middle() if _knots.has(id) else Vector2.ZERO


## Alles auf einen Blick.
func overview(quick := false) -> void:
	_frame(_all(), quick)


func show_area(area: StringName, quick := false) -> void:
	_frame(_bands[area].rect, quick)


func _all() -> Rect2:
	var all: Rect2 = _bands.values()[0].rect
	for band: Dictionary in _bands.values():
		all = all.merge(band.rect)
	return all.grow_individual(8, 0, 8, 0)


func _frame(rect: Rect2, quick: bool) -> void:
	# Der Name darüber ist immer gleich groß und braucht seinen Platz.
	var near := clampf(minf(size.x / rect.size.x, (size.y - HEAD) / rect.size.y), FURTHEST, 1.0)
	_glide_to(rect.get_center() - Vector2(0, HEAD / 2 / near), near, quick)


## Rückt nur so weit wie nötig, damit der Knoten mit etwas Luft zu sehen ist.
func _go_to(id: StringName) -> void:
	var free := (size / zoom - CELL * 1.6).max(Vector2.ZERO) / 2
	var at := _spot(id)
	_glide_to(_look.clamp(at - free, at + free), zoom)


func _glide_to(look: Vector2, near: float, quick := false) -> void:
	if _glide:
		_glide.kill()
	if quick or not is_inside_tree():
		_look = look
		zoom = near
		_place()
		return
	var from := _look
	var was := zoom
	_glide = create_tween()
	_glide.tween_method(func(part: float) -> void:
		_look = from.lerp(look, part)
		zoom = lerpf(was, near, part)
		_place(), 0.0, 1.0, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _place() -> void:
	_world.scale = Vector2.ONE * zoom
	_world.position = size / 2 - _look * zoom
	var names := zoom >= NAMES_FROM
	for knot: Knot in _knots.values():
		if knot.names != names:
			knot.names = names
			knot.dress()
	# Die Namen der Bereiche bleiben in jeder Entfernung gleich groß.
	for area: StringName in _titles:
		var title := _titles[area]
		var band: Dictionary = _bands[area]
		title.scale = Vector2.ONE / minf(zoom, 1.0)
		title.position = Vector2(band.hub.x - 25, band.rect.position.y - title.get_combined_minimum_size().y * title.scale.y)


func _draw_wood(on: Control) -> void:
	for area: StringName in _bands:
		var hub: Vector2 = _bands[area].hub
		var here := not _searching or _hits.any(func(id: StringName) -> bool: return nodes[id].area == area)
		for id: StringName in nodes:
			if nodes[id].area == area:
				_draw_branch(on, id, hub, COLORS[area])
		on.draw_circle(hub, 25, Color(COLORS[area], 1.0 if here else DIM), true, -1.0, true)


func _draw_branch(on: Control, id: StringName, hub: Vector2, color: Color) -> void:
	var before := parent_of(id)
	var knot := _knots[id]
	var faint := DIM if _searching and not id in _hits else 1.0
	var path := _branch(hub if before == &"" else _spot(before), _spot(id))
	var tint := Color(1, 1, 1, 0.14) if knot.state in [Knot.State.LOCKED, Knot.State.BLOCKED] else Color(color, 0.95 if knot.count > 0 else 0.45)
	on.draw_polyline(path, Color(tint, tint.a * faint), 4.0 if knot.count > 0 else 2.5, true)
	if _pulse.has(id):
		on.draw_circle(_along(path, _pulse[id]), 7.0, Ui.TEXT, true, -1.0, true)
	# Entweder-oder: ein Bügel an der Außenseite fasst die beiden zusammen.
	var rival: StringName = nodes[id].get("rival", &"")
	if rival != &"" and _spot(rival).y > _spot(id).y:
		var x := _spot(id).x + Knot.RADIUS + 28
		var a := Vector2(x, _spot(id).y)
		var b := Vector2(x, _spot(rival).y)
		var line := Color(1, 1, 1, 0.34 * faint)
		on.draw_polyline(PackedVector2Array([a - Vector2(12, 0), a, b, b - Vector2(12, 0)]), line, 2.0, true)
		var middle := (a + b) / 2
		on.draw_circle(middle, 9, Color(0.06, 0.075, 0.1), true, -1.0, true)
		for up: float in [-1.0, 1.0]:
			var tip := middle + Vector2(0, up * 7)
			on.draw_polyline(PackedVector2Array([tip - Vector2(4, up * 4), tip, tip - Vector2(-4, up * 4)]), Color(1, 1, 1, 0.7 * faint), 2.0, true)


## Waagerecht hinaus, dann mit runden Ecken zur Zeile des Nachfolgers.
func _branch(from: Vector2, to: Vector2) -> PackedVector2Array:
	var path := PackedVector2Array([from])
	var bend := to.x - Knot.RADIUS - 32
	var drop := to.y - from.y
	if absf(drop) > 1.0:
		var bow := minf(14.0, absf(drop) / 2)
		var down := signf(drop)
		for i in 7:
			var turn := i / 6.0 * PI / 2
			path.append(Vector2(bend - bow * (1 - sin(turn)), from.y + down * bow * (1 - cos(turn))))
		for i in 7:
			var turn := i / 6.0 * PI / 2
			path.append(Vector2(bend + bow * (1 - cos(turn)), to.y - down * bow * (1 - sin(turn))))
	path.append(to)
	return path


func _along(path: PackedVector2Array, part: float) -> Vector2:
	var left := 0.0
	for i in path.size() - 1:
		left += path[i].distance_to(path[i + 1])
	left *= part
	for i in path.size() - 1:
		var bit := path[i].distance_to(path[i + 1])
		if left <= bit and bit > 0.0:
			return path[i].lerp(path[i + 1], left / bit)
		left -= bit
	return path[-1]


## Gekauft: Ein Licht läuft die Linie entlang, dann federt der Knoten.
func celebrate(id: StringName) -> void:
	var tween := create_tween()
	tween.tween_method(func(part: float) -> void:
		_pulse[id] = part
		_wood.queue_redraw(), 0.0, 1.0, 0.18)
	tween.tween_callback(func() -> void:
		_pulse.erase(id)
		_wood.queue_redraw())
	tween.tween_property(_knots[id], "scale", Vector2.ONE * 1.16, 0.06)
	tween.tween_property(_knots[id], "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Treffer leuchten, der Rest tritt zurück; die Ansicht rückt zum besten. Gibt die Treffer zurück, den besten zuerst.
func search(text: String) -> Array[StringName]:
	_searching = SkillSearch.fold(text) != ""
	_hits.clear()
	if _searching:
		_hits = SkillSearch.find(text, areas, nodes)
	for id: StringName in _knots:
		_knots[id].modulate.a = 1.0 if not _searching or id in _hits else DIM
	for area: StringName in _titles:
		var here := not _searching or _hits.any(func(id: StringName) -> bool: return nodes[id].area == area)
		_titles[area].modulate.a = 1.0 if here else DIM
	_wood.queue_redraw()
	if _hits:
		choose(_hits[0], false)
		# Alle Treffer auf einmal, solange man sie noch lesen kann, sonst zum besten.
		var all := Rect2(_spot(_hits[0]), Vector2.ZERO)
		for id in _hits:
			all = all.expand(_spot(id))
		all = all.grow_individual(CELL.x / 2, Knot.RADIUS + 12, CELL.x / 2, CELL.y - Knot.RADIUS)
		if minf(size.x / all.size.x, (size.y - HEAD) / all.size.y) >= NAMES_FROM:
			_frame(all, false)
		else:
			show_area(nodes[_hits[0]].area)
	return _hits


func _knot_at(at: Vector2) -> StringName:
	var spot := (at - _world.position) / zoom
	for id: StringName in _knots:
		if spot.distance_to(_spot(id)) < Knot.RADIUS + 8:
			return id
	return &""


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			if event.pressed:
				var near := clampf(zoom * (1.12 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1 / 1.12), FURTHEST, NEAREST)
				# Was unter dem Zeiger liegt, bleibt dort.
				var off: Vector2 = event.position - size / 2
				_glide_to(_look + off / zoom - off / near, near, true)
			accept_event()
		elif event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_MIDDLE]:
			_drag = event.pressed
			if event.pressed:
				_moved = 0.0
			elif _moved < 6.0:
				choose(_knot_at(event.position), false)
			accept_event()
	elif event is InputEventMouseMotion:
		if _drag:
			_moved += event.relative.length()
			var all := _all()
			_glide_to((_look - event.relative / zoom).clamp(all.position, all.end), zoom, true)
			return
		var over := _knot_at(event.position)
		mouse_default_cursor_shape = CURSOR_POINTING_HAND if over else CURSOR_ARROW
		for id: StringName in _knots:
			if _knots[id].hovered != (id == over):
				_knots[id].hovered = id == over
				_knots[id].queue_redraw()
