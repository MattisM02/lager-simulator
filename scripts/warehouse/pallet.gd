class_name Pallet
extends StaticBody3D
## Europalette mit Kisten. Die lange Seite (1,2 m) liegt auf der lokalen Z-Achse.

const SIZE := Vector3(0.8, 0.144, 1.2)
const MAX_CRATES := 20
## Ab hier reichen die einfachen Modelle.
const FAR := 16.0
## Bis hier ist der Palettenschein zu sehen.
const SLIP_RANGE := 30.0

static var _wood_mesh: ArrayMesh
static var _far_wood_mesh: ArrayMesh
static var _shadow_mesh: BoxMesh
static var _film_mesh: BoxMesh
static var _slip_meshes := {}
static var _count := 0

var crates: Array[StringName] = []
## Regalfach, in dem die Palette steht (oder null).
var rack: Rack
var rack_slot := -1

## Ware -> [nahe, ferne] gesammelt gezeichnete Kisten
var _crate_nodes := {}
var _shadow: MultiMeshInstance3D
var _shape: CollisionShape3D
var _film: MeshInstance3D
var _slip: MeshInstance3D
var _seed := 0


func _init() -> void:
	collision_layer = Layers.GOODS
	collision_mask = 0
	_count += 1
	_seed = _count


static func create(good := &"", count := 0) -> Pallet:
	var pallet := Pallet.new()
	for i in count:
		pallet.crates.append(good)
	return pallet


static func wood_mesh() -> ArrayMesh:
	if _wood_mesh == null:
		var wood := Geo.textured("wood", Color(1.0, 0.86, 0.66), 1.3)
		var dark := Geo.textured("wood", Color(0.8, 0.64, 0.46), 1.9)
		var geo := Geo.new()
		for i in 5:
			geo.box(wood, Vector3(0.135, 0.022, 1.2), Vector3(-0.332 + i * 0.166, 0.133, 0), Vector3.ZERO, 0.004)
		for z: float in [-0.53, 0.0, 0.53]:
			geo.box(wood, Vector3(0.8, 0.022, 0.14), Vector3(0, 0.111, z))
			for x: float in [-0.33, 0.0, 0.33]:
				geo.box(dark, Vector3(0.12, 0.078, 0.14), Vector3(x, 0.061, z), Vector3.ZERO, 0.004)
		for x: float in [-0.33, 0.0, 0.33]:
			geo.box(wood, Vector3(0.12, 0.022, 1.2), Vector3(x, 0.011, 0))
		_wood_mesh = geo.mesh()
	return _wood_mesh


static func far_wood_mesh() -> ArrayMesh:
	if _far_wood_mesh == null:
		var wood := Geo.textured("wood", Color(1.0, 0.86, 0.66), 1.3)
		var geo := Geo.new()
		geo.box(wood, Vector3(0.8, 0.044, 1.2), Vector3(0, 0.122, 0))
		for x: float in [-0.33, 0.0, 0.33]:
			geo.box(wood, Vector3(0.12, 0.022, 1.2), Vector3(x, 0.011, 0))
			for z: float in [-0.53, 0.0, 0.53]:
				geo.box(wood, Vector3(0.12, 0.078, 0.14), Vector3(x, 0.061, z))
		_far_wood_mesh = geo.mesh()
	return _far_wood_mesh


static func film_mesh() -> BoxMesh:
	if _film_mesh == null:
		var film := ShaderMaterial.new()
		film.shader = load("res://assets/shaders/film.gdshader")
		film.set_shader_parameter("wrinkles", load("res://assets/textures/floor_stains.jpg"))
		_film_mesh = BoxMesh.new()
		_film_mesh.size = Vector3(0.815, MAX_CRATES / 4 * Goods.CRATE_SIZE.y + 0.04, 1.215)
		_film_mesh.material = film
	return _film_mesh


## Palettenschein auf beiden Stirnseiten, oben mit einem Streifen in der Farbe der Ware.
static func slip_mesh(good: StringName) -> ArrayMesh:
	if not _slip_meshes.has(good):
		var geo := Geo.new()
		for side: float in [-1.0, 1.0]:
			var turn := Vector3(0, 0 if side > 0 else 180, 0)
			geo.sheet(Geo.paper(true), Vector2(0.17, 0.17), Vector3(0, 0, side * 0.612), turn)
			geo.sheet(Geo.material(Goods.CATALOG[good].color, 0.75), Vector2(0.17, 0.07), Vector3(0, 0.12, side * 0.612), turn)
		_slip_meshes[good] = geo.mesh()
	return _slip_meshes[good]


func _ready() -> void:
	add_to_group("pallets")
	for far: bool in [false, true]:
		var wood := MeshInstance3D.new()
		wood.mesh = far_wood_mesh() if far else wood_mesh()
		wood.layers = Layers.INDOOR
		_limit(wood, far)
		add_child(wood)
	if _shadow_mesh == null:
		_shadow_mesh = BoxMesh.new()
		_shadow_mesh.size = Goods.CRATE_SIZE
	_shape = Geo.collider(self, SIZE, Vector3.ZERO)
	_film = MeshInstance3D.new()
	_film.mesh = film_mesh()
	_film.layers = Layers.INDOOR
	_film.position.y = SIZE.y + _film_mesh.size.y / 2.0 - 0.02
	_film.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_film)
	_slip = MeshInstance3D.new()
	_slip.layers = Layers.INDOOR
	_slip.position.y = 0.86
	_slip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_slip.visibility_range_end = SLIP_RANGE
	add_child(_slip)
	_refresh()


