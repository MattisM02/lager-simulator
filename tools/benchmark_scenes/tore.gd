extends "res://tools/benchmark_scene.gd"
## An den Toren im Westen, mit Blick quer durch die ganze Halle.


func set_up() -> void:
	bench.stand(Vector3(-31, 0, 14), -PI / 2, 0.0)


func move(at: float) -> void:
	player.rig.yaw = -PI / 2 + sin(at * 0.8) * 1.0
