class_name Traffic
extends Node3D
## Verkehr auf der Landstraße und der Straße hinter dem Zaun. Alle halten Abstand, lassen
## abbiegende Lkw durch und bremsen für Menschen.

## Hier beginnt und endet die Fahrt, weit draußen im Dunst.
const REACH := 240.0
const LANE := 1.8
const BRAKE := 5.0
const ACCELERATION := 2.2
const GAP := 3.0
## So weit hört man ein Auto.
const EARSHOT := 60.0
## So weit vor der Mitte der Einmündung warten alle, wenn ein Lkw abbiegt.
const JUNCTION := 15.0
## [Straße, Richtung, Zahl der Fahrzeuge]
## Mitte des Aufliegers hinter der Mitte des Lkw.
const TRAILER_AT := 1.7
const LANES := [
	[Grounds.NORTH_ROAD, 1.0, 5], [Grounds.NORTH_ROAD, -1.0, 5],
	[Grounds.PUBLIC_ROAD, 1.0, 3], [Grounds.PUBLIC_ROAD, -1.0, 3],
]


class Car extends AnimatableBody3D:
	var speed := 0.0
	var cruise := 14.0
	var length := 4.4
	var way := 1.0
	var radius := 0.33
	var axles: Array[Node3D] = []
	var lights: MeshInstance3D
	var noise: AudioStreamPlayer3D
	var _lit := 0.0

	func roll(before: float, delta: float) -> void:
		for axle in axles:
			axle.rotation.x = wrapf(axle.rotation.x - speed * delta / radius, -PI, PI)
		# Kurz nachleuchten, sonst flackert es bei jedem Tippen auf die Bremse.
		_lit = 0.25 if speed < before - 0.01 or speed < 0.1 else _lit - delta
		lights.visible = _lit > 0.0

	## Nur wer nahe genug vorbeifährt, macht Lärm. Schwere Wagen klingen tiefer.
	func sound(ear: Vector3, muffle: float) -> void:
		var near := global_position.distance_to(ear) < EARSHOT
		noise.pitch_scale = (0.7 if length > 10.0 else 0.88 if length > 5.0 else 1.0) * (0.55 + 0.45 * speed / 14.0)
		Noises.set_level(noise, (0.05 + 0.4 * speed / 14.0) * muffle if near else 0.0)


