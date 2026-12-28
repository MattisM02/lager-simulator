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
## So viele Stapelmuster gibt es: Versatz und Abnutzung der Kisten.
const VARIANTS := 6
const WORN := Color(2.4, 2.3, 2.15)

static var _wood_mesh: ArrayMesh
static var _far_wood_mesh: ArrayMesh
static var _stack_meshes := {}
## Stapelmuster -> alle 20 Kisten, aus denen die kleineren Stapel geschnitten werden.
static var _stacks := {}
static var _shadow_meshes := {}
static var _film_mesh: BoxMesh
static var _slip_meshes := {}
static var _count := 0
static var _far_plastic: StandardMaterial3D

var crates: Array[StringName] = []
## Regalfach, in dem die Palette steht (oder null).
var rack: Rack:
	set(value):
		rack = value
		if rack:
			remove_from_group("loose")
		else:
			add_to_group("loose")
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

## Ware -> nahe Kisten
var _crate_nodes := {}
## Ware -> die offenen Kisten obenauf in der Ferne, nur der Inhalt
var _far_loads := {}
## Farbstreifen der verdeckten Kisten je Ware, nah wie fern.
var _mark_nodes := {}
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
	add_to_group("loose")


static func create(good := &"", count := 0) -> Pallet:
	var pallet := Pallet.new()
	for i in count:
		pallet.crates.append(good)
	return pallet


## Alle Paletten im Umkreis und dazu ein paar weiter weg: Regale fallen als Ganzes heraus, denn in
## einer vollen Halle wären Hunderte Paletten einzeln zu prüfen.
static func near(tree: SceneTree, at: Vector3, reach: float) -> Array[Pallet]:
	var result: Array[Pallet] = []
	for pallet: Pallet in tree.get_nodes_in_group("loose"):
		if pallet.is_in_group("pallets"):
			result.append(pallet)
	for each: Rack in tree.get_nodes_in_group("racks"):
		var gap := each.global_position - at
		if Vector2(gap.x, gap.z).length() < reach + Rack.LENGTH:
			for pallet in each.slots:
				if pallet:
					result.append(pallet)
	return result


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
		_wood_mesh = geo.mesh_with_lods()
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
static func crate_place(variant: int, i: int) -> Array:
	var chance := hash(Vector2i(variant, i))
	var yaw := (chance % 100 / 99.0 - 0.5) * 0.02
	var at := Goods.crate_spot(i) + Vector3(0, SIZE.y, 0)
	at += Vector3((chance / 100 % 100 / 99.0 - 0.5) * 0.006, 0, (chance / 10000 % 100 / 99.0 - 0.5) * 0.008)
	var wear := pow(chance / 1000000 % 100 / 99.0, 2.0)
	return [Transform3D(Basis(Vector3.UP, yaw), at), Color.WHITE.lerp(WORN, wear)]


## Alle Kistenkörper eines Stapels samt Etiketten, ohne Ware.
static func far_stack_mesh(variant: int, count: int) -> ArrayMesh:
	var key := Vector2i(variant, count)
	if not _stack_meshes.has(key):
		if _far_plastic == null:
			# Farben im Modell reichen nur bis 1, deshalb steckt die hellste Stufe im Material.
			_far_plastic = StandardMaterial3D.new()
			_far_plastic.albedo_color = (Goods.PLASTIC.srgb_to_linear() * WORN.r).linear_to_srgb()
			_far_plastic.roughness = 0.5
			_far_plastic.vertex_color_use_as_albedo = true
		if not _stacks.has(variant):
			_stacks[variant] = _build_stack(variant)
		_stack_meshes[key] = (_stacks[variant] as Geo).mesh(float(count) / MAX_CRATES)
	return _stack_meshes[key]


