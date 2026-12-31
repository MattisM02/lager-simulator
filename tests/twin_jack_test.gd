extends TestCase
## Lange Ameise: zwei Paletten auf einmal oder einzeln, die Scheren heben sie auf Hüfthöhe.

const FREE := Vector3(0, 0, 8)

var _game: Game
var _player: Player
var _jack: TwinJack


func test_twin_takes_two_and_can_leave_one() -> void:
	await _start()
	var pallets: Array[Pallet] = []
	for i in 2:
		pallets.append(_game._add_pallet([&"aepfel", &"aepfel"] as Array[StringName], Transform3D(Basis.IDENTITY, FREE + Vector3(0, 0, _jack.load_z + LongJack.SPACING * i))))
	# Wirklich einfahren: Die Gabel fädelt erst beim Fahren ein.
	_jack.global_position.z -= 3.2
	await physics_frames(3)
	Input.action_press("move_back", 0.5)
	for i in 400:
		await physics_frames(1)
		if _jack.global_position.z > FREE.z - 0.02:
			break
	Input.action_release("move_back")
	await physics_frames(30)
	await _press("fork_up", 12)
	check(_jack.loads() == pallets, "Ein Hub nimmt %d Paletten" % _jack.loads().size())
	var saved: Array = _game.to_save().vehicles.filter(func(entry: Array) -> bool: return entry[0] == "Lange Ameise")
	check(saved.size() == 1, "Nicht gespeichert")
	await _press("fork_down", 60)
	check(_jack.loads().is_empty() and pallets[0].global_position.y == 0.0 and pallets[1].global_position.y == 0.0, "Nicht beide abgesetzt")
	# Ein Stück vor: Nur noch die innere liegt über der Gabel, die äußere bleibt stehen.
	_jack.speed = 0.0
	_jack.global_position.z -= LongJack.SPACING
	await physics_frames(5)
	await _press("fork_up", 12)
	check(_jack.loads() == [pallets[0]] and pallets[1].global_position.y == 0.0, "Hebt nicht genau eine: %d" % _jack.loads().size())


func test_twin_lifts_to_the_hip_on_its_scissors() -> void:
	await _start()
	_jack.grab(Pallet.create(&"aepfel", 8))
	var fast := await _pace()
	await _press("fork_up", 120)
	check(absf(_jack.fork_height - Balance.TWIN_LIFT) < 0.01, "Hebt nur auf %.2f m" % _jack.fork_height)
	check(_jack.model._arms.size() == 4, "Mehr als ein Kreuz: %d Arme" % _jack.model._arms.size())
	for i in _jack.model._arms.size():
		var end := _jack.to_local(_jack.model._arms[i].global_transform * Vector3(0, 0, TwinJackModel.ARM))
		# Beide Arme einer Seite enden oben unter der Gabel, und unten steht jeder auf der Schiene.
		var high := TwinJackModel.JOINT.y + _jack.fork_height
		check(absf(_jack.to_local(_jack.model._arms[i].global_position).y - TwinJackModel.JOINT.y) < 0.03, "Arm %d hebt vom Boden ab" % i)
		check(absf(end.y - high) < 0.06, "Arm %d endet auf %.2f statt %.2f m" % [i, end.y, high])
	var slow := await _pace()
	check(fast > slow * 1.4 and slow < Balance.TWIN_JACK.forward * 0.5 and slow > 0.5, "Gehoben %.1f, unten %.1f m/s" % [slow, fast])


func test_twin_boards_from_both_sides() -> void:
	await _start()
	for side: float in [-1.2, 1.2]:
		_player.leave()
		_player.global_position = FREE + Vector3(side, 0, -0.3)
		await physics_frames(5)
		check(_player.vehicle == null, "Nicht abgestiegen")
		_player.enter(_jack)
		check(_player.vehicle == _jack, "Von %.1f kommt man nicht hinauf" % side)
	check(_game.summon.can_come(_jack), "Kommt nicht auf Zuruf")


func _pace() -> float:
	_place()
	Input.action_press("move_forward")
	await physics_frames(110)
	Input.action_release("move_forward")
	var result := _jack.speed
	_place()
	return result


func _press(action: String, frames: int) -> void:
	Input.action_press(action)
	await physics_frames(frames)
	Input.action_release(action)
	await physics_frames(3)


func _place() -> void:
	_jack.speed = 0.0
	_jack.global_transform = Transform3D(Basis.IDENTITY, FREE)


func _start() -> void:
	_game = add_scene("res://scenes/main.tscn")
	_player = _game.get_node("Player")
	await physics_frames(10)
	_game._order_timer = 1000.0
	_player.crew = null
	_jack = _game.add_vehicle(TwinJack.new(), FREE, 0.0)
	_player.enter(_jack)
	await physics_frames(5)
