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
