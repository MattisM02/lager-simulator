class_name SkillTree
extends Control
## Die Ausbauten als Baum: Jeder Bereich hat seine Wurzel und wächst von links nach rechts.
## Angeordnet wird allein aus den Daten (areas, nodes); Orte stehen nirgends.

signal chosen(id: StringName)
## Ein Knoten wurde angeklickt.
signal clicked(id: StringName)

const CELL := Vector2(240, 112)
## Das Zeichen des Bereichs und der erste Ausbau, von links gezählt.
const HUB := 26.0
const FIRST := 204.0
## Luft neben und unter einem Bereich; darüber steht sein Name.
const BESIDE := 20.0
const BETWEEN := 56.0
const HEAD := 30.0
const FURTHEST := 0.2
const NEAREST := 1.25
## Ab hier steht der Preis unter dem Namen. Weiter weg bleibt der Name, solange er passt, und die Zeichen werden kräftiger.
const PRICES_FROM := 0.6
const BULK := 1.2
## Kleiner als so viele Bildpunkte wird kein Name geschrieben.
const LEAST := 12.0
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
	## Abgeblendet beim Suchen.
	var dim := false
	var best := false
	## So groß ist das Zeichen, 1 = aus der Nähe.
	var bulk := 1.0
	var _near := true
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
		icon.pivot_offset = Vector2(16, 16)
		add_child(icon)
		title = Ui.label(self, Ui.SMALL, Ui.TEXT, Ui.BOLD)
		title.text = text
		below = Ui.label(self, Ui.SMALL, Ui.MUTED)
		for line: Label in [title, below]:
			line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			line.clip_text = true
			line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			line.size = Vector2(CELL.x - 4, 20)
		below.position = Vector2(2, RADIUS * 2 + 29)
		lock = Glyph.new(&"schloss", 13, Ui.MUTED)
		lock.position = middle() + Vector2(21, 21) - Vector2(6.5, 6.5)
		add_child(lock)

	static func middle() -> Vector2:
		return Vector2(CELL.x / 2, RADIUS + 4)

	## Schrift behält im Bild ihre Größe, egal wie weit weg der Baum ist.
	func fit(zoom: float, named: bool) -> void:
		var near := zoom >= PRICES_FROM
		var write := lettering(zoom)
		# Mit großer Schrift macht das Zeichen dem Preis darüber Platz.
		bulk = BULK if not near else 0.88 if write > 1.1 else 1.0
		icon.scale = Vector2.ONE * bulk
		title.visible = near or named
		title.scale = Vector2.ONE * write
		title.size = Vector2((CELL.x - 4) / write, 20)
		title.position = Vector2(2, middle().y + RADIUS * bulk + (7 if near else 1))
		below.visible = near
		below.scale = title.scale
		below.size = title.size
		below.position = title.position + Vector2(0, 18 * write)
		_near = near
		lock.visible = near and state == State.LOCKED
		queue_redraw()

	## Breite des Namens im Baum.
	func wide() -> float:
		return minf(title.get_theme_font("font").get_string_size(tr(title.text), HORIZONTAL_ALIGNMENT_LEFT, -1, title.get_theme_font_size("font_size")).x, title.size.x) * title.scale.x

	## Von Weitem gleicht die Schrift den Abstand ganz aus, aus der Nähe nur so weit, wie Name und Preis Platz haben.
	static func lettering(zoom: float) -> float:
		return 1.0 / zoom if zoom < PRICES_FROM else clampf(1.0 / zoom, 1.0, 1.2)

	func dress() -> void:
		icon.color = color if dim else Ui.INK if state == State.MAXED else Color(color, 0.42) if state == State.LOCKED else Color(1, 1, 1, 0.28) if state == State.BLOCKED else color
		lock.visible = _near and state == State.LOCKED
		Ui.tint(title, Ui.MUTED if state in [State.LOCKED, State.BLOCKED] else Ui.TEXT)
		Ui.tint(below, Ui.MONEY if state == State.OPEN else Ui.MUTED)
		queue_redraw()

	func _draw() -> void:
		draw_set_transform(middle(), 0.0, Vector2.ONE * bulk)
		var at := Vector2.ZERO
		if picked or hovered:
			draw_circle(at, RADIUS + 7, Color(1, 1, 1, 0.95 if picked else 0.35), false, 2.0, true)
		if state == State.OPEN:
			draw_circle(at, RADIUS + 5, Color(color, 0.2), true, -1.0, true)
		draw_circle(at, RADIUS - 1, Color(0.085, 0.1, 0.13), true, -1.0, true)
		var fill := 0.32 if dim else 1.0 if state == State.MAXED else 0.32 if count > 0 else 0.0 if state in [State.LOCKED, State.BLOCKED] else 0.12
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
		if lock.visible:
			draw_circle(at + Vector2(21, 21) / bulk, 11.0 / bulk, Color(0.085, 0.1, 0.13), true, -1.0, true)
		elif best:
			draw_circle(at + Vector2(22, -22), 8.0, Color(0.085, 0.1, 0.13), true, -1.0, true)
			draw_circle(at + Vector2(22, -22), 5.5, Ui.MONEY, true, -1.0, true)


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
## Wohin der Blick gerade unterwegs ist.
var _goal := Vector2.ZERO
var _goal_zoom := 1.0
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
var _progress: Progress
## So breit ist der längste Name.
var _widest := 0.0
## Zu sehen ist gerade alles; so bleibt es auch, wenn sich das Fenster ändert.
var _whole := true
## Der Ausschnitt, den der Baum gerade ganz zeigt; leer, sobald jemand schiebt oder zoomt.
var _framed := Rect2()
## Mit diesem Bereich hat es begonnen, seitdem hat niemand den Ausschnitt geändert.
var _first := &""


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
	resized.connect(func() -> void:
		# Ein Ausschnitt bleibt ganz im Bild, bis jemand selbst schiebt oder zoomt.
		if _first != &"":
			begin(_first)
			return
		var whole := _whole
		if _framed.has_area() or _whole:
			_frame(_framed if _framed.has_area() else _all(), true)
			_whole = whole
		else:
			_place())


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


