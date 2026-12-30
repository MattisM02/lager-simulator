class_name OuterStairs
## Was man an der Außentreppe sieht: Geländer, Beton, Leuchten, Schmutz und das Schild an der Hallenwand.
## Stufen, Podest und Kollision stehen in Entrance.

const HAND := 0.024
const POST := 0.022
const STAVE := 0.008
## Abstand der Füllstäbe, Höhe von Handlauf und Untergurt.
const GAP := 0.14
const TOP := 0.95
const LOW := 0.12
const LAMP_LIGHT := Color(1.0, 0.9, 0.72)
## Leuchten an der Hallenwand, x und Höhe über dem Hallenboden.
const LAMPS: Array[Vector2] = [Vector2(15.7, 2.1), Vector2(11.9, 0.1)]


static func concrete(light: float) -> Material:
	return Wear.concrete(Color(light, light, light * 0.975), 0.55, {"reach": 1.4, "tender": 0.9, "soil": 0.9})


static func steel() -> Material:
	return Wear.lacquer(Color(0.2, 0.23, 0.27), 0.2)


## Handlauf, Untergurt und Stäbe von start über top hinunter zu foot, die Pfosten stehen auf Fußplatten.
static func rail(geo: Geo, mat: Material, start: Vector3, top: Vector3, foot: Vector3) -> void:
	for part: Array in [[start, top], [top, foot]]:
		var from: Vector3 = part[0]
		var to: Vector3 = part[1]
		if from.distance_to(to) >= 0.05:
			stretch(geo, mat, from, to, from != top or start == top)
	# Handlauf am Fuß nach unten gebogen, damit niemand hängen bleibt
	var ahead := foot - top
	ahead.y = 0.0
	ahead = ahead.normalized() * 0.16
	geo.rod(mat, HAND, foot + Vector3.UP * TOP, foot + ahead + Vector3.UP * (TOP - 0.05), 10)
	geo.rod(mat, HAND, foot + ahead + Vector3.UP * (TOP - 0.05), foot + ahead + Vector3.UP * (TOP - 0.2), 10)


## Ein gerades Stück; first: mit Pfosten am Anfang.
static func stretch(geo: Geo, mat: Material, from: Vector3, to: Vector3, first := true) -> void:
	for y: float in [LOW, TOP]:
		geo.rod(mat, HAND if y == TOP else STAVE * 1.6, from + Vector3.UP * y, to + Vector3.UP * y, 10)
	var flat := Vector2(to.x - from.x, to.z - from.z).length()
	var fields := maxi(1, roundi(flat / 1.25))
	for i in range(0 if first else 1, fields + 1):
		post(geo, mat, from.lerp(to, float(i) / fields))
	var staves := roundi(flat / GAP)
	for i in range(1, staves):
		var at := from.lerp(to, float(i) / staves)
		geo.rod(mat, STAVE, at + Vector3.UP * LOW, at + Vector3.UP * TOP, 5)


static func post(geo: Geo, mat: Material, at: Vector3) -> void:
	var bolt := Geo.material(Color(0.6, 0.6, 0.6), 0.4, 0.8)
	geo.rod(mat, POST, at, at + Vector3.UP * TOP, 10)
	geo.box(mat, Vector3(0.09, 0.01, 0.09), at + Vector3.UP * 0.006)
	for x: float in [-0.032, 0.032]:
		for z: float in [-0.032, 0.032]:
			geo.cylinder(bolt, 0.007, 0.012, at + Vector3(x, 0.014, z), Vector3.ZERO, -1.0, 6)


