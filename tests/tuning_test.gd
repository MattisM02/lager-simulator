extends TestCase
## Ausbau-Teile sitzen an jedem Gerät an: jede Stufe, Kopf gerade und eingeschlagen, Gabel unten und oben.

## So weit darf ein Teil höchstens vom Gerät abstehen, seine eigene Dicke kommt dazu (m).
const NEAR := 0.02
## Abstand der Prüfpunkte auf den Kanten (m)
const STEP := 0.06
const SLICE := 0.05

## Teile, die in dieser Haltung schon als anliegend bekannt sind; die Stufen bauen aufeinander auf.
var _fine := {}


func test_upgrade_parts_touch_the_jacks() -> void:
	await _check_vehicles([HandJack, PalletJack, TwinJack])


func test_upgrade_parts_touch_the_other_vehicles() -> void:
	await _check_vehicles([LongJack, Forklift, Bicycle])


func test_scrubber_wears_no_jack_parts() -> void:
	var scrubber := Scrubber.new()
	add_child(scrubber)
	Tuning.fit(scrubber, 3, 3)
	check(scrubber.extras.is_empty(), "Teile der Ameise an der Scheuersaugmaschine")
	scrubber.free()


func _check_vehicles(kinds: Array) -> void:
	for make: GDScript in kinds:
		var vehicle: Vehicle = make.new()
		add_child(vehicle)
		vehicle.set_physics_process(false)
		vehicle.set_process(false)
		for pose: Array in [[0.0, 0.0], [0.9, 1.0]]:
			vehicle.steer = pose[0]
			vehicle.fork_height = pose[1] * vehicle.fork_max
			for i in 60:
				vehicle._animate(0.05)
			if vehicle.fork:
				vehicle.fork.position.y = vehicle.fork_height
			Tuning.fit(vehicle, 0, 0)
			await get_tree().process_frame
			await get_tree().process_frame
			var hull := _sliced(_triangles(vehicle, vehicle))
			_fine.clear()
			for step in [1, 2, 3]:
				for lift: int in [0, step] if vehicle.has_fork else [0]:
					Tuning.fit(vehicle, 0, 0)
					check(vehicle.extras.is_empty(), "%s: ohne Ausbau bleibt etwas dran" % vehicle.title)
					Tuning.fit(vehicle, 0 if lift else step, lift)
					check(not vehicle.extras.is_empty(), "%s: Stufe %d, Hub %d ist nicht zu sehen" % [vehicle.title, step, lift])
					var loose := _loose(vehicle, hull)
					check(loose.is_empty(), "%s, Stufe %d, Hub %d, Haltung %s: %s" % [vehicle.title, step, lift, pose, " | ".join(loose)])
		vehicle.free()


## Teile, die irgendwo weiter als NEAR vom Gerät abstehen. Ein Teil darf auch an einem anderen sitzen, das selbst anliegt.
func _loose(vehicle: Vehicle, hull: Dictionary) -> PackedStringArray:
	var pending: Array[PackedVector3Array] = []
	for part in vehicle.extras:
		if part is MeshInstance3D and (part as MeshInstance3D).mesh is ArrayMesh:
			pending.append_array(_pieces(_triangles(vehicle, part)))
	var grounds: Array[Dictionary] = [hull]
	while true:
		var held := PackedVector3Array()
		var rest: Array[PackedVector3Array] = []
		for piece in pending:
			if _touches(piece, grounds):
				held.append_array(piece)
			else:
				rest.append(piece)
		pending = rest
		if held.is_empty() or pending.is_empty():
			break
		grounds.append(_sliced(held))
	var result := PackedStringArray()
	for piece in pending:
		var box := _box(piece)
		result.append("%.2v groß bei %.2v" % [box.size, box.get_center()])
	return result


func _box(piece: PackedVector3Array) -> AABB:
	var box := AABB(piece[0], Vector3.ZERO)
	for at in piece:
		box = box.expand(at)
	return box


