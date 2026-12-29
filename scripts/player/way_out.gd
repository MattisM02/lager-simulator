class_name WayOut
extends Node
## Niemand bleibt eingeklemmt: Wer laufen will, nicht vom Fleck kommt und rundum keinen Ausweg hat, wird von abgestellten
## Fahrzeugen durchgelassen, bis er wieder frei steht. Wer nur gegen eines läuft, um das man herumgehen kann, prallt wie immer ab.
## Ein BT, der sich selbst dort hingestellt hat, darf auch keinen Durchgang zustellen: Er lässt vorbei, wenn es keinen kurzen Weg um ihn gibt.

const GRID := 0.25

var _player: Player
var _tries := 0.0
var _from := Vector3.INF
var _open: Array[Vehicle] = []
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
	for vehicle in _open.duplicate():
		if not is_instance_valid(vehicle) or _player.vehicle or _grace == 0.0 and not _touches(vehicle):
			_open.erase(vehicle)
			if is_instance_valid(vehicle):
				_player.remove_collision_exception_with(vehicle)
	var wants := not _player.vehicle and _player.has_control() and Input.get_vector("move_left", "move_right", "move_forward", "move_back") != Vector2.ZERO
	if not wants or _player.global_position.distance_to(_from) > Assist.SQUEEZE_MOVE:
		_from = _player.global_position
		_tries = 0.0
		return
	_tries += delta
	if _tries < Assist.SQUEEZE_TIME:
		return
	_tries = 0.0
	if is_shut_in():
		for vehicle: Vehicle in get_tree().get_nodes_in_group("vehicles"):
			if vehicle.global_position.distance_to(_player.global_position) < Assist.SQUEEZE_WAY + 1.0 and not vehicle in _open:
				_open.append(vehicle)
				_player.add_collision_exception_with(vehicle)
		return
	var game := get_tree().get_first_node_in_group("game") as Game
	var jack: PalletJack = game.summon.came if game and game.summon else null
	if is_instance_valid(jack) and not jack in _open and _is_barred_by(jack):
		_open.append(jack)
		_grace = Assist.SQUEEZE_TIME
		_player.add_collision_exception_with(jack)


## Gibt es in Laufrichtung freien Boden in der Nähe, den man nur wegen dieses Fahrzeugs nicht erreicht?
func _is_barred_by(vehicle: Vehicle) -> bool:
	if vehicle.global_position.distance_to(_player.global_position) > Assist.SQUEEZE_PAST:
		return false
	var push := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var way := Vector2(push.x, push.y).rotated(-_player.rig.yaw).normalized()
	var with := _walk(Assist.SQUEEZE_PAST)
	_query.exclude = [vehicle.get_rid()]
	var without := _walk(Assist.SQUEEZE_PAST)
	_query.exclude = []
	for cell: Vector2i in without:
		if not with.has(cell) and Vector2(cell).normalized().dot(way) > Assist.SQUEEZE_AHEAD and _is_free(_place(cell)):
			return true
	return false


## Kommt man zu Fuß nirgends weiter als SQUEEZE_WAY?
func is_shut_in() -> bool:
	return not _walk(Assist.SQUEEZE_WAY + GRID).keys().any(func(cell: Vector2i) -> bool: return Vector2(cell).length() * GRID > Assist.SQUEEZE_WAY)


## Alle Felder im Umkreis, die man zu Fuß erreicht.
func _walk(far: float) -> Dictionary[Vector2i, bool]:
	var reached: Dictionary[Vector2i, bool] = {Vector2i.ZERO: true}
	var closed := {}
	var next: Array[Vector2i] = [Vector2i.ZERO]
	while not next.is_empty():
		var cell: Vector2i = next.pop_back()
		for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var there := cell + step
			if reached.has(there) or closed.has(there) or Vector2(there).length() * GRID > far:
				continue
			if _is_free(_place(there)):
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


func _touches(vehicle: Vehicle) -> bool:
	_query.transform = Transform3D(Basis.IDENTITY, _player.global_position + Vector3.UP * 0.86)
	return _player.get_world_3d().direct_space_state.intersect_shape(_query, 8).any(func(hit: Dictionary) -> bool: return hit.collider == vehicle) \
			or is_shut_in()
