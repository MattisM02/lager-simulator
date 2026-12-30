class_name HeadShape
## Verformt einen Kopf in der Ruhepose. Gemessen wird ab der Nasenspitze, dem vordersten Punkt: So gilt alles für jeden Kopf.
## Augen und Lider bleiben, wo sie sind, sonst passen die Augäpfel nicht mehr.

## Ruhepose: x quer, y nach hinten, z nach oben, in Metern.
static func apply(source: ArrayMesh, shape: Dictionary) -> ArrayMesh:
	var result := ArrayMesh.new()
	for surface in source.get_surface_count():
		var arrays := source.surface_get_arrays(surface)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var tip := points[0]
		for at in points:
			if at.y < tip.y:
				tip = at
		for i in points.size():
			points[i] += _push(points[i], tip, shape)
		_turn_normals(arrays, points)
		arrays[Mesh.ARRAY_VERTEX] = points
		var format := Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], source.get_meta("lods", {}), format)
	return result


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