## Je Spur alle Fahrzeuge.
var lanes: Array[Array] = []


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var colors: Array[Color] = [Color(0.75, 0.76, 0.77), Color(0.05, 0.06, 0.075), Color(0.09, 0.2, 0.42), Color(0.5, 0.05, 0.04), Color(0.3, 0.32, 0.34)]
	var cars: Array[ArrayMesh] = []
	for color in colors:
		cars.append(Grounds.car(color, false, cars.size() % 3))
	var vans := [_van(Color(0.84, 0.85, 0.86), Color(0.85, 0.4, 0.05)), _van(Color(0.1, 0.2, 0.34), Color(0.85, 0.86, 0.88))]
	var cabs: Array[Color] = [Color(0.12, 0.3, 0.5), Color(0.36, 0.04, 0.03), Color(0.7, 0.72, 0.74), Color(0.06, 0.2, 0.12)]
	var lorries := range(cabs.size()).map(func(at: int) -> ArrayMesh: return _lorry(cabs[at], Grounds.TRAILERS[at]))
	# Reihum eine andere Spedition, die eigene zuletzt
	var firm := 0
	var wheels := [_axle(0.33, 0.76, 0.24), _axle(0.36, 0.88, 0.26), _lorry_axle(false)]
	var driven := _lorry_axle(true)
	var lights := [_lights(Vector3(0.64, 0.76, 2.2), Vector2(0.34, 0.13)), _lights(Vector3(0.88, 1.0, 2.81), Vector2(0.14, 0.4)),
			_lights(Vector3(0.95, 1.02, 1.74 + Grounds.TRAILER.z / 2), Vector2(0.4, 0.16))]
	for lane: Array in LANES:
		var list := []
		for i: int in lane[2]:
			var kind := rng.randf()
			var car := Car.new()
			car.sync_to_physics = false
			car.collision_layer = Layers.WORLD
			car.collision_mask = 0
			car.way = lane[1]
			car.length = 17.0 if kind < 0.25 else 5.6 if kind < 0.5 else 4.4
			car.cruise = rng.randf_range(10.5, 11.5) if kind < 0.25 else rng.randf_range(12.5, 15.5)
			car.speed = car.cruise
			car.rotation.y = -car.way * PI / 2
			car.position = Vector3(-REACH + (i + rng.randf_range(0.1, 0.7)) * 2.0 * REACH / lane[2], 0, lane[0] + car.way * LANE)
			var wide := 1.8 if car.length < 5.0 else 2.1 if car.length < 10.0 else 2.5
			var high := 1.45 if car.length < 5.0 else 2.5 if car.length < 10.0 else 3.9
			Geo.collider(car, Vector3(wide, high, car.length), Vector3(0, high / 2, 0))
			var body := MeshInstance3D.new()
			if car.length > 10.0:
				firm = (firm + 1) % lorries.size()
				Grounds.letter(car, Grounds.TRAILERS[firm], TRAILER_AT)
			body.mesh = lorries[firm] if car.length > 10.0 else vans[i % 2] if car.length > 5.0 else cars[(lanes.size() + i * 2) % cars.size()]
			body.layers = Layers.OUTDOOR
			car.add_child(body)
			Geo.join_shadow(body)
			var shade := Geo.new()
			shade.sheet(Geo.shade(), Vector2(wide + 1.2, car.length + 1.4), Vector3(0, 0.014, 0), Vector3(-90, 0, 0))
			shade.instance(car, "Shade").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var size := 0 if car.length < 5.0 else 1 if car.length < 10.0 else 2
			car.radius = [0.33, 0.36, 0.5][size]
			for z: float in [[-1.36, 1.34], [-1.8, 1.7], [-7.3, -4.2, 4.3, 5.6, 6.9]][size]:
				# Beim Lkw ist nur die vorderste Achse gelenkt
				var axle := _part(car, driven if size == 2 and not car.axles.is_empty() else wheels[size])
				axle.position = Vector3(0, car.radius, z)
				car.axles.append(axle)
			car.lights = _part(car, lights[size])
			Grounds.headlights(car, Vector3(0, 0.75, -car.length / 2 - 0.1))
			car.add_to_group("cars")
			add_child(car)
			car.noise = Noises.loop(car, &"road", EARSHOT)
			list.append(car)
		lanes.append(list)


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var ear := camera.global_position
	# Durch die Hallenwand kommt nur ein leises Rauschen.
	var inside := absf(ear.x) < Hall.EAST and ear.z > Hall.NORTH and ear.y < Hall.HEIGHT
	for list in lanes:
		for car: Car in list:
			car.sound(ear, 0.3 if inside else 1.0)


func _physics_process(delta: float) -> void:
	var player: Node3D = get_tree().get_first_node_in_group("player")
	var trucks := get_tree().get_nodes_in_group("trucks")
	for list in lanes:
		for car: Car in list:
			var free := INF
			for other: Car in list:
				if other != car:
					free = minf(free, _ahead(car, other.position.x) - other.length / 2)
			if player and absf(player.global_position.z - car.position.z) < 1.9:
				free = minf(free, _ahead(car, player.global_position.x))
			for truck: Node3D in trucks:
				# Am Tor oder auf einer anderen Straße, auch mit dem Auflieger weit weg.
				if absf(truck.global_position.z - car.position.z) > 20.0 and not turning_off(truck):
					continue
				free = minf(free, _before_truck(car, truck))
				if turning_off(truck) and absf(car.position.z - Grounds.PUBLIC_ROAD) < 4.0 and not _follows(truck, car):
					var line := _ahead(car, -car.way * JUNCTION)
					# Schon über der Linie: weiterfahren und Platz machen.
					if line > 0.0:
						free = minf(free, line)
			var safe := sqrt(2.0 * BRAKE * maxf(free - GAP, 0.0)) if free < 1000.0 else car.cruise
			var before := car.speed
			car.speed = move_toward(car.speed, minf(car.cruise, safe), (BRAKE * 1.6 if safe < car.speed else ACCELERATION) * delta)
			car.position.x += car.way * car.speed * delta
			car.roll(before, delta)
			# Erst wieder losfahren, wenn am anderen Ende Platz ist.
			if car.position.x * car.way > REACH and list.all(func(other: Car) -> bool: return other == car or (other.position.x * car.way + REACH) > 30.0):
				car.position.x = -REACH * car.way
				car.reset_physics_interpolation()


