class_name Tuning
## Macht Ausbauten an den Fahrzeugen sichtbar: Motorstufen am Aufbau, Hydraulikstufen an der Gabel.

## [Ausbau, Stufe, was dazukommt]
const STEPS := [
	[&"bahn", 1, "Die Förderbahn läuft: Kisten fahren jetzt über der Fahrgasse."],
	[&"rad_tempo", 1, "Neu: Zierstreifen"], [&"rad_tempo", 2, "Das Fahrrad ist jetzt ein E-Bike."], [&"rad_tempo", 3, "Neu: Unterbodenlicht"],
]
## Was mit den drei Stufen von Motor und Hub an Ameise, Stapler und BT dazukommt.
const MOTOR := ["Neu: Zierstreifen", "Neu: Chrom", "Neu: Unterbodenlicht"]
const LIFT := ["Neu: goldene Hydraulik", "Neu: Lichtkanten an der Gabel", "Neu: goldene Gabel"]
const ICE := Color(0.25, 0.65, 1.0)

static var _halo: StandardMaterial3D


## Meldung zu einer gerade gekauften Stufe, leer, wenn man nichts davon sieht.
static func news(id: StringName, count: int) -> String:
	for step: Array in STEPS:
		if step[0] == id and step[1] == count:
			return step[2]
	for looks: Array in ([MOTOR] if id.ends_with("_tempo") else [LIFT] if id.ends_with("_hub") else []):
		return looks[count - 1]
	if id == &"schulung":
		return Crew.news(count)
	var worn: String = Avatar.NEWS.get(id, {}).get(count, "")
	return Words.of("Du trägst jetzt %s.") % worn if worn != "" else ""


## Baut die Teile für diese Stufen (0 bis 3) an; bisherige verschwinden.
static func fit(vehicle: Vehicle, motor: int, lift: int) -> void:
	if not vehicle.has_fork:
		lift = 0
	if vehicle.tuned == Vector2i(motor, lift):
		return
	vehicle.tuned = Vector2i(motor, lift)
	for part: Node in vehicle.extras:
		part.queue_free()
	vehicle.extras.clear()
	if vehicle is Bicycle:
		_bike(vehicle, motor)
		return
	var heavy := vehicle is Forklift
	var body := Geo.new()
	var fork := Geo.new()
	if motor >= 1:
		_stripes(body, heavy)
	if motor >= 2:
		_chrome(body, vehicle, heavy)
	if motor >= 3:
		_underglow(body, vehicle, heavy)
	var gold := Geo.material(Color(1.0, 0.72, 0.2), 0.3, 0.6, 0.12)
	if lift >= 1:
		for side: float in [-1.0, 1.0]:
			if heavy:
				body.cylinder(gold, 0.035, 1.46, Vector3(side * 0.4, 0.95, -0.61))
			else:
				fork.cylinder(gold, 0.028, 0.34, Vector3(side * 0.24, 0.3, 0.215))
				fork.box(gold, Vector3(0.09, 0.03, 0.05), Vector3(side * 0.24, 0.265, 0.215), Vector3.ZERO, 0.006)
	if lift >= 2:
		var line := Geo.material(ICE, 0.4, 0.0, 2.4)
		for side: float in [-1.0, 1.0]:
			if heavy:
				fork.box(line, Vector3(0.006, 0.014, 1.0), Vector3(side * 0.268, 0.062, -1.38))
			else:
				fork.box(line, Vector3(0.006, 0.014, 1.1 + vehicle.reach), Vector3(side * 0.273, 0.072, 0.83 + vehicle.reach / 2))
	if lift >= 3:
		for side: float in [-1.0, 1.0]:
			if heavy:
				fork.box(gold, Vector3(0.112, 0.004, 1.08), Vector3(side * 0.21, 0.085, -1.44))
				fork.box(gold, Vector3(0.112, 0.46, 0.004), Vector3(side * 0.21, 0.33, -0.877))
			else:
				fork.box(gold, Vector3(0.155, 0.004, 1.12 + vehicle.reach), Vector3(side * 0.19, 0.098, 0.8 + vehicle.reach / 2))
	if motor >= 1 or lift >= 1:
		_add(vehicle, body, vehicle.body)
	if lift >= (2 if heavy else 1):
		_add(vehicle, fork, vehicle.fork)


