extends TestCase
## Autos, Armaturenbrett und Straßenbaukasten für die Heimfahrt.


func test_road_cars_are_one_piece() -> void:
	for sort: StringName in CarModel.KINDS:
		var mesh := CarModel.body(sort)
		check(mesh.get_surface_count() == 1, "%s: %d Zeichenaufrufe" % [sort, mesh.get_surface_count()])
		check(mesh == CarModel.make(sort).mesh, "%s baut sein Netz jedes Mal neu" % sort)
		var count := mesh.surface_get_array_index_len(0) / 3
		check(count < 13000, "%s hat %d Dreiecke" % [sort, count])
		var least: int = Geo.lods_of(mesh)[0].values().map(func(part: PackedInt32Array) -> int: return part.size() / 3).min()
		check(least < 400, "%s hat fern noch %d Dreiecke" % [sort, least])
		var box := mesh.get_aabb()
		check(absf(box.position.y) < 0.03, "%s steht %.2f m neben dem Boden" % [sort, box.position.y])
		check(absf(box.size.z - CarModel.length_of(sort)) < 0.12, "%s ist %.2f statt %.2f m lang" % [sort, box.size.z, CarModel.length_of(sort)])
		var arrays := mesh.surface_get_arrays(0)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		for i in points.size():
			if absf(normals[i].length() - 1.0) > 0.02:
				check(false, "%s: kaputte Normale %s bei %s" % [sort, normals[i], points[i]])
				break


func test_road_car_lights_and_wheels() -> void:
	var car := CarModel.make(&"kombi")
	add_child(car)
	car.braking = true
	car.lights = true
	check(car.get_instance_shader_parameter("brake") == 1.0 and car.get_instance_shader_parameter("lights") == 1.0, "Leuchten bleiben aus")
	car.roll(2.5)
	check(is_equal_approx(car.get_instance_shader_parameter("roll"), 2.5), "Räder stehen")
	car.blinker = -1
	var seen := {}
	for i in 70:
		await get_tree().create_timer(0.02).timeout
		var blink: Vector2 = car.get_instance_shader_parameter("blink")
		seen[blink] = true
		check(blink.y == 0.0, "Rechts blinkt mit")
	check(seen.size() == 2, "Blinker taktet nicht: %s" % [seen.keys()])
	car.blinker = 0
	check(car.get_instance_shader_parameter("blink") == Vector2.ZERO, "Blinker bleibt an")
	car.queue_free()


func test_road_cockpit_hands_stay_on_the_wheel() -> void:
	var cockpit := Cockpit.new()
	add_child(cockpit)
	cockpit.speed = 20.0
	cockpit.steer = 2.4
	await get_tree().process_frame
	for hand in cockpit._seat.hands:
		var away := hand.global_position.distance_to(cockpit._wheel.global_position)
		check(absf(away - Cockpit.WHEEL) < 0.03, "Hand %.2f m von der Nabe" % away)
	check(absf(cockpit._hold.rotation.z) <= Cockpit.REACH, "Arme überkreuzen sich")
	check(cockpit._gauges.get_instance_shader_parameter("pace") > 0.3, "Tempoanzeige steht")
	cockpit.free()


func test_road_kit_pieces_are_shared() -> void:
	var spot := func(place: float, side: float) -> Transform3D: return Transform3D(Basis.IDENTITY, Vector3(side, 0, -place))
	var road := RoadKit.surface(spot, 0.0, 40.0)
	check(road.mesh.get_surface_count() == 1 and is_equal_approx(road.mesh.get_aabb().size.z, 40.0), "Straße: %s" % road.mesh.get_aabb())
	road.free()
	for number in 8:
		for make: Callable in [RoadKit.house, RoadKit.hall_block]:
			var a: MeshInstance3D = make.call(number, 1.0)
			var b: MeshInstance3D = make.call(number, 0.0)
			check(a.mesh == b.mesh and a.get_instance_shader_parameter("wall") == b.get_instance_shader_parameter("wall"), "Haus %d sieht jedes Mal anders aus" % number)
			check(a.mesh.get_surface_count() == 1, "Haus %d braucht %d Zeichenaufrufe" % [number, a.mesh.get_surface_count()])
			check(b.get_instance_shader_parameter("lit") == 0.0, "Am Tag brennt Licht")
			a.free()
			b.free()
	var light := RoadKit.traffic_light()
	for state in [0, 1, 2, 3, -1]:
		RoadKit.show_light(light, state)
		var on := range(3).filter(func(i: int) -> bool: return (light.get_node("Light%d" % i) as Node3D).visible)
		check(on == ([0, 1] if state == 3 else [] if state < 0 else [state]), "Ampel zeigt bei %d %s" % [state, on])
	light.free()
	for kind: StringName in [&"tempo", &"stop", &"vorfahrt", &"vorfahrt_achten", &"baustelle", &"ampel", &"bahn", &"zebra", &"ort", &"ort_ende", &"wegweiser"]:
		var sign := RoadKit.sign(kind, "30")
		check(sign.mesh.get_aabb().position.y > -0.05 and sign.mesh.get_aabb().size.y > 2.0, "Schild %s: %s" % [kind, sign.mesh.get_aabb()])
		sign.free()
