extends TestCase
## Modell des großen BT: Maße, freie Sicht zur Gabel, bewegliche Teile.


func test_bt_model_fits_its_anchors() -> void:
	await _frames_of(1)
	var body := Node3D.new()
	var fork := Node3D.new()
	add_child(body)
	add_child(fork)
	var parts := BtModel.build(body, fork)
	var hull := (body.get_node("Hull") as MeshInstance3D).get_aabb()
	check(hull.size.x < 0.95 and hull.position.z > -1.25, "Rumpf zu groß: %s" % hull)
	check(hull.end.y > 1.8 and hull.end.y < 2.0, "Lehne %.2f m hoch" % hull.end.y)
	var tip := (fork.get_node("Forks") as MeshInstance3D).get_aabb().end.z
	check(absf(tip - BtModel.FORK_TIP) < 0.02 and BtModel.FORK_TIP > BtModel.LOADS[-1] + 0.6, "Gabelspitze bei %.2f" % tip)
	for part: String in ["knob", "drive", "rollers", "lens", "tail_lens"]:
		check(parts.has(part), "Es fehlt: %s" % part)
	# Zwischen Kopf und Gabel steht über der Haube nur die klare Scheibe.
	var mesh := (body.get_node("Hull") as MeshInstance3D).mesh
	var highest := 0.0
	for i in mesh.get_surface_count():
		for point: Vector3 in mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
			if point.z > BtModel.WALL + 0.02:
				highest = maxf(highest, point.y)
	check(highest < 1.46, "%.2f m hoch vor der Gabel" % highest)
	# Hände, Füße und Hüfte liegen im Rumpf, und Arme und Beine reichen hin.
	for at: Vector3 in BtModel.HANDS + BtModel.FEET + [BtModel.HIP]:
		check(absf(at.x) < BtModel.HALF and at.z > BtModel.FRONT and at.z < BtModel.WALL, "Außerhalb: %s" % at)
	body.queue_free()
	fork.queue_free()


func _frames_of(count: int) -> void:
	for i in count:
		await get_tree().process_frame
