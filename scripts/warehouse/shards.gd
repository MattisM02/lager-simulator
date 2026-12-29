class_name Shards
extends Node3D
## Ein großes Bruchstück einer Flasche: Boden, Hals oder Wand. Jedes hebt man einzeln auf, sein Ursprung ist
## die Mitte des Stücks. Solange es liegt, saugt die Scheuersaugmaschine dort nicht. Feines Glas: GlassDust.

enum Part { BASE, NECK, LABEL, WALL }

## So weit fliegen die Stücke, und so nah saugt nichts auf.
const SPREAD := Vector2(0.09, 0.24)
const KEEP := 0.1
## Verschiedene Bruchkanten je Teil
const VARIANTS := 3
const FAR := 26.0
## Maße der Flasche in Metern
const RADIUS := 0.04
const NECK := 0.0155
const THICK := 0.0034

static var _meshes := {}
static var _looks := {}

var glass := Color.WHITE
var part := Part.BASE


## Alle Teile einer Flasche. landing(von, nach) sagt, wo ein Stück liegen bleibt.
static func scatter(parent: Node3D, at: Vector3, glass_color: Color, landing := Callable()) -> void:
	var turn := randf() * TAU
	for piece: Part in Part.values():
		var away := Vector3.RIGHT.rotated(Vector3.UP, turn + TAU * (piece + randf_range(-0.25, 0.25)) / Part.size())
		var to := at + away * randf_range(SPREAD.x, SPREAD.y)
		if landing.is_valid():
			to = landing.call(at, to)
		put(parent, Transform3D(Basis(Vector3.UP, randf() * TAU), Vector3(to.x, 0, to.z)), glass_color, piece)


static func put(parent: Node3D, where: Transform3D, glass_color: Color, piece: Part) -> Shards:
	var result := Shards.new()
	result.glass = glass_color
	result.part = piece
	result.transform = where
	parent.add_child(result)
	return result


func _ready() -> void:
	add_to_group("shards")
	var piece := MeshInstance3D.new()
	piece.mesh = mesh(part, posmod(hash(Vector2i((position * 50.0).x, (position * 50.0).z)), VARIANTS))
	piece.material_override = look(glass)
	piece.visibility_range_end = FAR
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(piece)


static func lie_at(node: Node, at: Vector3) -> bool:
	for shards: Shards in node.get_tree().get_nodes_in_group("shards"):
		if Vector2(shards.global_position.x - at.x, shards.global_position.z - at.z).length_squared() < KEEP * KEEP:
			return true
	return false


static func to_save(spills: Node) -> Array:
	return spills.get_tree().get_nodes_in_group("shards").map(func(shards: Shards) -> Array:
		return [shards.global_transform, shards.glass, shards.part])


func pick_up() -> void:
	Noises.play(get_parent(), Spills.SOUNDS.pick, global_position, -10.0, 2.2)
	remove_from_group("shards")
	queue_free()


static func look(color: Color) -> ShaderMaterial:
	if not _looks.has(color):
		var made := ShaderMaterial.new()
		made.shader = load("res://assets/shaders/glass_shard.gdshader")
		made.set_shader_parameter("glass", color)
		_looks[color] = made
	return _looks[color]


static func mesh(piece: Part, variant: int) -> ArrayMesh:
	var key := Vector2i(piece, variant)
	if not _meshes.has(key):
		_meshes[key] = _build(piece, variant)
	return _meshes[key]


static func _build(piece: Part, variant: int) -> ArrayMesh:
	var dice := RandomNumberGenerator.new()
	dice.seed = 40 + variant * 7 + piece
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	match piece:
		Part.BASE:
			# Steht: dicker Boden mit Wölbung nach innen, darum ein Rest der Wand mit Zacken
			_shell(tool, dice, TAU, Vector2(0.0, 0.0), Vector2(0.012, 0.045), Basis.IDENTITY)
			_bottom(tool)
		Part.NECK:
			# Liegt: runde Mündung, zur Schulter hin weiter und abgebrochen
			_shell(tool, dice, TAU, Vector2(0.0, 0.0), Vector2(0.075, 0.11), Basis(Vector3.RIGHT, PI / 2), true)
		Part.LABEL:
			_shell(tool, dice, 2.5, Vector2(0.0, 0.02), Vector2(0.08, 0.11), Basis(Vector3.RIGHT, PI / 2), false, true)
		Part.WALL:
			_shell(tool, dice, 1.7, Vector2(0.0, 0.022), Vector2(0.05, 0.085), Basis(Vector3.RIGHT, PI / 2))
	var arrays := tool.commit_to_arrays()
	# Mittig über den Ursprung und auf den Boden
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var box := AABB(points[0], Vector3.ZERO)
	for point in points:
		box = box.expand(point)
	var middle := box.get_center()
	arrays[Mesh.ARRAY_VERTEX] = Transform3D(Basis.IDENTITY, Vector3(-middle.x, 0.0015 - box.position.y, -middle.z)) * points
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return result


