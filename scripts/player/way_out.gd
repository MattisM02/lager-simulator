class_name WayOut
extends Node
## Niemand bleibt eingeklemmt: Wer laufen will, nicht vom Fleck kommt und rundum keinen Ausweg hat, wird von abgestellten
## Fahrzeugen durchgelassen, bis er wieder frei steht. Wer nur gegen eines läuft, um das man herumgehen kann, prallt wie immer ab.

const GRID := 0.25

var _player: Player
var _tries := 0.0
var _from := Vector3.INF
var _open: Array[Vehicle] = []
var _query := PhysicsShapeQueryParameters3D.new()


func _init(player: Player) -> void:
	_player = player
	var shape := CapsuleShape3D.new()
	shape.radius = Assist.SQUEEZE_BODY
	shape.height = 1.6
	_query.shape = shape
	_query.collision_mask = Layers.SOLID


func _physics_process(delta: float) -> void:
	for vehicle in _open.duplicate():
		if not is_instance_valid(vehicle) or _player.vehicle or not _touches(vehicle):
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


## Kommt man zu Fuß nirgends weiter als SQUEEZE_WAY?
func is_shut_in() -> bool:
	var seen := {Vector2i.ZERO: true}
	var next: Array[Vector2i] = [Vector2i.ZERO]
	while not next.is_empty():
		var cell: Vector2i = next.pop_back()
		if Vector2(cell).length() * GRID > Assist.SQUEEZE_WAY:
			return false
		for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var there := cell + step
			if not seen.has(there):
				seen[there] = true
				if _is_free(_player.global_position + Vector3(there.x, 0, there.y) * GRID):
					next.append(there)
	return true


func _is_free(at: Vector3) -> bool:
	_query.transform = Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.86)
	return _player.get_world_3d().direct_space_state.intersect_shape(_query, 1).is_empty()


func _touches(vehicle: Vehicle) -> bool:
	_query.transform = Transform3D(Basis.IDENTITY, _player.global_position + Vector3.UP * 0.86)
	return _player.get_world_3d().direct_space_state.intersect_shape(_query, 8).any(func(hit: Dictionary) -> bool: return hit.collider == vehicle) \
			or is_shut_in()
