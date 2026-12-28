class_name Pallet
extends StaticBody3D
## Europalette mit Kisten. Die lange Seite (1,2 m) liegt auf der lokalen Z-Achse.

const SIZE := Vector3(0.8, 0.144, 1.2)
const MAX_CRATES := 20
## Ab hier reichen die einfachen Modelle.
const FAR := 16.0
## Bis hier ist der Palettenschein zu sehen.
const SLIP_RANGE := 30.0
const MARK_RANGE := 40.0
## So viele Muster der Abnutzung gibt es. Je weniger, desto mehr Paletten zeichnet der Renderer auf einmal.
const VARIANTS := 6
## Farbe der am stärksten abgenutzten Kiste, als Vielfaches des neuen Kunststoffs.
const WORN := Color(2.4, 2.3, 2.15)
## Wie schief von Hand gestapelt wird: Drehung im Bogenmaß, Versatz in Metern.
const CROOKED := 0.02
const SHIFTED := Vector2(0.006, 0.008)
const WOOD := Color(1.0, 0.86, 0.66)
const DARK_WOOD := Color(0.8, 0.64, 0.46)

static var _wood_mesh: ArrayMesh
static var _far_wood_mesh: ArrayMesh
static var _stack_meshes := {}
static var _shadow_meshes := {}
static var _film_mesh: BoxMesh
static var _slip_meshes := {}
static var _full_meshes := {}
static var _count := 0
static var _far_plastic: StandardMaterial3D

var crates: Array[StringName] = []
## Regalfach, in dem die Palette steht (oder null).
var rack: Rack
var rack_slot := -1
## Frisch geliefert: Das erste Einlagern von Hand bringt eine Prämie.
var fresh := false:
	set(value):
		fresh = value
		show_bonus()
## Was das Einlagern gerade bringt, für das Schild über frischen Paletten.
static var bonus := ""
## Dasselbe für eine Punktlandung.
static var precise_bonus := ""
## Wie weit die Gabel beim letzten Einlagern neben der Fachmitte stand, in Metern.
var missed := INF

## Ware -> [nahe Kisten, ferne Früchte]
var _crate_nodes := {}
## Farbstreifen der verdeckten Kisten je Ware, nah wie fern.
var _mark_nodes := {}
## Einheitlich volle Palette: Kisten nah, Ware nah, Ware fern. Entstehen erst, wenn sie gebraucht werden.
var _full_nodes: Array[MeshInstance3D] = []
var _far_crates: MeshInstance3D
var _shadow: MeshInstance3D
var _shape: CollisionShape3D
var _film: MeshInstance3D
var _slip: MeshInstance3D
var _variant := 0


var _flight: Tween
var _bonus_tag: Label3D
var _counted := {}
var _counted_state := [].hash()
var _far_wood: MeshInstance3D


func _init() -> void:
	collision_layer = Layers.GOODS
	collision_mask = 0
	_count += 1
	_variant = _count % VARIANTS


static func create(good := &"", count := 0) -> Pallet:
	var pallet := Pallet.new()
	for i in count:
		pallet.crates.append(good)
	return pallet


static func wood_mesh() -> ArrayMesh:
	if _wood_mesh == null:
		var wood := Geo.textured("wood", WOOD, 1.3)
		var dark := Geo.textured("wood", DARK_WOOD, 1.9)
		var geo := Geo.new()
		for i in 5:
			geo.box(wood, Vector3(0.135, 0.022, 1.2), Vector3(-0.332 + i * 0.166, 0.133, 0), Vector3.ZERO, 0.004)
		for z: float in [-0.53, 0.0, 0.53]:
			geo.box(wood, Vector3(0.8, 0.022, 0.14), Vector3(0, 0.111, z))
			for x: float in [-0.33, 0.0, 0.33]:
				geo.box(dark, Vector3(0.12, 0.078, 0.14), Vector3(x, 0.061, z), Vector3.ZERO, 0.004)
		for x: float in [-0.33, 0.0, 0.33]:
			geo.box(wood, Vector3(0.12, 0.022, 1.2), Vector3(x, 0.011, 0))
		_wood_mesh = geo.mesh_with_lods()
	return _wood_mesh


