class_name Stacker
extends Node3D
## Das Setzen von Regalware: zeigt durchscheinend, wo die Packungen aus der Hand hinkämen und ob sie dort halten.
## Der Blick bestimmt den Platz; nahe an Rändern und Nachbarn rastet er ein. Gut steht still mit einem Rahmen,
## Wackeliges schwankt, und wo es nicht geht, liegt ein Kreuz darauf.

const COLORS := {Stack.GOOD: Color(0.35, 1.0, 0.5), Stack.SHAKY: Color(1.0, 0.78, 0.2), Stack.BAD: Color(1.0, 0.25, 0.18)}
## Kurz, warum es dort nicht gut steht.
const WHY := {&"auflage": "liegt kaum auf", &"schwerpunkt": "kippt", &"last": "unten zu schwach", &"rand": "ragt über", &"hoch": "zu hoch", &"": ""}
const STEP := 0.03
const REACH := 3.4
## Meter nach hinten je Meter, den der Blick über der vorderen Kante liegt.
const GENTLE := 2.0
const BAR := 0.014

## Palette, auf die gerade gezielt wird, und der Block, der dorthin käme.
var pallet: Pallet
var piece: Stack.Piece
## Ergebnis von Stack.check für diesen Platz.
var verdict := {}
## Angebrochener Griff derselben Ware, den dieser Griff auffüllt, sonst null.
var fills: Stack.Piece
## Gegenüber der üblichen Lage gedreht, je Ware.
var turned := false
## Mit dem Gamepad und eingeschalteter Zielhilfe: Der nächste passende Platz zieht sanft an. Welcher, entscheidet der Blick.
var soft := false
## Der Platz, an dem die Vorschau gerade hängt.
var _seat := Vector2.INF
var _ghost := MultiMeshInstance3D.new()
var _look := StandardMaterial3D.new()
var _bars_look := StandardMaterial3D.new()
var _frame := MeshInstance3D.new()
var _cross := MeshInstance3D.new()
var _key := []
var _tested := {}
var _fitting := {}
var _tested_for := []
var _drawn_for := []
## Laufende Rechnung und wohin ihre Antwort gehört: [Verzeichnis, Platz, Antwort]
var _task := -1
var _answer := []
## Ohne Fenster gibt es nichts, was stocken könnte.
var _at_once := DisplayServer.get_name() == "headless"
var _time := 0.0


func _init() -> void:
	name = "Stacker"
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for look: StandardMaterial3D in [_look, _bars_look]:
		# Vor dem Griff in der Hand gemalt, damit sie durch ihn hindurch zu sehen ist.
		look.render_priority = -2
		look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost.material_override = _look
	var frame := Geo.new()
	for side: float in [-0.5, 0.5]:
		frame.box(_bars_look, Vector3(1, 1, BAR), Vector3(0, 0, side))
		frame.box(_bars_look, Vector3(BAR, 1, 1), Vector3(side, 0, 0))
	_frame.mesh = frame.mesh()
	var cross := Geo.new()
	for turn: float in [-45.0, 45.0]:
		cross.box(_bars_look, Vector3(1.2, 1, 0.12), Vector3.ZERO, Vector3(0, turn, 0))
	_cross.mesh = cross.mesh()
	for node: GeometryInstance3D in [_ghost, _frame, _cross]:
		node.layers = Layers.FLOATING
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
	visible = false


## Lässt sich auf dieser Palette frei stapeln? Im Regal steht Ware immer im Raster.
static func takes(on: Pallet, good: StringName) -> bool:
	return Goods.is_pack(good) and on.rack == null and not on.is_sorted() and on.accepts(good)


func turn() -> void:
	turned = not turned
	_key = []


