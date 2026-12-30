extends TestCase
## Palettenwerkstatt: Vor der Bank bleibt Platz, nichts steht ineinander, und sie kostet wenig.


func test_workshop_keeps_the_bench_reachable_and_stays_cheap() -> void:
	for room: Vector2 in [Vector2(7.5, 9.0), Vector2(8.6, 5.0), Vector2(11.0, 6.0), Vector2(14.0, 9.0)]:
		var wide := room.x
		var shop := Workshop.new(room.x, room.y)
		add_child(shop)
		var shapes := shop.find_children("*", "CollisionShape3D", true, false)
		if shapes.is_empty():
			shapes = shop._body.get_children()
		check(shapes.size() >= 7, "Kaum etwas aufgestellt")
		var areas: Array[Rect2] = []
		for shape: CollisionShape3D in shapes:
			var size: Vector3 = (shape.shape as BoxShape3D).size
			var area := Rect2(shape.position.x - size.x / 2, shape.position.z - size.z / 2, size.x, size.z)
			check(not area.intersects(Workshop.FREE), "Bei %.1f m Breite steht etwas vor der Bank: %s" % [wide, area])
			check(area.position.x > -wide / 2 - 0.05 and area.end.x < wide / 2 + 0.05, "Steckt in der Wand: %s" % area)
			for other in areas:
				check(not other.grow(-0.02).intersects(area), "Bei %.1f m Breite stehen zwei Dinge ineinander: %s und %s" % [wide, other, area])
			areas.append(area)
		var mesh := (shop.get_node("WorkshopMesh") as MeshInstance3D).mesh
		check(mesh.get_surface_count() <= 14, "%d Flächen" % mesh.get_surface_count())
		shop.queue_free()
