class_name Bicycle
extends Vehicle
## Lagerfahrrad mit Holzkiste: leicht, schnell, legt sich in die Kurve.

const WHEEL_RADIUS := 0.33
## Mitte des Vorderrads am Boden, von dort aus der Fuß des Steuerrohrs und seine Richtung.
const AXLE := Vector3(0, 0, -0.58)
const HEAD := Vector3(0, 0.7, 0.13)
const HEAD_AXIS := Vector3(0, 0.35, 0.22)

var pedal_angle := 0.0
var front: Node3D
## Tacho am Lenker, sobald der Motor ausgebaut ist; siehe Tuning.
var display: Label3D
## Halterung am Lenker: Pfeil und Entfernung zum nächsten Schritt.
var _phone := VehicleScreen.create(Vector2(0.15, 0.085), 0.06)
var _arrow: MeshInstance3D
var _goal := Vector3.ZERO
var _whirr: AudioStreamPlayer3D
var _push := 0.0
var _cranks: Node3D
var _stand: Node3D
var _lean := 0.0
## Eingesammelte Päckchen in der Holzkiste.
var _load: Array[MeshInstance3D] = []


func _build() -> void:
	title = "Fahrrad"
	_set_drive(Balance.BICYCLE)
	wheelbase = 1.08
	shades = [Rect2(-0.15, 0.13, 0.3, 0.74), Rect2(-0.15, -0.95, 0.3, 0.74), Rect2(-0.4, -0.95, 0.8, 1.9)]
	axle_z = 0.5
	tracks = [Vector3(0, 0.5, 0.032)]
	seat = Vector3(0, 0, 0.27)
	eye_height = 1.62
	hip = Vector3(0, 1.03, 0.27)
	lean = 0.45
	has_motor = false
	hum_pitch = 0.9
	_whirr = Noises.loop(self, &"whirr")

	var black := Geo.material(Color(0.045, 0.05, 0.055), 0.3, 0.3)
	var green := Geo.material(Color(0.35, 0.8, 0.12), 0.4)
	var chrome := Geo.material(Color(0.75, 0.76, 0.78), 0.2, 0.9)
	var wood := Geo.textured("wood", Color(1.0, 0.84, 0.62), 1.6)
	var rubber := Geo.material(Color(0.04, 0.04, 0.045), 0.75)
	var steel := Geo.material(Color(0.3, 0.3, 0.32), 0.4, 0.8)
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
	# Sattel: hinten breit, vorn schmal, auf zwei Federn
	frame.sphere(rubber, 0.1, saddle + Vector3(0, 0.03, 0.07), Vector3(0.9, 0.34, 0.85), 20)
	frame.sphere(rubber, 0.1, saddle + Vector3(0, 0.032, -0.02), Vector3(0.36, 0.28, 1.35), 20)
	for side: float in [-0.05, 0.05]:
		frame.rod(chrome, 0.014, saddle + Vector3(side, -0.05, 0.1), saddle + Vector3(side, 0.02, 0.1))
	frame.rod(chrome, 0.007, saddle + Vector3(-0.05, -0.045, 0.1), saddle + Vector3(0.05, -0.045, 0.1))
	frame.rod(chrome, 0.007, saddle + Vector3(0, -0.045, 0.1), saddle + Vector3(0, -0.03, -0.01))
	# Kette mit Schutz, hinteres Schutzblech
	frame.rod(steel, 0.005, crank + Vector3(0.05, 0.072, 0), rear + Vector3(0.05, 0.03, 0))
	frame.rod(steel, 0.005, crank + Vector3(0.05, -0.072, 0), rear + Vector3(0.05, -0.03, 0))
	frame.box(black, Vector3(0.012, 0.06, 0.4), Vector3(0.063, 0.365, 0.26), Vector3.ZERO, 0.005)
	_mudguard(frame, black, rear, -70, 100)
	# Gepäckträger mit Holzkiste
	frame.box(black, Vector3(0.14, 0.02, 0.4), Vector3(0, 0.72, 0.6))
	frame.box(wood, Vector3(0.36, 0.02, 0.44), Vector3(0, 0.74, 0.64))
	for side: float in [-1.0, 1.0]:
		frame.rod(black, 0.007, rear + Vector3(side * 0.06, 0, 0), Vector3(side * 0.06, 0.715, 0.76))
		frame.rod(black, 0.007, rear + Vector3(side * 0.06, 0, 0), Vector3(side * 0.06, 0.715, 0.5))
		# Zwei Bretter je Seite mit Fuge, innen Eckleisten
		for y: float in [0.782, 0.872]:
			frame.box(wood, Vector3(0.018, 0.082, 0.44), Vector3(side * 0.18, y, 0.64), Vector3.ZERO, 0.004)
			frame.box(wood, Vector3(0.378, 0.082, 0.018), Vector3(0, y, 0.64 + side * 0.229), Vector3.ZERO, 0.004)
			for end: float in [-1.0, 1.0]:
				for x: float in [0.155, 0.12]:
					frame.sphere(steel, 0.0045, Vector3(end * x, y, 0.64 + side * 0.238), Vector3.ONE, 6)
		for end: float in [-1.0, 1.0]:
			frame.box(wood, Vector3(0.024, 0.165, 0.024), Vector3(side * 0.159, 0.83, 0.64 + end * 0.208))
	# Rücklicht
	frame.box(black, Vector3(0.09, 0.045, 0.02), Vector3(0, 0.7, 0.81), Vector3.ZERO, 0.006)
	frame.box(Geo.material(Color(0.9, 0.05, 0.03), 0.25, 0.0, 1.2), Vector3(0.078, 0.034, 0.012), Vector3(0, 0.7, 0.82), Vector3.ZERO, 0.004)
	frame.instance(body)
	# Seitenständer; klappt beim Fahren nach hinten.
	_stand = Node3D.new()
	_stand.position = Vector3(-0.06, 0.3, 0.3)
	body.add_child(_stand)
	var stand := Geo.new()
	stand.rod(chrome, 0.009, Vector3.ZERO, Vector3(-0.13, -0.272, 0.02))
	stand.sphere(rubber, 0.014, Vector3(-0.13, -0.27, 0.02))
	stand.instance(_stand)

	wheels.append(_spoked_wheel(body, rear))
	front = Node3D.new()
	front.position = AXLE
	body.add_child(front)
	wheels.append(_spoked_wheel(front, Vector3(0, WHEEL_RADIUS, 0)))
	var steering := Geo.new()
	var top := Vector3(0, 1.05, 0.35)
	for side: float in [-0.05, 0.05]:
		steering.rod(chrome, 0.012, Vector3(side, WHEEL_RADIUS, 0), Vector3(side, 0.72, 0.13))
	steering.rod(black, 0.018, Vector3(0, 0.7, 0.13), top)
	for side: float in [-1.0, 1.0]:
		steering.rod(black, 0.013, top, top + Vector3(side * 0.18, 0.06, -0.05))
		steering.rod(black, 0.013, top + Vector3(side * 0.18, 0.06, -0.05), top + Vector3(side * 0.32, 0.035, 0.06))
		# Griffe, Bremshebel
		steering.rod(Geo.material(Color(0.13, 0.08, 0.05), 0.8), 0.019, top + Vector3(side * 0.225, 0.052, -0.014), top + Vector3(side * 0.324, 0.0345, 0.063))
		steering.rod(chrome, 0.005, top + Vector3(side * 0.2, 0.05, -0.06), top + Vector3(side * 0.31, 0.02, 0.0))
		# Bremszug im Bogen zum Gabelkopf
		var from := top + Vector3(side * 0.2, 0.05, -0.03)
		var last := from
		for i in range(1, 9):
			var next := from.bezier_interpolate(top + Vector3(side * 0.16, 0.06, -0.2), Vector3(side * 0.03, 0.95, 0.0), Vector3(side * 0.02, 0.72, 0.1), i / 8.0)
			steering.rod(rubber, 0.0035, last, next, 6)
			last = next
	# Scheinwerfer, Klingel, Schutzblech
	steering.cylinder(black, 0.045, 0.07, Vector3(0, 0.8, 0.07), Vector3(90, 0, 0))
	steering.cylinder(Geo.material(Color(1.0, 0.95, 0.85), 0.2, 0.0, 1.5), 0.036, 0.074, Vector3(0, 0.8, 0.067), Vector3(90, 0, 0))
	steering.sphere(chrome, 0.026, top + Vector3(0.09, 0.05, -0.02), Vector3(1, 0.7, 1))
	# Halterung mit Bildschirm, zum Fahrer geneigt
	var phone := top + Vector3(0, 0.12, -0.2)
	steering.rod(black, 0.009, top + Vector3(0, 0, -0.01), phone + Vector3(0, -0.02, -0.01))
	steering.box(rubber, Vector3(0.166, 0.101, 0.016), phone, Vector3(-35, 0, 0), 0.007)
	steering.box(Geo.material(Color(0.02, 0.09, 0.14), 0.25, 0.0, 0.6), Vector3(0.15, 0.085, 0.002), phone + Vector3(0, 0, 0.008).rotated(Vector3.RIGHT, deg_to_rad(-35)), Vector3(-35, 0, 0))
	_phone.position = phone + Vector3(0, 0, 0.0095).rotated(Vector3.RIGHT, deg_to_rad(-35))
	_phone.rotation_degrees.x = -35
	front.add_child(_phone)
	panels = {_phone: _phone.size}
	var arrow := Geo.new()
	var lit := Geo.material(VehicleScreen.ORANGE, 0.4, 0.0, 0.5)
	arrow.box(lit, Vector3(0.007, 0.036, 0.0006), Vector3(0, -0.001, 0))
	for side: float in [-1.0, 1.0]:
		arrow.box(lit, Vector3(0.007, 0.024, 0.0006), Vector3(side * 0.0062, 0.0105, 0), Vector3(0, 0, side * 45))
	_arrow = arrow.instance(_phone, "Arrow")
	_arrow.position = Vector3(-0.042, 0.0, 0.001)
	_arrow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	show_way({})
	_mudguard(steering, black, Vector3(0, WHEEL_RADIUS, 0), -30, 110)
	steering.instance(front)
	_add_beam(front, Vector3(0, 0.8, -0.1), -9.0)
	_add_tail(Vector3(0, 0.6, 1.0))
	hands = [_grip(front, top + Vector3(-0.275, 0.05, 0.025)), _grip(front, top + Vector3(0.275, 0.05, 0.025))]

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


