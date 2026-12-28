class_name Conveyor
extends Node3D
## Die Förderbahn unter dem Hallendach: ein Rundkurs über der Fahrgasse, an dem Kisten hängen.
## Mit jeder Stufe werden es mehr. Sie hängt über allen Köpfen und stößt nirgends an.

## Halbe Breite des Rundkurses: innerhalb der Banner und der Platznummern an der Leine.
const SIDE := 2.35
## Höhe der Schiene, unter den Ventilatoren.
const TOP := 5.22
## So tief hängt der Boden einer Kiste unter der Schiene.
const DROP := 0.46
const SPEED := 0.7
const CRATES_PER_STEP := 3
## So hoch ragt das Schutzgitter über die Gabel.
const GRILLE := 1.1
## Freier Raum um einen Hubmast, der bis an die Kisten reicht, und wie weit die Bahn vorausschaut.
const CLEARANCE := 0.85
const LOOKAHEAD := 0.3
const TURN_PARTS := 14
const FIRST := Hall.NORTH + 9.0

var _game: Game
var _steps := 0
var _south := 0.0
var _track: Node3D
var _hangers: MeshInstance3D
var _crates: Array[MultiMeshInstance3D] = []
var _hooks: MultiMeshInstance3D
var _way := 0.0
var _speed := SPEED
var _noise: AudioStreamPlayer3D


func _init(game: Game) -> void:
	name = "Conveyor"
	_game = game
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func _process(delta: float) -> void:
	var steps := _game.progress.count(&"bahn")
	if steps == 0 and _steps == 0:
		return
	if steps != _steps or _south != _game.hall.south:
		_steps = steps
		if _south != _game.hall.south or _track == null or steps == 0:
			_south = _game.hall.south
			_build()
		_load()
	if _track == null:
		return
	# Das Gestänge zur Decke geht mit dem Dach, die Bahn bleibt auch in der Planung sichtbar.
	var open := _game.hall.openness()
	_hangers.transparency = open
	_hangers.visible = open < 0.99
	# Von oben sind die Bügel kaum einen Bildpunkt breit.
	_hooks.visible = _hangers.visible
	_speed = move_toward(_speed, 0.0 if is_blocked() else SPEED, delta * 2.0)
	_way = fposmod(_way + delta * _speed, length())
	_move()
	# Das Surren kommt von der nächsten Stelle der Schiene.
	var ear := get_viewport().get_camera_3d().global_position
	_noise.position = Vector3(signf(ear.x) * SIDE, TOP, clampf(ear.z, FIRST + SIDE, _south - 4.0 - SIDE))
	_noise.pitch_scale = 0.6 + 0.4 * _speed / SPEED
	Noises.set_level(_noise, 0.16 * (1.0 - open) * _speed / SPEED)


## Eine Lichtschranke: Führe die nächste Kiste gleich in einen gehobenen Mast, wartet die Bahn.
func is_blocked() -> bool:
	for vehicle: Vehicle in get_tree().get_nodes_in_group("vehicles"):
		if vehicle.fork_max < 1.0:
			continue
		var top := vehicle.fork_height + GRILLE
		if vehicle.load_pallet:
			top = maxf(top, vehicle.fork_height + vehicle.load_pallet.height())
		var mast := vehicle.fork.global_position
		if top < TOP - DROP - 0.05 or absf(absf(mast.x) - SIDE) > CLEARANCE + 1.5:
			continue
		var forward := -vehicle.global_basis.z
		# Vom Mast bis zur Gabelspitze.
		var from := Vector2(mast.x + forward.x * 0.8, mast.z + forward.z * 0.8)
		var to := Vector2(mast.x + forward.x * 1.9, mast.z + forward.z * 1.9)
		for n in crates():
			var way := _way + length() / crates() * n
			if _gap(way, from, to) >= CLEARANCE and _gap(way + LOOKAHEAD, from, to) < CLEARANCE:
				return true
	return false


func _gap(way: float, from: Vector2, to: Vector2) -> float:
	var at := place(way).origin
	var flat := Vector2(at.x, at.z)
	return flat.distance_to(Geometry2D.get_closest_point_to_segment(flat, from, to))


func crates() -> int:
	return _steps * CRATES_PER_STEP


## Länge des Rundkurses in Metern.
func length() -> float:
	return 2.0 * _straight() + TAU * SIDE


## Stelle und Richtung nach so vielen Metern: im Osten nach Süden, im Westen zurück.
func place(way: float) -> Transform3D:
	var straight := _straight()
	var turn := PI * SIDE
	var north := FIRST + SIDE
	way = fposmod(way, length())
	if way < straight:
		return Transform3D(Basis.IDENTITY, Vector3(SIDE, TOP, north + way))
	way -= straight
	if way < turn:
		return _bend(way / SIDE, north + straight)
	way -= turn
	if way < straight:
		return Transform3D(Basis(Vector3.UP, PI), Vector3(-SIDE, TOP, north + straight - way))
	return _bend(PI + (way - straight) / SIDE, north)


