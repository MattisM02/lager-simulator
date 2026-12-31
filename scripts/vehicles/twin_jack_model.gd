class_name TwinJackModel
extends Node3D
## Aussehen der Langen Ameise: vorn der Antrieb mit Akku, dahinter ein offener, niedriger Stand zum Durchsteigen, ein Gitter zur
## Ladung und die lange Gabel auf einer großen Schere. Auch ohne Vehicle zu gebrauchen: create(), dann point(). −z ist vorn.

const LOAD_Z := 0.86
const FORK_TIP := 2.72
## Räder: Antrieb vorn, Lastrollen unter den Gabelspitzen.
const DRIVE := Vector3(0, 0.125, -1.18)
const AXLE_Z := 2.3
## Lenkgriff und Stand
const WHEEL := Vector3(0, 1.115, -0.66)
const WHEEL_TILT := 42.0
const STAND := Vector3(0, 0.12, -0.3)
## Schere: ein Kreuz über die Länge der Gabel. Länge eines Arms und sein festes Ende am Rahmen.
const ARM := 2.1
const JOINT := Vector3(0.19, 0.05, 0.4)

var fork := Node3D.new()
var tiller := Tiller.new()
var tail_look: Material
var _drive := Node3D.new()
## Je Seite zwei Arme: Der erste ist unten am Rahmen gelagert, der zweite oben an der Gabel.
var _arms: Array[Node3D] = []
## Querstangen: Drehbolzen in der Mitte, die laufenden Enden unten und oben.
var _bars: Array[Node3D] = []


static func create(number := "38") -> TwinJackModel:
	var model := TwinJackModel.new()
	model._build(number)
	return model


## high: Höhe der Gabel über dem Boden, swing: Einschlag des Antriebsrads.
func point(high: float, swing: float) -> void:
	_drive.rotation.y = swing
	var angle := asin(clampf(high / ARM, 0.0, 0.95))
	for i in _arms.size():
		var arm := _arms[i]
		if i % 2 == 0:
			# Unten fest, oben läuft die Rolle in der Gabel.
			arm.position.z = JOINT.z
			arm.rotation.x = -angle
		else:
			# Oben fest, unten läuft die Rolle auf der Schiene.
			arm.position.z = JOINT.z + ARM * cos(angle)
			arm.rotation.x = PI + angle
	var far := JOINT.z + ARM * cos(angle)
	_bars[0].position = Vector3(0, JOINT.y + high / 2.0, (JOINT.z + far) / 2.0)
	_bars[1].position = Vector3(0, JOINT.y, far)
	_bars[2].position = Vector3(0, JOINT.y + high, far)
	for bar in _bars:
		# Flach liegt alles in den Zinken.
		bar.visible = high > 0.05


