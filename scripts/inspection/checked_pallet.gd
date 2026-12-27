class_name CheckedPallet
extends StaticBody3D
## Die Palette auf der Waage des Prüfplatzes. Anders als im Lager ist hier jede Kiste ein eigenes
## Ding: Man visiert sie an, sperrt sie oder durchleuchtet sie. Sie gehört nicht zu den Paletten
## des Lagers, also fasst sie weder Fahrzeug noch Personal an.

const FLIES := 6
const ROTTEN := Color(0.17, 0.11, 0.05)
const MOULD := Color(0.36, 0.4, 0.33)

static var _rotten := {}
static var _parts := {}

var delivery: Delivery
## Gesperrte und durchleuchtete Kisten, als Plätze im Stapel.
var marks: Array[int] = []
var scanned: Array[int] = []

var _variant := 0
var _crates: Array[MeshInstance3D] = []
var _stickers := {}
var _shape: CollisionShape3D
var _glow: MeshInstance3D
var _flies: MultiMeshInstance3D
var _spoiled: Array[int] = []
var _time := 0.0


func _init(checked: Delivery) -> void:
	delivery = checked
	_variant = checked.number % Pallet.VARIANTS
	collision_layer = 0
	collision_mask = 0


func _ready() -> void:
	var wood := MeshInstance3D.new()
	wood.mesh = Pallet.wood_mesh()
	wood.layers = Layers.INDOOR
	add_child(wood)
	var count := delivery.crates.size()
	for index in count:
		var covered := index + 4 < count
		var good := delivery.crates[index]
		var crate := MeshInstance3D.new()
		crate.name = "Crate%d" % index
		crate.layers = Layers.INDOOR
		crate.mesh = Goods.crate_mesh(&"" if covered else good)
		crate.transform = place(index)
		add_child(crate)
		_crates.append(crate)
		if covered:
			_part(crate, Goods.mark_mesh(good))
		if delivery.flaws[index] == &"faul":
			_spoil(crate, index, good, covered)
	_add_slip()
	_shape = Geo.collider(self, Vector3(Pallet.SIZE.x, height(), Pallet.SIZE.z), Vector3(0, height() / 2.0, 0))
	_glow = MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Goods.CRATE_SIZE + Vector3.ONE * 0.016
	box.material = _clear(Color(1.0, 0.86, 0.45, 0.22))
	_glow.mesh = box
	_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_glow.visible = false
	add_child(_glow)
	if not _spoiled.is_empty():
		_add_flies()


func _process(delta: float) -> void:
	if _flies == null:
		return
	_time += delta
	for i in _spoiled.size() * FLIES:
		var index := _spoiled[i / FLIES]
		var out := outside(index)
		var speed := 2.1 + 0.37 * (i % 7)
		var phase := _time * speed + i * 1.9
		var middle := place(index).origin + Vector3(out.x * 0.2, 0.2, out.y * 0.3)
		var at := middle + Vector3(cos(phase) * 0.16, 0.07 * sin(phase * 1.7 + i), sin(phase * 1.3) * 0.2)
		_flies.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, at))


func height() -> float:
	return Pallet.SIZE.y + ceilf(delivery.crates.size() / 4.0) * Goods.CRATE_SIZE.y


## Wo diese Kiste im Stapel steht.
func place(index: int) -> Transform3D:
	return Pallet.crate_place(_variant, index)[0]


## Nach welcher Seite die Kiste außen liegt: x und z, jeweils −1 oder 1.
static func outside(index: int) -> Vector2:
	return Vector2(-1.0 if index % 2 == 0 else 1.0, -1.0 if index % 4 < 2 else 1.0)


## Solange die Palette rollt, läuft man durch sie hindurch.
func set_solid(solid: bool) -> void:
	collision_layer = Layers.WORLD if solid else 0


## Worauf der Blick fällt: {index, front} oder leer. `front`: auf eine Stirnseite, wo der
## Palettenschein klebt.
func aim(from: Vector3, direction: Vector3, reach: float) -> Dictionary:
	var start := global_transform.affine_inverse() * from
	var way := global_basis.inverse() * direction
	var best := {}
	var nearest := reach
	for index in delivery.crates.size():
		var middle := place(index).origin + Vector3(0, Goods.CRATE_SIZE.y / 2.0, 0)
		# Eine Spur größer: Durch die Fugen zwischen den Kisten fällt kein Blick.
		var hit: Variant = AABB(middle - Goods.CRATE_SIZE / 2.0, Goods.CRATE_SIZE).grow(0.012).intersects_ray(start, way)
		if hit == null:
			continue
		var distance := start.distance_to(hit)
		if distance < nearest:
			nearest = distance
			best = {"index": index, "front": absf((hit as Vector3).z) > 0.57}
	return best