## Zielt mit count Packungen auf diese Palette. lines: der Auftrag, für den gepackt wird.
func aim(on: Pallet, good: StringName, count: int, eye: Vector3, gaze: Vector3, lines := {}) -> void:
	pallet = on
	var stack := on.stack if on.stack else Stack.new()
	var spot := looked_at(on, eye, gaze)
	var next := Stack.Piece.new(good, count)
	# Von allein liegt sie so, wie sie ins Raster passt.
	next.turned = bool(Stack.shape(good).turned) != turned
	_forget_old(stack, next, lines)
	fills = _open_grip(stack, spot, good, count)
	# Selbst gedreht geht vor.
	if fills and turned and fills.turned != next.turned:
		fills = null
	if fills:
		next.at = fills.at
		next.turned = fills.turned
		next.count = fills.count + count
	else:
		next.at = _snapped(stack, next, spot)
		_seat = _pulled(stack, next, spot) if soft else Vector2.INF
		if _seat.is_finite():
			next.at = Vector3(_seat.x, 0, _seat.y)
	var key := [on, good, count, next.at.snapped(Vector3.ONE * 0.001), next.turned, stack.pieces.size(), fills]
	if key != _key:
		_key = key
		if fills == null and not _assist(stack, next, lines):
			# Nächstes Bild geht es weiter. Solange sich sonst nichts geändert hat, bleibt die Vorschau, wo sie ist.
			_key = []
			if _drawn_for == _tested_for:
				visible = true
				return
		if fills:
			stack.pieces.erase(fills)
		verdict = stack.check(next)
		if fills:
			stack.pieces.append(fills)
			stack.weigh()
		piece = next
		_drawn_for = _tested_for
		_draw()
	visible = true


## Welche Stelle der Palette der Blick trifft, von oben gesehen.
static func looked_at(on: Pallet, eye: Vector3, gaze: Vector3) -> Vector2:
	var into := (on.global_transform * Transform3D(Basis.IDENTITY, Vector3.UP * Pallet.SIZE.y)).affine_inverse()
	return _spot(on.stack if on.stack else Stack.new(), into * eye, (into.basis * gaze).normalized())


func fade() -> void:
	visible = false
	_seat = Vector2.INF
	pallet = null
	piece = null
	_drawn_for = []
	verdict = {}
	_key = []


func can_put() -> bool:
	return piece != null and verdict.state != Stack.BAD


func text() -> String:
	if piece == null:
		return ""
	return "" if verdict.state == Stack.GOOD else tr("wackelt: %s" if verdict.state == Stack.SHAKY else "geht nicht: %s") % tr(WHY[verdict.why])


## Setzt den Block. Danach gehört er der Palette.
func put(hurt: int) -> void:
	piece.hurt = mini(hurt, piece.count)
	if fills:
		piece.hurt = mini(hurt + fills.hurt, piece.count)
		pallet.stack.pieces.erase(fills)
	var done := piece
	var on := pallet
	fade()
	on.put_piece(done)


## Der Block, auf den man blickt, auch wenn noch etwas auf ihm steht.
static func seen(on: Pallet, eye: Vector3, gaze: Vector3) -> Stack.Piece:
	if on.stack == null:
		return null
	var into := (on.global_transform * Transform3D(Basis.IDENTITY, Vector3.UP * Pallet.SIZE.y)).affine_inverse()
	var from := into * eye
	var to := from + (into.basis * gaze).normalized() * REACH
	var best: Stack.Piece = null
	var least := INF
	for each in on.stack.pieces:
		var size := each.size()
		var hit: Variant = AABB(each.at - Vector3(size.x / 2, 0, size.z / 2), size).intersects_segment(from, to)
		if hit != null and from.distance_to(hit) < least:
			least = from.distance_to(hit)
			best = each
	return best


## Wo der Blick auf Holz oder Ware trifft, von oben gesehen. Geht er über alles hinweg, zählt die hintere Kante.
static func _spot(stack: Stack, eye: Vector3, gaze: Vector3) -> Vector2:
	var at := eye
	var last := Vector2(at.x, at.z)
	var least := INF
	var entry := Vector3.INF
	for i in int(REACH / STEP):
		at += gaze * STEP
		var flat := Vector2(at.x, at.z)
		var beside := (flat.abs() - Stack.DECK / 2).max(Vector2.ZERO).length()
		if beside > 0.0:
			if beside < least:
				least = beside
				last = flat
			elif least == 0.0:
				break
			continue
		least = 0.0
		last = flat
		if entry == Vector3.INF:
			entry = at
		if at.y <= stack.rest_height(Rect2(flat - Vector2.ONE * 0.01, Vector2.ONE * 0.02)):
			break
	if entry == Vector3.INF:
		return last
	# Auf Augenhöhe streift der Blick über die Ware, und ein Haar entschiede zwischen vorn und hinten. Dort zählt,
	# wie hoch über der vorderen Kante man hinsieht.
	var front := Vector2(entry.x, entry.z)
	var inward := front - front.normalized() * 0.1
	var over := entry.y - stack.rest_height(Rect2(inward - Vector2.ONE * 0.05, Vector2.ONE * 0.1))
	if over > 0.0:
		last = front + (last - front).limit_length(over * GENTLE)
	return last


