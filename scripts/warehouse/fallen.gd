class_name Fallen
extends Node3D
## Heruntergefallene Regalware: ein Umkarton, der am Boden liegt, ein Druck hebt ihn auf. Er fliegt
## einmal kurz und ruht dann ohne Physik. Von Zerbrochenem bleibt je Griff ein Rest. Alles in der Gruppe „lying“ lässt sich aufheben: good, count, grip_point(), frame() und take().

const FLIGHT := 0.55
## So weit (m, rad) sind die Packungen im Bündel verrutscht.
const SLIP := 0.025
const TWIST := 0.09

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
	var many := Goods.units_in(good, count)
	return "%d× %s" % [many, Goods.title(good)] if many > 1 else Goods.title(good)


func grip_point() -> Vector3:
	return global_position + Vector3.UP * 0.15


## Umriss am Boden, für den Rahmen.
func frame() -> Transform3D:
	return global_transform * Transform3D(Basis.from_scale(Stack.block(good, count) / Goods.CRATE_SIZE), Vector3.ZERO)


## Nimmt eine Packung weg, heile zuerst.
func take() -> StringName:
	take_some(1 if broken else Goods.unit(good))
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


func _packs() -> Array[StringName]:
	var result: Array[StringName] = []
	result.resize(count)
	result.fill(good)
	return result


func _scatter() -> void:
	var rng := RandomNumberGenerator.new()
	# Aus dem Ort gewürfelt: Nach dem Laden liegt alles wie vorher.
	rng.seed = hash([good, snappedf(position.x, 0.01), snappedf(position.z, 0.01)])
	if not neat:
		rotation.y = rng.randf() * TAU
	_to.clear()
	var parts := Goods.units(_packs())
	for i in parts.size():
		var place := Transform3D(Basis.IDENTITY, Vector3.UP * i * Stack.block(good, Goods.unit(good)).y)
		if not neat:
			place.basis = Basis(Vector3.UP, rng.randf_range(-TWIST, TWIST))
			place.origin += Vector3(rng.randf_range(-SLIP, SLIP), 0, rng.randf_range(-SLIP, SLIP))
		_to.append(place)
	for node in _nodes:
		node.queue_free()
	_nodes.clear()
	for i in parts.size():
		# Eingedrücktes steckt in den obersten.
		var crushed := (parts.size() - 1 - i) * Goods.unit(good) < hurt
		var many: int = parts[i][1]
		var places: Array[Transform3D] = [_to[i]]
		var node := MultiMeshInstance3D.new()
		node.layers = Layers.INDOOR
		node.multimesh = PackView.multi(Packs.case_damaged(good, many, PackModels.Damage.BURST if broken else PackModels.Damage.DENTED) if crushed else Packs.case_mesh(good, many), places)
		node.set_meta("first", i)
		add_child(node)
		_nodes.append(node)
	_way = 0.0 if _from.size() >= _to.size() else 1.0
	set_process(_way < 1.0)
	_show_flight()


func _process(delta: float) -> void:
	_way = minf(_way + delta / FLIGHT, 1.0)
	_show_flight()
	if _way == 1.0:
		set_process(false)


func _show_flight() -> void:
	if _from.size() < _to.size():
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
