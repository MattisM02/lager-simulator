class_name Pallet
extends StaticBody3D
## Europalette mit Kisten. Die lange Seite (1,2 m) liegt auf der lokalen Z-Achse.

const SIZE := Vector3(0.8, 0.144, 1.2)
const MAX_CRATES := 20

static var _wood_mesh: ArrayMesh
static var _film_mesh: BoxMesh

var crates: Array[StringName] = []
## Regalfach, in dem die Palette steht (oder null).
var rack: Rack
var rack_slot := -1

var _crate_nodes: Array[MeshInstance3D] = []
var _shape: CollisionShape3D
var _film: MeshInstance3D


func _init() -> void:
	collision_layer = Layers.GOODS
	collision_mask = 0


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


static func film_mesh() -> BoxMesh:
	if _film_mesh == null:
		var film := ShaderMaterial.new()
		film.shader = load("res://assets/shaders/film.gdshader")
		film.set_shader_parameter("wrinkles", load("res://assets/textures/floor_stains.jpg"))
		_film_mesh = BoxMesh.new()
		_film_mesh.size = Vector3(0.815, MAX_CRATES / 4 * Goods.CRATE_SIZE.y + 0.04, 1.215)
		_film_mesh.material = film
	return _film_mesh


func _ready() -> void:
	add_to_group("pallets")
	var wood := MeshInstance3D.new()
	wood.mesh = wood_mesh()
	add_child(wood)
	_shape = Geo.collider(self, SIZE, Vector3.ZERO)
	_film = MeshInstance3D.new()
	_film.mesh = film_mesh()
	_film.position.y = SIZE.y + _film_mesh.size.y / 2.0 - 0.02
	_film.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_film)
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
	while _crate_nodes.size() > crates.size():
		_crate_nodes.pop_back().queue_free()
	for i in crates.size():
		if i == _crate_nodes.size():
			var node := MeshInstance3D.new()
			add_child(node)
			_crate_nodes.append(node)
			node.position = Vector3(-0.2 if i % 2 == 0 else 0.2, SIZE.y + (i / 4) * Goods.CRATE_SIZE.y,
					-0.3 if i % 4 < 2 else 0.3)
		_crate_nodes[i].mesh = Goods.crate_mesh(crates[i])
	# Volle Paletten sind gewickelt; mit der ersten Kiste ist die Folie ab.
	_film.visible = is_full()
	var box := _shape.shape as BoxShape3D
	box.size = Vector3(SIZE.x, height(), SIZE.z)
	_shape.position.y = height() / 2.0
