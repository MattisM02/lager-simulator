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
	spots.append_array([Vector3(41.0, 0, 49.4), Vector3(41.0, 0, 51.2), Vector3(28.5, 0, 20.2), Vector3(27.6, 0, 32.35), Vector3(25.1, 0, 32.4), Vector3(28.5, 0, 53.1), Vector3(14.8, Entrance.PARKING_Y, Entrance.CAR_SPOT.z)])
	for x: float in Entrance.TABLES_X:
		for z: float in Entrance.TABLES_Z:
			spots.append(Vector3(x + 1.5, 0, z - 1.05))
	for z in range(ceili(Entrance.NORTH + 2.0), floori(Entrance.SOUTH - 1.0)):
		spots.append(Vector3(Entrance.HALLWAY, 0, z))
	for spot in spots:
		query.transform.origin = spot + Vector3.UP * 1.0
		check(space.intersect_shape(query, 1).is_empty(), "Kein Platz zum Stehen bei %s" % spot)
	game.queue_free()


## Jeder Weg des Wegweisers kommt an allen Möbeln vorbei: Eine Figur läuft ihn ab, streift und rutscht wie der Spieler.
func test_every_way_leads_past_the_furniture() -> void:
	var game := _open()
	await physics_frames(20)
	var walker := CharacterBody3D.new()
	walker.collision_layer = 0
	walker.collision_mask = Layers.WORLD
	var shape := CollisionShape3D.new()
	var person := CapsuleShape3D.new()
	person.radius = 0.3
	person.height = 1.7
	shape.shape = person
	shape.position.y = 0.86
	walker.add_child(shape)
	game.add_child(walker)
	walker.add_collision_exception_with(game.player)
	for door in game.entrance.doors():
		walker.add_collision_exception_with(door.find_children("*", "CollisionObject3D", true, false)[0])
	var goals: Array[Vector3] = [Entrance.CLOCK, Entrance.CAR_SPOT, Entrance.PINBOARD, Entrance.HALL_SPOT, Entrance.MEN_LOCKER + Vector3.FORWARD * 0.35,
			Entrance.WOMEN_LOCKER + Vector3.BACK * 0.35, Office.LANDING, Office.DESK, Office.BOARD, Office.RADIO]
	var starts: Array[Vector3] = goals.duplicate()
	starts.append_array(Entrance.CREW_START)
	starts.append_array([Entrance.CREW_WAY[0], Vector3(34.4, 0, 52.45)])
	# Man kann von überall im Flur loslaufen, auch dicht an der Wand.
	for z in range(ceili(Entrance.NORTH + 1.0), floori(Entrance.SOUTH - 1.0), 4):
		for side: float in [-1.2, 0.0, 1.2]:
			starts.append(Vector3(Entrance.HALLWAY + side, Entrance.FLOOR, z))
	var walked := 0
	var stuck := {}
	for start: Vector3 in starts:
		for goal in goals:
			walker.global_position = start + Vector3.UP * 0.02
			if walker.test_move(walker.global_transform, Vector3.ZERO):
				break
			var at := walker.global_position
			var before := Vector3.INF
			for i in 600:
				at = walker.global_position
				if Vector2(at.x - goal.x, at.z - goal.z).length() < 0.7:
					break
				if i % 40 == 0:
					if at.distance_to(before) < 0.5:
						break
					before = at
				var next := Entrance.route(at, goal)
				_step(walker, Vector3(next.x - at.x, 0, next.z - at.z).normalized() * 0.2)
			if Vector2(at.x - goal.x, at.z - goal.z).length() < 0.7 and absf(at.y - goal.y) < 0.5:
				walked += 1
			else:
				stuck[Vector3i(at * 2.0)] = "Von %s nach %s bleibt man bei %s hängen" % [start, goal, at]
	for text: String in stuck.values():
		check(false, text)
	check(walked > 200, "Nur %d Wege geschafft" % walked)
	# Das Personal geht aus der Kantine einen festen Weg.
	for i in Entrance.CREW_WAY.size() - 1:
		for step in 20:
			var at := Entrance.CREW_WAY[i].lerp(Entrance.CREW_WAY[i + 1], step / 20.0)
			check(not walker.test_move(Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.02), Vector3.ZERO), "Der Weg des Personals stößt bei %s an" % at)
	# Sonst sucht es sich seinen Weg selbst und muss dabei von überall ins Lager und zu den Pausentischen finden.
	for start: Vector3 in Entrance.CREW_START:
		for goal: Vector3 in [Entrance.HALL_SPOT, Entrance.CREW_WAY[0], Entrance.PINBOARD]:
			var path := game.crew.way(start, goal)
			check(path.size() > 0 and Vector2(path[-1].x - goal.x, path[-1].z - goal.z).length() < 0.6, "Das Personal findet von %s nicht nach %s" % [start, goal])
	# Ein Stapler passt mittig durch das Tor der Werkstatt bis vor die Arbeitsfläche.
	var truck := BoxShape3D.new()
	truck.size = Vector3(1.6, 1.8, 2.6)
	shape.shape = truck
	var depth := Areas.WORKSHOP.position.y + Areas.WORKSHOP.size.y - Workshop.FREE.end.y
	for z: float in [Areas.WORKSHOP.position.y - 1.5, Areas.WORKSHOP.position.y + 1.0, Areas.WORKSHOP.position.y + 2.5, depth - 1.3]:
		check(not walker.test_move(Transform3D(Basis.IDENTITY, Vector3(Areas.WORKSHOP_GATE.x, 0.15, z)), Vector3.ZERO), "Kein Platz für den Stapler bei z %.1f" % z)
	game.queue_free()


