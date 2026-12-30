class_name FruitSigns
extends RefCounted
## Umriss jeder Obst- und Gemüsesorte für die Kiste. Rote Sorten unterscheidet so die Form, nicht nur der Farbton.
## Jede Figur liegt zwischen -1 und 1, Lücken trennen ihre Teile. Neue Sorte: Zeile in _drawn.

static var _done := {}


## Fertige Dreiecke in der Ebene, je drei Punkte.
static func triangles(good: StringName) -> PackedVector2Array:
	if not _done.has(good):
		var result := PackedVector2Array()
		for part: PackedVector2Array in _drawn(good):
			if Geometry2D.is_polygon_clockwise(part):
				part.reverse()
			for i in Geometry2D.triangulate_polygon(part):
				result.append(part[i])
		_done[good] = result
	return _done[good]


static func _drawn(good: StringName) -> Array:
	var leaf := _oval(Vector2(0.34, 0.82), Vector2(0.3, 0.13), 6, 0.5)
	match good:
		&"aepfel":
			return [_bent(_oval(Vector2(0, -0.15), Vector2(0.85, 0.78), 16), 0.34), leaf]
		&"strauchtomaten":
			return _without([_oval(Vector2(0, -0.12), Vector2(0.92, 0.8), 14)], _star(Vector2(0, 0.62), 0.62)) + [_star(Vector2(0, 0.66), 0.4)]
		&"paprika":
			return [PackedVector2Array([Vector2(-0.12, 0.42), Vector2(-0.6, 0.55), Vector2(-0.8, 0.2), Vector2(-0.62, -0.75), Vector2(-0.35, -0.95), Vector2(-0.18, -0.72),
					Vector2(0, -0.95), Vector2(0.18, -0.72), Vector2(0.35, -0.95), Vector2(0.62, -0.75), Vector2(0.8, 0.2), Vector2(0.6, 0.55), Vector2(0.12, 0.42)]),
					PackedVector2Array([Vector2(-0.12, 0.56), Vector2(0.12, 0.56), Vector2(0.3, 0.98), Vector2(0.05, 0.98)])]
		&"nektarinen":
			return _without([_oval(Vector2(0, -0.12), Vector2(0.86, 0.82), 14)], _arc(Vector2(-0.75, 0.0), 0.95, 0.12, -1.2, 1.2)) + [leaf]
		&"zitronen":
			return [PackedVector2Array([Vector2(-1, -0.5), Vector2(-0.78, 0.12), Vector2(-0.3, 0.55), Vector2(0.3, 0.68), Vector2(0.72, 0.6), Vector2(1, 0.62), Vector2(0.9, 0.36),
					Vector2(0.78, -0.12), Vector2(0.3, -0.55), Vector2(-0.3, -0.68), Vector2(-0.72, -0.6)])]
		&"gurken":
			return [_oval(Vector2(-0.02, 0.02), Vector2(1.15, 0.34), 14, 0.72)]
		&"bananen":
			return [_crescent(Vector2(0.35, 0.75), 1.45, 0.4, 3.0, 4.75), _crescent(Vector2(0.55, 0.95), 1.0, 0.34, 3.1, 4.75)]
		&"kartoffeln":
			return [_oval(Vector2(-0.3, 0.3), Vector2(0.62, 0.46), 9, 0.35), _oval(Vector2(0.38, -0.42), Vector2(0.58, 0.44), 9, -0.3)]
		&"auberginen":
			return [PackedVector2Array([Vector2(0.28, 0.6), Vector2(0.02, 0.32), Vector2(-0.52, 0.1), Vector2(-0.88, -0.35), Vector2(-0.8, -0.8), Vector2(-0.35, -0.95), Vector2(0.15, -0.72),
					Vector2(0.42, -0.2), Vector2(0.58, 0.3)]),
					PackedVector2Array([Vector2(0.25, 0.75), Vector2(0.72, 0.36), Vector2(0.72, 0.68), Vector2(0.98, 0.95), Vector2(0.84, 1.0), Vector2(0.58, 0.82)])]
		&"moehren":
			return [PackedVector2Array([Vector2(-0.95, -0.95), Vector2(-0.12, 0.42), Vector2(0.16, 0.44), Vector2(0.44, 0.16), Vector2(0.42, -0.12)]),
					_oval(Vector2(0.3, 0.8), Vector2(0.28, 0.1), 6, 1.45), _oval(Vector2(0.62, 0.62), Vector2(0.34, 0.1), 6, 0.78), _oval(Vector2(0.8, 0.3), Vector2(0.28, 0.1), 6, 0.1)]
		&"melonen":
			return [_arc(Vector2(0, 0.5), 0.95, 0.2, PI, TAU), _half(Vector2(0, 0.5), 0.74)]
		&"birnen":
			return [PackedVector2Array([Vector2(-0.14, 0.62), Vector2(-0.3, 0.3), Vector2(-0.38, 0.0), Vector2(-0.66, -0.35), Vector2(-0.62, -0.75), Vector2(-0.28, -0.98), Vector2(0.28, -0.98),
					Vector2(0.62, -0.75), Vector2(0.66, -0.35), Vector2(0.38, 0.0), Vector2(0.3, 0.3), Vector2(0.14, 0.62)]),
					PackedVector2Array([Vector2(-0.06, 0.72), Vector2(0.06, 0.72), Vector2(0.24, 1.0), Vector2(0.1, 1.0)])]
		&"rotkohl":
			var parts := [_oval(Vector2.ZERO, Vector2(0.95, 0.92), 14)]
			for cut: PackedVector2Array in [_bar(Vector2(0, -1), Vector2(0, 0.7)), _bar(Vector2(0, -0.45), Vector2(-0.95, 0.25)), _bar(Vector2(0, -0.45), Vector2(0.95, 0.25)),
					_bar(Vector2(0, 0.1), Vector2(-0.6, 0.85)), _bar(Vector2(0, 0.1), Vector2(0.6, 0.85))]:
				parts = _without(parts, cut)
			return parts
	return [_oval(Vector2.ZERO, Vector2(0.8, 0.8), 12)]


