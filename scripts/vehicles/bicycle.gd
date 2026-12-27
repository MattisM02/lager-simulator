class_name Bicycle
extends Vehicle
## Lagerfahrrad mit Holzkiste: leicht, schnell, legt sich in die Kurve.

const WHEEL_RADIUS := 0.33

var pedal_angle := 0.0
var _front: Node3D
var _wheels: Array[Node3D] = []
var _cranks: Node3D
var _lean := 0.0


func _build() -> void:
	title = "Fahrrad"
	max_forward = 6.4
	max_reverse = 0.9
	acceleration = 2.6
	braking = 6.0
	coasting = 0.55
	wheelbase = 1.08
	shades = [Rect2(-0.15, 0.13, 0.3, 0.74), Rect2(-0.15, -0.95, 0.3, 0.74), Rect2(-0.4, -0.95, 0.8, 1.9)]
	axle_z = 0.5
	max_steer = deg_to_rad(48.0)
	steer_speed = deg_to_rad(130.0)
	grip = 4.6
	seat = Vector3(0, 0, 0.27)
	eye_height = 1.62
	hip = Vector3(0, 1.03, 0.27)
	lean = 0.45
	hum_pitch = 2.2

	var black := Geo.material(Color(0.045, 0.05, 0.055), 0.3, 0.3)
	var green := Geo.material(Color(0.35, 0.8, 0.12), 0.4)
	var chrome := Geo.material(Color(0.75, 0.76, 0.78), 0.2, 0.9)
	var wood := Geo.textured("wood", Color(0.85, 0.62, 0.42), 1.6)
	var rear := Vector3(0, WHEEL_RADIUS, 0.5)
	var crank := Vector3(0, 0.29, 0.06)
	var head := Vector3(0, 0.82, -0.4)
	var saddle := Vector3(0, 0.88, 0.27)
	var frame := Geo.new()
	frame.rod(black, 0.024, head, crank)
	frame.rod(green, 0.026, head.lerp(crank, 0.25), head.lerp(crank, 0.45))
	frame.rod(black, 0.02, crank, saddle)
	for side: float in [-0.05, 0.05]:
		frame.rod(black, 0.011, crank + Vector3(side, 0, 0), rear + Vector3(side, 0, 0))
		frame.rod(black, 0.011, saddle + Vector3(side * 0.4, -0.15, 0), rear + Vector3(side, 0, 0))
	frame.box(black, Vector3(0.17, 0.06, 0.26), saddle + Vector3(0, 0.03, 0.02), Vector3.ZERO, 0.025)
	# Gepäckträger mit Holzkiste
	frame.box(black, Vector3(0.14, 0.02, 0.4), Vector3(0, 0.72, 0.6))
	frame.box(wood, Vector3(0.36, 0.02, 0.44), Vector3(0, 0.74, 0.64))
	for side: float in [-1.0, 1.0]:
		frame.box(wood, Vector3(0.02, 0.17, 0.44), Vector3(side * 0.18, 0.82, 0.64), Vector3.ZERO, 0.004)
		frame.box(wood, Vector3(0.38, 0.17, 0.02), Vector3(0, 0.82, 0.64 + side * 0.22), Vector3.ZERO, 0.004)
	frame.instance(body)

	_wheels.append(_spoked_wheel(body, rear))
	_front = Node3D.new()
	_front.position = Vector3(0, 0, -0.58)
	body.add_child(_front)
	_wheels.append(_spoked_wheel(_front, Vector3(0, WHEEL_RADIUS, 0)))
	var steering := Geo.new()
	var top := Vector3(0, 1.06, 0.24)
	for side: float in [-0.05, 0.05]:
		steering.rod(chrome, 0.012, Vector3(side, WHEEL_RADIUS, 0), Vector3(side, 0.72, 0.13))
	steering.rod(black, 0.018, Vector3(0, 0.7, 0.13), top)
	for side: float in [-1.0, 1.0]:
		steering.rod(black, 0.013, top, top + Vector3(side * 0.18, 0.06, -0.05))
		steering.rod(black, 0.013, top + Vector3(side * 0.18, 0.06, -0.05), top + Vector3(side * 0.29, 0.03, 0.14))
		# Griffe, Bremshebel
		steering.rod(Geo.material(Color(0.13, 0.08, 0.05), 0.8), 0.019, top + Vector3(side * 0.24, 0.044, 0.05), top + Vector3(side * 0.292, 0.03, 0.145))
		steering.rod(chrome, 0.005, top + Vector3(side * 0.2, 0.05, -0.03), top + Vector3(side * 0.3, 0.02, 0.07))
	# Scheinwerfer, Klingel, Schutzblech
	steering.cylinder(black, 0.045, 0.07, Vector3(0, 0.8, 0.07), Vector3(90, 0, 0))
	steering.cylinder(Geo.material(Color(1.0, 0.95, 0.85), 0.2, 0.0, 1.5), 0.036, 0.074, Vector3(0, 0.8, 0.067), Vector3(90, 0, 0))
	steering.sphere(chrome, 0.026, top + Vector3(0.09, 0.05, -0.02), Vector3(1, 0.7, 1))
	for i in 7:
		var angle := deg_to_rad(-20.0 + i * 20.0)
		steering.box(black, Vector3(0.055, 0.004, 0.13), Vector3(0, WHEEL_RADIUS + cos(angle) * 0.365, sin(angle) * 0.365), Vector3(rad_to_deg(angle), 0, 0))
	steering.instance(_front)
	hands = [_grip(_front, top + Vector3(-0.28, 0.05, 0.11)), _grip(_front, top + Vector3(0.28, 0.05, 0.11))]

	_cranks = Node3D.new()
	_cranks.position = crank
	body.add_child(_cranks)
	var cranks := Geo.new()
	for side: float in [-1.0, 1.0]:
		cranks.box(chrome, Vector3(0.015, 0.17, 0.025), Vector3(side * 0.08, side * 0.085, 0))
		cranks.box(black, Vector3(0.1, 0.02, 0.07), Vector3(side * 0.14, side * 0.17, 0))
	cranks.cylinder(chrome, 0.08, 0.01, Vector3(0.05, 0, 0), Vector3(0, 0, 90))
	cranks.instance(_cranks)
	feet = [_grip(_cranks, Vector3(-0.13, -0.16, 0)), _grip(_cranks, Vector3(0.13, 0.18, 0))]
	Geo.collider(self, Vector3(0.44, 1.2, 1.7), Vector3(0, 0.72, 0))


