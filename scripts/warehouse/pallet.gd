class_name Pallet
extends StaticBody3D
## Europalette mit Ware. Die lange Seite (1,2 m) liegt auf der lokalen Z-Achse.
## Obst steht in Kisten, vier je Lage. Regalware steht sortenrein im Raster, so wie sie geliefert wird, oder frei
## gestapelt (stack), sobald jemand sie für einen Auftrag auf eine leere Palette stellt.

## Der Stapel hat nachgegeben: Diese Blöcke fallen herunter.
signal collapsed(pieces: Array[Stack.Piece])

const SIZE := Vector3(0.8, 0.144, 1.2)
## Gruppe der Paletten, die geschoben oder bepackt wurden und noch nicht wieder ruhen, siehe Jobs.
const RESTLESS := &"restless"
## Obstkisten je Lage.
const LAYER := 4
const MAX_CRATES := Balance.PALLET_LAYERS * LAYER
## Höhe der vollen Palette samt Holz.
const TALL := SIZE.y + Balance.PALLET_LAYERS * Goods.CRATE_SIZE.y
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
## Stapelmuster und nah oder fern -> alle Kisten, aus denen die kleineren Stapel geschnitten werden.
static var _stacks := {}
static var _shadow_meshes := {}
static var _film_mesh: BoxMesh
static var _slip_meshes := {}
static var _count := 0
static var _far_plastic: StandardMaterial3D

## Alles, was darauf steht, einzeln.
var crates: Array[StringName] = []
## Frei gestapelte Regalware, sonst null. Solange es sie gibt, folgt crates daraus.
var stack: Stack
var _rocks: Tween
## Lagerplatz im Regal oder in der Bodenreihe, auf dem die Palette steht (oder null).
var rack: Store:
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
## Bereitgestellt für diesen Auftrag; sie steht in der Bahn, bis er vollständig ist. Sonst null.
var staged: Order:
	set(value):
		staged = value
		show_waiting()
## Stand für diesen Auftrag bereit und wurde aus der Bahn geschoben: Zurückgeschoben zählt sie wieder. Sonst null.
var slipped: Order
## In welchem Physikbild sie zuletzt geschoben wurde, sonst -1. Ruht sie danach in einer Ladebahn, zählt sie, siehe Jobs.
var pushed := -1
## In welchem Physikbild sich zuletzt geändert hat, was auf ihr liegt, sonst -1: In der Bahn fertig gepackt zählt sie auch.
var packed := -1
var _packed_state := -1
## Wie weit die Palette selbst beim letzten Einlagern neben der Fachmitte stand (m) und wie schief (rad), siehe Store.miss().
var missed := INF
var askew := 0.0

## Alle Kisten des Stapels in der Nähe, ohne Ware
var _near_crates: MeshInstance3D
## Inhalt der höchstens vier offenen Kisten obenauf in der Nähe
var _near_loads: Array[MeshInstance3D] = []
## Kisten, die gerade auf den Stapel fliegen
var _flying: Array[MeshInstance3D] = []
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
var _packs: PackView
var _wobble: Wobble
## Was die Fahrt mit der Ladung macht, sobald sie jemand gefahren hat.
var ride_load: RideLoad
var _tilts := {}
var _wrapped := false
## So hoch ist die letzte volle, ebene Lage, für die es schon etwas gab.
var evened := 0.0
var _bonus_tag: Label3D
var _wait_tag: Label3D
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


## Alle Paletten im Umkreis und dazu ein paar weiter weg: Lagerplätze fallen als Ganzes heraus, denn in
## einer vollen Halle wären Hunderte Paletten einzeln zu prüfen.
static func near(tree: SceneTree, at: Vector3, reach: float) -> Array[Pallet]:
	var result: Array[Pallet] = []
	for pallet: Pallet in tree.get_nodes_in_group("loose"):
		if pallet.is_in_group("pallets"):
			result.append(pallet)
	for each: Store in tree.get_nodes_in_group("stores"):
		var gap := each.global_position - at
		if Vector2(gap.x, gap.z).length() < reach + Store.LENGTH:
			for pallet in each.slots:
				if pallet:
					result.append(pallet)
	return result


static func wood_mesh() -> ArrayMesh:
	if _wood_mesh == null:
		var wood := Wear.wood(WOOD, 1.3)
		var dark := Wear.wood(DARK_WOOD, 1.9)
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
		var wood := Wear.wood(WOOD, 1.3)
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
		_film_mesh.size = Vector3(0.815, Balance.PALLET_LAYERS * Goods.CRATE_SIZE.y + 0.04, 1.215)
		_film_mesh.material = film
	return _film_mesh