static func _build_stack(variant: int) -> Geo:
	var geo := Geo.new()
	var arrays := Goods.far_crate_mesh().surface_get_arrays(0)
	var colors := PackedColorArray()
	colors.resize((arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
	for i in MAX_CRATES:
		var place := crate_place(variant, i)
		var where: Transform3D = place[0]
		var tint: Color = place[1] / WORN.r
		tint.a = 1.0
		colors.fill(tint)
		arrays[Mesh.ARRAY_COLOR] = colors
		geo.append(_far_plastic, arrays, where, where.basis)
		for side: float in [-1.0, 1.0]:
			geo.sheet(Geo.paper(true), Vector2(0.12, 0.09),
					where.origin + Vector3(0, 0.09, side * (Goods.CRATE_SIZE.z / 2 + 0.004)), Vector3(0, 0 if side > 0 else 180, 0))
	return geo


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
	var node: MultiMeshInstance3D = _crate_nodes[crates.back()]
	var last := node.multimesh.visible_instance_count - 1
	var start := global_transform.affine_inverse() * from
	var goal: Transform3D = crate_place(_variant, crates.size() - 1)[0]
	_flight = create_tween()
	_flight.tween_method(func(way: float) -> void:
		var at := start.interpolate_with(goal, way)
		at.origin.y += sin(way * PI) * 0.18
		_hold_still(node)
		node.multimesh.set_instance_transform(last, at), 0.0, 1.0, TIME) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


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
	var result := 0
	for node: MultiMeshInstance3D in _crate_nodes.values():
		result += node.multimesh.visible_instance_count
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
	# Nah: alle gleichen Kisten in einem Zeichenaufruf. In verdeckten sieht man die Ware nicht.
	var places := {}
	var marks := {}
	var open := maxi(crates.size() - 4, 0)
	for i in crates.size():
		if i < open:
			marks[crates[i]] = marks.get(crates[i], 0) | 1 << i
		places.get_or_add(&"" if i < open else crates[i], []).append(crate_place(_variant, i))
	for good: StringName in places:
		if not _crate_nodes.has(good):
			_crate_nodes[good] = _batch(Goods.crate_mesh(good))
	for good: StringName in _crate_nodes:
		_place(_crate_nodes[good], places.get(good, []))
	# Streifen, ferne Ware, ferne Kisten und Schatten: Modelle, die sich alle Paletten teilen.
	# Die fasst der Renderer zusammen.
	for good: StringName in marks:
		var under: Array[Transform3D] = []
		for i in open:
			if crates[i] == good:
				under.append(crate_place(_variant, i)[0])
		_share(_mark_nodes, good, Goods.mark_mesh(good, [_variant, marks[good]], under)).visibility_range_end = MARK_RANGE
	for good: StringName in _mark_nodes:
		_mark_nodes[good].visible = marks.has(good)
	for good: StringName in places:
		if good:
			var filled := 0
			for i in range(open, crates.size()):
				filled |= int(crates[i] == good) << i - open
			var far := _share(_far_loads, good, Goods.far_load_mesh(good, open % 4, filled))
			far.position.y = SIZE.y + open / 4 * Goods.CRATE_SIZE.y
			_limit(far, true)
	for good: StringName in _far_loads:
		_far_loads[good].visible = places.has(good)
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


## Knoten für diese Ware mit einem gemeinsamen Netz.
func _share(nodes: Dictionary, good: StringName, mesh: Mesh) -> MeshInstance3D:
	if not nodes.has(good):
		var node := MeshInstance3D.new()
		node.layers = Layers.INDOOR
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		nodes[good] = node
	nodes[good].mesh = mesh
	return nodes[good]


func _batch(mesh: Mesh) -> MultiMeshInstance3D:
	var node := MultiMeshInstance3D.new()
	node.layers = Layers.INDOOR
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_limit(node, false)
	node.multimesh = MultiMesh.new()
	node.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	node.multimesh.use_colors = true
	node.multimesh.mesh = mesh
	# Feste Größe: im selben Bild füllen und leeren verträgt der Renderer sonst nicht.
	node.multimesh.instance_count = MAX_CRATES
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
	if node.get_parent() == null:
		# Erst gefüllt in den Baum: Leer holte der Renderer die Kisten von der Grafikkarte zurück, 6 ms je Netz.
		add_child(node)
		_hold_still(node)


static func _limit(node: GeometryInstance3D, far: bool) -> void:
	if far:
		node.visibility_range_begin = FAR
	else:
		node.visibility_range_end = FAR
