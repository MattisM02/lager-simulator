class_name WalkGrid
extends Node3D
## Wo man in der Halle zu Fuß durchkommt. Tastet Regale, Säulen und Wände ab und findet Wege.

const CELL := 0.5
## So viele Felder je Bild, damit das Abtasten nicht ruckelt.
const PER_FRAME := 500
const RACKS_PER_FRAME := 12
## Zuerst wird ein ganzer Block abgetastet. Ist er leer, sind es alle seine Felder, sonst geht es in Vierteln weiter.
const BLOCK := 8
## So viele Blöcke je Bild teilen sich alle, die eine bekannte Halle nur auffrischen: Stapler und Packer tasten oft zugleich.
const SHARED := 8
const HEAD_ROOM := Vector3(0.7, 1.2, 0.7)

## Wie viele im vorigen und in diesem Bild auffrischen.
static var _sharers := 1
static var _counted := 0
static var _counted_at := -1

var _grid := AStarGrid2D.new()
var _next := 0
var _ready_once := false
## Felder unter Regalen und Bodenreihen, für das laufende Abtasten, und Lagerplätze, die dafür noch fehlen.
var _racked := {}
var _racks: Array[Node] = []
## Blöcke, in denen solche Felder liegen.
var _racked_blocks := {}
var _query := PhysicsShapeQueryParameters3D.new()
## Anzahl der Felder -> Kasten, der sie abtastet.
var _bodies := {}
var _room := HEAD_ROOM
## Felder mit einer Lache und der Stand, von dem sie sind.
var _wet := {}
var _spills_seen := 0


## Felder mit losen Paletten und der Stand, von dem sie sind.
var _piled := {}
var _piles_seen := 0
## Was als Hindernis gilt, und wer dabei nicht zählt.
var _mask := Layers.WORLD
var _pace := PER_FRAME
var skip: Array[RID] = []
## Was herumsteht und sich verschieben lässt: Darum führt jeder Weg herum. Ohne das gelten nur lose Paletten.
var avoid: Surroundings
var _blocked := {}
## So viel Abstand halten Wege von dem, was herumsteht.
var margin := Balance.CREW_ROOM
var _blocks_seen := -1
## Hält Abstand von Wänden und Regalen, wo Platz ist: Felder direkt daneben, und bis wohin sie bestimmt sind.
var roomy := false
var _edges := {}
var _edge_next := 0


## room: So viel Platz braucht, wer hier unterwegs ist; per_frame: Felder je Bild.
func _init(room := HEAD_ROOM, mask := Layers.WORLD, per_frame := PER_FRAME) -> void:
	_room = room
	_mask = mask
	_pace = per_frame
	_grid.cell_size = Vector2(CELL, CELL)
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES


func is_usable() -> bool:
	return _ready_once


func is_scanning() -> bool:
	return _next < _count_blocks().x * _count_blocks().y


func _count_blocks() -> Vector2i:
	return Vector2i((Vector2(_grid.region.size) / BLOCK).ceil())


## Nach jedem Umbau: alles neu abtasten. Bis dahin gelten die alten Wege weiter.
func scan(area: Rect2) -> void:
	var region := Rect2i(Vector2i((area.position / CELL).ceil()), Vector2i((area.size / CELL).floor()))
	if region != _grid.region:
		_ready_once = false
		_grid.region = region
		_grid.offset = Vector2.ZERO
		_grid.update()
		_spills_seen = -1
	_next = 0
	_racked.clear()
	_racked_blocks.clear()
	_racks = get_tree().get_nodes_in_group("stores")


func _note_rack() -> void:
	# Seit dem Umbau kann ein Lagerplatz wieder weg sein.
	var found: Variant = _racks.pop_back()
	if not is_instance_valid(found) or not found.is_inside_tree():
		return
	var rack: Store = found
	var middle := _cell(rack.global_position)
	var most := ceili((Store.LENGTH / 2 + 0.3) / CELL)
	for x in range(-most, most + 1):
		for y in range(-most, most + 1):
			var cell := middle + Vector2i(x, y)
			var local := rack.to_local(_place(cell)).abs()
			if local.x < Store.LENGTH / 2 + 0.3 and local.z < rack.depth() / 2 + 0.3:
				_racked[cell] = true
				_racked_blocks[Vector2i((Vector2(cell - _grid.region.position) / BLOCK).floor())] = true