## Der angebrochene Griff, auf den man blickt. Ein Stück daneben gilt noch, der nächste zuerst: Man trägt Packung für Packung
## und soll nicht jedes Mal genau zielen.
static func _open_grip(stack: Stack, spot: Vector2, good: StringName, count: int) -> Stack.Piece:
	var best: Stack.Piece = null
	var least: float = Stack.rules().assist
	for each in stack.pieces:
		if each.good != good or each.count + count > Stack.grip(good):
			continue
		var area := each.rect()
		var away := spot.distance_to(spot.clamp(area.position, area.end))
		if away <= least and stack.is_free(each):
			least = away
			best = each
	return best


## Der nächste Platz im Raster, der gut trägt, wenn der Blick nahe genug liegt. Wo die Vorschau schon hängt, hält er etwas
## länger: Sonst spränge sie bei jedem Zittern des Sticks.
func _pulled(stack: Stack, next: Stack.Piece, spot: Vector2) -> Vector2:
	if next.turned != bool(Stack.shape(next.good).turned):
		return Vector2.INF
	var best := Vector2.INF
	var least: float = Stack.rules().snap * Assist.PAD_SNAP
	for seat in Stack.seats(next.good):
		var away := seat.distance_to(spot) - (Assist.PAD_HOLD if seat.is_equal_approx(_seat) else 0.0)
		if away < least and _carries(stack, next, seat):
			least = away
			best = seat
	return best


func _carries(stack: Stack, next: Stack.Piece, seat: Vector2) -> bool:
	var there := Stack.Piece.new(next.good, next.count)
	there.turned = next.turned
	there.at = Vector3(seat.x, 0, seat.y)
	return _judge(stack, there).state == Stack.GOOD


## Prüft einen Platz und merkt sich die Antwort, bis sich der Stapel, der Griff oder der Auftrag ändert: Gefragt wird in
## jedem Bild, solange der Blick wandert, und fast immer nach denselben Plätzen.
func _judge(stack: Stack, next: Stack.Piece) -> Dictionary:
	var place := _place(next)
	if not _tested.has(place):
		_tested[place] = stack.check(next)
	return _tested[place]


## Passt der Rest des Auftrags noch, wenn der Griff dort steht? next: null fragt nach dem Stapel, wie er ist.
## Das dauert bis zu 30 ms und läuft darum im Hintergrund. Falsch, solange die Antwort noch nicht in _fitting steht.
func _knows_room(stack: Stack, next: Stack.Piece, lines: Dictionary) -> bool:
	_collect(false)
	var place := _place(next)
	if _fitting.has(place):
		return true
	if _task >= 0:
		return false
	var trial := stack.copy()
	if next:
		next.at.y = _judge(stack, next).y
		trial.pieces.append(Stack.Piece.from_data(next.to_data()))
	if _at_once:
		_fitting[place] = trial.takes_rest(lines)
		return true
	var wanted := lines.duplicate()
	var answer := [_fitting, place, false]
	_answer = answer
	_task = WorkerThreadPool.add_task(func() -> void: answer[2] = trial.takes_rest(wanted))
	return false


func _collect(wait: bool) -> void:
	if _task >= 0 and (wait or WorkerThreadPool.is_task_completed(_task)):
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_answer[0][_answer[1]] = _answer[2]


static func _place(next: Stack.Piece) -> Array:
	return [next.at.x, next.at.z, next.turned] if next else []


func _exit_tree() -> void:
	_collect(true)


func _forget_old(stack: Stack, next: Stack.Piece, lines: Dictionary) -> void:
	var now := [stack.mark(), next.good, next.count, lines.hash(), Stack.mode, Stack.easy]
	if now != _tested_for:
		_tested_for = now
		_tested.clear()
		# Ein neues Verzeichnis: In das alte schreibt vielleicht noch eine laufende Rechnung.
		_fitting = {}


## Hängt die Vorschau an einem passenden Platz?
func holds() -> bool:
	return visible and soft and _seat.is_finite()