## Schutzblech als Bogen um die Nabe; 0 Grad ist oben, positiv geht es nach hinten hinunter.
func _mudguard(geo: Geo, mat: Material, hub: Vector3, from: int, to: int) -> void:
	for degrees in range(from, to + 1, 7):
		var angle := deg_to_rad(degrees)
		geo.box(mat, Vector3(0.056, 0.004, 0.048), hub + Vector3(0, cos(angle), sin(angle)) * 0.362, Vector3(degrees, 0, 0))
	var end := deg_to_rad(to - 15)
	for side: float in [-0.028, 0.028]:
		geo.rod(Geo.material(Color(0.75, 0.76, 0.78), 0.2, 0.9), 0.0025, hub + Vector3(side * 1.5, 0, 0), hub + Vector3(side, cos(end) * 0.362, sin(end) * 0.362), 6)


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
	# Speichenreflektoren
	for side: float in [-1.0, 1.0]:
		geo.box(Geo.material(Color(1.0, 0.45, 0.05), 0.25, 0.0, 0.4), Vector3(0.012, 0.03, 0.08), Vector3(0, side * 0.21, 0), Vector3.ZERO, 0.005)
	geo.instance(node)
	return node


func show_parcels(count: int) -> void:
	while _load.size() > count:
		_load.pop_back().queue_free()
	while _load.size() < count:
		var i := _load.size()
		var box := Parcels.box_of(0.15)
		# Zwei mal zwei nebeneinander, das fünfte obendrauf.
		box.position = Vector3(0, 0.915, 0.64) if i == 4 else Vector3((i % 2 - 0.5) * 0.165, 0.805, 0.64 + (i / 2 - 0.5) * 0.2)
		box.rotation.y = [0.05, -0.08, 0.1, -0.04, 0.5][i]
		body.add_child(box)
		_load.append(box)


