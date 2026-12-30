extends "res://tools/benchmark_scene.gd"
## Zwanzig Paletten mit loser Ware in Pappsteigen in einem Blick. kartons.gd stellt an dieselben Plätze geschlossene Kartons.

var wares: Array[StringName] = [&"kakteen", &"gartenzwerge", &"giesskannen", &"wandfarbe"]
var _made: Array[Node] = []


func set_up() -> void:
	bench.stand(Vector3(-31, 0, 14), -PI / 2, 0.0)
	for i in 20:
		var good := wares[i % wares.size()]
		var pallet := Pallet.create(good, Goods.per_pallet(good))
		# Zwei Etagen zu je zehn, damit keine die andere verdeckt.
		pallet.position = Vector3(-23.5, i / 10 * 2.1, 14 + (i % 10 - 4.5) * 1.3)
		game.add_child(pallet)
		_made.append(pallet)


func move(at: float) -> void:
	player.rig.yaw = -PI / 2 + sin(at * 1.3) * 0.1


func tear_down() -> void:
	for pallet in _made:
		pallet.queue_free()
	_made.clear()
