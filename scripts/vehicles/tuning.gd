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
	if vehicle is Scrubber:
		return
	var body := Geo.new()
	var fork := Geo.new()
	# Was sich mit der Deichsel dreht, gibt es nur an der Hand-Ameise.
	var head := Geo.new()
	if motor >= 1:
		_stripes(vehicle, body, head)
	if motor >= 2:
		_chrome(vehicle, body, head)
	if motor >= 3:
		_underglow(vehicle, body, head)
	if lift >= 1:
		_hydraulics(vehicle, body, fork)
	if lift >= 2:
		_forks(vehicle, fork, lift)
	_add(vehicle, body, vehicle.body)
	_add(vehicle, fork, vehicle.fork)
	if vehicle is HandJack:
		_add(vehicle, head, (vehicle as HandJack).model._head)


static func _add(vehicle: Vehicle, geo: Geo, parent: Node3D) -> void:
	var part := geo.instance(parent, "Tuning")
	if part.mesh.get_surface_count() == 0:
		part.queue_free()
	else:
		vehicle.extras.append(part)


## Jedes Gerät hat eigene Flächen, deshalb steht für jedes hier, wo die Teile anliegen; siehe tests/tuning_test.gd.
static func _stripes(vehicle: Vehicle, body: Geo, head: Geo) -> void:
	var blue := Geo.material(Color(0.02, 0.1, 0.45), 0.35)
	var white := Geo.material(Color(0.92, 0.92, 0.9), 0.4)
	# Blauer Streifen mit schmalem weißen darunter: Mitte und Länge
	var line := func(geo: Geo, at: Vector3, long: float) -> void:
		geo.box(blue, Vector3(0.006, 0.035, long), at)
		geo.box(white, Vector3(0.006, 0.01, long), at - Vector3(0, 0.032, 0))
	for side: float in [-1.0, 1.0]:
		if vehicle is Forklift:
			body.box(blue, Vector3(0.006, 0.05, 0.46), Vector3(side * 0.522, 0.83, 0.81))
			body.box(white, Vector3(0.006, 0.014, 0.46), Vector3(side * 0.522, 0.79, 0.81))
			# Zwei Streifen über das Heckgewicht: So sieht man sie von hinten und von oben.
			body.box(blue, Vector3(0.13, 0.006, 0.36), Vector3(side * 0.16, 0.972, 0.74), Vector3(-2.4, 0, 0))
			body.box(white, Vector3(0.02, 0.006, 0.36), Vector3(side * 0.255, 0.972, 0.74), Vector3(-2.4, 0, 0))
		elif vehicle is HandJack:
			line.call(head, Vector3(side * (HandJackModel.ROUND - 0.004), 0.328, -0.125), 0.22)
			line.call(body, Vector3(side * 0.3, 0.52, 0.0475), 0.14)
		elif vehicle is TwinJack:
			line.call(body, Vector3(side * 0.391, 0.46, -0.88), 0.4)
			line.call(body, Vector3(side * 0.408, 0.46, -1.31), 0.28)
		elif vehicle is LongJack:
			var from := BtModel.FRONT + BtModel.ROUND
			line.call(body, Vector3(side * BtModel.HALF, 0.515, (from + BtModel.SEAM) / 2), BtModel.SEAM - from - 0.04)
		else:
			body.box(blue, Vector3(0.006, 0.035, 0.38), Vector3(side * 0.382, 0.76, -0.76))
			body.box(blue, Vector3(0.05, 0.62, 0.006), Vector3(side * 0.325, 0.45, 0.197))
			body.box(white, Vector3(0.012, 0.62, 0.006), Vector3(side * 0.288, 0.45, 0.197))


static func _chrome(vehicle: Vehicle, body: Geo, head: Geo) -> void:
	var chrome := Geo.material(Color(0.88, 0.9, 0.93), 0.1, 1.0)
	# Leiste rund um den Stoßfänger: halbe Breite, Höhe, Bug, Mitte und Länge der Seiten
	var bumper := func(geo: Geo, half: float, y: float, bow: float, wide: float, middle: float, long: float) -> void:
		geo.box(chrome, Vector3(wide, 0.035, 0.012), Vector3(0, y, bow), Vector3.ZERO, 0.004)
		for side: float in [-1.0, 1.0]:
			geo.box(chrome, Vector3(0.012, 0.035, long), Vector3(side * half, y, middle), Vector3.ZERO, 0.004)
	if vehicle is HandJack:
		bumper.call(head, HandJackModel.ROUND, 0.145, -HandJackModel.BOW, 0.42, -0.125, 0.22)
	elif vehicle is TwinJack:
		bumper.call(body, 0.43, 0.2, -1.561, 0.74, -1.06, 0.78)
	elif vehicle is LongJack:
		bumper.call(body, BtModel.HALF + 0.002, 0.25, -1.572, 0.7, -0.6, 1.4)
	elif not vehicle is Forklift:
		bumper.call(body, 0.403, 0.17, -1.134, 0.68, -0.75, 0.56)
		for side: float in [-1.0, 1.0]:
			body.rod(chrome, 0.016, Vector3(side * 0.36, 0.84, 0.15), Vector3(side * 0.36, 0.1, 0.205))
	else:
		for side: float in [-1.0, 1.0]:
			body.box(chrome, Vector3(0.012, 0.035, 0.5), Vector3(side * 0.503, 0.38, 0.12), Vector3.ZERO, 0.004)
		body.box(chrome, Vector3(0.7, 0.04, 0.014), Vector3(0, 0.41, 1.212), Vector3.ZERO, 0.004)
		for wheel in vehicle.wheels:
			var out := signf(wheel.position.x)
			var radius := wheel.position.y * 0.58
			var cap := Geo.new()
			cap.cylinder(chrome, radius, 0.012, Vector3(out * 0.108, 0, 0), Vector3(0, 0, 90), -1.0, 28)
			cap.ring(chrome, radius, 0.012, Vector3(out * 0.112, 0, 0), Vector3(0, 0, 90))
			cap.sphere(chrome, radius * 0.4, Vector3(out * 0.112, 0, 0), Vector3(0.5, 1, 1), 16)
			_add(vehicle, cap, wheel)