## Fährt der Lkw auf derselben Spur hinter dem Auto? Dann muss es vor ihm weg statt zu warten.
static func _follows(truck: Node3D, car: Car) -> bool:
	return absf(truck.global_position.z - car.position.z) < 1.0 and (truck.global_position.x - car.position.x) * car.way < 0.0


static func turning_off(truck: Node3D) -> bool:
	return truck is Truck and (truck as Truck).in_junction()


## Meter von der Stoßstange bis zu einem Punkt voraus, INF für alles dahinter.
static func _ahead(car: Car, x: float) -> float:
	var distance := (x - car.position.x) * car.way
	return distance - car.length / 2 if distance > 0.0 else INF


## Abbiegende Lkw ragen aus ihrer Spur. Wer entgegenkommt, stört nicht.
static func _before_truck(car: Car, truck: Node3D) -> float:
	var free := INF
	var along := absf(truck.global_basis.z.x) > 0.97
	for back: float in [0.0, -8.0, -16.0]:
		var point := truck.global_transform * Vector3(0, 0, back)
		if absf(point.z - car.position.z) < (2.2 if along else 3.0):
			free = minf(free, _ahead(car, point.x) - 1.5)
	return free


func _part(car: Car, mesh: ArrayMesh) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.layers = Layers.OUTDOOR
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	car.add_child(part)
	return part


## Räderpaar mit Speichen, an denen man das Drehen sieht.
static func _axle(radius: float, out: float, width: float) -> ArrayMesh:
	var geo := Geo.new()
	Grounds.wheel_pair(geo, radius, out, width)
	return geo.mesh()


## Zwei Lkw-Räder. Gelenkte Achsen haben eine gewölbte Felge, die anderen eine tiefe.
static func _lorry_axle(deep: bool) -> ArrayMesh:
	var geo := Geo.new()
	var tire := Geo.material(Color(0.03, 0.03, 0.034), 0.9)
	var rim := Geo.material(Color(0.6, 0.62, 0.64), 0.35, 0.8)
	var dark := Geo.material(Color(0.012, 0.012, 0.014), 0.8)
	for side: float in [-1.0, 1.0]:
		Truck.wheel(geo, geo, Vector3(side, 0, 0), 0.5, 0.34, side, tire, rim, dark, deep)
	return geo.mesh_with_lods()


static func _lights(at: Vector3, size: Vector2) -> ArrayMesh:
	var geo := Geo.new()
	var glow := Geo.material(Grounds.BRAKE_RED, 0.4, 0.0, 2.2)
	for side: float in [-1.0, 1.0]:
		geo.sheet(glow, size, Vector3(side * at.x, at.y, at.z))
	return geo.mesh()


