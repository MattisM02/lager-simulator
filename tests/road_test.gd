extends TestCase
## Autos auf dem Parkplatz und auf der Straße vor dem Lager.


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


## Trecker, Zug, Ballon und Gleis sind je ein Netz mit bezahlbarer Dreieckszahl, der Trecker so lang wie angegeben.
## Zu liegt der Baum quer über der Fahrbahn, offen ragt er nach oben, und es blinkt nur ein Licht zur Zeit.
## Der Blick nach hinten wird nur jedes REAR_EVERY-te Bild erneuert und zeigt den Innenraum nicht.
