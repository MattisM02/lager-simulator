extends "res://tools/benchmark_scene.gd"
## Im Chefbüro am Schreibtisch, mit Blick über die ganze Halle.


func set_up() -> void:
	bench.stand(Office.DESK, 0.4, 0.0)


func move(at: float) -> void:
	player.rig.yaw = 0.4 + sin(at * 0.8) * 0.8