func _touches(piece: PackedVector3Array, grounds: Array[Dictionary]) -> bool:
	var box := _box(piece)
	var title := str(box)
	if _fine.has(title):
		return true
	var limit := NEAR + box.size[box.size.min_axis_index()]
	box = box.grow(limit)
	var close := PackedVector3Array()
	for slice in range(floori(box.position.z / SLICE), floori(box.end.z / SLICE) + 1):
		for ground in grounds:
			var near: PackedVector3Array = ground.get(slice, PackedVector3Array())
			for i in range(0, near.size(), 3):
				if AABB(near[i], Vector3.ZERO).expand(near[i + 1]).expand(near[i + 2]).grow(0.0001).intersects(box):
					close.append_array([near[i], near[i + 1], near[i + 2]])
	for at: Vector3 in _samples(piece):
		var gap := INF
		for i in range(0, close.size(), 3):
			gap = minf(gap, _distance(at, close[i], close[i + 1], close[i + 2]))
			if gap < limit:
				break
		if gap > limit:
			return false
	_fine[title] = true
	return true


## Dreiecke nach Scheiben entlang z, damit jedes Teil nur seine Nachbarn ansehen muss.
func _sliced(faces: PackedVector3Array) -> Dictionary:
	var result := {}
	for i in range(0, faces.size(), 3):
		var from := minf(faces[i].z, minf(faces[i + 1].z, faces[i + 2].z))
		var to := maxf(faces[i].z, maxf(faces[i + 1].z, faces[i + 2].z))
		for slice in range(floori(from / SLICE), floori(to / SLICE) + 1):
			if not result.has(slice):
				result[slice] = PackedVector3Array()
			result[slice].append_array([faces[i], faces[i + 1], faces[i + 2]])
	return result


## Alle sichtbaren Dreiecke unter root, im Raum des Geräts.
func _triangles(vehicle: Vehicle, root: Node) -> PackedVector3Array:
	var result := PackedVector3Array()
	for node: Node in [root] + root.find_children("*", "MeshInstance3D", true, false):
		var item := node as MeshInstance3D
		if item == null or item.mesh == null or item.mesh is PlaneMesh or item.mesh is QuadMesh or not item.is_visible_in_tree():
			continue
		var to := vehicle.global_transform.affine_inverse() * item.global_transform
		for at in item.mesh.get_faces():
			result.append(to * at)
	return result


## Zerlegt Dreiecke in zusammenhängende Stücke.
func _pieces(faces: PackedVector3Array) -> Array[PackedVector3Array]:
	var group := {}
	var find := func(key: Vector3i) -> Vector3i:
		while group[key] != key:
			key = group[key]
		return key
	var keys: Array[Vector3i] = []
	for at in faces:
		var key := Vector3i((at * 5000.0).round())
		keys.append(key)
		if not group.has(key):
			group[key] = key
	for i in range(0, faces.size(), 3):
		var first: Vector3i = find.call(keys[i])
		for j in [1, 2]:
			group[find.call(keys[i + j])] = first
	var found := {}
	for i in faces.size():
		var root: Vector3i = find.call(keys[i])
		if not found.has(root):
			found[root] = PackedVector3Array()
		found[root].append(faces[i])
	var result: Array[PackedVector3Array] = []
	result.assign(found.values())
	return result


func _samples(faces: PackedVector3Array) -> Array:
	var seen := {}
	for i in range(0, faces.size(), 3):
		for j in 3:
			var from := faces[i + j]
			var to := faces[i + (j + 1) % 3]
			var parts := maxi(ceili(from.distance_to(to) / STEP), 1)
			for k in parts:
				seen[from.lerp(to, float(k) / parts).snapped(Vector3.ONE * 0.01)] = true
	return seen.keys()


func _distance(at: Vector3, a: Vector3, b: Vector3, c: Vector3) -> float:
	var normal := (b - a).cross(c - a)
	if normal.length_squared() > 1e-14:
		normal = normal.normalized()
		var flat := at - normal * normal.dot(at - a)
		if normal.dot((b - a).cross(flat - a)) >= 0.0 and normal.dot((c - b).cross(flat - b)) >= 0.0 and normal.dot((a - c).cross(flat - c)) >= 0.0:
			return at.distance_to(flat)
	var result := INF
	for edge: Array in [[a, b], [b, c], [c, a]]:
		result = minf(result, at.distance_to(Geometry3D.get_closest_point_to_segment(at, edge[0], edge[1])))
	return result