static func _oval(middle: Vector2, wide: Vector2, corners: int, turned := 0.0) -> PackedVector2Array:
	var result := PackedVector2Array()
	for i in corners:
		result.append(middle + (Vector2.from_angle(TAU * i / corners) * wide).rotated(turned))
	return result


## Mulde oben in der Mitte, wie am Stiel eines Apfels
static func _bent(points: PackedVector2Array, deep: float) -> PackedVector2Array:
	for i in points.size():
		if points[i].y > 0.0:
			points[i].y -= deep * exp(-pow(points[i].x / 0.26, 2))
	return points


static func _star(middle: Vector2, wide: float) -> PackedVector2Array:
	var result := PackedVector2Array()
	for i in 10:
		result.append(middle + Vector2.from_angle(-PI / 2 + PI * i / 5) * wide * (1.0 if i % 2 == 0 else 0.42))
	return result


static func _arc(middle: Vector2, far: float, thick: float, from: float, to: float) -> PackedVector2Array:
	var result := PackedVector2Array()
	for i in 9:
		result.append(middle + Vector2.from_angle(lerpf(from, to, i / 8.0)) * far)
	for i in 9:
		result.append(middle + Vector2.from_angle(lerpf(to, from, i / 8.0)) * (far - thick))
	return result


## Bogen, der an beiden Enden schmal wird
static func _crescent(middle: Vector2, far: float, thick: float, from: float, to: float) -> PackedVector2Array:
	var result := PackedVector2Array()
	for i in 9:
		result.append(middle + Vector2.from_angle(lerpf(from, to, i / 8.0)) * far)
	for i in 9:
		result.append(middle + Vector2.from_angle(lerpf(to, from, i / 8.0)) * (far - thick * (0.25 + 0.75 * sin(PI * i / 8.0))))
	return result


static func _half(middle: Vector2, wide: float) -> PackedVector2Array:
	var result := PackedVector2Array()
	for i in 9:
		result.append(middle + Vector2.from_angle(lerpf(PI, TAU, i / 8.0)) * wide)
	return result


static func _bar(from: Vector2, to: Vector2) -> PackedVector2Array:
	var out := (to - from).normalized().orthogonal() * 0.05
	return PackedVector2Array([from - out, to - out, to + out, from + out])


static func _without(parts: Array, cut: PackedVector2Array) -> Array:
	var result := []
	for part: PackedVector2Array in parts:
		result.append_array(Geometry2D.clip_polygons(part, cut))
	return result
