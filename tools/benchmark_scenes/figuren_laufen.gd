extends "res://tools/benchmark_scene.gd"
## 16 Leute gehen und rennen im Kreis durch die volle Halle, 3 bis 22 m vor dem Spieler: Was kostet die Bewegung?

const PEOPLE := 16

var _people: Array[Avatar] = []
var _was := 0.0


func set_up() -> void:
	bench.stand(Vector3(-26, 0, 2.5), -PI / 2, 0.0)
	_was = 0.0
	for i in PEOPLE:
		var one := Avatar.new()
		one.outfit = Crew.outfit(i)
		one.steps_in_place = true
		game.add_child(one)
		one.global_position = Vector3(-22.0 + 1.2 * i, 0, 2.5 + 1.4 * (i % 4 - 1.5))
		one.rotation.y = i * 1.3
		_people.append(one)


func move(at: float) -> void:
	var step := clampf(at - _was, 0.0, 0.1)
	_was = at
	for i in _people.size():
		var one := _people[i]
		var speed := 4.5 if i % 4 == 0 else 1.45
		one.rotation.y += step * speed / 1.6
		one.position -= one.basis.z * speed * step
		one.update(null, speed, false, 0.0, false)


func tear_down() -> void:
	for one in _people:
		one.queue_free()
	_people.clear()