static func _add(vehicle: Vehicle, geo: Geo, parent: Node3D) -> void:
	vehicle.extras.append(geo.instance(parent, "Tuning"))


static func _stripes(geo: Geo, heavy: bool) -> void:
	var blue := Geo.material(Color(0.02, 0.1, 0.45), 0.35)
	var white := Geo.material(Color(0.92, 0.92, 0.9), 0.4)
	for side: float in [-1.0, 1.0]:
		if heavy:
			geo.box(blue, Vector3(0.006, 0.05, 0.46), Vector3(side * 0.522, 0.83, 0.81))
			geo.box(white, Vector3(0.006, 0.014, 0.46), Vector3(side * 0.522, 0.79, 0.81))
			# Zwei Streifen über das Heckgewicht: So sieht man sie von hinten und von oben.
			geo.box(blue, Vector3(0.13, 0.006, 0.36), Vector3(side * 0.16, 0.972, 0.74), Vector3(-2.4, 0, 0))
			geo.box(white, Vector3(0.02, 0.006, 0.36), Vector3(side * 0.255, 0.972, 0.74), Vector3(-2.4, 0, 0))
		else:
			geo.box(blue, Vector3(0.006, 0.035, 0.38), Vector3(side * 0.382, 0.76, -0.76))
			geo.box(blue, Vector3(0.05, 0.62, 0.006), Vector3(side * 0.325, 0.45, 0.197))
			geo.box(white, Vector3(0.012, 0.62, 0.006), Vector3(side * 0.288, 0.45, 0.197))


static func _chrome(geo: Geo, vehicle: Vehicle, heavy: bool) -> void:
	var chrome := Geo.material(Color(0.88, 0.9, 0.93), 0.1, 1.0)
	if not heavy:
		geo.box(chrome, Vector3(0.68, 0.035, 0.012), Vector3(0, 0.17, -1.134), Vector3.ZERO, 0.004)
		for side: float in [-1.0, 1.0]:
			geo.box(chrome, Vector3(0.012, 0.035, 0.56), Vector3(side * 0.403, 0.17, -0.75), Vector3.ZERO, 0.004)
			geo.rod(chrome, 0.016, Vector3(side * 0.36, 0.84, 0.15), Vector3(side * 0.36, 0.1, 0.205))
		return
	for side: float in [-1.0, 1.0]:
		geo.box(chrome, Vector3(0.012, 0.035, 0.5), Vector3(side * 0.503, 0.38, 0.12), Vector3.ZERO, 0.004)
	geo.box(chrome, Vector3(0.7, 0.04, 0.014), Vector3(0, 0.41, 1.212), Vector3.ZERO, 0.004)
	for wheel in vehicle.wheels:
		var out := signf(wheel.position.x)
		var radius := wheel.position.y * 0.58
		var cap := Geo.new()
		cap.cylinder(chrome, radius, 0.012, Vector3(out * 0.108, 0, 0), Vector3(0, 0, 90), -1.0, 28)
		cap.ring(chrome, radius, 0.012, Vector3(out * 0.112, 0, 0), Vector3(0, 0, 90))
		cap.sphere(chrome, radius * 0.4, Vector3(out * 0.112, 0, 0), Vector3(0.5, 1, 1), 16)
		_add(vehicle, cap, wheel)


static func _underglow(geo: Geo, vehicle: Vehicle, heavy: bool) -> void:
	var tube := Geo.material(ICE, 0.4, 0.0, 3.0)
	for side: float in [-1.0, 1.0]:
		if heavy:
			geo.box(tube, Vector3(0.02, 0.025, 0.66), Vector3(side * 0.49, 0.165, 0.22))
		else:
			geo.box(tube, Vector3(0.02, 0.02, 0.46), Vector3(side * 0.375, 0.055, -0.22))
	_pool(vehicle, Vector2(2.3, 3.0) if heavy else Vector2(1.9, 2.3), 0.2 if heavy else -0.35)


