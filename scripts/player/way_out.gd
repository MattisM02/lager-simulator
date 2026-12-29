class_name WayOut
extends Node
## Niemand bleibt eingeklemmt: Wer laufen will, nicht vom Fleck kommt und rundum keinen Ausweg hat, wird von abgestellten
## Fahrzeugen und Paletten durchgelassen, bis er wieder frei steht. Wer nur gegen eines läuft, um das man herumgehen kann, prallt wie immer ab.
## Hält ihn dann immer noch etwas fest (Regal, Wand, Gebautes), steht er auf dem nächsten freien Fleck der Halle.
## Eine Ameise, die sich selbst dort hingestellt hat, darf auch keinen Durchgang zustellen: Sie lässt vorbei, wenn es keinen kurzen Weg um sie gibt.

const GRID := 0.125
## So oft wird nachgesehen, ob man schon wieder frei steht.
const LOOK_AGAIN := 0.2

const OUT := Vector2i.MAX

var _player: Player
var _tries := 0.0
var _from := Vector3.INF
var _open: Array[PhysicsBody3D] = []
var _look := 0.0
## So lange bleibt offen, was gerade aufging, auch wenn man noch nicht darin steckt.
var _grace := 0.0
var _query := PhysicsShapeQueryParameters3D.new()


func _init(player: Player) -> void:
	_player = player
	var shape := CapsuleShape3D.new()
	shape.radius = Assist.SQUEEZE_BODY
	shape.height = 1.6
	_query.shape = shape
	_query.collision_mask = Layers.SOLID


func _physics_process(delta: float) -> void:
	_grace = maxf(_grace - delta, 0.0)
	_look -= delta
	if not _open.is_empty() and (_look <= 0.0 or _player.vehicle):
		_look = LOOK_AGAIN
		_close()
	var wants := not _player.vehicle and _player.can_move() and Input.get_vector("move_left", "move_right", "move_forward", "move_back") != Vector2.ZERO
	if not wants or _player.global_position.distance_to(_from) > Assist.SQUEEZE_MOVE:
		_from = _player.global_position
		_tries = 0.0
		return
	_tries += delta
	if _tries < Assist.SQUEEZE_TIME:
		return
	_tries = 0.0
	if is_shut_in():
		free_up()
		return
	var game := get_tree().get_first_node_in_group("game") as Game
	var jack: PalletJack = game.summon.came if game and game.summon else null
	if is_instance_valid(jack) and not jack in _open and _is_barred_by(jack):
		_open.append(jack)
		_grace = Assist.SQUEEZE_TIME
		_player.add_collision_exception_with(jack)


## Macht den Weg frei: erst Fahrzeuge und Paletten ringsum, hilft das nicht, auf den nächsten freien Fleck.
func free_up() -> void:
	var around: Array[PhysicsBody3D] = []
	for group: StringName in [&"vehicles", &"pallets"]:
		for body: PhysicsBody3D in get_tree().get_nodes_in_group(group):
			if body.global_position.distance_to(_player.global_position) < Assist.SQUEEZE_NEAR:
				around.append(body)
	_query.exclude = around.map(func(body: PhysicsBody3D) -> RID: return body.get_rid())
	var helps := not is_shut_in()
	_query.exclude = []
	if not helps:
		if is_shut_in(_player.global_position, Assist.SQUEEZE_TIGHT):
			_set_free()
		return
	for body in around:
		if not body in _open:
			_open.append(body)
			_player.add_collision_exception_with(body)


## Der nächste Fleck, von dem aus man wieder laufen kann.
func _set_free() -> void:
	var game := get_tree().get_first_node_in_group("game") as Game
	if game == null:
		return
	var inside: Rect2 = game.hall.floor_rect().grow(-0.5)
	var start := _player.global_position
	# Nur auf der Fläche: Oben im Büro und in den Räumen baut niemand etwas zu.
	if start.y > 0.5 or not game.hall.floor_rect().has_point(Vector2(start.x, start.z)):
		return
	for ring in range(1, int(Assist.SQUEEZE_FAR / 0.5) + 1):
		for turn in ring * 6:
			var at := start + Vector3(ring * 0.5, 0, 0).rotated(Vector3.UP, TAU * turn / (ring * 6))
			if inside.has_point(Vector2(at.x, at.z)) and _is_free(at) and not is_shut_in(at):
				_player.global_position = at
				_player.velocity = Vector3.ZERO
				_player.reset_physics_interpolation()
				return


func _close() -> void:
	var shut := not _player.vehicle and is_shut_in()
	for body in _open.duplicate():
		if not is_instance_valid(body) or _player.vehicle or _grace == 0.0 and not shut and not _touches(body):
			_open.erase(body)
			if is_instance_valid(body):
				_player.remove_collision_exception_with(body)


## Gibt es in Laufrichtung freien Boden in der Nähe, den man nur wegen dieses Fahrzeugs nicht erreicht?
func _is_barred_by(vehicle: Vehicle) -> bool:
	if vehicle.global_position.distance_to(_player.global_position) > Assist.SQUEEZE_PAST:
		return false
	var push := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var way := Vector2(push.x, push.y).rotated(-_player.rig.walk_yaw()).normalized()
	var with := _walk(Assist.SQUEEZE_PAST)
	_query.exclude = [vehicle.get_rid()]
	var without := _walk(Assist.SQUEEZE_PAST)
	_query.exclude = []
	for cell: Vector2i in without:
		if not with.has(cell) and Vector2(cell).normalized().dot(way) > Assist.SQUEEZE_AHEAD and _is_free(_place(cell)):
			return true
	return false


## Kommt man zu Fuß nirgends weiter als way?
func is_shut_in(from := _player.global_position, way := Assist.SQUEEZE_WAY) -> bool:
	return not _walk(way + GRID * 2.0, from, way).has(OUT)


## Alle Felder im Umkreis, die man zu Fuß erreicht. Mit enough ist Schluss, sobald man so weit kommt: Dann steht OUT darin.
func _walk(far: float, from := _player.global_position, enough := INF) -> Dictionary[Vector2i, bool]:
	var reached: Dictionary[Vector2i, bool] = {Vector2i.ZERO: true}
	var closed := {}
	var next: Array[Vector2i] = [Vector2i.ZERO]
	while not next.is_empty():
		var cell: Vector2i = next.pop_back()
		for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var there := cell + step
			if reached.has(there) or closed.has(there) or Vector2(there).length() * GRID > far:
				continue
			if _is_free(from + Vector3(there.x, 0, there.y) * GRID):
				if Vector2(there).length() * GRID > enough:
					reached[OUT] = true
					return reached
				reached[there] = true
				next.append(there)
			else:
				closed[there] = true
	return reached


func _place(cell: Vector2i) -> Vector3:
	return _player.global_position + Vector3(cell.x, 0, cell.y) * GRID


func _is_free(at: Vector3) -> bool:
	_query.transform = Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.86)
	return _player.get_world_3d().direct_space_state.intersect_shape(_query, 1).is_empty()


func _touches(vehicle: PhysicsBody3D) -> bool:
	_query.transform = Transform3D(Basis.IDENTITY, _player.global_position + Vector3.UP * 0.86)
	return _player.get_world_3d().direct_space_state.intersect_shape(_query, 8).any(func(hit: Dictionary) -> bool: return hit.collider == vehicle)