func refresh(progress: Progress, money: int, best := &"") -> void:
	_progress = progress
	_widest = 0.0
	for id: StringName in nodes:
		var knot := _knots[id]
		knot.count = progress.count(id)
		knot.most = nodes[id].max
		knot.below.text = ""
		knot.best = id == best
		_widest = maxf(_widest, Ui.width(tr(nodes[id].name), Ui.SMALL, Ui.font(Ui.BOLD)))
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
	_place()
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
	if go and not _whole:
		_go_to(id)
	chosen.emit(id)


## Zum nächsten Knoten in dieser Richtung; beim Suchen nur von Treffer zu Treffer. False, wenn es dort nicht weitergeht.
func step(way: Vector2) -> bool:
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
	if next == picked:
		return false
	choose(next)
	return true


func _spot(id: StringName) -> Vector2:
	return _knots[id].position + Knot.middle() if _knots.has(id) else Vector2.ZERO


## Zum Öffnen: alles auf einen Blick. Passen dabei keine Namen hinein, etwa bei großer Schrift, gleich dieser Bereich. Leer: immer alles.
func begin(area: StringName) -> void:
	overview(true)
	if area != &"" and not names_fit():
		show_area(area, true)
	# Steht die Größe noch nicht fest, wird beim nächsten Mal neu entschieden.
	_first = area


## Alles auf einen Blick.
func overview(quick := false) -> void:
	_frame(_all(), quick)
	_whole = true


func shows_all() -> bool:
	return _whole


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
	_framed = rect


## Rückt nur so weit wie nötig, damit der Knoten mit etwas Luft zu sehen ist.
func _go_to(id: StringName) -> void:
	var free := (size / _goal_zoom - CELL * 1.6).max(Vector2.ZERO) / 2
	var at := _spot(id)
	_glide_to(_goal.clamp(at - free, at + free), _goal_zoom)


