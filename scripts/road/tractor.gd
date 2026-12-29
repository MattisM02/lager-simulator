class_name Tractor
extends RefCounted
## Alter Trecker mit Heuwagen als weitere Art von CarModel: CarModel.make(&"trecker", farbe). Front nach −Z.

const LENGTH := 7.4
const BIG := 0.74
const SMALL := 0.42
const CART := 0.36


static func build(look: Material) -> ArrayMesh:
	var geo := Geo.new()
	_engine(geo, look)
	_seat(geo, look)
	for side: float in [-1.0, 1.0]:
		_wheel(geo, look, Vector3(side * 0.82, BIG, -0.95), BIG, 0.36, side, true)
		_wheel(geo, look, Vector3(side * 0.72, SMALL, -2.95), SMALL, 0.2, side, false)
		for z: float in [1.0, 2.9]:
			_wheel(geo, look, Vector3(side * 0.82, CART, z), CART, 0.18, side, false)
	_cart(geo, look)
	return geo.mesh_with_lods()


static func _engine(geo: Geo, look: Material) -> void:
	CarModel.stamp(geo, look, CarModel.Stuff.PAINT, func(part: Geo, mat: Material) -> void:
		part.hull(mat, [Vector2(-3.52, 0.82), Vector2(-3.56, 1.34), Vector2(-3.42, 1.46), Vector2(-1.75, 1.56), Vector2(-1.7, 0.86)], 0.62, Vector3.ZERO, 0.07, 0.09)
		part.box(mat, Vector3(0.66, 0.55, 0.36), Vector3(0, 1.28, -1.62), Vector3.ZERO, 0.05)
		# Kotflügel über den großen Rädern
		for side: float in [-1.0, 1.0]:
			for i in 7:
				var angle := deg_to_rad(20.0 + i * 24.0)
				part.box(mat, Vector3(0.4, 0.025, 0.36), Vector3(side * 0.8, BIG + sin(angle) * (BIG + 0.08), -0.95 + cos(angle) * (BIG + 0.08)), Vector3(90.0 - rad_to_deg(angle), 0, 0), 0.008))
	CarModel.stamp(geo, look, CarModel.Stuff.TRIM, func(part: Geo, mat: Material) -> void:
		part.box(mat, Vector3(0.42, 0.42, 2.7), Vector3(0, 0.72, -2.1), Vector3.ZERO, 0.05)
		part.box(mat, Vector3(1.3, 0.1, 0.12), Vector3(0, SMALL, -2.95))
		part.box(mat, Vector3(1.4, 0.2, 0.2), Vector3(0, BIG, -0.95), Vector3.ZERO, 0.04)
		# Kühlergrill und seitliche Lüftungsschlitze
		part.box(mat, Vector3(0.44, 0.42, 0.03), Vector3(0, 1.1, -3.55), Vector3.ZERO, 0.02)
		for side: float in [-1.0, 1.0]:
			for i in 7:
				part.box(mat, Vector3(0.012, 0.24, 0.05), Vector3(side * 0.31, 1.2, -3.2 + i * 0.13), Vector3(0, 0, 0), 0.004)
			part.box(mat, Vector3(0.36, 0.04, 0.62), Vector3(side * 0.42, 0.66, -1.5), Vector3.ZERO, 0.01)
		# Auspuff mit Klappe
		part.rod(mat, 0.035, Vector3(0.2, 1.45, -2.7), Vector3(0.2, 2.28, -2.7), 10)
		part.cylinder(mat, 0.065, 0.42, Vector3(0.2, 1.78, -2.7), Vector3.ZERO, -1.0, 14)
		part.box(mat, Vector3(0.09, 0.012, 0.09), Vector3(0.2, 2.3, -2.68), Vector3(-28, 0, 0)))
	CarModel.stamp(geo, look, CarModel.Stuff.CHROME, func(part: Geo, mat: Material) -> void:
		for i in 5:
			part.box(mat, Vector3(0.4, 0.012, 0.012), Vector3(0, 0.96 + i * 0.07, -3.57))
		for side: float in [-1.0, 1.0]:
			part.sphere(mat, 0.11, Vector3(side * 0.42, 1.24, -3.36), Vector3(1, 1, 0.9), 14)
			part.rod(mat, 0.015, Vector3(side * 0.42, 1.2, -3.32), Vector3(side * 0.28, 1.08, -3.3), 6))
	CarModel.stamp(geo, look, CarModel.Stuff.LAMP, func(part: Geo, mat: Material) -> void:
		for side: float in [-1.0, 1.0]:
			part.cylinder(mat, 0.09, 0.03, Vector3(side * 0.42, 1.24, -3.455), Vector3(90, 0, 0), -1.0, 18))


