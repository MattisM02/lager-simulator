extends "res://tools/benchmark_scene.gd"
## Vom Fahrersitz des Staplers durch die Mitte, mit Blick in die Rückspiegel.


func _lift() -> Forklift:
	for vehicle in bench.get_nodes_in_group("vehicles"):
		if vehicle is Forklift:
			return vehicle
	return null


func is_possible() -> bool:
	return _lift() != null


func set_up() -> void:
	var lift := _lift()
	bench.stand(Vector3(3, 0, 40), 0.0, 0.0)
	lift.global_transform = Transform3D(Basis.IDENTITY, Vector3(1.5, 0, 42))
	lift.reset_physics_interpolation()
	player.enter(lift)
	Input.action_press("move_forward", 0.6)


func move(at: float) -> void:
	player.rig.yaw = sin(at * 0.8) * 0.5


func tear_down() -> void:
	player.vehicle.speed = 0.0
	player.leave()
