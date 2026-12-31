class_name HeadShape
## Verformt einen Kopf in der Ruhepose. Gemessen wird ab der Nasenspitze, dem vordersten Punkt: So gilt alles für jeden Kopf.
## Augen und Lider bleiben, wo sie sind, sonst passen die Augäpfel nicht mehr.

## Geglättete Schädel: je Kopf die Punkte und Normalen über der Stirn. Das Glätten dauert, darum nur einmal je Kopf.
static var _domes := {}
## Köpfe entstehen auch in Hintergrund-Threads.
static var _lock := Mutex.new()


## Glättet den Schädel dieses Kopfs schon beim Laden.
static func round_ahead(source: Array) -> void:
	var arrays := own(source)
	_dome(arrays, _tip(arrays[Mesh.ARRAY_VERTEX]))


## Ruhepose: x quer, y nach hinten, z nach oben, in Metern.
static func apply(source: ArrayMesh, shape: Dictionary) -> ArrayMesh:
	var result := ArrayMesh.new()
	for surface in source.get_surface_count():
		var arrays := source.surface_get_arrays(surface)
		form(arrays, shape)
		add_to(result, arrays, source.get_meta("lods", {}))
	return result


## Eine Kopie, die form() ändern darf: Punktlisten sind sonst nur Verweise, und jeder Kopf verböge die gemeinsame Vorlage.
static func own(arrays: Array) -> Array:
	var copy := arrays.duplicate()
	for kind: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL]:
		copy[kind] = (arrays[kind] as PackedVector3Array).duplicate()
	return copy


## Der Rechenteil von apply(), auch für Hintergrund-Threads: Er ändert nur diese Liste.
static func form(arrays: Array, shape: Dictionary) -> void:
	var tip := _tip(arrays[Mesh.ARRAY_VERTEX])
	# Vor allem Persönlichen, damit jeder Kopf mit seinem fertigen Schädel auskommt.
	if shape.has(&"dome"):
		_dome(arrays, tip)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i in points.size():
		points[i] += _push(points[i], tip, shape)
	_turn_normals(arrays, points)
	arrays[Mesh.ARRAY_VERTEX] = points


static func add_to(result: ArrayMesh, arrays: Array, lods: Dictionary) -> void:
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], lods, Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)


static func _tip(points: PackedVector3Array) -> Vector3:
	var tip := points[0]
	for at in points:
		if at.y < tip.y:
			tip = at
	return tip


## Setzt den geglätteten Schädel ein. Erkannt wird ein Kopf an seinen Punkten über den Brauen: Darunter unterscheiden
## sich die Netze zum Zeigen und zum Aufsetzen der Haare.
static func _dome(arrays: Array, tip: Vector3) -> void:
	const OVER := 0.038
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var upper := PackedInt32Array()
	var skull := PackedVector3Array()
	for i in points.size():
		if points[i].z - tip.z >= OVER:
			upper.append(i)
			skull.append(points[i])
	var key := hash(skull)
	_lock.lock()
	var ready: Array = _domes.get(key, [])
	_lock.unlock()
	if ready.is_empty():
		_round_off(arrays, tip)
		var round_points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var round_normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var turned := PackedVector3Array()
		for k in upper.size():
			skull[k] = round_points[upper[k]]
			turned.append(round_normals[upper[k]])
		_lock.lock()
		_domes[key] = [skull, turned]
		_lock.unlock()
		return
	for k in upper.size():
		points[upper[k]] = ready[0][k]
		normals[upper[k]] = ready[1][k]
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals


## Unter dem gemalten Haar hat jeder Kopf einen Wulst: Rasiert stand er als Stufe quer über der Stirn.
## Der Abstand zur Schädelmitte wird über etwa 2 cm gemittelt, so bleibt die Wölbung und die Stufe geht.
static func _round_off(arrays: Array, tip: Vector3) -> void:
	const FROM := 0.058
	const FULL := 0.092
	const TURNS := 45
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var corners: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var middle := tip + Vector3(-tip.x, 0.135, 0.05)
	# Punkte an Bildnähten liegen doppelt und müssen zusammenbleiben.
	var spot_of := PackedInt32Array()
	spot_of.resize(points.size())
	spot_of.fill(-1)
	var spots := {}
	var ways := PackedVector3Array()
	var reach := PackedFloat32Array()
	var share := PackedFloat32Array()
	for i in points.size():
		if points[i].z - tip.z < FROM - 0.02:
			continue
		var key := Vector3i((points[i] * 20000.0).round())
		if not spots.has(key):
			spots[key] = ways.size()
			var away := points[i] - middle
			ways.append(away.normalized())
			reach.append(away.length())
			share.append(smoothstep(FROM, FULL, points[i].z - tip.z))
		spot_of[i] = spots[key]
	var beside: Array[Dictionary] = []
	for i in ways.size():
		beside.append({})
	for i in range(0, corners.size(), 3):
		for k in 3:
			var a := spot_of[corners[i + k]]
			var b := spot_of[corners[i + (k + 1) % 3]]
			if a >= 0 and b >= 0 and a != b:
				beside[a][b] = true
				beside[b][a] = true
	var near: Array[PackedInt32Array] = []
	for others in beside:
		near.append(PackedInt32Array(others.keys()))
	for turn in TURNS:
		var next := reach.duplicate()
		var next_ways := ways.duplicate()
		for i in reach.size():
			if share[i] > 0.0 and near[i]:
				var sum := 0.0
				var toward := Vector3.ZERO
				for other in near[i]:
					sum += reach[other]
					toward += ways[other]
				next[i] = lerpf(reach[i], sum / near[i].size(), 0.7 * share[i])
				# Am Wulst liegt das Netz übereinander: Auch die Richtungen gleichen sich aus, sonst bliebe eine Falte.
				next_ways[i] = ways[i].lerp(toward.normalized(), 0.7 * share[i]).normalized()
		reach = next
		ways = next_ways
	for i in points.size():
		if spot_of[i] >= 0 and share[spot_of[i]] > 0.0:
			points[i] = middle + ways[spot_of[i]] * reach[spot_of[i]]
	var turned := PackedVector3Array()
	turned.resize(ways.size())
	for i in range(0, corners.size(), 3):
		var a := points[corners[i]]
		var face := (points[corners[i + 2]] - a).cross(points[corners[i + 1]] - a)
		for k in 3:
			if spot_of[corners[i + k]] >= 0:
				turned[spot_of[corners[i + k]]] += face
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	for i in points.size():
		if spot_of[i] >= 0:
			normals[i] = normals[i].lerp(turned[spot_of[i]].normalized(), share[spot_of[i]]).normalized()
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals


static func _bell(away: float, wide: float) -> float:
	return exp(-away * away / (wide * wide))


## Wie weit ein Ohr an dieser Stelle (Ruhepose) nach außen rückt.
static func ear_push(source: Mesh, at: Vector3, shape: Dictionary) -> Vector3:
	if shape.get(&"ears", 0.0) == 0.0:
		return Vector3.ZERO
	var tip := Vector3.ZERO
	for point: Vector3 in source.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		if point.y < tip.y:
			tip = point
	return Vector3(_push(at + Vector3(signf(at.x) * 0.006, 0, 0), tip, {&"ears": shape[&"ears"]}).x, 0, 0)


static func _push(at: Vector3, tip: Vector3, shape: Dictionary) -> Vector3:
	var high := at.z - tip.z
	var deep := at.y - tip.y
	var side := absf(at.x)
	var way := signf(at.x)
	var push := Vector3.ZERO
	# Nase: vorn und schmal, nach oben bis zur Wurzel auslaufend
	var nose := _bell(side, 0.019) * smoothstep(0.036, 0.004, deep) * (_bell(high, 0.016) if high < 0.0 else _bell(high, 0.026))
	push.y -= 0.0075 * shape.get(&"nose", 0.0) * nose
	push.z -= 0.002 * shape.get(&"nose", 0.0) * nose
	var wings := _bell(high + 0.004, 0.013) * smoothstep(0.03, 0.012, deep) * smoothstep(0.003, 0.014, side) * smoothstep(0.03, 0.02, side)
	push.x += way * 0.0042 * shape.get(&"nose_wide", 0.0) * wings
	# Kiefer: seitlich unterhalb der Ohren, vorn am Kinn und am Hals nichts
	var jaw := _bell(high + 0.05, 0.03) * smoothstep(0.025, 0.05, side) * smoothstep(0.15, 0.11, deep)
	push.x += way * 0.0085 * shape.get(&"jaw", 0.0) * jaw
	var chin := _bell(high + 0.08, 0.021) * _bell(side, 0.03) * smoothstep(0.065, 0.03, deep)
	push += Vector3(0, -0.0055, -0.005) * shape.get(&"chin", 0.0) * chin
	var cheeks := _bell(high + 0.014, 0.022) * _bell(side - 0.05, 0.02) * smoothstep(0.1, 0.06, deep)
	push += Vector3(way * 0.0055, -0.0035, 0) * shape.get(&"cheeks", 0.0) * cheeks
	# Ohren: was seitlich am weitesten absteht
	var ears := smoothstep(0.068, 0.084, side) * _bell(high - 0.01, 0.045) * _bell(deep - 0.15, 0.045)
	push.x += way * 0.011 * shape.get(&"ears", 0.0) * ears
	var lips := _bell(high + 0.038, 0.011) * _bell(side, 0.022) * smoothstep(0.04, 0.02, deep)
	push += Vector3(0, -0.0032, signf(high + 0.038) * 0.0016 * smoothstep(0.001, 0.005, absf(high + 0.038))) * shape.get(&"lips", 0.0) * lips
	# Länge und Breite: das Gesicht unterhalb der Augen, zum Hals hin nichts
	var lower := smoothstep(-0.004, -0.075, high) * smoothstep(0.12, 0.05, deep)
	push.z -= 0.0085 * shape.get(&"long", 0.0) * lower
	var broad := smoothstep(0.03, 0.06, side) * smoothstep(-0.12, -0.07, high) * smoothstep(0.03, -0.01, high) * smoothstep(0.13, 0.1, deep)
	push.x += way * 0.006 * shape.get(&"wide", 0.0) * broad
	return push


## Die Normalen drehen sich mit der Fläche: je Punkt um den Unterschied zwischen alter und neuer Flächennormale.
static func _turn_normals(arrays: Array, points: PackedVector3Array) -> void:
	var before: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var corners: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var old := PackedVector3Array()
	var new := PackedVector3Array()
	old.resize(points.size())
	new.resize(points.size())
	for i in range(0, corners.size(), 3):
		var a := corners[i]
		var b := corners[i + 1]
		var c := corners[i + 2]
		if points[a] == before[a] and points[b] == before[b] and points[c] == before[c]:
			continue
		var was := (before[c] - before[a]).cross(before[b] - before[a])
		var now := (points[c] - points[a]).cross(points[b] - points[a])
		for corner in [a, b, c]:
			old[corner] += was
			new[corner] += now
	for i in points.size():
		if old[i].length_squared() > 1e-16 and new[i].length_squared() > 1e-16:
			normals[i] = Basis(Quaternion(old[i].normalized(), new[i].normalized())) * normals[i]
	arrays[Mesh.ARRAY_NORMAL] = normals