static func far_wood_mesh() -> ArrayMesh:
	if _far_wood_mesh == null:
		var wood := Geo.textured("wood", WOOD, 1.3)
		var geo := Geo.new()
		geo.box(wood, Vector3(0.8, 0.044, 1.2), Vector3(0, 0.122, 0))
		for x: float in [-0.33, 0.0, 0.33]:
			geo.box(wood, Vector3(0.12, 0.022, 1.2), Vector3(x, 0.011, 0))
			for z: float in [-0.53, 0.0, 0.53]:
				geo.box(wood, Vector3(0.12, 0.078, 0.14), Vector3(x, 0.061, z))
		_far_wood_mesh = geo.mesh_with_lods()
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
		_slip_meshes[good] = geo.mesh_with_lods()
	return _slip_meshes[good]


## Von Hand gestapelt: jede Kiste steht etwas anders und ist anders abgenutzt. [Lage, Farbe]
## Schief stehen alle Stapel gleich, damit sich volle Paletten die Ware teilen können.
static func crate_place(variant: int, i: int) -> Array:
	var chance := hash(Vector2i(0, i))
	var yaw := (chance % 100 / 99.0 - 0.5) * CROOKED
	var at := Vector3(-0.2 if i % 2 == 0 else 0.2, SIZE.y + (i / 4) * Goods.CRATE_SIZE.y, -0.3 if i % 4 < 2 else 0.3)
	at += Vector3((chance / 100 % 100 / 99.0 - 0.5) * SHIFTED.x, 0, (chance / 10000 % 100 / 99.0 - 0.5) * SHIFTED.y)
	var wear := pow(hash(Vector2i(variant, i)) / 1000000 % 100 / 99.0, 2.0)
	return [Transform3D(Basis(Vector3.UP, yaw), at), Color.WHITE.lerp(WORN, wear)]


## Alle Kistenkörper eines Stapels samt Etiketten, ohne Ware.
static func far_stack_mesh(variant: int, count: int) -> ArrayMesh:
	var key := Vector2i(variant, count)
	if not _stack_meshes.has(key):
		var geo := Geo.new()
		var arrays: Array = Geo.parts(Goods.far_crate_mesh())[0]
		for i in count:
			var where: Transform3D = crate_place(variant, i)[0]
			_add_plastic(geo, arrays, variant, i)
			for side: float in [-1.0, 1.0]:
				geo.sheet(Geo.paper(true), Vector2(0.12, 0.09),
						where.origin + Vector3(0, 0.09, side * (Goods.CRATE_SIZE.z / 2 + 0.004)), Vector3(0, 0 if side > 0 else 180, 0))
		_stack_meshes[key] = geo.mesh_with_lods()
	return _stack_meshes[key]