## Ein Schritt mit Stufen und Rutschen entlang der Hindernisse.
func _step(walker: CharacterBody3D, way: Vector3) -> void:
	walker.move_and_collide(Vector3.UP * 0.3)
	for i in 3:
		var hit := walker.move_and_collide(way)
		if not hit:
			break
		var against := Vector3(hit.get_normal().x, 0, hit.get_normal().z)
		if against.length() < 0.1:
			break
		way = hit.get_remainder().slide(against.normalized())
	walker.move_and_collide(Vector3.DOWN * 0.6)


## Mehr Leute als Stühle: Der Rest bleibt stehen, und niemand teilt sich einen Platz mit einem Sitzenden.
func test_who_finds_no_chair_stands() -> void:
	var game := _open()
	await physics_frames(5)
	var crew := game.crew
	var seats := Entrance.CANTEEN_TABLES.size() * 4
	var spots: Array[Vector3] = []
	for i in seats:
		spots.append(crew.canteen_spot(i))
		for k in i:
			check(spots[i].distance_to(spots[k]) > 0.5, "Stuhl %d und %d haben denselben Platz daneben" % [k, i])
	for i in range(seats, seats + 8):
		var at := crew.canteen_spot(i)
		for k in spots.size():
			check(at.distance_to(spots[k]) > 0.5, "Nummer %d steht im Platz von Nummer %d" % [i, k])
		spots.append(at)
	game.queue_free()


## Ist mitten im Essen Feierabend oder ruft am Morgen die Besprechung, stehen alle auf und die Tabletts sind weg.
func test_lunch_can_end_at_any_moment() -> void:
	var game := _open()
	await physics_frames(5)
	var staff := await _seat_all(game)
	# Wer zum Nachbarn schaut, schaut auch dorthin. Die gedrehten Knochen gibt es nur, solange das Skelett rechnet.
	var heads := {}
	for member in staff:
		var helmet := member._avatar.helmet()
		check(helmet == null or not helmet.visible, "%s isst mit Helm" % member.nickname)
		check(member._avatar._body_look.get_shader_parameter("bare_hands") == true, "%s isst mit Handschuhen" % member.nickname)
	for i in 4:
		staff[i]._tray._time = LunchTray.LOOK.x + 0.8
		var skeleton: Skeleton3D = staff[i].find_children("*", "Skeleton3D", true, false)[0]
		var bone := skeleton.find_bone(WorkerRig.HEAD)
		skeleton.skeleton_updated.connect(func() -> void:
			heads[i] = skeleton.global_basis * skeleton.get_bone_global_pose(bone).basis * skeleton.get_bone_global_rest(bone).basis.inverse() * Vector3.BACK)
	await physics_frames(50)
	for i in 4:
		var to := staff[i ^ 1].position - staff[i].position
		check(heads[i].dot(to) > 0.2, "%s schaut vom Nachbarn weg: %s statt %s" % [staff[i].nickname, heads[i], to])
	game.day.phase = Day.Phase.EVENING
	await physics_frames(60 * 3)
	for member in staff:
		check(member.is_seated(), "%s steht am Feierabend ohne Grund auf" % member.nickname)
	# Einer ist gerade erst aufgestanden, als es losgeht.
	for i in staff.size():
		staff[i].gather(Entrance.CREW_WAY[1] + Vector3(0, 0, -1.5 + i * 0.6), Entrance.CREW_WAY[0], 0.0)
	await physics_frames(20)
	staff[0].rest(staff[0]._stood.origin)
	await physics_frames(60 * 4)
	for member in staff:
		check(not member.is_seated(), "%s sitzt noch" % member.nickname)
		check(member._tray == null, "%s hat das Tablett noch" % member.nickname)
		check(member._avatar.helmet() == null or member._avatar.helmet().visible, "%s hat den Helm vergessen" % member.nickname)
		check(member._avatar._body_look.get_shader_parameter("bare_hands") == false, "%s hat die Handschuhe vergessen" % member.nickname)
	game.queue_free()