## Aus dem Lagerrad wird ein E-Bike: Mittelmotor, Akku am Rahmen und Tacho am Lenker.
static func _bike(bike: Bicycle, motor: int) -> void:
	if motor < 1:
		return
	var blue := Geo.material(Color(0.02, 0.14, 0.6), 0.3)
	var white := Geo.material(Color(0.92, 0.92, 0.9), 0.4)
	var body := Geo.new()
	var head := Vector3(0, 0.82, -0.4)
	var crank := Vector3(0, 0.29, 0.06)
	var saddle := Vector3(0, 0.88, 0.27)
	body.rod(blue, 0.0225, crank.lerp(saddle, 0.3), crank.lerp(saddle, 0.72))
	for at: float in [0.3, 0.72]:
		body.rod(white, 0.0235, crank.lerp(saddle, at - 0.012), crank.lerp(saddle, at + 0.012))
	for side: float in [-1.0, 1.0]:
		body.box(blue, Vector3(0.003, 0.04, 0.44), Vector3(side * 0.1905, 0.872, 0.64))
		body.box(blue, Vector3(0.378, 0.04, 0.003), Vector3(0, 0.872, 0.64 + side * 0.2395))
	if motor >= 2:
		var dark := Geo.material(Color(0.03, 0.033, 0.04), 0.35, 0.3)
		var chrome := Geo.material(Color(0.88, 0.9, 0.93), 0.1, 1.0)
		var lamp := Geo.material(ICE, 0.4, 0.0, 2.4)
		body.cylinder(dark, 0.078, 0.085, crank + Vector3(0, 0.01, 0), Vector3(0, 0, 90), -1.0, 28)
		body.ring(chrome, 0.066, 0.006, crank + Vector3(-0.043, 0.01, 0), Vector3(0, 0, 90))
		# Der Akku liegt oben auf dem Unterrohr, mit Ladeanzeige an beiden Seiten.
		var slope := rad_to_deg(atan2(head.y - crank.y, crank.z - head.z))
		var up := Vector3(0, cos(deg_to_rad(slope)), sin(deg_to_rad(slope)))
		var middle := head.lerp(crank, 0.62) + up * 0.055
		body.box(dark, Vector3(0.068, 0.075, 0.28), middle, Vector3(slope, 0, 0), 0.012)
		for side: float in [-1.0, 1.0]:
			body.box(lamp, Vector3(0.003, 0.012, 0.16), middle + Vector3(side * 0.035, 0, 0), Vector3(slope, 0, 0))
		var steering := Geo.new()
		var screen := Vector3(0, 1.115, 0.33)
		steering.box(dark, Vector3(0.1, 0.062, 0.014), screen, Vector3(-50, 0, 0), 0.006)
		steering.rod(dark, 0.009, Vector3(0, 1.05, 0.35), screen)
		_add(bike, steering, bike.front)
		bike.display = Geo.sign_text(bike.front, "0", screen + Vector3(0, 0.0065, 0.0055), 0.04, ICE * 1.6)
		bike.display.rotation_degrees.x = -50
		bike.extras.append(bike.display)
	if motor >= 3:
		for wheel in bike.wheels:
			var rim := Geo.new()
			rim.ring(Geo.material(ICE, 0.4, 0.0, 3.0), Bicycle.WHEEL_RADIUS - 0.06, 0.006, Vector3.ZERO, Vector3(0, 0, 90))
			_add(bike, rim, wheel)
		_pool(bike, Vector2(1.3, 2.4), 0.0)
	_add(bike, body, bike.body)


## Schein auf dem Boden statt eines echten Lichts: kostet fast nichts.
static func _pool(vehicle: Vehicle, size: Vector2, z: float) -> void:
	var pool := MeshInstance3D.new()
	var quad := PlaneMesh.new()
	quad.size = size
	quad.material = _glow()
	pool.mesh = quad
	pool.position = Vector3(0, 0.02, z)
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	vehicle.add_child(pool)
	vehicle.extras.append(pool)


static func _glow() -> StandardMaterial3D:
	if _halo == null:
		var fade := Gradient.new()
		fade.set_color(0, ICE * 1.0)
		fade.set_color(1, Color.BLACK)
		fade.add_point(0.55, ICE * 0.5)
		var texture := GradientTexture2D.new()
		texture.gradient = fade
		texture.fill = GradientTexture2D.FILL_RADIAL
		texture.fill_from = Vector2(0.5, 0.5)
		texture.fill_to = Vector2(1.0, 0.5)
		_halo = StandardMaterial3D.new()
		_halo.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_halo.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_halo.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_halo.albedo_texture = texture
	return _halo