## Zieht die Ränder an die der Palette und der Nachbarn heran, je Richtung an den nächsten.
static func _snapped(stack: Stack, next: Stack.Piece, spot: Vector2) -> Vector3:
	var limits := Stack.rules()
	var snap: float = limits.snap
	var size := next.size()
	var half := Vector2(size.x, size.z) / 2
	# Weiter als ein gutes Stück über den Rand zielt niemand mit Absicht.
	var most: Vector2 = (Stack.DECK / 2 - half + Vector2.ONE * limits.overhang * 2.5).max(Vector2.ZERO)
	var at := spot.clamp(-most, most)
	if next.turned == bool(Stack.shape(next.good).turned):
		# Zuerst zieht das gedachte Raster der Palette, in dem alles aufgeht.
		for seat in Stack.seats(next.good):
			var off := (seat - at).abs()
			if maxf(off.x, off.y) < snap * 1.2:
				return Vector3(seat.x, 0, seat.y)
	var edges := [[-Stack.DECK.x / 2, Stack.DECK.x / 2], [-Stack.DECK.y / 2, Stack.DECK.y / 2]]
	for each in stack.pieces:
		var area := each.rect()
		if not area.grow(half.length() + snap).has_point(at):
			continue
		edges[0].append_array([area.position.x, area.end.x])
		edges[1].append_array([area.position.y, area.end.y])
	for axis in 2:
		var best := snap
		var goal := at[axis]
		for edge: float in edges[axis]:
			for side: float in [-1.0, 1.0]:
				var there: float = edge + side * half[axis]
				if absf(there) <= most[axis] + 0.001 and absf(there - at[axis]) < best:
					best = absf(there - at[axis])
					goal = there
		at[axis] = goal
	return Vector3(at.x, 0, at.y)


## Geht es dort nicht gut, wandert die Vorschau auf den nächsten guten Platz in der Nähe. Nach leichten Regeln sucht sie
## überall und meidet auch Plätze, nach denen der Rest des Auftrags nicht mehr passte.
## Falsch, solange dafür noch gerechnet wird.
func _assist(stack: Stack, next: Stack.Piece, lines: Dictionary) -> bool:
	var wish := next.at
	# Ist die Säule dort schon voll, verdeckt sie oft die Lücke dahinter: dann sucht die Vorschau weiter.
	# Ebenso, wenn es dort einseitig würde: Erst wird die Lage voll, dann geht es in die Höhe.
	var there := _judge(stack, next)
	var tower: bool = there.why == &"schwerpunkt" or stack.towers(next)
	var reach: float = Stack.rules().behind if tower or there.why == &"hoch" else Stack.rules().assist
	var places: Array[Vector3] = []
	for spot in Stack.seats(next.good):
		if spot.distance_to(Vector2(wish.x, wish.z)) <= reach:
			places.append(Vector3(spot.x, 0, spot.y))
	places.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_squared_to(wish) < b.distance_squared_to(wish))
	if tower:
		var low := places.filter(func(place: Vector3) -> bool:
			next.at = place
			return not stack.towers(next))
		next.at = wish
		places.assign(low + [wish])
	else:
		places.push_front(wish)
	var ahead: bool = Stack.rules().ahead and not lines.is_empty()
	if ahead:
		if not _knows_room(stack, null, lines):
			return false
		ahead = _fitting[[]]
	var good := Vector3.INF
	for place in places:
		next.at = place
		if _judge(stack, next).state != Stack.GOOD:
			continue
		if not good.is_finite():
			good = place
		if ahead:
			if not _knows_room(stack, next, lines):
				next.at = good
				return false
			if not _fitting[_place(next)]:
				continue
		return true
	next.at = good if good.is_finite() else wish
	return true


func _draw() -> void:
	var places: Array[Transform3D] = []
	for i in range(fills.count if fills else 0, piece.count):
		places.append(Transform3D(Basis.IDENTITY, -piece.at) * PackView.spot(piece, i))
	_ghost.multimesh = PackView.multi(Packs.mesh(piece.good), places)
	var size := piece.size()
	_frame.scale = Vector3(size.x + 0.01, BAR, size.z + 0.01)
	_cross.scale = Vector3(size.x, BAR, size.z) * Vector3(0.9, 1, 0.9)
	_cross.position.y = size.y + 0.02
	var tint: Color = COLORS[verdict.state]
	_look.albedo_color = Color(tint, 0.42)
	_bars_look.albedo_color = Color(tint, 0.95)
	_cross.visible = verdict.state == Stack.BAD
	_frame.visible = verdict.state != Stack.BAD


func _process(delta: float) -> void:
	if not visible or not is_instance_valid(pallet):
		return
	_time += delta
	var at := pallet.get_global_transform_interpolated() * Transform3D(Basis.IDENTITY, piece.at + Vector3.UP * Pallet.SIZE.y)
	if verdict.state == Stack.SHAKY:
		at = at * Transform3D(Basis(Vector3.BACK, sin(_time * 6.0) * 0.07), Vector3.UP * 0.02)
	global_transform = at
