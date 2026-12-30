extends TestCase
## Losziehen geht sofort, auch ohne vorher geschoben zu haben, egal von wo man die Hand-Ameise greift und wie lange man dann steht.


func test_handjack_pulls_away_without_pushing_first() -> void:
	var game: Game = add_scene("res://scenes/main.tscn")
	game.weather._left = INF
	await physics_frames(10)
	for waits: int in [0, 20, 60, 150]:
		for from: Vector3 in [Vector3(0.1, 0, -1.7), Vector3(0, 0, -1.3), Vector3(0.7, 0, -1.2), Vector3(-0.7, 0, -1.2), Vector3(0, 0, -2.0)]:
			for eyes: bool in [false, true]:
				var jack: HandJack = game.add_vehicle(HandJack.new(), Vector3(0, 0, 7), 0.0)
				jack.rest_on_ground()
				await physics_frames(3)
				var player := game.player
				player.rig.zoom = 0.0 if eyes else 0.2
				player.rig.zoom_target = player.rig.zoom
				player.rig.yaw = 0.0
				player.global_position = jack.to_global(from)
				player.enter(jack)
				await physics_frames(waits)
				var start := jack.global_position
				Input.action_press("move_forward")
				await physics_frames(120)
				Input.action_release("move_forward")
				var far := start.z - jack.global_position.z
				check(far > 0.8, "Steht %d Bilder bei %s, Ich-Ansicht %s: nur %.2f m gezogen" % [waits, from, eyes, far])
				player.leave()
				await physics_frames(20)
				jack.queue_free()
				await physics_frames(2)