func _physics_process(_delta: float) -> void:
	var count := _grid.region.get_area()
	if not is_scanning():
		if roomy and _edge_next < count:
			_note_edges(count)
		return
	if _racks:
		for i in mini(RACKS_PER_FRAME, _racks.size()):
			_note_rack()
		return
	_query.collision_mask = _mask
	_query.exclude = skip
	var space := get_world_3d().direct_space_state
	var blocks := _count_blocks()
	var total := blocks.x * blocks.y
	var pace := ceili(_pace / float(BLOCK * BLOCK))
	if _ready_once:
		if _counted_at != Engine.get_physics_frames():
			_counted_at = Engine.get_physics_frames()
			_sharers = maxi(_counted, 1)
			_counted = 0
		_counted += 1
		pace = mini(pace, maxi(SHARED / _sharers, 1))
	for i in mini(pace, total - _next):
		var block := Vector2i(_next % blocks.x, _next / blocks.x)
		_feel(space, Rect2i(_grid.region.position + block * BLOCK, Vector2i.ONE * BLOCK).intersection(_grid.region),
				_racked_blocks.has(block))
		_next += 1
	if _next >= total:
		_ready_once = true
		_edge_next = 0


## Tastet diese Felder ab. Der Kasten reicht genau so weit wie die Kästen der einzelnen Felder zusammen.
func _feel(space: PhysicsDirectSpaceState3D, cells: Rect2i, racked: bool) -> void:
	if racked and _is_racked(cells):
		_grid.fill_solid_region(cells, true)
		return
	if not _bodies.has(cells.size):
		_bodies[cells.size] = BoxShape3D.new()
		_bodies[cells.size].size = _room + Vector3(cells.size.x - 1, 0, cells.size.y - 1) * CELL
	_query.shape = _bodies[cells.size]
	# Unten stößt man nur an die Pfosten, zwischen den Paletten geht trotzdem niemand durch.
	_query.transform.origin = (_place(cells.position) + _place(cells.end - Vector2i.ONE)) / 2.0 \
			+ Vector3.UP * (0.15 + HEAD_ROOM.y / 2.0)
	var hit := not space.intersect_shape(_query, 1).is_empty()
	if cells.size == Vector2i.ONE:
		_grid.set_point_solid(cells.position, hit)
	elif hit:
		var half := (cells.size + Vector2i.ONE) / 2
		for x in 2:
			for y in 2:
				var part := Rect2i(cells.position + Vector2i(x, y) * half, half).intersection(cells)
				if part.has_area():
					_feel(space, part, racked)
	else:
		_grid.fill_solid_region(cells, false)
		if racked:
			for x in range(cells.position.x, cells.end.x):
				for y in range(cells.position.y, cells.end.y):
					if _racked.has(Vector2i(x, y)):
						_grid.set_point_solid(Vector2i(x, y), true)


## Liegt alles davon unter Regalen?
func _is_racked(cells: Rect2i) -> bool:
	for x in range(cells.position.x, cells.end.x):
		for y in range(cells.position.y, cells.end.y):
			if not _racked.has(Vector2i(x, y)):
				return false
	return true


## Felder neben etwas Festem kosten mehr: Niemand streift freiwillig am Regal entlang.
func _note_edges(count: int) -> void:
	for i in mini(_pace, count - _edge_next):
		var cell := _grid.region.position + Vector2i(_edge_next % _grid.region.size.x, _edge_next / _grid.region.size.x)
		_edge_next += 1
		var beside := false
		if not _grid.is_point_solid(cell):
			for way: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
				beside = beside or not _grid.is_in_boundsv(cell + way) or _grid.is_point_solid(cell + way)
		if beside != _edges.has(cell):
			if beside:
				_edges[cell] = true
			else:
				_edges.erase(cell)
			_weigh(cell)


func _weigh(cell: Vector2i) -> void:
	if not _grid.is_in_boundsv(cell):
		return
	var weight := Balance.CREW_WALL_DETOUR if _edges.has(cell) else 1.0
	if _wet.has(cell):
		weight = maxf(weight, Balance.SPILL_DETOUR)
	if _piled.has(cell):
		weight = maxf(weight, Balance.PALLET_DETOUR)
	if _blocked.has(cell):
		weight = maxf(weight, Balance.CREW_BLOCK_DETOUR)
	_grid.set_point_weight_scale(cell, weight)