func _seat_all(game: Game) -> Array[CrewMember]:
	game.progress.owned[&"personal"] = 7
	game.orders.clear()
	game._order_timer = INF
	game.day.running = true
	game.day.phase = Day.Phase.WORK
	game.day.minutes = Balance.DAY_LUNCH.x + 1
	for i in 600:
		await physics_frames(1)
		if game.crew._lunch:
			break
	check(game.crew._lunch, "Es wird nicht Mittag")
	var staff := game.crew.members()
	check(staff.size() >= 6, "Nur %d Leute" % staff.size())
	for member in staff:
		member.arrive_now()
	await physics_frames(60 * 4)
	var seated := staff.filter(func(member: CrewMember) -> bool: return member._seated == 1.0 and member._tray and member._tray.visible)
	check(seated.size() == staff.size(), "%d von %d sitzen beim Essen" % [seated.size(), staff.size()])
	return staff


## Mittags sitzt das Personal auf den Stühlen, danach stehen alle auf und finden wieder hinaus.
func test_staff_sits_down_for_lunch() -> void:
	var game := _open()
	await physics_frames(5)
	var staff := await _seat_all(game)
	for i in staff.size():
		for k in i:
			check(staff[i].position.distance_to(staff[k].position) > 0.5, "%s und %s sitzen ineinander" % [staff[i].nickname, staff[k].nickname])
	game.day.minutes = Balance.DAY_LUNCH.y + 1
	for i in 40:
		await physics_frames(60)
		if staff.all(func(member: CrewMember) -> bool: return not Entrance.covers(member.position)):
			break
	for member in staff:
		check(not member.is_seated(), "%s bleibt sitzen" % member.nickname)
		check(not Entrance.covers(member.position), "%s kommt nicht zurück ins Lager, steht bei %s" % [member.nickname, member.position])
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


## Alles Gedruckte gibt es in beiden Sprachen, umgeschaltet wird ohne Neustart.
func test_prints_speak_both_languages() -> void:
	var before := TranslationServer.get_locale()
	for language: String in DecoPrint.PRINTS:
		TranslationServer.set_locale(language)
		for part: Array in [[DecoPrint.material(), DecoPrint.PRINTS, DecoPrint.speak], [StaffPrint.material(), StaffPrint.PRINTS, StaffPrint.speak],
				[StaffPrint.lit(), StaffPrint.PRINTS, StaffPrint.speak], [RoomPrint.material(), RoomPrint.PRINTS, RoomPrint.speak]]:
			part[2].call()
			var look: StandardMaterial3D = part[0]
			check(look.albedo_texture.resource_path == part[1][language], "Falsches Bild für %s: %s" % [language, look.albedo_texture.resource_path])
		check(StaffPrint.lit().emission_texture == StaffPrint.material().albedo_texture, "Bildschirme leuchten in der falschen Sprache")
	TranslationServer.set_locale(before)
	for speak: Callable in [DecoPrint.speak, StaffPrint.speak, RoomPrint.speak]:
		speak.call()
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