## Hebt die Kiste hervor, auf die man schaut; −1 nimmt den Schein weg.
func show_aim(index: int) -> void:
	_glow.visible = index >= 0
	if index >= 0:
		_glow.transform = place(index).translated(Vector3(0, Goods.CRATE_SIZE.y / 2.0, 0))


## Sperrt eine Kiste oder gibt sie wieder frei. Antwort: Ist sie jetzt gesperrt?
func toggle_mark(index: int) -> bool:
	if index in marks:
		marks.erase(index)
		_stickers[index].queue_free()
		_stickers.erase(index)
		return false
	marks.append(index)
	_stickers[index] = _part(_crates[index], _sticker(outside(index)))
	return true


## Durchleuchtet eine Kiste. Antwort: Steckt etwas darin?
func scan(index: int) -> bool:
	if index in scanned:
		return delivery.flaws[index] == &"schmuggel"
	scanned.append(index)
	var hot := delivery.flaws[index] == &"schmuggel"
	if hot:
		lit(index, Color(1.0, 0.7, 0.1, 0.34))
	else:
		_part(_crates[index], _dot(outside(index)))
	return hot


## Lässt eine Kiste dauerhaft leuchten, etwa die übersehene nach dem Urteil.
func lit(index: int, color: Color) -> void:
	var shell := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Goods.CRATE_SIZE + Vector3.ONE * 0.03
	box.material = _clear(color)
	shell.mesh = box
	shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shell.position.y = Goods.CRATE_SIZE.y / 2.0
	_crates[index].add_child(shell)


func _part(crate: MeshInstance3D, mesh: Mesh) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.layers = Layers.INDOOR
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	crate.add_child(node)
	return node


## Faulige Ware, braune Laufspuren an den Außenseiten und Fliegen darüber.
func _spoil(crate: MeshInstance3D, index: int, good: StringName, covered: bool) -> void:
	_spoiled.append(index)
	_part(crate, _stains(outside(index)))
	if covered:
		return
	for surface in crate.mesh.get_surface_count():
		if crate.mesh.surface_get_material(surface) is ShaderMaterial:
			crate.set_surface_override_material(surface, _rotten_fruit(good, crate.mesh.surface_get_material(surface)))


func _add_flies() -> void:
	_flies = MultiMeshInstance3D.new()
	_flies.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_flies.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flies.layers = Layers.INDOOR
	var body := BoxMesh.new()
	body.size = Vector3(0.018, 0.012, 0.018)
	body.material = Geo.material(Color(0.02, 0.02, 0.02), 0.5)
	_flies.multimesh = MultiMesh.new()
	_flies.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_flies.multimesh.mesh = body
	_flies.multimesh.instance_count = _spoiled.size() * FLIES
	add_child(_flies)


## Der Palettenschein auf beiden Stirnseiten, so hoch wie die letzte volle Lage.
func _add_slip() -> void:
	var good := delivery.main_good()
	var layers := maxi(delivery.crates.size() / 4, 1)
	var middle := minf(Pallet.SIZE.y + layers * Goods.CRATE_SIZE.y - 0.15, 0.95)
	var geo := Geo.new()
	for side: float in [-1.0, 1.0]:
		var turn := Vector3(0, 0 if side > 0 else 180, 0)
		geo.sheet(Geo.material(Color(0.94, 0.94, 0.91), 0.8), Vector2(0.32, 0.25), Vector3(0, middle, side * 0.603), turn)
		geo.sheet(Geo.material(Goods.CATALOG[good].color, 0.75), Vector2(0.32, 0.035), Vector3(0, middle + 0.1075, side * 0.604), turn)
	var paper := geo.instance(self, "Slip")
	paper.layers = Layers.INDOOR
	paper.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for side: float in [-1.0, 1.0]:
		var turn := 0.0 if side > 0 else 180.0
		var title := Geo.sign_text(self, Goods.title(good).to_upper(), Vector3(0, middle + 0.055, side * 0.606), 0.042, Color(0.06, 0.06, 0.08), turn)
		var text := Geo.sign_text(self, slip_text(delivery), Vector3(0, middle - 0.045, side * 0.606), 0.027, Color(0.08, 0.08, 0.1), turn)
		for label: Label3D in [title, text]:
			label.font = Ui.font(Ui.BOLD)
			label.layers = Layers.INDOOR
			label.visibility_range_end = 9.0


