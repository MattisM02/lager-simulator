class_name PalletJack
extends Vehicle
## BT: Niederhubwagen mit Standplattform. Haube und Antrieb vorn, Gabel hinter dem Fahrer.

var _wheel: Node3D


func _build() -> void:
	title = "BT"
	price = 1500
	max_forward = 3.6
	max_reverse = 2.2
	acceleration = 2.4
	braking = 5.0
	coasting = 1.6
	wheelbase = 1.75
	axle_z = 1.05
	max_steer = deg_to_rad(78.0)
	steer_speed = deg_to_rad(170.0)
	grip = 3.4
	seat = Vector3(0, 0.16, -0.12)
	eye_height = 1.62
	has_fork = true
	fork_max = 0.2
	load_z = 0.86
	hum_pitch = 1.25

	var yellow := Geo.material(Color(0.96, 0.62, 0.02), 0.35)
	var dark := Geo.material(Color(0.13, 0.15, 0.18), 0.6)
	var steel := Geo.material(Color(0.55, 0.56, 0.58), 0.35, 0.7)
	var red := Geo.material(Color(0.75, 0.05, 0.04), 0.45)
	var rubber := Geo.material(Color(0.04, 0.04, 0.045), 0.9)
	var hull := Geo.new()
	hull.box(yellow, Vector3(0.76, 0.56, 0.6), Vector3(0, 0.52, -0.78), Vector3.ZERO, 0.08)
	hull.box(dark, Vector3(0.8, 0.2, 0.68), Vector3(0, 0.17, -0.78), Vector3.ZERO, 0.05)
	hull.box(dark, Vector3(0.6, 0.03, 0.34), Vector3(0, 0.81, -0.8), Vector3.ZERO, 0.01)
	hull.box(red, Vector3(0.13, 0.05, 0.07), Vector3(0.24, 0.83, -0.6), Vector3.ZERO, 0.01)
	hull.box(dark, Vector3(0.76, 0.1, 0.5), Vector3(0, 0.11, -0.22), Vector3.ZERO, 0.02)
	# Rückenlehne
	hull.box(yellow, Vector3(0.76, 0.7, 0.07), Vector3(0, 0.45, 0.16), Vector3.ZERO, 0.03)
	hull.box(dark, Vector3(0.4, 0.42, 0.09), Vector3(0, 1.0, 0.14), Vector3(6, 0, 0), 0.04)
	# Klemmbrett mit Auftragszettel
	hull.rod(steel, 0.018, Vector3(0.27, 0.8, -0.95), Vector3(0.27, 1.12, -0.95))
	hull.box(dark, Vector3(0.26, 0.36, 0.02), Vector3(0.27, 1.2, -0.95), Vector3(-35, 0, 0), 0.005)
	hull.box(Geo.material(Color(0.93, 0.93, 0.9), 0.9), Vector3(0.22, 0.3, 0.006), Vector3(0.27, 1.208, -0.937), Vector3(-35, 0, 0))
	hull.rod(dark, 0.045, Vector3(0, 0.78, -0.8), Vector3(0, 1.0, -0.62))
	hull.cylinder(rubber, 0.13, 0.1, Vector3(0, 0.13, -0.8), Vector3(0, 0, 90))
	hull.instance(body)

	_wheel = Node3D.new()
	_wheel.position = Vector3(0, 1.02, -0.6)
	_wheel.rotation_degrees.x = 38
	body.add_child(_wheel)
	var green := Geo.material(Color(0.02, 0.42, 0.2), 0.45)
	var handle := Geo.new()
	handle.ring(dark, 0.16, 0.024, Vector3.ZERO)
	handle.box(dark, Vector3(0.14, 0.05, 0.2), Vector3.ZERO, Vector3.ZERO, 0.02)
	for side: float in [-1.0, 1.0]:
		handle.box(green, Vector3(0.065, 0.065, 0.13), Vector3(side * 0.16, 0, 0), Vector3.ZERO, 0.025)
	handle.instance(_wheel)

	var forks := Geo.new()
	for side: float in [-0.19, 0.19]:
		forks.box(yellow, Vector3(0.16, 0.05, 1.2), Vector3(side, 0.07, 0.8), Vector3.ZERO, 0.015)
		forks.box(steel, Vector3(0.12, 0.045, 0.14), Vector3(side, 0.06, 1.42), Vector3(8, 0, 0), 0.015)
	forks.box(yellow, Vector3(0.6, 0.2, 0.06), Vector3(0, 0.15, 0.2), Vector3.ZERO, 0.015)
	forks.instance(fork)
	Geo.collider(self, Vector3(0.78, 1.0, 1.24), Vector3(0, 0.56, -0.44))


func _animate(_delta: float) -> void:
	_wheel.rotation.y = steer * 0.9
