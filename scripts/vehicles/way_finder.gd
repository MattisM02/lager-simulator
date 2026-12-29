class_name WayFinder
extends RefCounted
## Sucht einem Fahrzeug den Weg mit allem, was dazugehört: Bögen, Zurücksetzen, Wenden in mehreren Zügen. Jeder Schritt ist
## ein kurzer Kreisbogen der starren Achse, geprüft mit dem echten Umriss samt Ladung. Ziel ist ein Stand, bei dem die
## Palette griffbereit neben der Person steht. Rechnet häppchenweise, siehe search().

## So viel Platz braucht man an einer Längsseite der Palette zum Packen.
const SIDE_ROOM := Vector3(0.68, 1.4, 0.7)
## So viel mehr rechnet er dort ein, denn er hält nie auf den Zentimeter genau.
const SIDE_SPARE := Vector3(0.15, 0.0, 0.2)
const STEP := 0.5
## Krümmungen (1/m), nach links und rechts.
const BENDS: Array[float] = [0.0, 0.35, -0.35, 0.8, -0.8, 1.4, -1.4]
const CELL := 0.3
const TURNS := 24
## So viele Schritte sieht er sich höchstens an.
const MOST := 2500
## Umkehren kostet so viel wie diese Strecke.
const SWITCH := 1.6
const BUCKET := 0.25
## So viel Luft hält er zu Ware und Wand; aus einer engen Lücke heraus genügt weniger.
const AIR := 0.09
const TIGHT := 0.02
const PERSON := 0.4
## So viele Meter Umweg ist es wert, nicht auf einem leeren Bodenplatz zu halten und nach vorn frei wegfahren zu können.
const OFF_PLACE := 4.0
const WAY_OUT := 2.0
## Quer im Gang versperrt er den Weg und kommt schlecht wieder heraus: So viele Meter Umweg ist es wert, längs zu stehen.
const ACROSS := 3.0
## Und so viele, mit der Nase dorthin zu stehen, wohin die Palette danach muss.
const TURNED := 4.0
## Quer durch die Warenreihe fährt er nur, wenn es außen herum viel weiter ist.
const THROUGH := 1.0

enum {SEARCHES, FOUND, FAILED}

var state := SEARCHES
## Der Weg: je Schritt {at: Achse am Ende, way: 1 voraus oder -1 zurück, bend}.
var steps: Array[Dictionary] = []
var _jack: Vehicle
var _space: PhysicsDirectSpaceState3D
var _to := Vector3.ZERO
var _gaze := Vector3.ZERO
var _field := {}
var _nodes: Array[Dictionary] = []
var _best := {}
var _open := {}
var _lowest := 0
var _looked := 0
var _boxes: Array[CollisionShape3D] = []
var _stand := PhysicsShapeQueryParameters3D.new()
var _query := PhysicsShapeQueryParameters3D.new()
var _box := BoxShape3D.new()
var _start := Vector3.ZERO
## Felder auf und um leere Bodenplätze.
var _places := {}
## Quer zur Reihe, vor der die Person steht; ohne Reihe in der Nähe null.
var _out := Vector3.ZERO
## Dorthin geht es danach; ohne Auftrag unendlich fern.
var _then := Vector3.INF
## Bester Stand bisher; darauf fällt er zurück, wenn das Suchen zu lange dauert.
var _found := -1


## gaze: Blick der Person; dorthin stellt er sich ungern.
func _init(jack: Vehicle, to: Vector3, gaze: Vector3, grid: WalkGrid, then := Vector3.INF) -> void:
	_jack = jack
	_then = then
	_space = jack.get_world_3d().direct_space_state
	_to = Vector3(to.x, 0, to.z)
	_gaze = Vector3(gaze.x, 0, gaze.z).normalized()
	_boxes.assign(jack._shapes.filter(func(shape: CollisionShape3D) -> bool: return not shape.disabled))
	_query.shape = _box
	_query.collision_mask = Layers.SOLID | Layers.WALKERS_ONLY
	_query.exclude = [jack.get_rid()]
	var room := BoxShape3D.new()
	room.size = SIDE_ROOM + SIDE_SPARE
	_stand.shape = room
	_stand.collision_mask = Layers.SOLID
	_stand.exclude = [jack.get_rid()]
	_start = jack.to_global(Vector3(0, 0, jack.axle_z))
	_start.y = 0.0
	var nearest := 4.0
	for store: Store in jack.get_tree().get_nodes_in_group("stores"):
		for index in store.slots.size():
			var place: Vector3 = store.slot_transform(index).origin
			if place.distance_to(_to) < nearest:
				nearest = place.distance_to(_to)
				_out = store.slot_transform(index).basis.z.normalized()
			if store.slots[index] or place.y > 0.5:
				continue
			for x in range(-2, 3):
				for z in range(-2, 3):
					_places[_cell(place) + Vector2i(x, z)] = true
	_field = grid.distances(_to, _start)
	_push({"at": _start, "yaw": jack.global_rotation.y, "way": 0.0, "bend": 0.0, "cost": 0.0, "from": -1, "goal": false})


## Sieht sich count weitere Schritte an.
func search(count: int) -> void:
	for i in count:
		if state != SEARCHES:
			return
		var index := _pop()
		if index < 0 or _looked > MOST:
			if _found >= 0:
				_trace(_found)
			else:
				state = FAILED
			return
		_looked += 1
		var node := _nodes[index]
		if node.goal:
			_trace(index)
			return
		for way: float in [1.0, -1.0]:
			for bend in BENDS:
				_try(index, node, way, bend)


