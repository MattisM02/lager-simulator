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
	check(absf(hull.size.x - BtModel.WIDTH) < 0.08 and hull.position.z > BtModel.FRONT - 0.1, "Rumpf passt nicht: %s" % hull)
	check(hull.end.y > BtModel.RIM + 0.4 and hull.end.y < BtModel.EYE.y + 0.1, "Lehne %.2f m hoch" % hull.end.y)
	var tip := (fork.get_node("Forks") as MeshInstance3D).get_aabb().end.z
	check(absf(tip - BtModel.FORK_TIP) < 0.02 and BtModel.FORK_TIP > BtModel.LOADS[-1] + 0.6, "Gabelspitze bei %.2f" % tip)
	for part: String in ["knob", "drive", "rollers", "lens", "tail_lens"]:
		check(parts.has(part), "Es fehlt: %s" % part)
	# Vom Sitz sind die Gabelspitze und wenigstens die äußere Hälfte der Zinken frei zu sehen.
	check(not body.has_node("Shield"), "Zur Gabel hin steht keine Scheibe")
	var from := BtModel.EYE
	var seen := Vector3(0, 0.095, lerpf(BtModel.BACK, BtModel.FORK_TIP, 0.5))
	var mesh := (body.get_node("Hull") as MeshInstance3D).mesh
	var above := -INF
	for i in mesh.get_surface_count():
		for point: Vector3 in mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
			if point.z <= BtModel.WALL + 0.02 or point.z >= seen.z:
				continue
			# Der Blickkeil geht vom Auge zu den Außenkanten beider Zinken.
			var along := (point.z - from.z) / (seen.z - from.z)
			if point.x > lerpf(from.x, -0.27, along) and point.x < lerpf(from.x, 0.27, along):
				above = maxf(above, point.y - from.lerp(seen, along).y)
	check(above < 0.0, "%.2f m zu hoch vor der Gabel" % above)
	# Hände, Füße und Hüfte liegen im Rumpf, und Arme und Beine reichen hin.
	for at: Vector3 in BtModel.HANDS + BtModel.FEET + [BtModel.HIP]:
		check(absf(at.x) < BtModel.HALF and at.z > BtModel.FRONT and at.z < BtModel.WALL, "Außerhalb: %s" % at)
	# Stufen: von unten bis zum Boden der Kabine, keine höher als ein halber Meter.
	var below := 0.0
	for step in BtModel.STEPS + [Vector3(0, BtModel.FLOOR, 0)]:
		check(step.y > below and step.y - below < 0.5, "Stufe von %.2f auf %.2f" % [below, step.y])
		below = step.y
	body.queue_free()
	fork.queue_free()


func _frames_of(count: int) -> void:
	for i in count:
		await get_tree().process_frame