## Hoher Kastenwagen mit Schiebetür und Hecktüren.
static func _van(color: Color, stripe: Color) -> ArrayMesh:
	var geo := Geo.new()
	var paint := Geo.material(color, 0.28, 0.15)
	var glass := Geo.material(Color(0.02, 0.028, 0.035), 0.06, 0.2)
	var dark := Geo.material(Color(0.03, 0.03, 0.035), 0.75)
	var accent := Geo.material(stripe, 0.3)
	var side := PackedVector2Array([Vector2(-2.74, 0.36), Vector2(-2.82, 0.6), Vector2(-2.76, 0.98), Vector2(-2.05, 1.24), Vector2(-1.3, 2.2),
			Vector2(-0.95, 2.44), Vector2(2.6, 2.5), Vector2(2.76, 2.36), Vector2(2.8, 0.5), Vector2(2.76, 0.36)])
	for z: float in [1.7, -1.8]:
		for i in 9:
			var angle := PI * i / 8
			side.append(Vector2(z + cos(angle) * 0.45, maxf(0.36 + sin(angle) * 0.45, 0.36)))
		geo.cylinder(dark, 0.44, 1.56, Vector3(0, 0.38, z), Vector3(0, 0, 90))
	geo.hull(paint, side, 2.0, Vector3.ZERO, 0.08, 0.1)
	geo.box(dark, Vector3(1.6, 0.16, 5.2), Vector3(0, 0.38, 0))
	# Schräge Frontscheibe, dicht über dem Blech
	var slope := Vector2(0.75, 0.96)
	geo.box(glass, Vector3(1.66, slope.length() * 0.9, 0.03), Vector3(0, 1.735, -1.695), Vector3(rad_to_deg(atan2(slope.x, slope.y)), 0, 0), 0.01)
	geo.box(dark, Vector3(1.9, 0.26, 0.1), Vector3(0, 0.48, -2.79), Vector3.ZERO, 0.03)
	geo.box(dark, Vector3(0.95, 0.2, 0.06), Vector3(0, 0.82, -2.8), Vector3(-6, 0, 0), 0.02)
	geo.box(dark, Vector3(1.9, 0.18, 0.1), Vector3(0, 0.46, 2.8), Vector3.ZERO, 0.03)
	# Hecktüren: Fuge, Scharniere, Griff
	geo.box(dark, Vector3(0.014, 1.65, 0.012), Vector3(0, 1.45, 2.795))
	geo.box(dark, Vector3(0.05, 0.16, 0.03), Vector3(0.08, 1.15, 2.8), Vector3.ZERO, 0.01)
	for z: float in [-2.85, 2.86]:
		geo.box(Geo.material(Color(0.92, 0.92, 0.9), 0.5), Vector3(0.5, 0.11, 0.02), Vector3(0, 0.5, z))
	for x: float in [-1.0, 1.0]:
		# Kotflügelkanten aus Kunststoff
		for z: float in [1.7, -1.8]:
			var arch := PackedVector2Array()
			for i in 11:
				arch.append(Vector2(z, 0.36) + Vector2.from_angle(PI * i / 10) * 0.54)
			for i in 11:
				arch.append(Vector2(z, 0.36) + Vector2.from_angle(PI - PI * i / 10) * 0.43)
			geo.hull(dark, arch, 0.05, Vector3(x * 0.99, 0, 0), 0.01, 0.01)
		geo.hull(glass, [Vector2(-1.72, 1.32), Vector2(-1.2, 1.98), Vector2(-0.45, 1.98), Vector2(-0.45, 1.32)], 0.03, Vector3(x * 0.995, 0, 0), 0.02, 0.005)
		geo.box(Geo.material(Color(0.95, 0.96, 1.0), 0.15, 0.0, 2.0), Vector3(0.36, 0.17, 0.1), Vector3(x * 0.73, 0.86, -2.76), Vector3(0, x * -8, 0), 0.03)
		geo.box(Geo.material(Color(0.5, 0.02, 0.02), 0.25), Vector3(0.14, 0.4, 0.05), Vector3(x * 0.88, 1.0, 2.775), Vector3.ZERO, 0.015)
		geo.box(dark, Vector3(0.17, 0.3, 0.12), Vector3(x * 1.1, 1.5, -1.62), Vector3.ZERO, 0.04)
		# Zierstreifen, Fahrertür, Schiebetür mit Laufschiene
		geo.box(accent, Vector3(0.006, 0.3, 2.75), Vector3(x * 1.001, 1.5, 1.2))
		geo.box(accent, Vector3(0.007, 0.06, 2.75), Vector3(x * 1.001, 1.26, 1.2))
		for z: float in [-1.3, -0.32, 0.95]:
			geo.box(dark, Vector3(0.008, 1.35 if z > -1.0 else 0.4, 0.014), Vector3(x * 1.0, 1.3 if z > -1.0 else 1.05, z))
		geo.box(dark, Vector3(0.012, 0.035, 1.5), Vector3(x * 1.0, 1.12, 1.7))
		geo.box(dark, Vector3(0.03, 0.035, 0.17), Vector3(x * 1.005, 1.14, -0.5), Vector3.ZERO, 0.008)
		geo.box(dark, Vector3(0.02, 0.12, 2.3), Vector3(x * 1.0, 0.56, -0.05), Vector3.ZERO, 0.005)
	return geo.mesh()