func height() -> float:
	return SIZE.y + ceilf(crates.size() / 4.0) * Goods.CRATE_SIZE.y


func is_full() -> bool:
	return crates.size() >= MAX_CRATES


func add_crate(good: StringName) -> bool:
	if is_full():
		return false
	crates.append(good)
	_refresh()
	return true


## Nimmt die oberste Kiste; leerer Name, wenn keine da ist.
func take_crate() -> StringName:
	if crates.is_empty():
		return &""
	var good: StringName = crates.pop_back()
	_refresh()
	return good


## Ware -> Anzahl Kisten.
func contents() -> Dictionary:
	var result := {}
	for good in crates:
		result[good] = result.get(good, 0) + 1
	return result


func describe() -> String:
	if crates.is_empty():
		return "Leere Palette"
	var parts: PackedStringArray = []
	var counted := contents()
	for good: StringName in counted:
		parts.append("%d× %s" % [counted[good], Goods.title(good)])
	return ", ".join(parts)


## Gezeichnete Kisten, für Tests.
func drawn_crates() -> int:
	var result := 0
	for nodes: Array in _crate_nodes.values():
		result += (nodes[0] as MultiMeshInstance3D).multimesh.visible_instance_count
	return result


## Auf der Gabel stößt die Palette nicht selbst an, das übernimmt das Fahrzeug.
func set_carried(carried: bool) -> void:
	collision_layer = 0 if carried else Layers.GOODS
	if carried and rack:
		rack.slots[rack_slot] = null
		rack = null
		rack_slot = -1


func _refresh() -> void:
	if not is_node_ready() and _shape == null:
		return
	# Alle gleichen Kisten in einem Zeichenaufruf. In verdeckten sieht man die Ware nicht.
	# Schlüssel: [Modell, fern?]; Schatten werfen nur schlichte Kästen.
	var places := {}
	var shadows := []
	for i in crates.size():
		var good := &"" if i + 4 < crates.size() else crates[i]
		var at := Vector3(-0.2 if i % 2 == 0 else 0.2, SIZE.y + (i / 4) * Goods.CRATE_SIZE.y, -0.3 if i % 4 < 2 else 0.3)
		# Von Hand gestapelt: jede Kiste steht etwas anders und ist anders abgenutzt.
		var chance := hash(Vector2i(_seed, i))
		var yaw := (chance % 100 / 99.0 - 0.5) * 0.02
		at += Vector3((chance / 100 % 100 / 99.0 - 0.5) * 0.006, 0, (chance / 10000 % 100 / 99.0 - 0.5) * 0.008)
		var wear := pow(chance / 1000000 % 100 / 99.0, 2.0)
		places.get_or_add(good, []).append([Transform3D(Basis(Vector3.UP, yaw), at),
				Color.WHITE.lerp(Color(14.0, 13.0, 11.5), wear)])
		shadows.append([Transform3D(Basis.IDENTITY, at + Vector3(0, Goods.CRATE_SIZE.y / 2, 0)), Color.WHITE])
	for good: StringName in places:
		if not _crate_nodes.has(good):
			_crate_nodes[good] = [_batch(Goods.crate_mesh(good)), _batch(Goods.far_crate_mesh(good))]
			for far in 2:
				_limit(_crate_nodes[good][far], far == 1)
				_crate_nodes[good][far].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for good: StringName in _crate_nodes:
		for node: MultiMeshInstance3D in _crate_nodes[good]:
			_place(node, places.get(good, []))
	if _shadow == null:
		_shadow = _batch(_shadow_mesh)
		_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	_place(_shadow, shadows)
	# Volle Paletten sind gewickelt; mit der ersten Kiste ist die Folie ab.
	_film.visible = is_full()
	_slip.visible = is_full()
	if is_full():
		_slip.mesh = slip_mesh(crates.back())
	var box := _shape.shape as BoxShape3D
	box.size = Vector3(SIZE.x, height(), SIZE.z)
	_shape.position.y = height() / 2.0


func _batch(mesh: Mesh) -> MultiMeshInstance3D:
	var node := MultiMeshInstance3D.new()
	node.layers = Layers.INDOOR
	node.multimesh = MultiMesh.new()
	node.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	node.multimesh.use_colors = true
	node.multimesh.mesh = mesh
	# Feste Größe: im selben Bild füllen und leeren verträgt der Renderer sonst nicht.
	node.multimesh.instance_count = MAX_CRATES
	add_child(node)
	return node


## places: je Kiste [Lage, Farbe].
func _place(node: MultiMeshInstance3D, places: Array) -> void:
	node.visible = not places.is_empty()
	node.multimesh.visible_instance_count = places.size()
	for i in places.size():
		node.multimesh.set_instance_transform(i, places[i][0])
		node.multimesh.set_instance_color(i, places[i][1])
	node.multimesh.reset_instances_physics_interpolation()


static func _limit(node: GeometryInstance3D, far: bool) -> void:
	if far:
		node.visibility_range_begin = FAR
	else:
		node.visibility_range_end = FAR