## Trägt ein, wo Fahrzeuge und Paletten gerade stehen. Gesperrt ist nichts, sonst fände sich eingeparkt kein Weg.
func _note_blocks() -> void:
	if _blocks_seen == avoid.version:
		return
	_blocks_seen = avoid.version
	var old := _blocked
	_blocked = {}
	for block in avoid.blocks:
		if block.drives:
			continue
		var reach := ceili((block.half.length() + margin) / CELL)
		var middle := _cell(Vector3(block.middle.x, 0, block.middle.y))
		for x in range(-reach, reach + 1):
			for y in range(-reach, reach + 1):
				var cell := middle + Vector2i(x, y)
				if block.gap(Vector2(cell) * CELL) < margin:
					_blocked[cell] = true
	for cell: Vector2i in old:
		if not _blocked.has(cell):
			_weigh(cell)
	for cell: Vector2i in _blocked:
		if not old.has(cell):
			_weigh(cell)


## Hier kam gerade jemand nicht durch: Bis sich das nächste Mal etwas verschiebt, führen Wege außen herum.
func bar(at: Vector3, radius: float) -> void:
	if avoid:
		_note_blocks()
	var middle := _cell(at)
	var most := ceili(radius / CELL)
	for x in range(-most, most + 1):
		for y in range(-most, most + 1):
			var cell := middle + Vector2i(x, y)
			if _place(cell).distance_to(Vector3(at.x, 0, at.z)) < radius:
				_blocked[cell] = true
				_weigh(cell)


## Ein Weg, der diesen Stellen fernbleibt. Für alle anderen bleiben sie frei.
func path_off(from: Vector3, to: Vector3, spots: Array[Vector3], radius: float) -> PackedVector3Array:
	if avoid:
		_note_blocks()
	var before := _blocked.duplicate()
	for at in spots:
		bar(at, radius)
	var way := path(from, to)
	for cell: Vector2i in _blocked.keys():
		if not before.has(cell):
			_blocked.erase(cell)
			_weigh(cell)
	return way


## Steht inzwischen etwas auf diesem Weg?
func is_cut(way: PackedVector3Array, from: Vector3) -> bool:
	_note_blocks()
	var at := from
	for point in way:
		var steps := ceili(at.distance_to(point) / CELL)
		for i in range(1, steps):
			if _blocked.has(_cell(at.lerp(point, i / float(steps)))):
				return true
		at = point
	return false


## Kommt man geradeaus dorthin, ohne durch Regal, Wand oder Gerät zu müssen? Die ersten Schritte zählen nicht, man steht oft eng.
func is_straight(from: Vector3, to: Vector3) -> bool:
	var steps := ceili(from.distance_to(to) / (CELL / 2.0))
	return is_free(to) and range(2, steps).all(func(i: int) -> bool: return is_free(from.lerp(to, i / float(steps)))) and not is_cut(PackedVector3Array([to]), from)


## Wegpunkte auf dem Boden, Start und Ziel eingeschlossen. Ohne Weg geht es geradeaus.
func path(from: Vector3, to: Vector3) -> PackedVector3Array:
	var start := _free_cell(from)
	var goal := _free_cell(to)
	var result := PackedVector3Array([from])
	_note_spills()
	if _ready_once:
		_note_pallets()
		if avoid:
			_note_blocks()
	if _ready_once and start != goal:
		var cells := _grid.get_id_path(start, goal, true)
		# Geradeaus, wo nichts im Weg steht, statt im Zickzack von Feld zu Feld.
		var at := 0
		while at < cells.size() - 1:
			var far := cells.size() - 1
			while far > at + 1 and not _sees(cells[at], cells[far]):
				far -= 1
			at = far
			result.append(_place(cells[at]))
	if result[-1].distance_to(to) > 0.05:
		result.append(to)
	return result