## Kistenkörper mit der Abnutzung von Kiste i.
static func _add_plastic(geo: Geo, arrays: Array, variant: int, i: int, lods := {}) -> void:
	if _far_plastic == null:
		# Farben im Modell reichen nur bis 1, deshalb steckt die hellste Stufe im Material.
		_far_plastic = StandardMaterial3D.new()
		_far_plastic.albedo_color = (Goods.PLASTIC.srgb_to_linear() * WORN.r).linear_to_srgb()
		_far_plastic.roughness = 0.5
		_far_plastic.vertex_color_use_as_albedo = true
	var place := crate_place(variant, i)
	var where: Transform3D = place[0]
	var tint: Color = place[1] / WORN.r
	tint.a = 1.0
	var colors := PackedColorArray()
	colors.resize((arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
	colors.fill(tint)
	arrays = arrays.duplicate()
	arrays[Mesh.ARRAY_COLOR] = colors
	geo.append(_far_plastic, arrays, where, where.basis, lods)


## Alle Kisten einer vollen Palette ohne Ware, für die Nähe.
static func full_crates_mesh(variant: int) -> ArrayMesh:
	if not _full_meshes.has(variant):
		var geo := Geo.new()
		var crate := Goods.crate_mesh(&"")
		var parts := Geo.parts(crate)
		var lods := Geo.lods_of(crate)
		for i in MAX_CRATES:
			var where: Transform3D = crate_place(variant, i)[0]
			for part in parts.size():
				var mat := crate.surface_get_material(part)
				if mat is BaseMaterial3D and (mat as BaseMaterial3D).vertex_color_use_as_albedo:
					_add_plastic(geo, parts[part], variant, i, lods[part])
				else:
					geo.append(mat, parts[part], where, where.basis, lods[part])
		_full_meshes[variant] = geo.mesh()
	return _full_meshes[variant]


## Was die Ware an einer vollen Palette zeigt: die oberste Lage und die Farbstreifen aller Kisten.
static func full_goods_mesh(good: StringName, far: bool) -> ArrayMesh:
	var key := [good, far]
	if not _full_meshes.has(key):
		var geo := Geo.new()
		var top := MAX_CRATES - 4
		var fruit := Goods.stacked_fruit(good, crate_place(0, top)[0].origin.y)
		var crate := Goods.far_fruit_mesh(good) if far else Goods.crate_mesh(good)
		var bare := Goods.crate_mesh(&"")
		var skipped := range(bare.get_surface_count()).map(bare.surface_get_material)
		var parts := Geo.parts(crate)
		var lods := Geo.lods_of(crate)
		var mark := Goods.mark_mesh(good)
		for i in MAX_CRATES:
			var where: Transform3D = crate_place(0, i)[0]
			if i < top:
				geo.append(mark.surface_get_material(0), Geo.parts(mark)[0], where, where.basis)
				continue
			for part in parts.size():
				var mat := crate.surface_get_material(part)
				if mat in skipped:
					continue
				var arrays: Array = parts[part]
				if mat is ShaderMaterial:
					mat = fruit
					arrays = arrays.duplicate()
					var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
					var locals := PackedVector2Array()
					for point in points:
						locals.append(Vector2(point.x, point.z))
					arrays[Mesh.ARRAY_TEX_UV2] = locals
				geo.append(mat, arrays, where, where.basis, lods[part])
		_full_meshes[key] = geo.mesh()
	return _full_meshes[key]


## Baut beim Laden, was sonst beim ersten Anliefern einer Ware das Bild anhielte.
static func warm_up() -> void:
	for variant in VARIANTS:
		full_crates_mesh(variant)
	for good: StringName in Goods.CATALOG:
		full_goods_mesh(good, false)
		full_goods_mesh(good, true)


## Schlichte Kästen, die den Schatten des Stapels werfen.
static func shadow_mesh(count: int) -> ArrayMesh:
	if not _shadow_meshes.has(count):
		var geo := Geo.new()
		var mat := Geo.material(Color.BLACK)
		var s := Goods.CRATE_SIZE
		var layers := count / 4
		if layers:
			# Steckt im Holz und wirft in der Ferne dessen Schatten mit.
			geo.box(mat, Vector3(0.7, SIZE.y - 0.02, 1.1), Vector3(0, SIZE.y / 2 + 0.01, 0))
			geo.box(mat, Vector3(0.79, layers * s.y, 1.19), Vector3(0, SIZE.y + layers * s.y / 2, 0))
		for i in range(layers * 4, count):
			geo.box(mat, s, crate_place(0, i)[0].origin + Vector3(0, s.y / 2, 0))
		_shadow_meshes[count] = geo.mesh_with_lods()
	return _shadow_meshes[count]


func _ready() -> void:
	add_to_group("pallets")
	for far: bool in [false, true]:
		var wood := MeshInstance3D.new()
		wood.mesh = far_wood_mesh() if far else wood_mesh()
		wood.layers = Layers.INDOOR
		_limit(wood, far)
		add_child(wood)
		_far_wood = wood
	_far_crates = MeshInstance3D.new()
	_far_crates.layers = Layers.INDOOR
	_far_crates.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_limit(_far_crates, true)
	add_child(_far_crates)
	_shadow = MeshInstance3D.new()
	_shadow.layers = Layers.INDOOR
	_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	add_child(_shadow)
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


## Spielzeit, zu der die erste Kiste von Hand daraufkam, −1 = nicht von Hand begonnen.
var begun := -1.0
## So viele Meter fuhr sie auf einer Gabel, und ob dabei etwas im Weg war.
var driven := 0.0
var jolted := false
## Titel des Fahrzeugs, das sie zuletzt bewegt hat, dessen Fahrpraxis zählt beim Lohn.
var carrier := ""


func rides_clean() -> bool:
	return driven >= Progress.CLEAN_WAY and not jolted


func add_crate(good: StringName) -> bool:
	if is_full():
		return false
	crates.append(good)
	_refresh()
	return true


## Wo die oberste Kiste steht, in der Welt.
func top_place() -> Transform3D:
	return global_transform * (crate_place(_variant, maxi(crates.size() - 1, 0))[0] as Transform3D)


## Wohin die nächste Kiste kommt, in der Welt.
func next_place() -> Transform3D:
	return global_transform * (crate_place(_variant, crates.size())[0] as Transform3D)


## Die eben abgestellte Kiste fliegt im Bogen von from (in der Welt) an ihren Platz.
func fly_in(from: Transform3D) -> void:
	const TIME := 0.24
	var start := global_transform.affine_inverse() * from
	var goal: Transform3D = crate_place(_variant, crates.size() - 1)[0]
	_flight = create_tween()
	_show_crates(true)
	var nodes: Array = _crate_nodes[crates.back()]
	var last: int = (nodes[0] as MultiMeshInstance3D).multimesh.visible_instance_count - 1
	_flight.tween_method(func(way: float) -> void:
		var at := start.interpolate_with(goal, way)
		at.origin.y += sin(way * PI) * 0.18
		for node: MultiMeshInstance3D in nodes:
			_hold_still(node)
			node.multimesh.set_instance_transform(last, at), 0.0, 1.0, TIME) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_flight.tween_callback(_show_crates)


## Nimmt die oberste Kiste; leerer Name, wenn keine da ist.
func take_crate() -> StringName:
	if crates.is_empty():
		return &""
	var good: StringName = crates.pop_back()
	_refresh()
	return good


## Nimmt die oberste Kiste dieser Ware heraus, wo auch immer sie steht.
func remove_crate(good: StringName) -> bool:
	var at := crates.rfind(good)
	if at < 0:
		return false
	crates.remove_at(at)
	_refresh()
	return true


## Ware -> Anzahl Kisten, nur zum Lesen. Neu gezählt wird erst, wenn sich an den Kisten etwas ändert:
## In einer vollen Halle fragen Anzeigen und Personal ständig Hunderte Paletten ab.
func contents() -> Dictionary:
	var state := crates.hash()
	if state != _counted_state:
		_counted_state = state
		_counted = {}
		for good in crates:
			_counted[good] = _counted.get(good, 0) + 1
		_counted.make_read_only()
	return _counted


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
	var result := MAX_CRATES if not _full_nodes.is_empty() and _full_nodes[0].visible else 0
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
	show_bonus()


func brings_bonus() -> bool:
	return fresh and rack == null and collision_layer != 0


## Schild über Paletten, die noch eine Prämie bringen. Auf der Gabel stört es nur.
func show_bonus() -> void:
	var wanted := brings_bonus() and bonus != ""
	if _bonus_tag == null:
		if not wanted:
			return
		_bonus_tag = Geo.sign_text(self, "", Vector3.ZERO, 0.13, Color(1.0, 0.8, 0.25))
		_bonus_tag.name = "Bonus"
		_bonus_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_bonus_tag.outline_size = 26
		_bonus_tag.outline_modulate = Color(0.04, 0.05, 0.08)
		_bonus_tag.visibility_range_end = 6.5
		_bonus_tag.visibility_range_end_margin = 1.5
		_bonus_tag.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	_bonus_tag.visible = wanted
	_bonus_tag.text = "Einlagern\n" + bonus
	_bonus_tag.position.y = height() + 0.3


func _refresh() -> void:
	if not is_node_ready() and _shape == null:
		return
	if _flight:
		_flight.kill()
	show_bonus()
	_show_crates()
	# Fern und als Schatten: Modelle, die sich alle Paletten teilen. Die fasst der Renderer zusammen.
	_far_crates.visible = not crates.is_empty()
	_shadow.visible = not crates.is_empty()
	_far_wood.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if crates.size() >= 4 else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	if not crates.is_empty():
		_far_crates.mesh = far_stack_mesh(_variant, crates.size())
		_shadow.mesh = shadow_mesh(crates.size())
	# Volle Paletten sind gewickelt; mit der ersten Kiste ist die Folie ab.
	_film.visible = is_full()
	_slip.visible = is_full()
	if is_full():
		_slip.mesh = slip_mesh(crates.back())
	var box := _shape.shape as BoxShape3D
	box.size = Vector3(SIZE.x, height(), SIZE.z)
	_shape.position.y = height() / 2.0


## Volle Paletten mit nur einer Ware teilen sich fertige Netze, alle anderen zeigen ihre Kisten einzeln.
## loose: auch die volle Palette einzeln, solange noch eine Kiste unterwegs ist.
func _show_crates(loose := false) -> void:
	var whole := not loose and is_full() and crates.count(crates[0]) == crates.size()
	if whole:
		if _full_nodes.is_empty():
			for far: bool in [false, false, true]:
				var node := MeshInstance3D.new()
				node.layers = Layers.INDOOR
				node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				_limit(node, far)
				add_child(node)
				_full_nodes.append(node)
			_full_nodes[0].mesh = full_crates_mesh(_variant)
		_full_nodes[1].mesh = full_goods_mesh(crates[0], false)
		_full_nodes[2].mesh = full_goods_mesh(crates[0], true)
	for node in _full_nodes:
		node.visible = whole
	# Nah: alle gleichen Kisten in einem Zeichenaufruf. In verdeckten sieht man die Ware nicht.
	var places := {}
	var marks := {}
	for i in 0 if whole else crates.size():
		if i + 4 < crates.size():
			marks.get_or_add(crates[i], []).append(crate_place(_variant, i))
		var good := &"" if i + 4 < crates.size() else crates[i]
		places.get_or_add(good, []).append(crate_place(_variant, i))
	for good: StringName in places:
		if not _crate_nodes.has(good):
			_crate_nodes[good] = [_batch(Goods.crate_mesh(good), false)]
			if good:
				_crate_nodes[good].append(_batch(Goods.far_fruit_mesh(good), true))
	for good: StringName in _crate_nodes:
		for node: MultiMeshInstance3D in _crate_nodes[good]:
			_place(node, places.get(good, []))
	for good: StringName in marks:
		if not _mark_nodes.has(good):
			_mark_nodes[good] = _batch(Goods.mark_mesh(good), false)
			_mark_nodes[good].visibility_range_end = MARK_RANGE
	for good: StringName in _mark_nodes:
		_place(_mark_nodes[good], marks.get(good, []))


func _batch(mesh: Mesh, far: bool) -> MultiMeshInstance3D:
	var node := MultiMeshInstance3D.new()
	node.layers = Layers.INDOOR
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_limit(node, far)
	node.multimesh = MultiMesh.new()
	node.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	node.multimesh.use_colors = true
	node.multimesh.mesh = mesh
	# Feste Größe: im selben Bild füllen und leeren verträgt der Renderer sonst nicht.
	node.multimesh.instance_count = MAX_CRATES
	add_child(node)
	return node


## Kisten stehen auf der Palette still, geglättet wird nur die Palette selbst. Jedes Umhängen im Baum
## schaltet das wieder ein, deshalb vor jeder Änderung.
static func _hold_still(node: MultiMeshInstance3D) -> void:
	RenderingServer.multimesh_set_physics_interpolated(node.multimesh.get_rid(), false)


## places: je Kiste [Lage, Farbe].
func _place(node: MultiMeshInstance3D, places: Array) -> void:
	_hold_still(node)
	node.visible = not places.is_empty()
	node.multimesh.visible_instance_count = places.size()
	for i in places.size():
		node.multimesh.set_instance_transform(i, places[i][0])
		node.multimesh.set_instance_color(i, places[i][1])


static func _limit(node: GeometryInstance3D, far: bool) -> void:
	if far:
		node.visibility_range_begin = FAR
	else:
		node.visibility_range_end = FAR
