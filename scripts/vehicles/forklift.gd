class_name Forklift
extends Vehicle
## Gegengewichtsstapler: starre Vorderachse, Hinterradlenkung, Hubmast vorn.

var _wheel: Node3D
var _rear: Array[Node3D] = []
var _mast: Node3D


func _build() -> void:
	title = "Gabelstapler"
	price = 4000
	max_forward = 4.4
	max_reverse = 3.4
	acceleration = 1.9
	braking = 4.6
	coasting = 1.3
	wheelbase = 1.3
	axle_z = -0.45
	max_steer = deg_to_rad(70.0)
	steer_speed = deg_to_rad(125.0)
	grip = 2.9
	seat = Vector3(0, 0.42, 0.3)
	eye_height = 1.28
	pose = &"sit"
	has_fork = true
	fork_max = 4.5
	load_z = -1.5
	hum_pitch = 0.85

	var yellow := Geo.material(Color(0.96, 0.62, 0.02), 0.35)
	var dark := Geo.material(Color(0.12, 0.13, 0.15), 0.6)
	var steel := Geo.material(Color(0.4, 0.42, 0.44), 0.35, 0.7)
	var screen := Geo.material(Color(1.0, 0.6, 0.05), 0.4, 0.0, 1.4)
	var red := Geo.material(Color(0.9, 0.08, 0.05), 0.4, 0.0, 1.0)
	var hull := Geo.new()
	hull.box(yellow, Vector3(1.04, 0.62, 0.62), Vector3(0, 0.6, 0.86), Vector3.ZERO, 0.1)
	hull.box(dark, Vector3(1.0, 0.26, 1.5), Vector3(0, 0.3, 0.2), Vector3.ZERO, 0.04)
	hull.box(yellow, Vector3(0.62, 0.32, 0.5), Vector3(0, 0.6, 0.42), Vector3.ZERO, 0.04)
	hull.box(yellow, Vector3(1.04, 0.42, 0.14), Vector3(0, 0.6, -0.5), Vector3.ZERO, 0.04)
	hull.box(dark, Vector3(0.94, 0.12, 0.2), Vector3(0, 0.86, -0.47), Vector3(-20, 0, 0), 0.03)
	hull.box(screen, Vector3(0.17, 0.09, 0.01), Vector3(0.3, 0.955, -0.42), Vector3(-35, 0, 0))
	# Sitz
	hull.box(dark, Vector3(0.48, 0.12, 0.46), Vector3(0, 0.82, 0.36), Vector3.ZERO, 0.04)
	hull.box(dark, Vector3(0.46, 0.58, 0.12), Vector3(0, 1.14, 0.62), Vector3(10, 0, 0), 0.04)
	hull.rod(dark, 0.03, Vector3(0, 0.6, -0.42), Vector3(0, 0.98, -0.2))
	# Schutzdach
	for x: float in [-0.47, 0.47]:
		hull.rod(dark, 0.028, Vector3(x, 0.75, -0.5), Vector3(x, 2.08, -0.28))
		hull.rod(dark, 0.028, Vector3(x, 0.85, 0.95), Vector3(x, 2.08, 0.72))
		hull.box(dark, Vector3(0.06, 0.06, 1.06), Vector3(x, 2.1, 0.22), Vector3.ZERO, 0.015)
	for i in 7:
		hull.box(dark, Vector3(0.94, 0.03, 0.05), Vector3(0, 2.11, -0.28 + i * 0.165))
	hull.cylinder(red, 0.05, 0.1, Vector3(0.3, 2.19, 0.6))
	hull.instance(body)

	_wheel = Node3D.new()
	_wheel.position = Vector3(0, 1.0, -0.19)
	_wheel.rotation_degrees.x = 32
	body.add_child(_wheel)
	var ring := Geo.new()
	ring.ring(dark, 0.165, 0.017, Vector3.ZERO)
	ring.box(dark, Vector3(0.32, 0.02, 0.05), Vector3.ZERO, Vector3.ZERO, 0.006)
	ring.cylinder(dark, 0.022, 0.07, Vector3(-0.13, 0.05, 0.09))
	ring.instance(_wheel)

	for x: float in [-0.47, 0.47]:
		_tire(Vector3(x, 0.26, axle_z), 0.26)
		_rear.append(_tire(Vector3(x * 0.95, 0.21, axle_z + wheelbase), 0.21))

	# Mast: äußerer Rahmen fest, innerer fährt halb so hoch mit.
	var outer := Geo.new()
	_mast = Node3D.new()
	add_child(_mast)
	var inner := Geo.new()
	for x: float in [-0.33, 0.33]:
		outer.box(steel, Vector3(0.09, 2.2, 0.12), Vector3(x, 1.18, -0.7), Vector3.ZERO, 0.01)
		inner.box(steel, Vector3(0.06, 2.15, 0.09), Vector3(x * 0.8, 1.18, -0.72), Vector3.ZERO, 0.01)
	outer.box(steel, Vector3(0.7, 0.08, 0.08), Vector3(0, 0.2, -0.68))
	inner.box(steel, Vector3(0.56, 0.08, 0.06), Vector3(0, 2.2, -0.72))
	outer.instance(self, "MastOuter")
	inner.instance(_mast)
	var forks := Geo.new()
	for x: float in [-0.21, 0.21]:
		forks.box(steel, Vector3(0.11, 0.045, 1.15), Vector3(x, 0.06, -1.42), Vector3.ZERO, 0.012)
		forks.box(steel, Vector3(0.11, 0.55, 0.05), Vector3(x, 0.3, -0.85), Vector3.ZERO, 0.012)
	for y: float in [0.16, 0.5]:
		forks.box(dark, Vector3(0.86, 0.08, 0.05), Vector3(0, y, -0.81), Vector3.ZERO, 0.01)
	for x: float in [-0.4, -0.2, 0.2, 0.4]:
		forks.box(dark, Vector3(0.03, 0.6, 0.03), Vector3(x, 0.8, -0.81))
	forks.box(dark, Vector3(0.83, 0.03, 0.03), Vector3(0, 1.1, -0.81))
	forks.instance(fork)
	Geo.collider(self, Vector3(1.06, 1.9, 1.96), Vector3(0, 1.05, 0.2))


func _tire(at: Vector3, radius: float) -> Node3D:
	var node := Node3D.new()
	node.position = at
	add_child(node)
	var geo := Geo.new()
	geo.cylinder(Geo.material(Color(0.04, 0.04, 0.045), 0.9), radius, 0.2, Vector3.ZERO, Vector3(0, 0, 90), -1.0, 24)
	geo.cylinder(Geo.material(Color(0.9, 0.88, 0.82), 0.5), radius * 0.55, 0.21, Vector3.ZERO, Vector3(0, 0, 90), -1.0, 12)
	geo.instance(node)
	return node


func _animate(_delta: float) -> void:
	_wheel.rotation.y = steer * 3.0
	for wheel in _rear:
		wheel.rotation.y = -steer
	_mast.position.y = fork_height / 2.0