## Stück einer Flaschenwand über den Bogen arc, unten und oben je zufällig gezackt zwischen den Grenzen.
## Farbe: r = Bruchkante, g = Etikett. laid dreht das fertige Stück, die Wölbung zeigt dann nach oben.
static func _shell(tool: SurfaceTool, dice: RandomNumberGenerator, arc: float, low: Vector2, high: Vector2, laid: Basis, neck := false, label := false) -> void:
	var closed := arc >= TAU - 0.01
	var steps := 22 if closed else maxi(int(arc * 5.0), 6)
	const ROWS := 5
	var bottoms := _jagged(dice, steps, low, closed)
	var tops := _jagged(dice, steps, high, closed)
	var point := func(i: int, row: float, inside: bool) -> Vector3:
		var k := i % steps if closed else i
		var up := lerpf(bottoms[k], tops[k], row)
		var turn := PI / 2 + arc * (float(i) / steps - 0.5)
		var radius := _neck_radius(up) if neck else RADIUS
		return laid * Vector3(cos(turn) * (radius - (THICK if inside else 0.0)), up, -sin(turn) * (radius - (THICK if inside else 0.0)))
	var normal := func(i: int, inside: bool) -> Vector3:
		var turn := PI / 2 + arc * (float(i) / steps - 0.5)
		return laid * Vector3(cos(turn), 0, -sin(turn)) * (-1.0 if inside else 1.0)
	# Druck und Papier misst der Shader am heilen Mantel, nicht an der Bruchkante.
	var place := func(i: int, row: float) -> Vector2:
		var k := i % steps if closed else i
		return Vector2(float(i) / steps, lerpf(bottoms[k], tops[k], row) / 0.11)
	var plain := Color(0, 1.0 if label else 0.0, 0)
	for i in steps:
		for row in ROWS:
			var a := float(row) / ROWS
			var b := float(row + 1) / ROWS
			for inside: bool in [false, true]:
				_quad(tool, [point.call(i, a, inside), point.call(i + 1, a, inside), point.call(i + 1, b, inside), point.call(i, b, inside)],
						[normal.call(i, inside), normal.call(i + 1, inside), normal.call(i + 1, inside), normal.call(i, inside)],
						Color(0, 0, 0) if inside else plain, [place.call(i, a), place.call(i + 1, a), place.call(i + 1, b), place.call(i, b)])
		for row: float in [0.0, 1.0]:
			var up := laid * Vector3(0, row * 2.0 - 1.0, 0)
			_quad(tool, [point.call(i, row, false), point.call(i + 1, row, false), point.call(i + 1, row, true), point.call(i, row, true)],
					[up, up, up, up], Color(1, 0, 0))
	if not closed:
		for i: int in [0, steps]:
			var side := laid * Vector3(1 if i == 0 else -1, 0, 0)
			for row in ROWS:
				_quad(tool, [point.call(i, float(row) / ROWS, false), point.call(i, float(row + 1) / ROWS, false),
						point.call(i, float(row + 1) / ROWS, true), point.call(i, float(row) / ROWS, true)], [side, side, side, side], Color(1, 0, 0))


static func _neck_radius(up: float) -> float:
	# Wulst an der Mündung, gerader Hals, dann die Schulter
	return NECK + (0.003 if up < 0.012 else 0.0) + (RADIUS - NECK) * smoothstep(0.055, 0.12, up)


## Bruchkante: wenige große Zacken statt eines gleichmäßigen Sägeblatts.
static func _jagged(dice: RandomNumberGenerator, steps: int, between: Vector2, closed: bool) -> PackedFloat32Array:
	var result := PackedFloat32Array()
	var at := dice.randf()
	var to := dice.randf()
	var length := 1
	var done := 0
	for i in steps + 1:
		if done >= length:
			at = to
			to = dice.randf()
			length = dice.randi_range(1, 5)
			done = 0
		result.append(lerpf(between.x, between.y, clampf(lerpf(at, to, float(done) / length) + dice.randf_range(-0.05, 0.05), 0.0, 1.0)))
		done += 1
	if closed:
		result[steps] = result[0]
	return result


static func _bottom(tool: SurfaceTool) -> void:
	const STEPS := 22
	for i in STEPS:
		var a := TAU * i / STEPS
		var b := TAU * (i + 1) / STEPS
		for ring: Vector4 in [Vector4(0.0, 0.62, 0.016, 0.006), Vector4(0.62, 1.0, 0.006, 0.004)]:
			var inner := ring.x * (RADIUS - 0.001)
			var outer := ring.y * (RADIUS - 0.001)
			var tilt := Vector3((cos(a) + cos(b)) * 0.15, 1, (sin(a) + sin(b)) * 0.15).normalized()
			_quad(tool, [Vector3(cos(a) * inner, ring.z, sin(a) * inner), Vector3(cos(b) * inner, ring.z, sin(b) * inner),
					Vector3(cos(b) * outer, ring.w, sin(b) * outer), Vector3(cos(a) * outer, ring.w, sin(a) * outer)],
					[tilt, tilt, tilt, tilt], Color(0.12 if ring.x > 0.5 else 0.0, 0, 0))


## Viereck, dessen Vorderseite in Richtung der ersten Normalen zeigt.
static func _quad(tool: SurfaceTool, at: Array[Vector3], normals: Array[Vector3], tint: Color, uvs: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]) -> void:
	var order: Array[int] = [0, 1, 2, 0, 2, 3]
	if (at[1] - at[0]).cross(at[2] - at[0]).dot(normals[0]) > 0.0:
		order.reverse()
	tool.set_color(tint)
	for i in order:
		tool.set_normal(normals[i])
		tool.set_uv(uvs[i])
		tool.add_vertex(at[i])
