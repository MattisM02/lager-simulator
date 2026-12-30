extends "res://tools/benchmark_scene.gd"
## Steht zwischen den Obstreihen, umgeben von offenen Paletten.


func set_up() -> void:
	bench.stand(Vector3(-26, 0, 2.5), -PI / 2, 0.0)


func move(at: float) -> void:
	player.rig.yaw = -PI / 2 + sin(at * 1.3) * 0.7
