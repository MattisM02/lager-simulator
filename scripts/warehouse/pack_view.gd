class_name PackView
extends Node3D
## Zeichnet die Regalware auf einer Palette: je Ware ein MultiMesh, eingedrückte in einem eigenen. Verdeckte Packungen
## bleiben ganz weg. Sortenreine Paletten zeigen in der Ferne ein einfaches Netz am Stück, und als Schatten überall
## denselben Kasten: Gleiche Netze fasst der Renderer über alle Paletten zu einem Aufruf zusammen, MultiMeshes nicht.

## Ab hier (m) genügen Kästen mit Bildern der Packungen: zehn Dreiecke statt bis zu 2800.
const FAR := 11.0

static var _sorted := {}
static var _boxes: BoxMesh
## [Ware, Anzahl] -> WeakRef auf das Netz für die Ferne. Es lebt nur, solange es jemand zeigt.
static var _far := {}

## Ware (Eingedrücktes mit "!" dahinter, Kästen für die Ferne mit "~") -> Knoten.
var _nodes := {}
var _shadow := MultiMeshInstance3D.new()
var _block := MeshInstance3D.new()
var _block_shadow := MeshInstance3D.new()


func _init() -> void:
	if _boxes == null:
		_boxes = BoxMesh.new()
		_boxes.material = Geo.material(Color.BLACK)
	_shadow.layers = Layers.INDOOR
	_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	add_child(_shadow)
	_block.layers = Layers.INDOOR
	_block.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_block.visibility_range_begin = FAR
	add_child(_block)
	_block_shadow.mesh = _boxes
	_block_shadow.layers = Layers.INDOOR
	_block_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	add_child(_block_shadow)


func show_sorted(good: StringName, count: int) -> void:
	var key := [good, count]
	if not _sorted.has(key):
		var unit := Stack.grip(good)
		var places: Array[Transform3D] = []
		for i in count / unit:
			places.append(Packs.case_spot(good, i))
		var size := Stack.block(good, unit)
		var around := AABB()
		for at in Packs.case_layer(good):
			around = around.merge(at * AABB(size * Vector3(-0.5, 0, -0.5), size))
		var multis := {}
		if places:
			multis[good] = multi(Packs.case_mesh(good, unit), places)
		if count % unit:
			# Der letzte ist angebrochen und flacher.
			var rest: Array[Transform3D] = [Packs.case_spot(good, count / unit)]
			multis[StringName(good + "+")] = multi(Packs.case_mesh(good, count % unit), rest)
		_sorted[key] = [multis, _box(Vector3(around.size.x - 0.01, Packs.cases_high(good, count) - 0.01, around.size.z - 0.01), Vector3.ZERO)]
	_show(_sorted[key][0], null, FAR)
	_block.mesh = far_block(good, count)
	_block.show()
	_block_shadow.transform = _sorted[key][1]
	_block_shadow.show()


static func far_block(good: StringName, count: int) -> ArrayMesh:
	var key := [good, count]
	var known: ArrayMesh = _far[key].get_ref() if _far.has(key) else null
	if known == null:
		var unit := Stack.grip(good)
		var geo := Geo.new()
		for i in ceili(float(count) / unit):
			var pack := Packs.case_far(good, mini(unit, count - i * unit))
			var place := Packs.case_spot(good, i)
			geo.append(pack.surface_get_material(0), pack.surface_get_arrays(0), place, place.basis)
		known = geo.mesh()
		_far[key] = weakref(known)
	return known


## bend: Block -> zusätzliche Lage im Raum der Palette, für das Wackeln. most: nur so viele Blöcke.
func show_stack(stack: Stack, bend := {}, most := 1000) -> void:
	var places := {}
	var shades: Array[Transform3D] = []
	for piece in stack.pieces.slice(0, most):
		var at: Transform3D = bend.get(piece, Transform3D.IDENTITY)
		var key: String = "%s:%d%s" % [piece.good, piece.count, "!" if piece.hurt else ""]
		if not places.has(key):
			var list: Array[Transform3D] = []
			places[key] = list
		places[key].append(at * spot(piece))
		shades.append(at * _box(piece.size() - Vector3.ONE * 0.01, piece.at))
	var multis := {}
	for key: String in places:
		var good := StringName(key.get_slice(":", 0))
		var count := key.get_slice(":", 1).to_int()
		multis[StringName(key)] = multi(Packs.case_mesh(good, count, key.ends_with("!")), places[key])
		# Wackelt er, steht jemand davor: Dann lohnen die Kästen für die Ferne nicht.
		if bend.is_empty():
			multis[StringName(key + "~")] = multi(Packs.case_far(good, count), places[key])
	_show(multis, multi(_boxes, shades), FAR if bend.is_empty() else 0.0)


func clear() -> void:
	_show({}, null)


## Wo ein Umkarton steht, ab der Holzfläche.
static func spot(piece: Stack.Piece) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, PI / 2 if piece.turned else 0.0), piece.at)


static func _box(size: Vector3, at: Vector3) -> Transform3D:
	return Transform3D(Basis.from_scale(size), at + Vector3.UP * size.y / 2)


func _show(multis: Dictionary, shade: MultiMesh, until := 0.0) -> void:
	_block.hide()
	_block_shadow.hide()
	for key: StringName in multis:
		if not _nodes.has(key):
			var node := MultiMeshInstance3D.new()
			node.layers = Layers.INDOOR
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(node)
			_nodes[key] = node
		_nodes[key].multimesh = multis[key]
		if key.ends_with("~"):
			_nodes[key].visibility_range_begin = FAR
		else:
			_nodes[key].visibility_range_end = until
	for key: StringName in _nodes:
		_nodes[key].visible = multis.has(key)
	_shadow.multimesh = shade
	_shadow.visible = shade != null


## Ein Netz an diesen Stellen.
static func multi(mesh: Mesh, places: Array[Transform3D]) -> MultiMesh:
	var result := MultiMesh.new()
	result.transform_format = MultiMesh.TRANSFORM_3D
	result.mesh = mesh
	result.instance_count = places.size()
	var high := 0.0
	for i in places.size():
		result.set_instance_transform(i, places[i])
		high = maxf(high, (places[i] * Vector3(0, mesh.get_aabb().end.y, 0)).y)
	# Ohne Grafikkarte gibt das MultiMesh seine Stellen nicht wieder her.
	result.set_meta("high", high)
	return result


## Gezeichnete Umkartons, für Tests.
func drawn() -> int:
	return _nodes.keys().filter(func(key: StringName) -> bool: return _nodes[key].visible and not key.ends_with("~")).reduce(
			func(sum: int, key: StringName) -> int: return sum + _nodes[key].multimesh.instance_count, 0)


## Oberkante der obersten gezeichneten Packung ab der Holzfläche, für Tests.
func top() -> float:
	var result := 0.0
	for node: MultiMeshInstance3D in _nodes.values():
		if node.visible:
			result = maxf(result, node.multimesh.get_meta("high"))
	return result