func _glide_to(look: Vector2, near: float, quick := false) -> void:
	if _glide:
		_glide.kill()
	_whole = false
	_framed = Rect2()
	_first = &""
	_goal = look
	_goal_zoom = near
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
	for knot: Knot in _knots.values():
		knot.fit(zoom, names_fit())
	_wood.queue_redraw()
	# Die Namen der Bereiche bleiben in jeder Entfernung gleich groß.
	for area: StringName in _titles:
		var title := _titles[area]
		var band: Dictionary = _bands[area]
		title.scale = Vector2.ONE / minf(zoom, 1.0)
		title.position = Vector2(band.hub.x - 25, band.rect.position.y - title.get_combined_minimum_size().y * title.scale.y)


## Von Weitem stehen die Namen nur da, wenn alle ganz Platz haben und lesbar sind.
func names_fit() -> bool:
	var real := get_viewport().get_screen_transform().get_scale().y if is_inside_tree() else 1.0
	return _widest <= (CELL.x - 6) * zoom and Ui.SMALL * real >= LEAST and CELL.y * zoom >= Knot.RADIUS * 2 * BULK * zoom + 18


func _draw_wood(on: Control) -> void:
	for area: StringName in _bands:
		var hub: Vector2 = _bands[area].hub
		var here := not _searching or _hits.any(func(id: StringName) -> bool: return nodes[id].area == area)
		for id: StringName in nodes:
			if nodes[id].area == area:
				_draw_branch(on, id, hub, COLORS[area])
		on.draw_circle(hub, 25, Color(COLORS[area], 1.0 if here else DIM), true, -1.0, true)
	# Eins von beiden: Wo sich der Weg zu den zweien teilt, steht „oder“.
	for id: StringName in nodes:
		var rival := _progress.rival(id) if _progress else &""
		if rival != &"" and _spot(rival).y > _spot(id).y:
			var names := maxf(_knots[id].wide(), _knots[rival].wide())
			_draw_or(on, Vector2(_bend(id), (_spot(id).y + _spot(rival).y) / 2), _spot(id).x - names / 2 - 6, _spot(parent_of(id)).x + Knot.RADIUS * BULK + 4 if parent_of(id) != &"" else -INF,
					DIM if _knots[id].dim and _knots[rival].dim else 1.0, _knots[id].count + _knots[rival].count > 0)


func _draw_branch(on: Control, id: StringName, hub: Vector2, color: Color) -> void:
	var before := parent_of(id)
	var knot := _knots[id]
	var faint := DIM if _searching and not id in _hits else 1.0
	var path := _branch(hub if before == &"" else _spot(before), _spot(id), _bend(id))
	var tint := Color(1, 1, 1, 0.14) if knot.state in [Knot.State.LOCKED, Knot.State.BLOCKED] else Color(color, 0.95 if knot.count > 0 else 0.45)
	on.draw_polyline(path, Color(tint, tint.a * faint), 4.0 if knot.count > 0 else 2.5, true)
	if _pulse.has(id):
		on.draw_circle(_along(path, _pulse[id]), 7.0, Ui.TEXT, true, -1.0, true)