## Sitz, Lenkrad, Überrollbügel mit Verdeck und jemand, der fährt.
static func _seat(geo: Geo, look: Material) -> void:
	CarModel.stamp(geo, look, CarModel.Stuff.TRIM, func(part: Geo, mat: Material) -> void:
		part.box(mat, Vector3(0.46, 0.08, 0.4), Vector3(0, 1.18, -0.72), Vector3.ZERO, 0.03)
		part.box(mat, Vector3(0.44, 0.34, 0.07), Vector3(0, 1.38, -0.5), Vector3(8, 0, 0), 0.03)
		part.rod(mat, 0.02, Vector3(0, 1.45, -1.55), Vector3(0, 1.66, -1.26), 8)
		part.ring(mat, 0.19, 0.014, Vector3(0, 1.67, -1.25), Vector3(35, 0, 0))
		for x: float in [-0.56, 0.56]:
			for z: float in [-1.55, -0.3]:
				part.rod(mat, 0.028, Vector3(x, 1.1, z), Vector3(x * 0.98, 2.46, z), 8)
		# Arbeitskleidung, Haltung leicht nach vorn
		part.hull(mat, [Vector2(-0.85, 1.22), Vector2(-0.93, 1.74), Vector2(-0.8, 1.82), Vector2(-0.62, 1.76), Vector2(-0.58, 1.22)], 0.42, Vector3.ZERO, 0.06, 0.1)
		for x: float in [-0.22, 0.22]:
			part.hose(mat, 0.05, [Vector3(x, 1.7, -0.78), Vector3(x * 1.25, 1.5, -0.95), Vector3(x * 0.75, 1.66, -1.2)] as Array[Vector3], 4)
			part.hose(mat, 0.07, [Vector3(x * 0.6, 1.26, -0.75), Vector3(x * 0.8, 1.28, -1.15), Vector3(x * 0.8, 0.86, -1.3)] as Array[Vector3], 4))
	CarModel.stamp(geo, look, CarModel.Stuff.PAINT, func(part: Geo, mat: Material) -> void:
		part.hull(mat, [Vector2(-1.72, 2.44), Vector2(-1.68, 2.5), Vector2(-0.9, 2.56), Vector2(-0.12, 2.5), Vector2(-0.08, 2.44)], 1.34, Vector3.ZERO, 0.03, 0.04)
		# Mütze
		part.sphere(mat, 0.125, Vector3(0, 2.02, -0.8), Vector3(1, 0.75, 1.08), 14)
		part.box(mat, Vector3(0.18, 0.015, 0.12), Vector3(0, 2.0, -0.95), Vector3(10, 0, 0), 0.005))
	CarModel.stamp(geo, look, CarModel.Stuff.WOOD, func(part: Geo, mat: Material) -> void:
		part.sphere(mat, 0.11, Vector3(0, 1.95, -0.8), Vector3(0.95, 1.2, 1.0), 14))
	for side: float in [-1.0, 1.0]:
		CarModel.stamp(geo, look, CarModel.Stuff.TAIL, func(part: Geo, mat: Material) -> void: part.box(mat, Vector3(0.12, 0.12, 0.04), Vector3(side * 0.86, 1.5, -0.12), Vector3.ZERO, 0.02))