## Palettenschein auf beiden Stirnseiten, oben mit einem Streifen in der Farbe der Ware.
static func slip_mesh(good: StringName) -> ArrayMesh:
	if not _slip_meshes.has(good):
		var geo := Geo.new()
		for side: float in [-1.0, 1.0]:
			var turn := Vector3(0, 0 if side > 0 else 180, 0)
			geo.sheet(Geo.paper(true), Vector2(0.17, 0.17), Vector3(0, 0, side * 0.612), turn)
			geo.sheet(Geo.material(Goods.mark(good) if Goods.is_pack(good) else Goods.FRUITS[good].color, 0.75), Vector2(0.17, 0.07), Vector3(0, 0.12, side * 0.612), turn)
		_slip_meshes[good] = geo.mesh_with_lods()
	return _slip_meshes[good]


## Von Hand gestapelt: jede Kiste steht etwas anders und ist anders abgenutzt. [Lage, Farbe]
## Schief stehen alle Stapel gleich, damit sich die Paletten Ware und Streifen teilen können.
static func crate_place(variant: int, i: int) -> Array:
	var chance := hash(Vector2i(0, i))
	var yaw := (chance % 100 / 99.0 - 0.5) * CROOKED
	var at := Goods.crate_spot(i) + Vector3(0, SIZE.y, 0)
	at += Vector3((chance / 100 % 100 / 99.0 - 0.5) * SHIFTED.x, 0, (chance / 10000 % 100 / 99.0 - 0.5) * SHIFTED.y)
	var wear := pow(hash(Vector2i(variant, i)) / 1000000 % 100 / 99.0, 2.0)
	return [Transform3D(Basis(Vector3.UP, yaw), at), Color.WHITE.lerp(WORN, wear)]


## Alle Kistenkörper eines Stapels samt Etiketten, ohne Ware. Gleiche Stapel fasst der Renderer zusammen.
static func stack_mesh(variant: int, count: int, far: bool) -> ArrayMesh:
	var key := [variant, count, far]
	if not _stack_meshes.has(key):
		_stack_meshes[key] = _stack(variant, far).share_mesh(float(count) / MAX_CRATES)
	return _stack_meshes[key]


static func far_stack_mesh(variant: int, count: int) -> ArrayMesh:
	return stack_mesh(variant, count, true)