func _try(index: int, node: Dictionary, way: float, bend: float) -> void:
	var yaw: float = node.yaw + STEP * way * bend
	var middle: float = node.yaw + STEP * way * bend / 2.0
	var at: Vector3 = node.at + Vector3(-sin(middle), 0, -cos(middle)) * STEP * way
	# Ruhig geradeaus ist besser als ein Schlängeln, das ein paar Zentimeter spart.
	var cost: float = node.cost + STEP * (1.0 + absf(bend) * 0.25) + absf(bend - node.bend) * 0.12
	if node.way != 0.0 and node.way != way:
		cost += SWITCH
	if _places.has(_cell(at)):
		cost += THROUGH
	var key := _key(at, yaw, way)
	if _best.get(key, INF) <= cost:
		return
	# Je enger der Bogen, desto weiter schwenken die Enden aus: dann auch dazwischen nachsehen.
	var checks := 1 + int(absf(yaw - node.yaw) / 0.15)
	for i in range(checks, 0, -1):
		var share := i / float(checks)
		var turned: float = (yaw - node.yaw) * share
		var half: float = node.yaw + turned / 2.0
		if not _fits(node.at + Vector3(-sin(half), 0, -cos(half)) * STEP * way * share, node.yaw + turned):
			return
	var goal := _is_goal(at, yaw)
	if goal and ((at - _to).normalized().dot(_gaze) > 0.4):
		# Steht im Blick: nur, wenn es anders weit wäre.
		cost += 2.0
	if goal:
		cost += _bother(at, yaw)
	_best[key] = cost
	_push({"at": at, "yaw": yaw, "way": way, "bend": bend, "cost": cost, "from": index, "goal": goal})
	if goal and (_found < 0 or cost < _nodes[_found].cost):
		_found = _nodes.size() - 1


## Wie ungünstig man dort steht: auf einem Bodenplatz böte sich beim Aufsteigen das Einlagern an.
func _bother(at: Vector3, yaw: float) -> float:
	var nose := Vector3(-sin(yaw), 0, -cos(yaw))
	var load := at - nose * (_jack.load_z - _jack.axle_z)
	var cost := 0.0
	if _places.has(_cell(at)) or _places.has(_cell(load)):
		cost += OFF_PLACE
	if not (_fits(at + nose * 0.7, yaw) and _fits(at + nose * 1.4, yaw)):
		cost += WAY_OUT
	for side: float in [-1.0, 1.0]:
		if not _can_stand(load + nose.cross(Vector3.UP) * side * (Pallet.SIZE.x / 2 + (SIDE_ROOM.x + SIDE_SPARE.x) / 2 + 0.02), yaw):
			cost += Balance.CALL_SIDES
	if _then.is_finite():
		cost += (1.0 - nose.dot((_then - at).normalized())) / 2.0 * TURNED
	return cost + absf(nose.dot(_out)) * ACROSS


## Passt jemand dort neben die Palette? Gepackt wird von beiden Längsseiten.
func _can_stand(at: Vector3, yaw: float) -> bool:
	_stand.transform = Transform3D(Basis(Vector3.UP, yaw), at + Vector3.UP * (SIDE_ROOM.y / 2 + 0.1))
	return _space.intersect_shape(_stand, 1).is_empty()


func _is_goal(at: Vector3, yaw: float) -> bool:
	var load := at + Vector3(sin(yaw), 0, cos(yaw)) * (_jack.load_z - _jack.axle_z)
	var away := load.distance_to(_to)
	if away < Balance.CALL_BESIDE - 0.3 or away > Balance.CALL_BESIDE + 0.25:
		return false
	var ray := PhysicsRayQueryParameters3D.create(_to + Vector3.UP * 0.5, load + Vector3.UP * 0.5, Layers.SOLID, [_jack.get_rid()])
	return _space.intersect_ray(ray).is_empty()


func _fits(at: Vector3, yaw: float) -> bool:
	var basis := Basis(Vector3.UP, yaw)
	var there := Transform3D(basis, at - basis * Vector3(0, 0, _jack.axle_z))
	var person := there.affine_inverse() * _to
	var air := TIGHT if at.distance_to(_start) < 1.3 else AIR
	for shape in _boxes:
		var size := (shape.shape as BoxShape3D).size
		var off := (person - shape.position).abs() - size / 2
		if maxf(off.x, off.z) < PERSON:
			return false
		_box.size = size + Vector3(air, 0, air) * 2.0
		_query.transform = there * shape.transform
		if not _space.intersect_shape(_query, 1).is_empty():
			return false
	return true


func _cell(at: Vector3) -> Vector2i:
	return Vector2i(roundi(at.x / CELL), roundi(at.z / CELL))


func _key(at: Vector3, yaw: float, way: float) -> Vector4i:
	return Vector4i(roundi(at.x / CELL), roundi(at.z / CELL), posmod(roundi(yaw / TAU * TURNS), TURNS), int(way))


func _push(node: Dictionary) -> void:
	_nodes.append(node)
	var at: Vector3 = node.at
	var left: float = 0.0 if node.goal else _field.get(Vector2i(roundi(at.x / WalkGrid.CELL), roundi(at.z / WalkGrid.CELL)), at.distance_to(_to) * 1.5 + 2.0)
	var bucket := int((node.cost + left * 1.15) / BUCKET)
	if not _open.has(bucket):
		_open[bucket] = []
	_open[bucket].append(_nodes.size() - 1)
	_lowest = mini(_lowest, bucket)


func _pop() -> int:
	while not _open.is_empty():
		if _open.has(_lowest):
			var row: Array = _open[_lowest]
			var index: int = row.pop_back()
			if row.is_empty():
				_open.erase(_lowest)
			return index
		_lowest += 1
	return -1


func _trace(index: int) -> void:
	state = FOUND
	while _nodes[index].from >= 0:
		steps.push_front(_nodes[index])
		index = _nodes[index].from
