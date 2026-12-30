extends TestCase
## Lastrollen: In jeder Hubhöhe stehen sie auf dem Boden und hängen über ihre Schwinge an der Gabel.


func test_rollers_hang_on_the_fork_at_every_height() -> void:
	var game: Game = add_scene("res://scenes/main.tscn")
	await physics_frames(5)
	for kind: GDScript in [HandJack, PalletJack, LongJack]:
		var vehicle: Vehicle = game.add_vehicle(kind.new(), Vector3(0, 0, 7), 0.0)
		await physics_frames(2)
		var arms: Array[Node] = vehicle.find_children("RollerArms", "", true, false)
		check(arms.size() == 1, "%s hat %d Paar Schwingen" % [vehicle.title, arms.size()])
		if arms.is_empty():
			continue
		var rollers: RollerArms = arms[0]
		for step in 9:
			vehicle.fork.position.y = vehicle.fork_max * step / 8.0
			rollers.pose()
			for i in 2:
				var arm := rollers._arms[i]
				var bogie := rollers._bogies[i]
				check(absf(bogie.position.y - RollerArms.AXLE) < 0.001, "%s: Rollen schweben" % vehicle.title)
				check((arm.transform * Vector3(0, 0, RollerArms.LONG)).distance_to(bogie.position) < 0.002, "%s: Schwinge trifft die Rollen nicht" % vehicle.title)
				check(absf(arm.position.y - vehicle.fork.position.y - RollerArms.HINGE) < 0.002, "%s: Schwinge hängt nicht an der Gabel" % vehicle.title)
		vehicle.queue_free()
		await physics_frames(2)