func _bend(angle: float, z: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, -angle), Vector3(cos(angle) * SIDE, TOP, z + sin(angle) * SIDE))


func _straight() -> float:
	return _south - 4.0 - FIRST - 2.0 * SIDE


func _build() -> void:
	if _track:
		_track.queue_free()
		_track = null
		_hooks = null
		_noise = null
	_crates.clear()
	if _steps == 0:
		return
	_track = Node3D.new()
	add_child(_track)
	var rail := Geo.paint(Color(1.0, 0.7, 0.05))
	var steel := Geo.material(Color(0.62, 0.65, 0.68), 0.4, 0.6)
	var track := Geo.new()
	var hangers := Geo.new()
	var straight := _straight()
	var parts: Array[Vector2] = [Vector2(straight / 2, straight), Vector2(straight * 1.5 + PI * SIDE, straight)]
	var bend := PI * SIDE / TURN_PARTS
	for i in TURN_PARTS:
		parts.append(Vector2(straight + (i + 0.5) * bend, bend))
		parts.append(Vector2(2.0 * straight + PI * SIDE + (i + 0.5) * bend, bend))
	for part in parts:
		var at := place(part.x)
		var turn := Vector3(0, rad_to_deg(at.basis.get_euler().y), 0)
		track.box(rail, Vector3(0.09, 0.12, part.y * 1.02), at.origin, turn)
	var way := 1.0
	while way < length():
		var at := place(way)
		track.box(steel, Vector3(0.14, 0.07, 0.14), at * Vector3(0, 0.08, 0), Vector3(0, rad_to_deg(at.basis.get_euler().y), 0))
		hangers.rod(steel, 0.018, at.origin, Vector3(at.origin.x, Hall.HEIGHT - 0.1, at.origin.z), 6)
		way += 3.0
	_show(track.instance(_track, "Track"))
	_hangers = hangers.instance(_track, "Hangers")
	_show(_hangers)
	for good: StringName in Goods.CATALOG:
		_crates.append(_batch(Goods.crate_mesh(good)))
	_hooks = _batch(_hook(steel))
	_noise = Noises.loop(_track, &"belt", 16.0)


## Rolle an der Schiene und Bügel um die Kiste.
func _hook(steel: Material) -> ArrayMesh:
	var geo := Geo.new()
	var half := Goods.CRATE_SIZE.x / 2 + 0.02
	geo.box(steel, Vector3(0.13, 0.09, 0.2), Vector3(0, -0.07, 0))
	geo.box(steel, Vector3(half * 2.0, 0.025, 0.05), Vector3(0, -0.12, 0))
	for side: float in [-1.0, 1.0]:
		geo.box(steel, Vector3(0.02, DROP - 0.1, 0.05), Vector3(side * half, -(DROP + 0.14) / 2, 0))
	geo.box(steel, Vector3(half * 2.0, 0.02, 0.05), Vector3(0, -DROP - 0.01, 0))
	return geo.mesh()


func _batch(mesh: Mesh) -> MultiMeshInstance3D:
	var node := MultiMeshInstance3D.new()
	node.multimesh = MultiMesh.new()
	node.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	node.multimesh.use_colors = true
	node.multimesh.mesh = mesh
	RenderingServer.multimesh_set_physics_interpolated(node.multimesh.get_rid(), false)
	# Die Kisten wandern, der Rahmen umfasst deshalb gleich die ganze Bahn.
	node.custom_aabb = AABB(Vector3(-SIDE - 0.5, TOP - 0.6, FIRST - 0.5), Vector3(2.0 * SIDE + 1.0, 0.8, _south - FIRST))
	_track.add_child(node)
	_show(node)
	return node


func _show(node: GeometryInstance3D) -> void:
	node.layers = Layers.INDOOR
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _load() -> void:
	for kind in _crates.size():
		_fill(_crates[kind].multimesh, ceili((crates() - kind) / float(_crates.size())))
	if _hooks:
		_fill(_hooks.multimesh, crates())


func _fill(many: MultiMesh, amount: int) -> void:
	many.instance_count = amount
	for i in amount:
		many.set_instance_color(i, Color.WHITE)


func _move() -> void:
	var gap := length() / maxi(crates(), 1)
	for n in crates():
		var at := place(_way + gap * n)
		_hooks.multimesh.set_instance_transform(n, at)
		_crates[n % _crates.size()].multimesh.set_instance_transform(n / _crates.size(), at.translated_local(Vector3(0, -DROP, 0)))