static func _cart(geo: Geo, look: Material) -> void:
	CarModel.stamp(geo, look, CarModel.Stuff.TRIM, func(part: Geo, mat: Material) -> void:
		part.rod(mat, 0.04, Vector3(0, 0.62, -0.75), Vector3(0, 0.68, 0.5), 8)
		for x: float in [-0.5, 0.5]:
			part.box(mat, Vector3(0.09, 0.14, 3.3), Vector3(x, 0.72, 1.98))
		for z: float in [1.0, 2.9]:
			part.box(mat, Vector3(1.5, 0.09, 0.09), Vector3(0, CART, z))
			part.box(mat, Vector3(0.9, 0.3, 0.12), Vector3(0, 0.56, z))
		part.box(mat, Vector3(1.6, 0.1, 0.05), Vector3(0, 0.62, 3.76)))
	CarModel.stamp(geo, look, CarModel.Stuff.WOOD, func(part: Geo, mat: Material) -> void:
		part.box(mat, Vector3(2.0, 0.07, 3.44), Vector3(0, 0.83, 2.02))
		for side: float in [-1.0, 1.0]:
			part.box(mat, Vector3(0.04, 0.42, 3.4), Vector3(side * 0.99, 1.08, 2.02))
			for z: float in [0.36, 1.45, 2.6, 3.68]:
				part.box(mat, Vector3(0.05, 0.56, 0.08), Vector3(side * 1.02, 1.06, z))
		for z: float in [0.32, 3.72]:
			part.box(mat, Vector3(1.98, 0.8, 0.04), Vector3(0, 1.26, z)))
	CarModel.stamp(geo, look, CarModel.Stuff.HAY, func(part: Geo, mat: Material) -> void:
		# Rundballen in zwei Lagen
		for i in 3:
			part.cylinder(mat, 0.54, 1.84, Vector3(0, 1.41, 0.9 + i * 1.12), Vector3(0, 0, 90), -1.0, 20)
		for i in 2:
			part.cylinder(mat, 0.53, 1.76, Vector3(0.04 - i * 0.08, 2.33, 1.46 + i * 1.12), Vector3(0, 0, 90), -1.0, 20))
	for side: float in [-1.0, 1.0]:
		CarModel.stamp(geo, look, CarModel.Stuff.TAIL, func(part: Geo, mat: Material) -> void: part.box(mat, Vector3(0.18, 0.09, 0.03), Vector3(side * 0.62, 0.62, 3.8), Vector3.ZERO, 0.01))
		CarModel.stamp(geo, look, CarModel.Stuff.AMBER, func(part: Geo, mat: Material) -> void: part.box(mat, Vector3(0.09, 0.09, 0.03), Vector3(side * 0.77, 0.62, 3.8), Vector3.ZERO, 0.01))


static func _wheel(geo: Geo, look: Material, at: Vector3, radius: float, wide: float, side: float, lugs: bool) -> void:
	var hub := Vector2(at.y, at.z)
	CarModel.stamp(geo, look, CarModel.Stuff.TYRE, func(part: Geo, mat: Material) -> void:
		part.cylinder(mat, radius * 0.95, wide, at, Vector3(0, 0, 90), -1.0, 28)
		if lugs:
			# Stollen in Pfeilform
			for i in 18:
				var angle := TAU * i / 18.0
				for half: float in [-1.0, 1.0]:
					var way := Vector3(0, cos(angle + half * 0.09), sin(angle + half * 0.09))
					part.box(mat, Vector3(wide * 0.52, 0.06, 0.055), at + way * radius * 0.96 + Vector3(half * wide * 0.25, 0, 0), Vector3(rad_to_deg(angle + half * 0.09), half * 24, 0)), hub, radius)
	CarModel.stamp(geo, look, CarModel.Stuff.RIM, func(part: Geo, mat: Material) -> void:
		var out := at + Vector3(side * wide * 0.5, 0, 0)
		part.cylinder(mat, radius * 0.56, 0.02, out, Vector3(0, 0, 90), -1.0, 22)
		part.ring(mat, radius * 0.55, 0.02, out, Vector3(0, 0, 90))
		part.cylinder(mat, radius * 0.16, 0.09, out + Vector3(side * 0.03, 0, 0), Vector3(0, 0, 90), -1.0, 12)
		for i in 6:
			var angle := TAU * i / 6.0
			part.cylinder(mat, 0.022, 0.05, out + Vector3(side * 0.02, cos(angle) * radius * 0.3, sin(angle) * radius * 0.3), Vector3(0, 0, 90), -1.0, 6), hub, radius)
