extends "res://tools/benchmark_scene.gd"
## Im Flur vor der offenen Wandöffnung: Räume und volle Halle auf einmal.


func set_up() -> void:
	bench.stand(Vector3(Entrance.HALLWAY + 1.2, Entrance.FLOOR, Entrance.HALL_DOOR + 1.6), PI / 2, 0.0)


func move(at: float) -> void:
	player.rig.yaw = PI / 2 + sin(at * 0.8) * 0.8