## Leuchten, Schild, Rostfahnen und Laub. Gehört zum Freien und verschwindet mit ihm.
static func dress(home: Entrance) -> void:
	var geo := Geo.new()
	var wall := Hall.MAX_SOUTH + 0.32
	var body := Geo.material(Color(0.12, 0.13, 0.14), 0.45, 0.6)
	var glow := Geo.material(LAMP_LIGHT, 0.4, 0.0, 3.0)
	for spot in LAMPS:
		_bulkhead(geo, body, glow, Vector3(spot.x, spot.y, wall + 0.03))
	StaffPrint.put(geo, "eingang", 0.62, Transform3D(Basis.IDENTITY, Vector3(Entrance.STEPS_END - 1.7, Entrance.PARKING_Y + 2.3, wall + 0.045)))
	var rust := Rooms.stain(Color(0.34, 0.16, 0.06), 0.5)
	var dirt := Rooms.stain(Color(0.09, 0.085, 0.07), 0.55)
	var landing := Entrance.LANDING
	for i in 4:
		geo.box(rust, Vector3(0.24, 0.002, 0.2), Vector3(landing.position.x + 0.1 + i * 0.62, Entrance.FLOOR + 0.002, landing.end.y - 0.1))
	geo.box(dirt, Vector3(1.6, 0.002, 1.3), Vector3(landing.end.x - 0.9, Entrance.FLOOR + 0.003, Entrance.FRONT_DOOR))
	geo.box(dirt, Vector3(1.8, 0.002, 2.2), Vector3(Entrance.STEPS_END - 0.7, Entrance.PARKING_Y + 0.012, Entrance.FLIGHT.get_center().y))
	_leaves(geo)
	geo.instance(home, "OuterStairsDress").layers = Layers.OUTDOOR
	for spot in LAMPS:
		_light(home, Vector3(spot.x, spot.y - 0.1, wall + 0.35))
	_light(home, Vector3(Entrance.PORCH.position.x - 0.7, Entrance.FLOOR + 2.4, Entrance.FRONT_DOOR))


## Ovale Schiffsleuchte mit Gitter, an der Wand nach Süden.
static func _bulkhead(geo: Geo, body: Material, glow: Material, at: Vector3) -> void:
	geo.box(body, Vector3(0.3, 0.17, 0.05), at, Vector3.ZERO, 0.02)
	geo.sphere(glow, 0.12, at + Vector3(0, 0, 0.025), Vector3(1.0, 0.55, 0.45))
	for x: float in [-0.06, 0.0, 0.06]:
		geo.rod(body, 0.006, at + Vector3(x, 0.075, 0.03), at + Vector3(x, 0.0, 0.095), 6)
		geo.rod(body, 0.006, at + Vector3(x, 0.0, 0.095), at + Vector3(x, -0.075, 0.03), 6)
	geo.rod(body, 0.007, at + Vector3(-0.125, 0, 0.05), at + Vector3(0.125, 0, 0.09), 6)


## Laub sammelt sich in den Winkeln der Stufen an der Wand.
static func _leaves(geo: Geo) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 1712
	var tints: Array[Material] = []
	for color: Color in [Color(0.36, 0.2, 0.05), Color(0.42, 0.3, 0.08), Color(0.22, 0.14, 0.06)]:
		tints.append(Geo.material(color, 0.85))
	var run := (Entrance.LANDING.position.x - Entrance.STEPS_END) / Entrance.STEPS
	var tall := Entrance.FLOOR - Entrance.PARKING_Y
	for i in 34:
		var step := dice.randi_range(0, Entrance.STEPS - 2)
		var high := tall * (Entrance.STEPS - step - 1) / Entrance.STEPS
		var at := Vector3(Entrance.LANDING.position.x - (step + dice.randf_range(0.1, 0.6)) * run, Entrance.PARKING_Y + high + 0.006,
				Entrance.LANDING.position.y + 0.12 + absf(dice.randfn(0.0, 0.16)))
		geo.box(tints[i % 3], Vector3(0.055, 0.003, 0.035), at, Vector3(dice.randf_range(-12, 12), dice.randf_range(0, 360), dice.randf_range(-12, 12)))


static func _light(home: Entrance, at: Vector3) -> void:
	var lamp := OmniLight3D.new()
	lamp.position = at
	lamp.omni_range = 4.0
	lamp.light_energy = 0.7
	lamp.light_color = LAMP_LIGHT
	lamp.light_specular = 0.3
	lamp.light_cull_mask = Layers.OUTDOOR
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 22.0
	lamp.distance_fade_length = 6.0
	home.add_child(lamp)
