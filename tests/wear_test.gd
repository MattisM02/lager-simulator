extends TestCase
## Gebrauchsspuren: einstellbar, fest am Ort und ohne Einfluss aufs Spiel.

var _wear := Wear.wear
var _litter := Wear.litter


func clean_up() -> void:
	Wear.wear = _wear
	Wear.litter = _litter
	RackWear._key = []
	super.clean_up()


func _rack(at: Vector3) -> Array:
	var rack := Rack.new()
	rack.position = at
	add_child(rack)
	var visual := rack.get_children().filter(func(node: Node) -> bool: return node is MeshInstance3D)[0] as MeshInstance3D
	var result := [visual.mesh, visual.rotation.y]
	rack.free()
	return result


func test_racks_share_few_dented_meshes_by_place() -> void:
	var seen := {}
	for i in 40:
		var at := Vector3(-20.0 + i, 0, i % 7)
		var look := _rack(at)
		seen[look[0]] = true
		check(look == _rack(at), "Regal bei %s sieht beim zweiten Mal anders aus" % at)
	check(seen.size() == RackWear.DENTS.size(), "%d Netze für alle Regale" % seen.size())


func test_dents_bend_the_mesh_and_vanish_when_new() -> void:
	var bounds := func() -> float:
		RackWear._key = []
		return RackWear._all()[2].get_aabb().size.x
	Wear.wear = 0.0
	var straight: float = bounds.call()
	check(is_equal_approx(straight, Rack.model().get_aabb().size.x), "neues Regal ist verbeult")
	Wear.wear = 1.0
	var points: PackedVector3Array = Geo.parts(RackWear._all()[2])[0][Mesh.ARRAY_VERTEX]
	var fresh: PackedVector3Array = Geo.parts(Rack.model())[0][Mesh.ARRAY_VERTEX]
	check(points.size() > fresh.size(), "Delle ohne zusätzliche Punkte")


func _look(rack: Rack) -> int:
	return RackWear._all().find(rack._visual.mesh)


func test_bought_racks_start_new_and_age_with_use() -> void:
	var rack := Rack.new()
	rack.position = Vector3(7, 0, 3)
	rack.use = 0
	add_child(rack)
	var fresh := RackWear.DENTS.size()
	check(_look(rack) == fresh, "gekauftes Regal ist nicht neu")
	rack.strain(RackWear.STORE)
	check(_look(rack) == fresh, "eine Palette verbeult das Regal")
	var seen := []
	for i in RackWear.STAGES[-1]:
		rack.strain(RackWear.STORE)
		if seen.is_empty() or seen[-1] != _look(rack):
			seen.append(_look(rack))
	check(seen == [fresh, 0, 1, 2], "Alter läuft über %s" % [seen])
	check(rack.use < RackWear.USED, "gekauftes Regal gilt als Startausstattung")
	rack.free()


func test_rack_age_survives_saving() -> void:
	var game: Game = add_scene("res://scenes/main.tscn")
	await physics_frames(3)
	check(get_tree().get_nodes_in_group("racks").all(func(rack: Rack) -> bool: return rack.use == RackWear.USED), "Startausstattung ist nicht gebraucht")
	var planner: Planner = game.get_node("Planner")
	var spot := Vector3(16, 0, 0)
	game.money = 100000
	(game.get_node("Player") as Player).rig.toggle_plan()
	await physics_frames(5)
	check(planner.place(&"regal", spot, 0.0), "Kauf klappt nicht")
	var bought: Rack = planner.rack_at(spot)
	check(bought.use == 0, "gekauftes Regal ist schon benutzt")
	bought.strain(50)
	# Abgerissen und zurückgeholt bleibt es dasselbe Regal.
	await physics_frames(2)
	planner.demolish(spot)
	await physics_frames(3)
	check(planner.undo() and planner.rack_at(spot).use == 50, "Regal kommt neu zurück")
	var data: Dictionary = bytes_to_var(var_to_bytes(game.to_save()))
	var ages := func() -> Array: return get_tree().get_nodes_in_group("racks").map(func(rack: Rack) -> int: return rack.use)
	var before: Array = ages.call()
	game.free()
	for old in [false, true]:
		if old:
			for entry: Array in data.racks:
				entry.resize(2)
		var other: Game = load("res://scenes/main.tscn").instantiate()
		other._saved = data.duplicate(true)
		other._saved.time = Time.get_unix_time_from_system()
		add_child(other)
		await physics_frames(3)
		var after: Array = ages.call()
		check(after.size() == before.size() and (after.all(func(use: int) -> bool: return use == RackWear.USED) if old else after == before), "Alter der Regale nach dem Laden: %s" % [after])
		other.free()


func _spots(litter: Litter) -> Dictionary:
	var result := {}
	for kind: String in litter.places:
		for place: Transform3D in litter.places[kind]:
			result[place.origin.snappedf(0.01)] = kind
	litter.free()
	return result


func test_litter_keeps_its_place_when_the_hall_grows() -> void:
	var busy: Array[Rect2] = [Hall.INBOUND_AREA]
	var small := _spots(Litter.new(Rect2(-24, -18, 48, 30), busy))
	var large := _spots(Litter.new(Rect2(-24, -18, 48, 40), busy))
	check(small.size() > 40 and small.size() < 600, "%d Kleinteile" % small.size())
	check(small.keys().all(func(spot: Vector3) -> bool: return large.get(spot) == small[spot]), "Kleinteile wandern beim Ausbau")
	Wear.litter = 0.0
	check(_spots(Litter.new(Rect2(-24, -18, 48, 30), busy)).is_empty(), "Kleinteile trotz 0")


func test_litter_has_no_collision() -> void:
	var litter := Litter.new(Rect2(-24, -18, 48, 30), [])
	check(litter.find_children("*", "CollisionObject3D", true, false).is_empty(), "Kleinteile stehen im Weg")
	litter.free()
