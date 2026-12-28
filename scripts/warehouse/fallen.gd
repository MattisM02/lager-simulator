class_name Fallen
extends Node3D
## Heruntergefallene Regalware: ein Griff Packungen, der verstreut am Boden liegt. Sie fliegt einmal kurz und ruht
## dann ohne Physik. Alles in der Gruppe „lying“ lässt sich aufheben: good, count, grip_point(), frame() und take().

const FLIGHT := 0.55
const SPREAD := 0.62

var good := &""
var count := 0
## So viele davon sind eingedrückt.
var hurt := 0
## Zerbrochen: gehört in den Müllbehälter und nicht mehr auf eine Palette.
var broken := false
## Von Hand abgestellt: steht ordentlich gestapelt da.
var neat := false
var _from: Array[Transform3D] = []
var _to: Array[Transform3D] = []
var _nodes: Array[MultiMeshInstance3D] = []
var _way := 1.0


## from: wo die Packungen eben noch standen, in der Welt. Leer: Sie liegen schon.
static func drop(parent: Node, what: StringName, many: int, crushed: int, at: Vector3, from: Array[Transform3D] = [], scrap := false, tidy := false) -> Fallen:
	var heap := Fallen.new()
	heap.good = what
	heap.count = many
	heap.hurt = many if scrap else crushed
	heap.broken = scrap
	heap.neat = tidy
	heap._from = from
	parent.add_child(heap)
	heap.global_position = Vector3(at.x, 0, at.z)
	heap.reset_physics_interpolation()
	heap._scatter()
	return heap


func _init() -> void:
	add_to_group("lying")
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func title() -> String:
	if broken:
		return Words.of("Bruch")
	return "%d× %s" % [count, Goods.title(good)] if count > 1 else Goods.title(good)


func grip_point() -> Vector3:
	return global_position + Vector3.UP * 0.15


## Umriss am Boden, für den Rahmen.
func frame() -> Transform3D:
	if neat:
		var box := Stack.block(good, count)
		return global_transform * Transform3D(Basis.from_scale(box / Goods.CRATE_SIZE), Vector3.ZERO)
	var high: float = Packs.CATALOG[good].size.y
	return global_transform * Transform3D(Basis.from_scale(Vector3(SPREAD * 2, high * 1.2, SPREAD * 2) / Goods.CRATE_SIZE), Vector3.UP * high * 0.6)


## Nimmt eine Packung weg, heile zuerst.
func take() -> StringName:
	take_some(1)
	return good


## Nimmt bis zu most Packungen und nennt, wie viele davon eingedrückt sind.
func take_some(most: int) -> int:
	var many := mini(most, count)
	var crushed := maxi(many - (count - hurt), 0)
	count -= many
	hurt -= crushed
	if count == 0:
		remove_from_group("lying")
		queue_free()
	else:
		_from.clear()
		_scatter()
	return crushed


func _scatter() -> void:
	var rng := RandomNumberGenerator.new()
	# Aus dem Ort gewürfelt: Nach dem Laden liegt alles wie vorher.
	rng.seed = hash([good, snappedf(position.x, 0.01), snappedf(position.z, 0.01)])
	var size: Vector3 = Packs.CATALOG[good].size
	_to.clear()
	for i in count if neat else 0:
		_to.append(Transform3D(Basis.IDENTITY, Stack.cell(good, i)))
	for i in 0 if neat else count:
		# Eine Spirale nach außen; was sich dabei überdeckt, liegt übereinander.
		var angle := i * 2.4 + rng.randf() * 0.5
		var far := SPREAD * sqrt((i + 0.3) / maxf(count, 4.0))
		var at := Vector3(cos(angle) * far, 0, sin(angle) * far)
		var turn := Basis(Vector3.UP, rng.randf() * TAU)
		if rng.randf() < 0.45:
			# Auf die Seite gekippt.
			turn = turn * Basis(Vector3.BACK, PI / 2)
			at += turn * Vector3(0, -size.y / 2, 0) + Vector3.UP * size.x / 2
		for other in _to:
			if Vector2(other.origin.x - at.x, other.origin.z - at.z).length() < minf(size.x, size.z) * 0.5:
				at.y += size.y * 0.5
				break
		_to.append(Transform3D(turn, at))
	for node in _nodes:
		node.queue_free()
	_nodes.clear()
	for crushed: bool in [false, true]:
		var places := _to.slice(count - hurt) if crushed else _to.slice(0, count - hurt)
		if places.is_empty():
			continue
		var node := MultiMeshInstance3D.new()
		node.layers = Layers.INDOOR
		node.multimesh = PackView.multi(Packs.mesh(good, crushed), places)
		node.set_meta("first", count - hurt if crushed else 0)
		add_child(node)
		_nodes.append(node)
	_way = 0.0 if _from.size() >= count else 1.0
	set_process(_way < 1.0)
	_show_flight()


func _process(delta: float) -> void:
	_way = minf(_way + delta / FLIGHT, 1.0)
	_show_flight()
	if _way == 1.0:
		set_process(false)


func _show_flight() -> void:
	if _from.size() < count:
		return
	var back := global_transform.affine_inverse()
	for node in _nodes:
		for i in node.multimesh.instance_count:
			var n: int = i + node.get_meta("first")
			var start := back * _from[n]
			var at := start.interpolate_with(_to[n], _way)
			# Wurfbahn: seitlich gleichmäßig, nach unten immer schneller.
			at.origin.y = lerpf(start.origin.y, _to[n].origin.y, _way * _way)
			at.basis = at.basis.rotated(Vector3.RIGHT, sin(_way * PI) * 1.2)
			node.multimesh.set_instance_transform(i, at)