## Was unter der Ware auf dem Palettenschein steht.
static func slip_text(checked: Delivery) -> String:
	return "Charge %s\nHaltbar bis %s\nHerkunft %s" % [checked.label_lot, Delivery.date(checked.best_before), checked.label_origin]


static func _rotten_fruit(good: StringName, fresh: ShaderMaterial) -> ShaderMaterial:
	if not _rotten.has(good):
		var copy := fresh.duplicate() as ShaderMaterial
		copy.set_shader_parameter("color", ROTTEN)
		copy.set_shader_parameter("ripe", MOULD)
		copy.set_shader_parameter("crown", 0.0)
		_rotten[good] = copy
	return _rotten[good]


## Durchscheinende Hülle um eine Kiste.
static func _clear(color: Color) -> StandardMaterial3D:
	var result := StandardMaterial3D.new()
	result.albedo_color = color
	result.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	result.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	result.cull_mode = BaseMaterial3D.CULL_DISABLED
	return result


## Baut ein Kleinteil für die beiden Außenseiten einer Kiste; `draw` bekommt (geo, Mitte, Drehung).
static func _on_faces(key: String, out: Vector2, draw: Callable) -> ArrayMesh:
	var id := [key, out]
	if not _parts.has(id):
		var size := Goods.CRATE_SIZE
		var geo := Geo.new()
		draw.call(geo, Vector3(0, 0, out.y * (size.z / 2 + 0.006)), Vector3(0, 0 if out.y > 0 else 180, 0))
		draw.call(geo, Vector3(out.x * (size.x / 2 + 0.005), 0, 0), Vector3(0, out.x * 90, 0))
		_parts[id] = geo.mesh()
	return _parts[id]


## Roter Aufkleber mit weißem Balken: gesperrt.
static func _sticker(out: Vector2) -> ArrayMesh:
	return _on_faces("sperre", out, func(geo: Geo, at: Vector3, turn: Vector3) -> void:
		var forward := Basis.from_euler(turn * PI / 180.0).z * 0.002
		geo.sheet(Geo.material(Color(0.86, 0.07, 0.05), 0.55, 0.0, 0.5), Vector2(0.2, 0.11), at + Vector3(0, 0.115, 0), turn)
		geo.sheet(Geo.material(Color(0.96, 0.96, 0.93), 0.6, 0.0, 0.3), Vector2(0.15, 0.028), at + Vector3(0, 0.115, 0) + forward, turn))


## Laufspuren unter dem Rand: Saft, der aus der Kiste sickert, und heller Schimmel darauf.
## Hell genug, dass man sie auf dem schwarzen Kunststoff sieht.
static func _stains(out: Vector2) -> ArrayMesh:
	return _on_faces("flecken", out, func(geo: Geo, at: Vector3, turn: Vector3) -> void:
		var around := Basis.from_euler(turn * PI / 180.0)
		var juice := Geo.material(Color(0.5, 0.31, 0.07), 0.25)
		var mould := Geo.material(Color(0.66, 0.7, 0.56), 0.9)
		for drip: Array in [[-0.1, 0.12, 0.04], [-0.03, 0.08, 0.055], [0.06, 0.15, 0.035], [0.115, 0.06, 0.045]]:
			geo.sheet(juice, Vector2(drip[2], drip[1]), at + around.x * drip[0] + Vector3(0, 0.205 - drip[1] / 2.0, 0), turn)
		for spot: Array in [[-0.07, 0.17, 0.03], [0.02, 0.185, 0.04], [0.09, 0.165, 0.028]]:
			geo.sheet(mould, Vector2(spot[2], spot[2] * 0.7), at + around.x * spot[0] + Vector3(0, spot[1], 0) + around.z * 0.002, turn))


## Grüner Punkt: durchleuchtet, nichts gefunden.
static func _dot(out: Vector2) -> ArrayMesh:
	return _on_faces("punkt", out, func(geo: Geo, at: Vector3, turn: Vector3) -> void:
		var along := Basis.from_euler(turn * PI / 180.0).x
		geo.sheet(Geo.material(Color(0.2, 0.85, 0.35), 0.5, 0.0, 0.8), Vector2(0.035, 0.035), at + along * 0.13 + Vector3(0, 0.2, 0), turn))