## Um eine Lache geht man herum, wenn es geht.
## Um lose Paletten geht es herum, wenn der Umweg nicht zu weit ist. Gesperrt sind sie nicht, sonst käme bei vollem
## Wareneingang niemand mehr durch.
func _note_pallets() -> void:
	var there := []
	for pallet: Node3D in get_tree().get_nodes_in_group("loose"):
		if pallet is Pallet and (pallet as Pallet).collision_layer != 0 and pallet.global_position.y < 0.5:
			there.append(pallet.global_transform)
	var seen := hash([there, _spills_seen])
	if seen == _piles_seen:
		return
	_piles_seen = seen
	for cell: Vector2i in _piled:
		if _grid.is_in_boundsv(cell):
			_grid.set_point_weight_scale(cell, Balance.SPILL_DETOUR if _wet.has(cell) else 1.0)
	_piled.clear()
	for at: Transform3D in there:
		var middle := _cell(at.origin)
		for x in range(-2, 3):
			for y in range(-2, 3):
				var cell := middle + Vector2i(x, y)
				var off := (at.affine_inverse() * _place(cell)).abs()
				if off.x < Pallet.SIZE.x / 2 + 0.25 and off.z < Pallet.SIZE.z / 2 + 0.25 and _grid.is_in_boundsv(cell):
					_piled[cell] = true
					_grid.set_point_weight_scale(cell, Balance.PALLET_DETOUR)


func _note_spills() -> void:
	if _spills_seen == Spills.changes():
		return
	_spills_seen = Spills.changes()
	var dry := _wet.keys()
	_wet.clear()
	for cell: Vector2i in dry:
		_weigh(cell)
	for place in Spills.wet_places(CELL):
		var cell := _cell(place)
		if _grid.is_in_boundsv(cell):
			_wet[cell] = true
			_weigh(cell)


func is_free(at: Vector3) -> bool:
	var cell := _cell(at)
	return _grid.is_in_boundsv(cell) and not _grid.is_point_solid(cell)


## Die nächste freie Stelle.
func free_spot(at: Vector3) -> Vector3:
	return _place(_free_cell(at))


## Wie weit es von den Feldern ringsum bis to ist, in Metern: Feld -> Weg. Hört auf, sobald from sicher erreicht ist.
func distances(to: Vector3, from: Vector3) -> Dictionary:
	var first := _free_cell(to)
	var last := _free_cell(from)
	var result := {first: 0.0}
	var row: Array[Vector2i] = [first]
	var most := INF
	while not row.is_empty():
		var next: Array[Vector2i] = []
		for cell in row:
			var far: float = result[cell] + CELL
			if far > most:
				continue
			for way: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
				var other := cell + way
				if not result.has(other) and _grid.is_in_boundsv(other) and not _grid.is_point_solid(other):
					result[other] = far
					next.append(other)
					if other == last:
						most = far + 6.0
		row = next
	return result


func _free_cell(at: Vector3) -> Vector2i:
	var cell := _cell(at).clamp(_grid.region.position, _grid.region.end - Vector2i.ONE)
	if not _grid.is_point_solid(cell):
		return cell
	var best := cell
	var least := INF
	for x in range(-4, 5):
		for y in range(-4, 5):
			var other := cell + Vector2i(x, y)
			if _grid.is_in_boundsv(other) and not _grid.is_point_solid(other) and Vector2(x, y).length_squared() < least:
				least = Vector2(x, y).length_squared()
				best = other
	return best


func _sees(from: Vector2i, to: Vector2i) -> bool:
	var steps := maxi(absi(to.x - from.x), absi(to.y - from.y)) * 2
	# Wer dicht neben etwas losgeht, darf dort heraus, aber nicht quer hindurch und nicht weiter vorn wieder hinein.
	var leaves := _blocked.has(from)
	var out := margin / CELL + 0.5
	for i in range(1, steps):
		var at := Vector2(from).lerp(Vector2(to), i / float(steps))
		var cell := Vector2i(at.round())
		leaves = leaves and at.distance_to(from) < out
		if _grid.is_point_solid(cell) or (_wet.has(cell) and not _wet.has(from)) or (_piled.has(cell) and not _piled.has(from)) \
				or (_blocked.has(cell) and not leaves) or (_edges.has(cell) and not _edges.has(from)):
			return false
		leaves = leaves and _blocked.has(cell)
	return true


func _cell(at: Vector3) -> Vector2i:
	return Vector2i(roundi(at.x / CELL), roundi(at.z / CELL))


func _place(cell: Vector2i) -> Vector3:
	return Vector3(cell.x * CELL, 0, cell.y * CELL)