## Bleibt zwischen „from“ und „until“, sonst verdeckt das Schild den Ring davor oder den Anfang eines langen Namens.
func _draw_or(on: Control, at: Vector2, until: float, from: float, faint: float, decided: bool) -> void:
	var write := Knot.lettering(zoom) * (1.0 if zoom >= PRICES_FROM or names_fit() else 0.75)
	var word := tr("oder")
	var face := Ui.font(Ui.BOLD)
	var wide := Ui.width(word, Ui.SMALL, face)
	if _knots.values()[0].title.visible:
		at.x = minf(maxf(at.x, from + (wide / 2 + 11) * write), until - (wide / 2 + 11) * write)
	on.draw_set_transform(at, 0.0, Vector2.ONE * write)
	var plate := Rect2(-wide / 2 - 8, -10, wide + 16, 20)
	on.draw_style_box(Ui.box(Ui.SOLID, 10), plate.grow(3))
	on.draw_style_box(Ui.box(Color(1, 1, 1, (0.1 if decided else 0.9) * faint), 10), plate)
	# Auf die Mitte der kleinen Buchstaben gesetzt, nicht auf die Zeile.
	on.draw_string(face, Vector2(-wide / 2, 4.5), word, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.SMALL, Color(1, 1, 1, 0.5 * faint) if decided else Color(Ui.INK, faint))
	on.draw_set_transform(Vector2.ZERO)


## Hier biegt der Weg zu diesem Knoten ab: mitten in der Lücke zwischen dem Namen davor und den Namen dahinter.
func _bend(id: StringName) -> float:
	var usual := _spot(id).x - CELL.x / 2 - 19
	var before := parent_of(id)
	if before == &"" or not _knots[id].title.visible:
		return usual
	var from := _spot(before).x + _knots[before].wide() / 2
	var until := INF
	for other: StringName in nodes:
		if parent_of(other) == before:
			until = minf(until, _spot(other).x - _knots[other].wide() / 2)
	return (from + until) / 2 if until > from else usual


## Waagerecht hinaus, dann mit runden Ecken zur Zeile des Nachfolgers.
func _branch(from: Vector2, to: Vector2, bend: float) -> PackedVector2Array:
	var path := PackedVector2Array([from])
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


## Gekauft: Ein Licht läuft die Linie entlang, dann federt der Knoten. Was dadurch frei wird, leuchtet danach genauso auf.
func celebrate(id: StringName, income := 0.0, freed: Array[StringName] = []) -> void:
	_flash(id)
	if income >= 0.05:
		_rise(id, income)
	if freed:
		create_tween().tween_callback(func() -> void: freed.map(_flash)).set_delay(0.2)


## Der Zuwachs steigt aus dem Knoten auf.
func _rise(id: StringName, income: float) -> void:
	var gain := Ui.label(self, Ui.BODY, Ui.MONEY, Ui.BOLD)
	gain.text = Ui.rate(income)
	gain.add_theme_constant_override("outline_size", 6)
	gain.add_theme_color_override("font_outline_color", Ui.SOLID)
	gain.position = _world.position + _spot(id) * zoom - Vector2(gain.get_minimum_size().x / 2, Knot.RADIUS * zoom + 24)
	gain.position.y = maxf(gain.position.y, 14.0)
	var tween := gain.create_tween()
	tween.tween_property(gain, "position:y", gain.position.y - 14, 0.7).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(gain, "modulate:a", 0.0, 0.3).set_delay(0.5)
	tween.tween_callback(gain.queue_free)


func _flash(id: StringName) -> void:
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
		_knots[id].dim = _searching and not id in _hits
		_knots[id].modulate.a = DIM if _knots[id].dim else 1.0
		_knots[id].dress()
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
		if minf(size.x / all.size.x, (size.y - HEAD) / all.size.y) >= PRICES_FROM:
			_frame(all, false)
		else:
			show_area(nodes[_hits[0]].area)
	return _hits


func finds() -> bool:
	return not _hits.is_empty()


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
				var near := clampf(zoom * (pow(1.12, (event.factor if event.factor > 0.0 else 1.0) * (1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1))), FURTHEST, NEAREST)
				# Was unter dem Zeiger liegt, bleibt dort.
				var off: Vector2 = event.position - size / 2
				_glide_to(_look + off / zoom - off / near, near, true)
			accept_event()
		elif event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_MIDDLE]:
			_drag = event.pressed
			if event.pressed:
				_moved = 0.0
			elif _moved < 6.0:
				var under := _knot_at(event.position)
				if under != &"":
					choose(under, false)
					clicked.emit(under)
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
