extends TestCase
## Einrichtung der Räume am Eingang und des Chefbüros: Türen schwingen frei, Wege bleiben offen, Verborgenes kostet nichts.


func test_room_details_leave_doors_and_ways_free() -> void:
	var game := _open()
	await physics_frames(20)
	var space := game.get_world_3d().direct_space_state
	var query := PhysicsShapeQueryParameters3D.new()
	query.collision_mask = Layers.WORLD
	query.exclude = [game.player.get_rid()]
	# Türen schwingen in beide Räume: vor und hinter der Öffnung bleibt ein Quadrat von Türbreite frei.
	var sweep := BoxShape3D.new()
	sweep.size = Vector3(Entrance.DOOR_WIDTH, 1.6, Entrance.DOOR_WIDTH)
	query.shape = sweep
	var doors := game.entrance.doors()
	check(doors.size() >= 9, "Türen fehlen: %d" % doors.size())
	query.exclude += doors.map(func(door: SwingDoor) -> RID: return (door.find_children("*", "CollisionObject3D", true, false)[0] as CollisionObject3D).get_rid())
	for door in doors:
		# Der Bürotrakt ist abgeschlossen, dahinter kommt niemand.
		if door.locked:
			continue
		sweep.size.x = door.width - 0.02
		sweep.size.z = door.width
		for side: float in [-1.0, 1.0]:
			query.transform = door.global_transform.translated_local(Vector3(0, 1.1, side * (0.14 + door.width / 2)))
			for hit in space.intersect_shape(query, 4):
				check(false, "Tür bei %s schwingt gegen etwas bei %s" % [door.global_position, (hit.collider as Node3D).global_position])
	# Stehplätze: vor dem eigenen Spind, Zwischenfall im Vorrat, WC bis zur letzten Kabine
	var person := CapsuleShape3D.new()
	person.radius = 0.32
	person.height = 1.7
	query.shape = person
	query.transform = Transform3D.IDENTITY
	var spots: Array[Vector3] = [Entrance.MEN_LOCKER + Vector3.FORWARD * 0.35, Entrance.WOMEN_LOCKER + Vector3.BACK * 0.35, Vector3(38.0, 0, 40.4),
			Vector3(30.6, 0, Entrance.LARDER_DOOR), Vector3(40.5, 0, Entrance.TOILET_DOOR - 0.6), Vector3(Entrance.SERVING.x + 1.0, 0, Entrance.COUNTER - 1.0),
			Vector3(21.9, 0, 44.0), Vector3(21.9, 0, 48.0), Vector3(Entrance.LANDING.get_center().x, 0, Entrance.FRONT_DOOR),
			Office.FOOT, Office.LANDING, Office.DESK, Office.BOARD, Office.RADIO, Office.TROPHIES + Vector3.FORWARD * 0.8]
	# Vor beiden Längsseiten des Tischkickers, vor Wertfächern und Postfächern, neben den Fahrrädern
	spots.append_array([Vector3(41.0, 0, 50.4), Vector3(41.0, 0, 52.2), Vector3(28.5, 0, 20.2), Vector3(27.6, 0, 32.35), Vector3(25.1, 0, 32.4), Vector3(28.5, 0, 53.1), Vector3(14.8, Entrance.PARKING_Y, Entrance.CAR_SPOT.z)])
	for x: float in Entrance.TABLES_X:
		for z: float in Entrance.TABLES_Z:
			spots.append(Vector3(x + 1.5, 0, z - 1.05))
	for z in range(ceili(Entrance.NORTH + 2.0), floori(Entrance.SOUTH - 1.0)):
		spots.append(Vector3(Entrance.HALLWAY, 0, z))
	for spot in spots:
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
	camera.global_position = Vector3(Entrance.HALLWAY, 1.6, 28.6)
	details._process(0.0)
	for title: String in ["Men", "Women", "Toilet", "Larder", "Store"]:
		check(not (details.get_node(title) as Node3D).visible, "%s wird hinter der geschlossenen Tür gezeichnet" % title)
	check((details.get_node("Corridor") as Node3D).visible, "Im Flur fehlt seine Einrichtung")
	camera.global_position = Entrance.MEN_LOCKER + Vector3.UP * 1.6
	details._process(0.0)
	check((details.get_node("Men") as Node3D).visible and not (details.get_node("Women") as Node3D).visible, "Im Raum sieht man die falsche Einrichtung")
	camera.global_position = Vector3(Entrance.HALLWAY, 1.6, Entrance.STORE_DOOR)
	# Türen fallen zu, sobald niemand mehr davor steht.
	game.player.global_position = Vector3(Entrance.WEST + 0.8, 0.02, Entrance.STORE_DOOR)
	for door in game.entrance.doors():
		if absf(door.position.z - Entrance.STORE_DOOR) < 0.1 and door.position.x < Entrance.HALLWAY - 1.0:
			door.open(camera.global_position)
	await physics_frames(20)
	details._process(0.0)
	check((details.get_node("Store") as Node3D).visible, "Durch die offene Tür ist der Lagerraum leer")
	game.queue_free()


## Zettel und Listen gibt es in beiden Sprachen, umgeschaltet wird ohne Neustart.
func test_deco_prints_speak_both_languages() -> void:
	var before := TranslationServer.get_locale()
	for language: String in DecoPrint.PRINTS:
		TranslationServer.set_locale(language)
		DecoPrint.speak()
		check(DecoPrint.material().albedo_texture.resource_path == DecoPrint.PRINTS[language], "Falsches Bild für %s" % language)
	TranslationServer.set_locale(before)
	DecoPrint.speak()
	for item: String in DecoPrint.ITEMS:
		var area: Rect2 = DecoPrint.ITEMS[item]
		check(Rect2(0, 0, 1024, 1024).encloses(area), "%s liegt neben dem Bild" % item)
		for other: String in DecoPrint.ITEMS:
			check(other == item or not area.intersects(DecoPrint.ITEMS[other]), "%s überdeckt %s" % [item, other])


func _open() -> Game:
	var game: Game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	game._saved = {}
	(game.get_node("Player") as Player).capture_mouse = false
	add_child(game)
	game.day.arrive()
	return game