static func _underglow(vehicle: Vehicle, body: Geo, head: Geo) -> void:
	var tube := Geo.material(ICE, 0.4, 0.0, 3.0)
	for side: float in [-1.0, 1.0]:
		if vehicle is Forklift:
			body.box(tube, Vector3(0.02, 0.025, 0.66), Vector3(side * 0.475, 0.165, 0.22))
		elif vehicle is HandJack:
			head.box(tube, Vector3(0.02, 0.02, 0.22), Vector3(side * (HandJackModel.ROUND - 0.015), 0.045, -0.125))
			body.box(tube, Vector3(0.02, 0.02, 0.16), Vector3(side * 0.28, 0.154, 0.0475))
		elif vehicle is TwinJack:
			body.box(tube, Vector3(0.02, 0.02, 0.6), Vector3(side * 0.42, 0.055, -0.27))
		elif vehicle is LongJack:
			body.box(tube, Vector3(0.02, 0.02, 1.1), Vector3(side * (BtModel.HALF - 0.005), 0.063, -0.7))
		else:
			body.box(tube, Vector3(0.02, 0.02, 0.46), Vector3(side * 0.375, 0.055, -0.22))
	# [Größe, Mitte]
	var pool: Array = [Vector2(2.3, 3.0), 0.2] if vehicle is Forklift else [Vector2(1.3, 1.6), -0.25] if vehicle is HandJack \
			else [Vector2(1.9, 2.8), -0.7] if vehicle is LongJack else [Vector2(1.9, 2.3), -0.35]
	_pool(vehicle, pool[0], pool[1])


static func _gold() -> Material:
	return Geo.material(Color(1.0, 0.72, 0.2), 0.3, 0.6, 0.12)


static func _hydraulics(vehicle: Vehicle, body: Geo, fork: Geo) -> void:
	var gold := _gold()
	for side: float in [-1.0, 1.0]:
		if vehicle is Forklift:
			body.cylinder(gold, 0.035, 1.46, Vector3(side * 0.4, 0.95, -0.61))
		elif vehicle is TwinJack:
			# Die Gabel steigt hier bis auf Hüfthöhe, die Zylinder bleiben unten an den Pfosten.
			body.cylinder(gold, 0.026, 0.34, Vector3(side * 0.375, 0.27, 0.197))
			for y: float in [0.13, 0.41]:
				body.box(gold, Vector3(0.075, 0.03, 0.05), Vector3(side * 0.375, y, 0.197), Vector3.ZERO, 0.006)
		else:
			# An der Hand-Ameise steht der Akkukasten weiter vorn als der Rücken der Ameise.
			var z := 0.182 if vehicle is HandJack else 0.215
			fork.cylinder(gold, 0.028, 0.34, Vector3(side * 0.24, 0.3, z))
			fork.box(gold, Vector3(0.09, 0.03, 0.05), Vector3(side * 0.24, 0.265, z), Vector3.ZERO, 0.006)


## Stufe 2: Lichtkanten, Stufe 3: vergoldete Zinken.
static func _forks(vehicle: Vehicle, fork: Geo, lift: int) -> void:
	var line := Geo.material(ICE, 0.4, 0.0, 2.4)
	var gold := _gold()
	var reach := vehicle.reach
	for side: float in [-1.0, 1.0]:
		if vehicle is Forklift:
			fork.box(line, Vector3(0.006, 0.014, 1.0), Vector3(side * 0.268, 0.062, -1.38))
		else:
			fork.box(line, Vector3(0.006, 0.014, 1.1 + reach), Vector3(side * 0.273, 0.072, 0.83 + reach / 2))
		if lift < 3:
			continue
		if vehicle is Forklift:
			fork.box(gold, Vector3(0.112, 0.004, 1.08), Vector3(side * 0.21, 0.085, -1.44))
			fork.box(gold, Vector3(0.112, 0.46, 0.004), Vector3(side * 0.21, 0.33, -0.877))
		else:
			fork.box(gold, Vector3(0.155, 0.004, 1.12 + reach), Vector3(side * 0.19, 0.098, 0.8 + reach / 2))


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