func _build(number: String) -> void:
	var salt := number.to_float()
	var yellow := Wear.lacquer(Color(1.0, 0.64, 0.02), 0.0, {"reach": 1.0, "salt": salt})
	var grey := Wear.lacquer(Color(0.36, 0.37, 0.39), 0.0, {"reach": 0.7, "tender": 1.2, "salt": salt})
	var dark := Wear.plastic(Color(0.13, 0.15, 0.18), 0.6, {"reach": 0.5, "salt": salt})
	var steel := Wear.lacquer(Color(0.7, 0.71, 0.73), 0.85, {"reach": 0.4, "coat": 0.0})
	var rubber := Wear.plastic(Color(0.04, 0.04, 0.045), 0.9, {"reach": 0.4, "soil": 2.0})
	var roller := Geo.material(Color(0.82, 0.74, 0.55), 0.5)
	var seam := Geo.material(Color(0.03, 0.03, 0.03), 0.9)
	var light := Geo.material(Color(1.0, 0.95, 0.85), 0.2, 0.0, 2.0)
	var hull := Geo.new()
	# Antrieb: graue Schürze, gelbe Haube, davor der flache Akku mit dunklem Deckel
	hull.hull(grey, [Vector2(-1.5, 0.05), Vector2(-1.56, 0.11), Vector2(-1.56, 0.3), Vector2(-1.51, 0.36), Vector2(-0.62, 0.36), Vector2(-0.62, 0.05)],
			0.86, Vector3.ZERO, 0.03, 0.12)
	hull.hull(yellow, [Vector2(-1.49, 0.36), Vector2(-1.51, 0.5), Vector2(-1.47, 0.74), Vector2(-1.4, 0.8), Vector2(-1.13, 0.8), Vector2(-1.13, 0.36)],
			0.82, Vector3.ZERO, 0.04, 0.1)
	hull.box(dark, Vector3(0.66, 0.025, 0.26), Vector3(0, 0.806, -1.28), Vector3.ZERO, 0.01)
	hull.hull(yellow, [Vector2(-1.12, 0.36), Vector2(-1.12, 0.88), Vector2(-1.06, 0.94), Vector2(-0.72, 0.94), Vector2(-0.67, 0.88), Vector2(-0.64, 0.36)],
			0.78, Vector3.ZERO, 0.04, 0.06)
	hull.box(dark, Vector3(0.6, 0.02, 0.3), Vector3(0, 0.945, -0.9), Vector3.ZERO, 0.008)
	hull.hull(dark, [Vector2(-1.02, 0.94), Vector2(-0.96, 0.98), Vector2(-0.77, 1.105), Vector2(-0.68, 1.085), Vector2(-0.74, 0.94)], 0.11,
			Vector3.ZERO, 0.02, 0.02)
	for side: float in [-1.0, 1.0]:
		for i in 5:
			hull.box(seam, Vector3(0.006, 0.012, 0.18), Vector3(side * 0.409, 0.5 + i * 0.028, -1.3))
		hull.box(dark, Vector3(0.2, 0.06, 0.03), Vector3(side * 0.24, 0.66, -1.487), Vector3(-6, 0, side * 6), 0.01)
		hull.box(light, Vector3(0.16, 0.03, 0.012), Vector3(side * 0.24, 0.662, -1.505), Vector3(-6, 0, side * 6), 0.005)
		hull.cylinder(rubber, 0.06, 0.05, Vector3(side * 0.34, 0.06, -1.36), Vector3(0, 0, 90))
		VehiclePrint.number(hull, number, 0.14, Vector3(side * 0.392, 0.66, -0.88), Vector3(0, side * 90, 0))
	VehiclePrint.put(hull, "nordhub_dunkel", 0.13, Vector3(0, 0.45, -1.506), Vector3(6, 180, 0))
	# Stand: knöchelhoch, von beiden Seiten frei, mit geriffelter Matte
	hull.box(grey, Vector3(0.84, 0.07, 0.78), Vector3(0, 0.075, -0.26), Vector3.ZERO, 0.015)
	hull.box(rubber, Vector3(0.74, 0.014, 0.66), Vector3(0, 0.113, -0.27), Vector3.ZERO, 0.004)
	for i in 8:
		hull.box(seam, Vector3(0.7, 0.004, 0.012), Vector3(0, 0.121, -0.55 + i * 0.08))
	# Gitter zur Ladung: Rohrrahmen mit Polster in Hüfthöhe
	for side: float in [-1.0, 1.0]:
		hull.box(grey, Vector3(0.09, 0.5, 0.1), Vector3(side * 0.375, 0.32, 0.13), Vector3.ZERO, 0.015)
		hull.rod(grey, 0.021, Vector3(side * 0.375, 0.55, 0.13), Vector3(side * 0.375, 1.6, 0.15))
		hull.rod(grey, 0.021, Vector3(side * 0.375, 1.6, 0.15), Vector3(side * 0.3, 1.7, 0.152))
	hull.rod(grey, 0.021, Vector3(-0.305, 1.7, 0.152), Vector3(0.305, 1.7, 0.152))
	hull.box(grey, Vector3(0.8, 0.4, 0.06), Vector3(0, 0.27, 0.15), Vector3.ZERO, 0.015)
	hull.box(dark, Vector3(0.56, 0.24, 0.07), Vector3(0, 0.9, 0.1), Vector3(4, 0, 0), 0.03)
	# In der Mitte bleibt es frei: Dort schaut man nach hinten hindurch.
	for x: float in [-0.3, -0.2, -0.1, 0.1, 0.2, 0.3]:
		hull.rod(steel, 0.0045, Vector3(x, 0.47, 0.152), Vector3(x, 1.7, 0.156), 6)
	for i in 5:
		hull.rod(steel, 0.0045, Vector3(-0.372, 0.6 + i * 0.19, 0.158), Vector3(0.372, 0.6 + i * 0.19, 0.158), 6)
	tail_look = Geo.material(Color(0.9, 0.05, 0.03), 0.3, 0.0, 0.8).duplicate()
	for side: float in [-1.0, 1.0]:
		hull.box(tail_look, Vector3(0.05, 0.022, 0.008), Vector3(side * 0.375, 0.5, 0.183), Vector3.ZERO, 0.003)
	# Zettelbrett und Bildschirm wie an der Ameise, siehe board() und display()
	hull.rod(steel, 0.016, Vector3(0.27, 0.93, -1.0), Vector3(0.27, 1.14, -1.0))
	hull.box(dark, Vector3(0.26, 0.36, 0.02), board().translated_local(Vector3(0, 0, -0.012)).origin, Vector3(-35, 0, 0), 0.005)
	hull.sheet(Geo.material(Color(0.93, 0.93, 0.9), 0.8), Vector2(0.23, 0.31), board().origin, Vector3(-35, 0, 0))
	hull.rod(steel, 0.014, Vector3(-0.3, 0.93, -1.02), Vector3(-0.3, 1.08, -1.02))
	hull.box(dark, Vector3(0.13, 0.19, 0.03), display().translated_local(Vector3(0, 0, -0.018)).origin, Vector3(-25, 0, 0), 0.01)
	# Schienen am Boden: Sie bleiben unten, wenn die Gabel steigt, und tragen Schere und Lastrollen.
	for side: float in [-0.19, 0.19]:
		for edge: float in [-0.062, 0.062]:
			hull.box(steel, Vector3(0.014, 0.024, FORK_TIP - 0.42), Vector3(side + edge, 0.034, (FORK_TIP + 0.12) / 2.0))
		for z: float in [AXLE_Z - 0.05, AXLE_Z + 0.05]:
			hull.cylinder(roller, 0.035, 0.09, Vector3(side, 0.035, z), Vector3(0, 0, 90), -1.0, 20)
			hull.cylinder(steel, 0.011, 0.134, Vector3(side, 0.035, z), Vector3(0, 0, 90))
	hull.instance(self)

	var wheel := Geo.new()
	wheel.cylinder(rubber, 0.125, 0.09, Vector3.ZERO, Vector3(0, 0, 90), -1.0, 28)
	wheel.cylinder(steel, 0.06, 0.095, Vector3.ZERO, Vector3(0, 0, 90))
	add_child(_drive)
	_drive.position = DRIVE
	wheel.instance(_drive)
	var column := Node3D.new()
	column.position = WHEEL
	column.rotation_degrees.x = WHEEL_TILT
	add_child(column)
	column.add_child(tiller)

	for side: float in [-1.0, 1.0]:
		for falls: bool in [false, true]:
			var arm := Node3D.new()
			arm.position = Vector3(side * (JOINT.x + (0.026 if falls else -0.026)), JOINT.y, JOINT.z)
			add_child(arm)
			var strut := Geo.new()
			strut.box(yellow, Vector3(0.036, 0.042, ARM - 0.02), Vector3(0, 0, ARM / 2.0), Vector3.ZERO, 0.012)
			strut.cylinder(steel, 0.034, 0.044, Vector3(0, 0, ARM / 2.0), Vector3(0, 0, 90), -1.0, 24)
			for z: float in [0.0, ARM]:
				strut.cylinder(steel, 0.021, 0.046, Vector3(0, 0, z), Vector3(0, 0, 90), -1.0, 20)
			strut.instance(arm)
			_arms.append(arm)
	for i in 3:
		var bar := Node3D.new()
		add_child(bar)
		var rod := Geo.new()
		rod.cylinder(steel, 0.02 if i == 0 else 0.014, JOINT.x * 2.0 + 0.1, Vector3.ZERO, Vector3(0, 0, 90), -1.0, 18)
		rod.instance(bar)
		_bars.append(bar)

	var forks := Geo.new()
	var paint := Wear.lacquer(Color(0.36, 0.37, 0.39), 0.0, {"reach": 0.3, "tender": 1.2, "salt": salt})
	for side: float in [-0.19, 0.19]:
		# Oben die Platte, seitlich zwei Wangen: Dazwischen verschwindet die Schere.
		forks.box(paint, Vector3(0.16, 0.014, FORK_TIP - 0.32), Vector3(side, 0.087, (FORK_TIP + 0.08) / 2.0), Vector3.ZERO, 0.004)
		for edge: float in [-0.076, 0.076]:
			forks.box(paint, Vector3(0.008, 0.04, FORK_TIP - 0.32), Vector3(side + edge, 0.066, (FORK_TIP + 0.08) / 2.0))
		forks.hull(steel, [Vector2(FORK_TIP - 0.12, 0.05), Vector2(FORK_TIP - 0.12, 0.094), Vector2(FORK_TIP - 0.07, 0.09), Vector2(FORK_TIP, 0.066),
				Vector2(FORK_TIP, 0.052)], 0.158, Vector3(side, 0, 0), 0.004, 0.004)
		forks.box(steel, Vector3(0.05, 0.003, FORK_TIP - 0.5), Vector3(side, 0.0955, (FORK_TIP + 0.2) / 2.0))
	forks.box(paint, Vector3(0.56, 0.12, 0.04), Vector3(0, 0.12, 0.215), Vector3.ZERO, 0.01)
	forks.instance(fork)
	point(0.0, 0.0)


static func board() -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-35.0)), Vector3(0.27, 1.22, -1.0))


static func display() -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-25.0)), Vector3(-0.3, 1.14, -1.0))