func _spoked_wheel(parent: Node3D, at: Vector3) -> Node3D:
	var node := Node3D.new()
	node.position = at
	parent.add_child(node)
	var chrome := Geo.material(Color(0.75, 0.76, 0.78), 0.2, 0.9)
	var geo := Geo.new()
	geo.ring(Geo.material(Color(0.04, 0.04, 0.045), 0.9), WHEEL_RADIUS - 0.02, 0.02, Vector3.ZERO, Vector3(0, 0, 90))
	geo.ring(chrome, WHEEL_RADIUS - 0.045, 0.008, Vector3.ZERO, Vector3(0, 0, 90))
	geo.cylinder(chrome, 0.025, 0.08, Vector3.ZERO, Vector3(0, 0, 90))
	for i in 9:
		var spoke := Vector3(0, cos(i * PI / 9), sin(i * PI / 9)) * (WHEEL_RADIUS - 0.045)
		geo.rod(chrome, 0.0025, -spoke, spoke)
	geo.instance(node)
	return node


func _animate(delta: float) -> void:
	_front.rotation.y = steer
	for wheel in _wheels:
		wheel.rotation.x = wrapf(wheel.rotation.x - speed / WHEEL_RADIUS * delta, -PI, PI)
	if driver and driver.has_control() and Input.is_action_pressed("move_forward"):
		pedal_angle = wrapf(pedal_angle - speed * 1.5 * delta, -PI, PI)
	_cranks.rotation.x = pedal_angle
	# Schräglage wie in echt: tan(Winkel) = v² / (r·g); abgestellt lehnt es auf dem Ständer.
	# Bei großem Lenkeinschlag beugt sich der Fahrer vor, damit beide Hände am Griff bleiben.
	lean = 0.45 + 0.4 * absf(steer) / max_steer
	var tilt := atan(speed * speed * tan(steer) / wheelbase / 9.8) if driver else -0.09
	_lean = lerpf(_lean, tilt, 1.0 - exp(-9.0 * delta))
	body.rotation.z = _lean