## Der volle Stapel, aus dem die kleineren geschnitten werden.
static func _stack(variant: int, far: bool) -> Geo:
	var key := [variant, far]
	if _stacks.has(key):
		return _stacks[key]
	if _far_plastic == null:
		# Farben im Modell reichen nur bis 1, deshalb steckt die hellste Stufe im Material.
		_far_plastic = Goods.worn_plastic(Color(WORN.r, WORN.r, WORN.r))
	var geo := Geo.new()
	var crate := Goods.far_crate_mesh() if far else Goods.crate_mesh(&"")
	var parts := Geo.parts(crate)
	var lods := Geo.lods_of(crate)
	for i in MAX_CRATES:
		var place := crate_place(variant, i)
		var where: Transform3D = place[0]
		for part in parts.size():
			var mat := crate.surface_get_material(part)
			var arrays: Array = parts[part]
			if (mat as BaseMaterial3D).vertex_color_use_as_albedo:
				mat = _far_plastic
				var tint: Color = place[1] / WORN.r
				tint.a = 1.0
				var colors := PackedColorArray()
				colors.resize((arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
				colors.fill(tint)
				arrays = arrays.duplicate()
				arrays[Mesh.ARRAY_COLOR] = colors
			geo.append(mat, arrays, where, where.basis, lods[part])
		for side: float in [-1.0, 1.0] if far else []:
			geo.sheet(Geo.paper(true), Vector2(0.12, 0.09),
					where.origin + Vector3(0, 0.09, side * (Goods.CRATE_SIZE.z / 2 + 0.004)), Vector3(0, 0 if side > 0 else 180, 0))
	_stacks[key] = geo
	return geo


## Baut beim Laden, was sonst mitten im Spiel entstünde.
static func warm_up() -> void:
	Goods.warm_up()
	# Der allererste Umkarton braucht am längsten. Die übrigen kommen nach und nach, sonst lüde jede neue Ware das Spiel länger.
	var packs: Array[StringName] = Goods.listed().filter(Goods.is_pack)
	if packs:
		Packs.case_mesh(packs[0], Goods.unit(packs[0]))
	Packs.fetch(packs)
	for variant in VARIANTS:
		for far: bool in [false, true]:
			stack_mesh(variant, MAX_CRATES, far)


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
	_near_crates = MeshInstance3D.new()
	_near_crates.layers = Layers.INDOOR
	_near_crates.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_limit(_near_crates, false)
	add_child(_near_crates)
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
	_slip.position.y = TALL * 0.64
	_slip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_slip.visibility_range_end = SLIP_RANGE
	add_child(_slip)
	_refresh()


## Was darauf steht, für den Spielstand: die Namen, bei freiem Stapel je Block eine Liste.
func data() -> Array:
	return stack.pieces.map(func(piece: Stack.Piece) -> Array: return piece.to_data()) if stack else crates.duplicate()


func fill(data: Array) -> void:
	stack = null
	crates.clear()
	if data and data[0] is Array:
		stack = Stack.new()
		for each: Array in data:
			stack.pieces.append(Stack.Piece.from_data(each))
		stack.mend()
		crates = stack.flat()
	else:
		crates.assign(data)
	_refresh()
	# Aus dem Spielstand: Das hat niemand gerade gepackt.
	packed = -1


## Regalware, sortenrein im Raster.
func is_sorted() -> bool:
	return stack == null and not crates.is_empty() and Goods.is_pack(crates[0])


## Passt diese Ware zu dem, was schon da steht? Kisten und Packungen kommen nie zusammen.
func accepts(good: StringName) -> bool:
	if crates.is_empty():
		return true
	return good == crates[0] if is_sorted() else Goods.is_pack(good) == Goods.is_pack(crates[0])


## So viele passen insgesamt darauf.
func capacity() -> int:
	return Goods.per_pallet(crates[0]) if is_sorted() else 1000 if stack else MAX_CRATES


func height() -> float:
	if stack:
		return SIZE.y + stack.height()
	if is_sorted():
		return SIZE.y + Packs.cases_high(crates[0], crates.size())
	return SIZE.y + ceilf(crates.size() / 4.0) * Goods.CRATE_SIZE.y


func is_full() -> bool:
	return crates.size() >= capacity()


## Fertig zum Verladen: kommt in Folie.
func wrap() -> void:
	_wrapped = true
	_refresh()


## Spielzeit, zu der die erste Kiste von Hand daraufkam, −1 = nicht von Hand begonnen.
var begun := -1.0
## War sie leer, bevor zuletzt etwas daraufkam? Dann hat, wer es ablegte, sie angefangen.
var was_empty := false
## Vom Personal gepackt oder angefangen: nie die angefangene Palette des Spielers, bis er selbst etwas darauflegt.
var by_crew := false
## Lagerware, die jemand von ihrem Platz geschoben hat.
var shoved_off := false
## Wann der Hinweis zuletzt „Verladen“ zu ihr zeigte (Spieluhr), sonst -1.
var promised := -1.0
## So viele Meter fuhr sie auf einer Gabel, und ob dabei etwas im Weg war.
var driven := 0.0
var jolted := false
## Wie stark die Ladung unterwegs höchstens gedrückt wurde, in m/s². Misst QuirkWatch.
var strain := 0.0
## Titel des Fahrzeugs, das sie zuletzt bewegt hat, dessen Fahrpraxis zählt beim Lohn.
var carrier := ""


func rides_clean() -> bool:
	return driven >= Progress.CLEAN_WAY and not jolted


func add_crate(good: StringName) -> bool:
	return add_crates(good, 1)


## Mehrere gleiche auf einmal; passt nicht alles darauf, bleibt sie, wie sie ist.
## Regalware sucht sich selbst den besten Platz; von Hand setzt man sie mit put_piece().
func add_crates(good: StringName, count: int) -> bool:
	if not accepts(good) or crates.size() + count > capacity():
		return false
	was_empty = crates.is_empty()
	if Goods.is_pack(good) and not is_sorted() and rack == null:
		if stack == null:
			stack = Stack.new()
		while count > 0:
			if stack.place(good, mini(count, Goods.grip(good))) == null:
				crates = stack.flat()
				_refresh()
				return false
			count -= Goods.grip(good)
		crates = stack.flat()
		_refresh()
		return true
	for i in count:
		crates.append(good)
	_refresh()
	return true


## Stellt einen Block genau dorthin, wo er ist.
func put_piece(piece: Stack.Piece) -> void:
	was_empty = crates.is_empty()
	if stack == null:
		stack = Stack.new()
	stack.add(piece)
	crates = stack.flat()
	_refresh()


## Nimmt den Umkarton herunter. Steht derselbe noch einmal frei darauf, kommt der: So kippt nichts.
## Gibt zurück, was man in der Hand hat.
func take_from(piece: Stack.Piece) -> Stack.Piece:
	for over in stack.above(piece):
		if over.good == piece.good and over.count == piece.count and stack.is_free(over):
			piece = over
			break
	take_piece(piece)
	return piece


## Nimmt count Packungen aus dem Block, sonst den ganzen. Stand etwas darauf, rutscht es nach und der Rest wackelt; ob er
## hält, entscheiden die Regeln des Stapels.
func take_piece(piece: Stack.Piece, count := piece.count) -> void:
	var over := stack.above(piece)
	var before := over.map(func(each: Stack.Piece) -> float: return each.at.y)
	if count < piece.count:
		piece.count -= count
		piece.hurt = maxi(piece.hurt - count, 0)
		stack.settle()
	else:
		stack.remove(piece)
	crates = stack.flat()
	if crates.is_empty():
		stack = null
	_refresh()
	if over:
		var drops := {}
		for i in over.size():
			drops[over[i]] = before[i] - over[i].at.y
		_wobble.slip(drops)
		shake(Balance.PULL_SHAKE)


## Nummer der Kiste oder Packung, die ein Blick von from in Richtung gaze (Welt) als erste trifft, sonst -1.
func crate_seen(from: Vector3, gaze: Vector3, reach: float) -> int:
	var into := global_transform.affine_inverse()
	var start := into * from
	var end := into * (from + gaze.normalized() * reach)
	var best := -1
	var least := INF
	for i in crates.size():
		var size := Goods.unit_size(crates[i], Goods.unit(crates[i]))
		var at := _place_of(i)
		var hit: Variant = AABB(Vector3(-size.x / 2, 0, -size.z / 2), size).intersects_segment(at.affine_inverse() * start, at.affine_inverse() * end)
		if hit != null and start.distance_to(at * (hit as Vector3)) < least:
			least = start.distance_to(at * (hit as Vector3))
			best = i
	return best


## Nimmt many Obstkisten derselben Ware und nennt, wo sie standen: zuerst die an Stelle seen, sonst von oben. Was darüber
## steht, rutscht nach.
func take_crates(good: StringName, many: int, seen := -1) -> Array[Transform3D]:
	var from: Array[Transform3D] = []
	for n in many:
		var i := seen if n == 0 and seen >= 0 else crates.rfind(good)
		from.append(global_transform * _place_of(i))
		if n == 0 and seen >= 0:
			_lift(i)
		else:
			crates.remove_at(i)
	_refresh()
	return from


## Nimmt genau diese Obstkiste heraus. Was in ihrer Säule darüber stand, rutscht nach; die letzte Kiste füllt die Lücke oben.
func _lift(i: int) -> void:
	while i + LAYER < crates.size():
		crates[i] = crates[i + LAYER]
		i += LAYER
	crates[i] = crates[-1]
	crates.pop_back()


## worst null: Alles kippt. Sonst: Gibt der Block nach, fällt er mit allem, was auf ihm steht. Ist er nur überladen, bleibt er selbst eingedrückt stehen.
func collapse(worst: Stack.Piece) -> void:
	var falling := stack.above(worst) if worst else stack.pieces.duplicate()
	if worst == null:
		pass
	elif worst.why == &"last" and falling:
		worst.hurt = mini(worst.hurt + 1, worst.count)
	else:
		falling.append(worst)
	_let_go(falling)


## Diese Blöcke fallen herunter. way: wohin, im Raum der Palette; ohne Angabe zu der Seite, auf der sie standen.
func _let_go(falling: Array[Stack.Piece], way := Vector3.ZERO) -> void:
	_tilts = {}
	for piece in falling:
		stack.pieces.erase(piece)
	stack.settle()
	crates = stack.flat()
	if crates.is_empty():
		stack = null
	_refresh()
	collapsed.emit(falling)
	if is_inside_tree():
		get_tree().call_group("game", "scatter", self, falling, way)


## Rempler oder ruppiges Fahren: Ein guter Stapel hält das aus.
func shake(strength: float) -> void:
	if _wobble:
		_wobble.shake(strength)


func is_warning() -> bool:
	return _wobble != null and _wobble.is_warning()


## Zeigt den Stapel mit geneigten Blöcken, siehe Wobble.
func bend(tilts: Dictionary) -> void:
	_tilts = tilts
	show_lean()


## Zeigt die Ladung so schief, wie sie in der Kurve gerade steht.
func show_lean() -> void:
	var lean := ride_load.lean if ride_load else Transform3D.IDENTITY
	if stack:
		var tilts := _tilts
		if lean != Transform3D.IDENTITY:
			tilts = {}
			for piece in stack.pieces:
				tilts[piece] = lean * (_tilts.get(piece, Transform3D.IDENTITY) as Transform3D)
		_packs.show_stack(stack, tilts)
	elif _packs:
		_packs.transform = Transform3D(Basis.IDENTITY, Vector3.UP * SIZE.y) * lean
	for node: Node3D in [_far_crates, _near_crates, _shadow]:
		node.transform = Transform3D(Basis.IDENTITY, Vector3.UP * SIZE.y) * lean * Transform3D(Basis.IDENTITY, Vector3.DOWN * SIZE.y)


func is_wrapped() -> bool:
	return _wrapped or is_full()


## Jemand fährt sie gerade, siehe RideLoad.
func ride(vehicle: Vehicle, delta: float) -> void:
	if ride_load == null:
		ride_load = RideLoad.new(self)
		add_child(ride_load)
	ride_load.ride(vehicle, delta)


## Rutscht in der Kurve ab: was oben steht, oder alles. way zeigt im Raum der Palette nach außen.
func slide_off(all: bool, way: Vector3) -> void:
	_wrapped = false
	if stack:
		_let_go(stack.pieces.duplicate() if all else stack.topmost(way), way)
		return
	var falling: Array[StringName] = []
	var from: Array[Transform3D] = []
	for i in Balance.RIDE_SHED * (3 if all else 1):
		if crates.is_empty():
			break
		from.append(global_transform * _place_of(crates.size() - 1))
		for n in (crates.size() - 1) % Goods.unit(crates[-1]) + 1:
			falling.append(crates.pop_back())
	_refresh()
	get_tree().call_group("game", "spill_crates", self, falling, from, global_basis * way)


## Zeigt so viel von einem fertigen Stapel, wie das Personal schon gepackt hat.
func show_part(whole: Stack, count: int) -> void:
	stack = Stack.new()
	var there := 0
	for piece in whole.pieces:
		if there >= count:
			break
		if there + piece.count > count:
			# Der oberste Block ist erst angefangen: Auch das liegt schon da und zählt.
			var begun_piece := Stack.Piece.from_data(piece.to_data())
			begun_piece.count = count - there
			stack.pieces.append(begun_piece)
			break
		there += piece.count
		stack.pieces.append(piece)
	stack.weigh()
	crates = stack.flat()
	_refresh()


## Ergänzt die Palette aus dieser Liste, bis so viele Kisten daraufstehen.
func fill_up(list: Array[StringName], count: int) -> void:
	if crates.size() >= count:
		return
	crates.append_array(list.slice(crates.size(), count))
	_refresh()


## Wo die oberste Kiste steht, in der Welt.
func top_place() -> Transform3D:
	return global_transform * _place_of(maxi(crates.size() - 1, 0))


## Wo die oberste Kiste dieser Ware steht, in der Welt.
func place_of(good: StringName) -> Transform3D:
	return global_transform * (crate_place(_variant, maxi(crates.rfind(good), 0))[0] as Transform3D)


## Wohin die nächste Kiste kommt, in der Welt.
func next_place() -> Transform3D:
	return global_transform * _place_of(crates.size())


## Wo die Kiste oder Packung mit dieser Nummer steht, im Raum der Palette.
func _place_of(i: int) -> Transform3D:
	var wood := Transform3D(Basis.IDENTITY, Vector3.UP * SIZE.y)
	if stack:
		for piece in stack.pieces:
			if i < piece.count:
				return wood * PackView.spot(piece)
			i -= piece.count
		return wood
	return wood * Packs.case_spot(crates[0], i / Goods.unit(crates[0])) if is_sorted() else crate_place(_variant, i)[0]


## Rahmen um die obersten Kisten oder um die nächsten freien Plätze: Mitte und Streckung gegenüber einer Kiste.
func grip_frame(count: int, puts: bool) -> Transform3D:
	var first := crates.size() if puts else maxi(crates.size() - count, 0)
	if is_sorted():
		var size := Goods.unit_size(crates[0], count)
		return frame_of(_place_of(first) * AABB(size * Vector3(-0.5, 0, -0.5), size))
	if count <= 1:
		return (next_place() if puts else top_place()).translated_local(Vector3.UP * Goods.CRATE_SIZE.y / 2)
	var box := AABB(Goods.crate_spot(first), Vector3.ZERO)
	for i in count:
		box = box.expand(Goods.crate_spot(first + i))
	var size := box.size + Goods.CRATE_SIZE
	return global_transform * Transform3D(Basis.from_scale(size / Goods.CRATE_SIZE),
			box.get_center() + Vector3.UP * (SIZE.y + Goods.CRATE_SIZE.y / 2))


## Der Rahmen um diesen Kasten im Raum der Palette, als Streckung gegenüber einer Kiste.
func frame_of(box: AABB) -> Transform3D:
	return global_transform * Transform3D(Basis.from_scale(box.size / Goods.CRATE_SIZE), box.get_center())


## Die eben abgestellten Kisten fliegen im Bogen von from (in der Welt) kurz nacheinander an ihren Platz.
func fly_in(from: Array[Transform3D]) -> void:
	const TIME := 0.24
	const LAG := 0.05
	# Regalware kommt immer als ein Umkarton.
	var many := 1
	if _packs and _packs.visible:
		many = stack.pieces[-1].count if stack else (crates.size() - 1) % Goods.unit(crates[0]) + 1
	var first := crates.size() - from.size() * many
	_flight = create_tween().set_parallel()
	for i in from.size():
		var goal := _place_of(first + i)
		var start := global_transform.affine_inverse() * from[i]
		if _flying.size() <= i:
			var node := MeshInstance3D.new()
			node.layers = Layers.INDOOR
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(node)
			_flying.append(node)
		var crate := _flying[i]
		crate.mesh = Goods.unit_mesh(crates[first + i], many)
		# Die erste Fläche ist der Kunststoff.
		crate.set_surface_override_material(0, null if Goods.is_pack(crates[first + i]) else Goods.worn_plastic(crate_place(_variant, first + i)[1]))
		crate.transform = start
		crate.reset_physics_interpolation()
		crate.show()
		_flight.tween_method(func(way: float) -> void:
			var at := start.interpolate_with(goal, way)
			at.origin.y += sin(way * PI) * 0.18
			crate.transform = at, 0.0, 1.0, TIME) \
				.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT).set_delay(i * LAG)
	if _packs and _packs.visible:
		if stack:
			_packs.show_stack(stack, {}, stack.pieces.size() - 1)
		elif first > 0:
			_packs.show_sorted(crates[0], first)
		else:
			_packs.clear()
		_flight.chain().tween_callback(_show_packs)
		return
	# So lange fehlen sie im Stapel.
	_show_first(first)
	_flight.chain().tween_callback(_show_near)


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
		return tr("Leere Palette")
	var parts: PackedStringArray = []
	var counted := contents()
	for good: StringName in counted:
		parts.append("%d× %s" % [counted[good], Goods.title(good)])
	return ", ".join(parts)


## Gezeichnete Kisten, für Tests.
func drawn_crates() -> int:
	if _packs and _packs.visible:
		return _packs.drawn()
	var result := _flying.filter(func(node: MeshInstance3D) -> bool: return node.visible).size()
	if _near_crates.visible:
		result += _near_crates.mesh.surface_get_array_index_len(0) / Goods.crate_mesh(&"").surface_get_array_index_len(0)
	return result


## Auf der Gabel stößt die Palette nicht selbst an, das übernimmt das Fahrzeug.
func set_carried(carried: bool) -> void:
	collision_layer = 0 if carried else Layers.GOODS
	if carried and rack:
		rack.slots[rack_slot] = null
		rack = null
		rack_slot = -1
	if carried:
		# Auf der Gabel entscheidet das Absetzen neu.
		slipped = null
		pushed = -1
		packed = -1
	show_bonus()
	show_waiting()


## Kippelt kurz auf einer Gabel, die nicht weit genug darunter ist. way: Seite der eigenen Länge, die sich hebt.
func rock(way: float) -> void:
	if _rocks and _rocks.is_running():
		return
	_rocks = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_rocks.tween_property(self, "rotation:x", way * 0.035, 0.14).set_trans(Tween.TRANS_SINE)
	_rocks.tween_property(self, "rotation:x", 0.0, 0.22).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


## Reserve oben im Regal: Sie kommt nur als Ganzes mit dem Stapler herunter, einzelne Kisten nimmt dort niemand.
func is_reserve() -> bool:
	return rack != null and rack_slot >= 0 and rack.is_reserve(rack_slot)


func brings_bonus() -> bool:
	return fresh and rack == null and collision_layer != 0


## Schild über Paletten, die noch eine Prämie bringen. Auf der Gabel stört es nur.
func show_bonus() -> void:
	var wanted := brings_bonus() and bonus != ""
	if _bonus_tag == null:
		if not wanted:
			return
		_bonus_tag = Geo.sign_text(self, "", Vector3.ZERO, Lettering.RACK, Color(1.0, 0.8, 0.25))
		_bonus_tag.name = "Bonus"
		_bonus_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_bonus_tag.outline_size = 26
		_bonus_tag.outline_modulate = Color(0.04, 0.05, 0.08)
		_bonus_tag.visibility_range_end = 6.5
		_bonus_tag.visibility_range_end_margin = 1.5
		_bonus_tag.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	_bonus_tag.visible = wanted
	_bonus_tag.text = tr("Einlagern") + "\n" + bonus
	_bonus_tag.position.y = height() + 0.3


## Über einer bereitgestellten Palette steht, die wievielte ihres Auftrags sie ist: Sie zählt und wartet auf den Rest.
func show_waiting() -> void:
	var job: Job = staged.job if staged else null
	var wanted := job != null and collision_layer != 0
	if _wait_tag == null:
		if not wanted:
			return
		_wait_tag = Geo.sign_text(self, "", Vector3.ZERO, Lettering.GATE, Color(0.55, 0.95, 0.6))
		_wait_tag.name = "Waiting"
		_wait_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_wait_tag.outline_size = 26
		_wait_tag.outline_modulate = Color(0.04, 0.05, 0.08)
		_wait_tag.visibility_range_end = Balance.STAGED_TAG_SEEN
		_wait_tag.visibility_range_end_margin = 1.5
		_wait_tag.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	_wait_tag.visible = wanted
	if wanted:
		_wait_tag.text = "%d/%d" % [job.place_of(staged), job.size]
		_wait_tag.position.y = height() + 0.35


func _refresh() -> void:
	if not is_node_ready() and _shape == null:
		return
	if _flight:
		_flight.kill()
	_sync_stack()
	show_bonus()
	show_waiting()
	var state := crates.hash()
	if state != _packed_state:
		# Der erste Stand ist der, mit dem sie kam; danach hat jemand an ihr gepackt.
		if _packed_state != -1 and rack == null and collision_layer != 0 and is_inside_tree():
			packed = Engine.get_physics_frames()
			add_to_group(RESTLESS)
		_packed_state = state
	if stack or is_sorted():
		if stack:
			for piece in stack.pieces:
				Packs.prepare(piece.good, piece.count)
		_show_packs()
		_fit()
		return
	if _packs:
		_packs.hide()
	_show_near()
	# Alle Netze teilen sich die Paletten, dann fasst der Renderer sie zusammen. In verdeckten Kisten
	# sieht man die Ware nicht, dort bleibt nur der Streifen.
	var tops := {}
	var marks := {}
	var open := maxi(crates.size() - 4, 0)
	for i in crates.size():
		if i < open:
			marks[crates[i]] = marks.get(crates[i], 0) | 1 << i
		else:
			tops[crates[i]] = tops.get(crates[i], 0) | 1 << i - open
	for good: StringName in marks:
		var under: Array[Transform3D] = []
		for i in open:
			if crates[i] == good:
				under.append(crate_place(_variant, i)[0])
		_share(_mark_nodes, good, Goods.mark_mesh(good, marks[good], under)).visibility_range_end = MARK_RANGE
	for good: StringName in _mark_nodes:
		_mark_nodes[good].visible = marks.has(good)
	# Oben überall dasselbe: ein Netz. Sonst je offener Kiste eines, auch das teilen sich alle Paletten.
	var whole := tops.size() == 1 and crates.size() >= 4
	var shown := 0 if crates.is_empty() else 1 if whole else crates.size() - open
	for i in shown:
		var far := _share(_far_loads, i, Goods.far_load_mesh(crates[open + i], open % 4 if whole else Goods.SINGLE))
		far.position = Vector3.UP * (SIZE.y + open / 4 * Goods.CRATE_SIZE.y) + (Vector3.ZERO if whole else Goods.crate_spot(open % 4 + i))
		_limit(far, true)
	for i: int in _far_loads:
		_far_loads[i].visible = i < shown
	_far_crates.visible = not crates.is_empty()
	_far_wood.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if crates.size() >= 4 else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	if not crates.is_empty():
		_far_crates.mesh = far_stack_mesh(_variant, crates.size())
	_fit()


## Hat jemand crates verändert (Personal, Umpacken), zieht der freie Stapel nach. Bunt gemischte Regalware aus
## alten Listen wird ordentlich gestapelt.
func _sync_stack() -> void:
	if stack:
		var there := contents()
		var counted := {}
		for piece in stack.pieces:
			counted[piece.good] = counted.get(piece.good, 0) + piece.count
		if counted == there:
			return
		for i in range(stack.pieces.size() - 1, -1, -1):
			var piece := stack.pieces[i]
			var over: int = counted[piece.good] - there.get(piece.good, 0)
			if over > 0:
				var gone := mini(over, piece.count)
				counted[piece.good] -= gone
				piece.count -= gone
				piece.hurt = mini(piece.hurt, piece.count)
				if piece.count == 0:
					stack.pieces.remove_at(i)
		stack.settle()
		crates = stack.flat()
		if crates.is_empty():
			stack = null
	elif contents().size() > 1 and Goods.is_pack(crates[0]):
		stack = Stack.pack(contents())
		crates = stack.flat()


func _show_packs() -> void:
	for node: MeshInstance3D in _flying + _near_loads + _mark_nodes.values() + _far_loads.values() + [_near_crates, _far_crates, _shadow]:
		node.hide()
	if _packs == null:
		_packs = PackView.new()
		_packs.position.y = SIZE.y
		add_child(_packs)
	_packs.show()
	if stack:
		_packs.show_stack(stack)
		if _wobble == null:
			_wobble = Wobble.new(self)
			add_child(_wobble)
		_wobble.wake()
	else:
		_packs.show_sorted(crates[0], crates.size())
	_far_wood.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Folie, Schein und Stoßkasten nach dem, was darauf steht.
func _fit() -> void:
	# Volle Paletten sind gewickelt; mit der ersten Kiste ist die Folie ab.
	var wrapped := _wrapped or is_full()
	_film.visible = wrapped
	_slip.visible = wrapped
	if wrapped and crates:
		_slip.mesh = slip_mesh(crates.back())
		var high := height() - SIZE.y + 0.04
		_film.scale.y = high / _film_mesh.size.y
		_film.position.y = SIZE.y + high / 2 - 0.02
	var box := _shape.shape as BoxShape3D
	box.size = Vector3(SIZE.x, height(), SIZE.z)
	_shape.position.y = height() / 2.0


## Der Stapel aus der Nähe: ein Netz für die Kisten, darauf je offener Kiste ihr Inhalt.
func _show_near() -> void:
	for node in _flying:
		node.hide()
	_show_first(crates.size())


## Aus der Nähe nur die ersten count Kisten, die obersten vier davon mit Ware.
func _show_first(count: int) -> void:
	_near_crates.visible = count > 0
	_shadow.visible = count > 0
	if count > 0:
		_near_crates.mesh = stack_mesh(_variant, count, false)
		_shadow.mesh = shadow_mesh(count)
	var open := maxi(count - 4, 0)
	for i in range(open, count):
		if _near_loads.size() <= i - open:
			var node := MeshInstance3D.new()
			node.layers = Layers.INDOOR
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_limit(node, false)
			add_child(node)
			_near_loads.append(node)
		var node := _near_loads[i - open]
		node.mesh = Goods.load_mesh(crates[i])
		node.transform = crate_place(_variant, i)[0]
		node.reset_physics_interpolation()
	for i in _near_loads.size():
		_near_loads[i].visible = i < count - open


## Knoten für diese Ware mit einem gemeinsamen Netz.
func _share(nodes: Dictionary, good: Variant, mesh: Mesh) -> MeshInstance3D:
	if not nodes.has(good):
		var node := MeshInstance3D.new()
		node.layers = Layers.INDOOR
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		nodes[good] = node
	nodes[good].mesh = mesh
	return nodes[good]


static func _limit(node: GeometryInstance3D, far: bool) -> void:
	if far:
		node.visibility_range_begin = FAR
	else:
		node.visibility_range_end = FAR