static func _lorry(color: Color, firm: Array) -> ArrayMesh:
	var geo := Geo.new()
	var paint := Geo.material(color, 0.28, 0.2)
	var glass := Geo.material(Color(0.02, 0.028, 0.035), 0.06, 0.2)
	var dark := Geo.material(Color(0.03, 0.03, 0.035), 0.7)
	var lamp := Geo.material(Color(0.95, 0.96, 1.0), 0.15, 0.0, 2.0)
	var steel := Geo.material(Color(0.55, 0.57, 0.6), 0.35, 0.7)
	var amber := Geo.material(Color(1.0, 0.45, 0.03), 0.3, 0.0, 0.6)
	var trailer := Grounds.trailer(false, firm[2], firm[1], firm[3])
	for i in trailer.get_surface_count():
		var where := Transform3D(Basis.IDENTITY, Vector3(0, 0, TRAILER_AT))
		geo.append(trailer.surface_get_material(i), trailer.surface_get_arrays(i), where, Basis.IDENTITY)
	# Fahrerhaus mit Radkasten, schräger Scheibe und Windleitblech
	var side := PackedVector2Array([Vector2(-8.3, 0.45), Vector2(-8.36, 1.7), Vector2(-8.12, 2.85), Vector2(-7.7, 3.2), Vector2(-6.1, 3.3), Vector2(-6.1, 0.95)])
	for i in 7:
		var angle := PI * 0.85 * i / 6
		side.append(Vector2(-7.3 + cos(angle) * 0.62, maxf(0.5 + sin(angle) * 0.62, 0.45)))
	geo.hull(paint, side, 2.44, Vector3.ZERO, 0.1, 0.1)
	geo.hull(paint, [Vector2(-7.6, 3.15), Vector2(-6.3, 3.95), Vector2(-6.1, 3.95), Vector2(-6.1, 3.15)], 2.2, Vector3.ZERO, 0.1, 0.12)
	geo.hull(glass, [Vector2(-8.4, 1.8), Vector2(-8.2, 2.8), Vector2(-7.9, 2.8), Vector2(-7.9, 1.8)], 2.24, Vector3.ZERO, 0.04, 0.08)
	geo.box(dark, Vector3(2.3, 0.16, 0.34), Vector3(0, 2.98, -8.18), Vector3(12, 0, 0), 0.04)
	for i in 4:
		geo.box(dark, Vector3(1.5, 0.11, 0.05), Vector3(0, 0.98 + i * 0.17, -8.36), Vector3.ZERO, 0.02)
	geo.box(dark, Vector3(2.46, 0.3, 0.16), Vector3(0, 0.55, -8.3), Vector3.ZERO, 0.05)
	geo.box(dark, Vector3(1.0, 0.25, 4.6), Vector3(0, 0.75, -5.9))
	for x: float in [-1.0, 1.0]:
		geo.box(glass, Vector3(0.03, 0.8, 0.95), Vector3(x * 1.215, 2.3, -7.45), Vector3.ZERO, 0.01)
		geo.box(lamp, Vector3(0.42, 0.18, 0.08), Vector3(x * 0.93, 0.86, -8.34), Vector3.ZERO, 0.03)
		geo.box(dark, Vector3(0.14, 0.72, 0.2), Vector3(x * 1.4, 2.3, -8.05), Vector3.ZERO, 0.04)
		geo.rod(dark, 0.02, Vector3(x * 1.18, 2.7, -8.0), Vector3(x * 1.4, 2.6, -8.05))
		geo.box(dark, Vector3(0.005, 1.6, 0.014), Vector3(x * 1.222, 1.95, -6.85))
		# Tür mit Fuge, Griff und Trittstufen, Tank mit Spannbändern, Dachleuchten
		geo.box(dark, Vector3(0.005, 1.5, 0.014), Vector3(x * 1.222, 2.0, -7.98))
		geo.box(dark, Vector3(0.005, 0.014, 1.13), Vector3(x * 1.222, 1.3, -7.415))
		geo.box(steel, Vector3(0.035, 0.05, 0.2), Vector3(x * 1.235, 1.62, -7.05), Vector3.ZERO, 0.012)
		geo.rod(steel, 0.018, Vector3(x * 1.26, 1.5, -6.78), Vector3(x * 1.26, 2.6, -6.78), 8)
		geo.cylinder(steel, 0.3, 1.2, Vector3(x * 0.92, 0.74, -5.45), Vector3(90, 0, 0), -1.0, 20)
		for z: float in [-5.8, -5.1]:
			geo.cylinder(dark, 0.308, 0.05, Vector3(x * 0.92, 0.74, z), Vector3(90, 0, 0), -1.0, 20)
		geo.box(amber, Vector3(0.16, 0.05, 0.06), Vector3(x * 0.85, 3.3, -7.45), Vector3.ZERO, 0.015)
		geo.box(steel, Vector3(0.5, 0.05, 0.02), Vector3(x * 0.8, 0.62, -8.385), Vector3.ZERO, 0.008)
		# Kotflügel über der Antriebsachse
		geo.box(dark, Vector3(0.4, 0.05, 1.15), Vector3(x * 1.0, 1.06, -4.2), Vector3.ZERO, 0.02)
	return geo.mesh_with_lods()