func show_way(step: Dictionary) -> void:
	_arrow.visible = not step.is_empty()
	if step.is_empty():
		_phone.show_page(pause_note.page if pause_note.free else {"head": "NORDHUB", "big": "Frei", "rows": [["kein Ziel", &""]]})
		return
	_goal = step.at
	var far := Vector2(_goal.x - global_position.x, _goal.z - global_position.z).length()
	# Dieselben Zeichen wie am Wegweiser: der Schritt, bei Ware eine Kiste in ihrer Farbe mit dem Namen darunter.
	var ware: bool = step.good != &""
	var next := {"sign": step.sign if step.sign != &"" else &"kiste", "big": "%d m" % roundi(far),
			"rows": [[" ".join([step.note, Goods.title(step.good)]).strip_edges(), step.good]] if ware else [[step.note, &""]]}
	if ware:
		next["tint"] = Goods.mark(step.good)
	_phone.show_page(next)


func _animate(delta: float) -> void:
	# Gelenkt wird um das schräge Steuerrohr, sonst löst sich der Lenker vom Rahmen.
	var turned := Basis(HEAD_AXIS.normalized(), steer)
	front.transform = Transform3D(turned, AXLE + HEAD - turned * HEAD)
	if _arrow.visible:
		var way := front.global_transform.affine_inverse() * _goal
		_arrow.rotation.z = atan2(-way.x, -way.z)
	if is_instance_valid(display):
		display.text = str(roundi(absf(speed) * 3.6))
	for wheel in wheels:
		wheel.rotation.x = wrapf(wheel.rotation.x - speed / WHEEL_RADIUS * delta, -PI, PI)
	var pedals := driver != null and driver.can_move() and Input.is_action_pressed("move_forward")
	# Der Motor hilft nur, solange man tritt.
	_push = move_toward(_push, 1.0 if pedals and is_instance_valid(display) else 0.0, delta * 2.5)
	var pace := clampf(absf(speed) / max_forward, 0.0, 1.2)
	_whirr.pitch_scale = 0.55 + 0.75 * pace
	Noises.set_level(_whirr, _push * (0.3 + 0.7 * minf(pace, 1.0)))
	if pedals:
		pedal_angle = wrapf(pedal_angle - speed * 1.5 * delta, -PI, PI)
	_cranks.rotation.x = pedal_angle
	# Schräglage wie in echt: tan(Winkel) = v² / (r·g); abgestellt lehnt es auf dem Ständer.
	# Bei großem Lenkeinschlag beugt sich der Fahrer vor, damit beide Hände am Griff bleiben.
	lean = 0.45 + 0.4 * absf(steer) / max_steer
	# Das Auge bleibt weiter hinten als der Kopf, sonst liegt der Lenker unter dem Bildrand.
	eye_reach = 0.12 * sin(lean)
	var tilt := atan(speed * speed * tan(steer) / wheelbase / 9.8) if driver else 0.09
	_stand.rotation.x = lerpf(_stand.rotation.x, deg_to_rad(-85.0) if driver else 0.0, 1.0 - exp(-10.0 * delta))
	_lean = lerpf(_lean, tilt, 1.0 - exp(-9.0 * delta))
	body.rotation.z = _lean
