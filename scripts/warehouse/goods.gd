class_name Goods
## Warenkatalog. Preise gelten pro Kiste.

const CATALOG := {
	&"aepfel": {"name": "Äpfel", "color": Color(0.72, 0.09, 0.07), "buy": 6, "sell": 14},
	&"gurken": {"name": "Gurken", "color": Color(0.16, 0.38, 0.1), "buy": 5, "sell": 12},
	&"nektarinen": {"name": "Nektarinen", "color": Color(0.9, 0.36, 0.12), "buy": 8, "sell": 18},
	&"zitronen": {"name": "Zitronen", "color": Color(0.93, 0.78, 0.12), "buy": 7, "sell": 16},
}
const CRATE_SIZE := Vector3(0.39, 0.24, 0.59)

static var _meshes := {}


static func title(good: StringName) -> String:
	return CATALOG[good].name


## Schwarze Klappkiste mit Ware darin; ohne Namen ist sie leer.
static func crate_mesh(good: StringName) -> ArrayMesh:
	if _meshes.has(good):
		return _meshes[good]
	var black := Geo.material(Color(0.035, 0.037, 0.042), 0.5)
	var label := Geo.paper(true)
	var color: Color = CATALOG[good].color if good else Color.BLACK
	# Zwei Reifegrade, damit die Ware nicht wie Plastik aussieht.
	var fruits: Array[Material] = [Geo.material(color, 0.32), Geo.material(color.lerp(Color(0.85, 0.6, 0.12), 0.28), 0.38)]
	var stem := Geo.material(Color(0.2, 0.13, 0.05), 0.9)
	var s := CRATE_SIZE
	var geo := Geo.new()
	geo.box(black, Vector3(s.x, 0.03, s.z), Vector3(0, 0.015, 0))
	for side: float in [-1.0, 1.0]:
		geo.box(black, Vector3(0.02, s.y - 0.05, s.z), Vector3(side * (s.x / 2 - 0.018), s.y / 2, 0))
		geo.box(black, Vector3(s.x, s.y - 0.05, 0.02), Vector3(0, s.y / 2, side * (s.z / 2 - 0.018)))
		# Rand und Rippen
		geo.box(black, Vector3(0.036, 0.03, s.z), Vector3(side * (s.x / 2 - 0.018), s.y - 0.015, 0))
		geo.box(black, Vector3(s.x, 0.03, 0.036), Vector3(0, s.y - 0.015, side * (s.z / 2 - 0.018)))
		for rib: float in [-0.2, 0.0, 0.2]:
			geo.box(black, Vector3(0.018, s.y - 0.04, 0.02), Vector3(side * (s.x / 2 - 0.008), s.y / 2, rib))
		# Griff, Rippen und Etikett an der Stirnseite
		geo.box(Geo.material(Color(0.01, 0.01, 0.012), 0.9), Vector3(0.12, 0.03, 0.004), Vector3(0, s.y - 0.055, side * (s.z / 2 - 0.007)))
		for rib: float in [-0.17, -0.1, 0.1, 0.17]:
			geo.box(black, Vector3(0.012, s.y - 0.05, 0.014), Vector3(rib, s.y / 2, side * (s.z / 2 - 0.004)))
		geo.sheet(label, Vector2(0.12, 0.09), Vector3(0.0, 0.09, side * (s.z / 2 - 0.0065)), Vector3(0, 0 if side > 0 else 180, 0))
	if good == &"":
		pass
	elif good == &"gurken":
		for i in 7:
			geo.cylinder(fruits[i % 2] if i % 3 else fruits[0], 0.026, 0.44, Vector3(-0.144 + i * 0.048, 0.18 + 0.012 * (i % 2), 0),
					Vector3(90, (i % 3 - 1) * 3.0, 0), -1.0, 8)
	else:
		var stretch := Vector3(1, 0.92, 1.25) if good == &"zitronen" else Vector3.ONE
		for x in 4:
			for z in 6:
				var at := Vector3(-0.129 + x * 0.086, 0.175 + 0.012 * ((x + z) % 2), -0.215 + z * 0.086)
				geo.sphere(fruits[(x * 3 + z * 5) % 7 / 5], 0.046, at, stretch, 10)
				if good != &"zitronen":
					geo.box(stem, Vector3(0.004, 0.016, 0.004), at + Vector3(0.004, 0.047, 0))
	_meshes[good] = geo.mesh()
	return _meshes[good]
