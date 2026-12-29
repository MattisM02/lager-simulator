extends TestCase
## Einrichtung von Lagerraum, Vorrat, Umkleiden und WC: Türen schwingen frei, Wege bleiben offen, Verborgenes kostet nichts.


func test_room_details_leave_doors_and_ways_free() -> void:
	var game := _open()
	await physics_frames(20)
	var space := game.get_world_3d().direct_space_state
	var query := PhysicsShapeQueryParameters3D.new()
	query.collision_mask = Layers.WORLD
	query.exclude = [game.player.get_rid()]
	# Türen schwingen in beide Räume: vor der Öffnung bleibt ein Quadrat von Türbreite frei.
	var sweep := BoxShape3D.new()
	sweep.size = Vector3(Entrance.DOOR_WIDTH, 1.6, Entrance.DOOR_WIDTH)
	for door: Array in [[Entrance.HALLWAY_WEST, Entrance.MEN_DOOR, -1.0], [Entrance.HALLWAY_WEST, Entrance.STORE_DOOR, -1.0], [Entrance.HALLWAY_EAST, Entrance.WOMEN_DOOR, 1.0],
			[Entrance.HALLWAY_EAST, Entrance.TOILET_DOOR, 1.0], [Entrance.HALLWAY_EAST, Entrance.LARDER_DOOR, 1.0]]:
		query.shape = sweep
		query.transform.origin = Vector3(door[0] + door[2] * (0.12 + Entrance.DOOR_WIDTH / 2), 1.1, door[1])
		check(space.intersect_shape(query, 1).is_empty(), "Tür bei %.1f / %.1f schwingt gegen etwas" % [door[0], door[1]])
	# Stehplätze: vor dem eigenen Spind, Zwischenfall im Vorrat, WC bis zur letzten Kabine
	var person := CapsuleShape3D.new()
	person.radius = 0.32
	person.height = 1.7
	query.shape = person
	for spot: Vector3 in [Entrance.MEN_LOCKER + Vector3.FORWARD * 0.35, Entrance.WOMEN_LOCKER + Vector3.BACK * 0.35, Vector3(39.6, 0, 5.4), Vector3(29.5, 0, 3.4), Vector3(41.2, 0, 2.2), Vector3(37.2, 0, 2.0)]:
		query.transform.origin = spot + Vector3.UP * 1.0
		check(space.intersect_shape(query, 1).is_empty(), "Kein Platz zum Stehen bei %s" % spot)
	game.queue_free()


func test_room_details_are_hidden_behind_closed_doors() -> void:
	var game := _open()
	# Beim Laden steht das Dach kurz offen.
	await physics_frames(60)
	var details := game.entrance.inside().get_node("RoomDetails") as RoomDetails
	var camera := Camera3D.new()
	game.add_child(camera)
	camera.make_current()
	camera.global_position = Vector3(Entrance.HALLWAY, 1.6, 6.0)
	details._process(0.0)
	for room: Node3D in details.get_children():
		check(not room.visible, "%s wird hinter der geschlossenen Tür gezeichnet" % room.name)
	camera.global_position = Entrance.MEN_LOCKER + Vector3.UP * 1.6
	details._process(0.0)
	check((details.get_node("Men") as Node3D).visible and not (details.get_node("Women") as Node3D).visible, "Im Raum sieht man die falsche Einrichtung")
	camera.global_position = Vector3(Entrance.HALLWAY, 1.6, Entrance.STORE_DOOR)
	# Türen fallen zu, sobald niemand mehr davor steht.
	game.player.global_position = Vector3(Entrance.HALLWAY, 0.02, Entrance.STORE_DOOR)
	for door in game.entrance.doors():
		if absf(door.position.z - Entrance.STORE_DOOR) < 0.1 and door.position.x < Entrance.HALLWAY:
			door.open(camera.global_position)
	await physics_frames(20)
	details._process(0.0)
	check((details.get_node("Store") as Node3D).visible, "Durch die offene Tür ist der Lagerraum leer")
	game.queue_free()


func _open() -> Game:
	var game: Game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	game._saved = {}
	(game.get_node("Player") as Player).capture_mouse = false
	add_child(game)
	game.day.arrive()
	return game
