extends "res://tools/benchmark_scene.gd"
## Sechs Figuren wie vom ersten Tag dicht vor dem Spieler, zum Vergleich mit figuren_voll.

var _people: Array[Avatar] = []


func set_up() -> void:
	bench.stand(Vector3(-26, 0, 2.5), -PI / 2, 0.0)
	for i in 6:
		var one := Avatar.new()
		game.add_child(one)
		one.global_position = Vector3(-23.6 + 0.3 * (i % 2), 0, 0.4 + 0.8 * i)
		one.rotation.y = PI / 2
		one.wear(outfit(i))
		_people.append(one)


## Was die Figur mit dieser Nummer trägt.
func outfit(i: int) -> Dictionary:
	return {"look": {&"body": i % 3}}


func move(_at: float) -> void:
	for one in _people:
		one.update(null, 0.0, false, 0.0, false)


func tear_down() -> void:
	for one in _people:
		one.queue_free()
	_people.clear()
