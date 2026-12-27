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
## So weit vor der Mitte der Einmündung warten alle, wenn ein Lkw abbiegt.
const JUNCTION := 15.0
## [Straße, Richtung, Zahl der Fahrzeuge]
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
	var _lit := 0.0

	func roll(before: float, delta: float) -> void:
		for axle in axles:
			axle.rotation.x = wrapf(axle.rotation.x - speed * delta / radius, -PI, PI)
		# Kurz nachleuchten, sonst flackert es bei jedem Tippen auf die Bremse.
		_lit = 0.25 if speed < before - 0.01 or speed < 0.1 else _lit - delta
		lights.visible = _lit > 0.0


## Je Spur alle Fahrzeuge.
var lanes: Array[Array] = []


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var colors: Array[Color] = [Color(0.75, 0.76, 0.77), Color(0.05, 0.06, 0.075), Color(0.09, 0.2, 0.42), Color(0.5, 0.05, 0.04), Color(0.3, 0.32, 0.34)]
	var cars: Array[ArrayMesh] = []
	for color in colors:
		cars.append(Grounds.car(color, false, cars.size() % 3))
	var van := _van()
	var lorries := [_lorry(Color(0.12, 0.3, 0.5), Color(0.05, 0.13, 0.4)), _lorry(Color(0.55, 0.09, 0.05), Color(0.5, 0.06, 0.04))]
	var wheels := [_axle(0.33, 0.8, 0.24), _axle(0.36, 0.88, 0.26), _axle(0.5, 1.0, 0.34)]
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
			body.mesh = lorries[i % 2] if car.length > 10.0 else van if car.length > 5.0 else cars[(lanes.size() + i * 2) % cars.size()]
			body.layers = Layers.OUTDOOR
			car.add_child(body)
			var shade := Geo.new()
			shade.sheet(Geo.shade(), Vector2(wide + 1.2, car.length + 1.4), Vector3(0, 0.014, 0), Vector3(-90, 0, 0))
			shade.instance(car, "Shade").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var size := 0 if car.length < 5.0 else 1 if car.length < 10.0 else 2
			car.radius = [0.33, 0.36, 0.5][size]
			for z: float in [[-1.36, 1.34], [-1.8, 1.7], [-7.3, -4.2, 4.3, 5.6, 6.9]][size]:
				var axle := _part(car, wheels[size])
				axle.position = Vector3(0, car.radius, z)
				car.axles.append(axle)
			car.lights = _part(car, lights[size])
			car.add_to_group("cars")
			add_child(car)
			list.append(car)
		lanes.append(list)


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


static func _lights(at: Vector3, size: Vector2) -> ArrayMesh:
	var geo := Geo.new()
	var glow := Geo.material(Color(1.0, 0.05, 0.03), 0.4, 0.0, 4.0)
	for side: float in [-1.0, 1.0]:
		geo.sheet(glow, size, Vector3(side * at.x, at.y, at.z))
	return geo.mesh()


static func _van() -> ArrayMesh:
	var geo := Geo.new()
	var paint := Geo.material(Color(0.84, 0.85, 0.86), 0.3, 0.1)
	var glass := Geo.material(Color(0.02, 0.028, 0.035), 0.06, 0.2)
	var dark := Geo.material(Color(0.03, 0.03, 0.035), 0.8)
	geo.hull(paint, [Vector2(-2.75, 0.35), Vector2(-2.8, 0.85), Vector2(-2.1, 1.15), Vector2(-1.35, 2.2), Vector2(-1.0, 2.4),
			Vector2(2.7, 2.45), Vector2(2.78, 0.35)], 2.0, Vector3.ZERO, 0.1, 0.08)
	geo.hull(glass, [Vector2(-2.14, 1.18), Vector2(-1.42, 2.12), Vector2(-1.25, 2.12), Vector2(-1.25, 1.25)], 1.8, Vector3(0, 0.02, -0.05), 0.04, 0.04)
	for side: float in [-1.0, 1.0]:
		geo.box(glass, Vector3(0.03, 0.6, 0.85), Vector3(side * 1.0, 1.6, -0.75))
		geo.box(Geo.material(Color(0.85, 0.4, 0.05), 0.3), Vector3(0.02, 0.4, 2.6), Vector3(side * 1.005, 1.2, 1.2))
		geo.box(Geo.material(Color(0.9, 0.92, 0.95), 0.15), Vector3(0.4, 0.18, 0.08), Vector3(side * 0.72, 0.8, -2.74))
		geo.box(Geo.material(Color(0.5, 0.02, 0.02), 0.25), Vector3(0.14, 0.4, 0.05), Vector3(side * 0.88, 1.0, 2.77))
	return geo.mesh()


static func _lorry(color: Color, stripe: Color) -> ArrayMesh:
	var geo := Geo.new()
	var paint := Geo.material(color, 0.28, 0.2)
	var glass := Geo.material(Color(0.02, 0.028, 0.035), 0.06, 0.2)
	var dark := Geo.material(Color(0.03, 0.03, 0.035), 0.7)
	var lamp := Geo.material(Color(0.95, 0.96, 1.0), 0.15, 0.0, 2.0)
	var trailer := Grounds.trailer(false, stripe)
	for i in trailer.get_surface_count():
		var where := Transform3D(Basis.IDENTITY, Vector3(0, 0, 1.7))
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
		geo.box(dark, Vector3(0.36, 0.55, 1.0), Vector3(x * 0.95, 0.75, -5.45), Vector3.ZERO, 0.04)
		# Kotflügel über der Antriebsachse
		geo.box(dark, Vector3(0.4, 0.05, 1.15), Vector3(x * 1.0, 1.06, -4.2), Vector3.ZERO, 0.02)
	return geo.mesh_with_lods()
