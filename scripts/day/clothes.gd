class_name Clothes
extends Node3D
## Was im offenen Spind hängt: Arbeitssachen oder Straßenkleidung, in den Farben der Person, siehe Avatar.clothes().
## Nullpunkt ist die Mitte des Schrankbodens, die Front zeigt nach +Z.

const SHELF := 1.48
const HOOK := 1.4


func _init(look: Dictionary) -> void:
	name = "Clothes"
	set_meta("top", look.top)
	var geo := Geo.new()
	var wire := Geo.material(Color(0.68, 0.7, 0.71), 0.32, 0.8)
	var dark := Geo.material(Color(0.05, 0.052, 0.06), 0.7)
	var shoes := Geo.material(look.shoes, 0.7)
	if look.work:
		_top(geo, wire, look.top, 0.0)
		var stripe := Geo.material(Color(0.82, 0.84, 0.83), 0.3)
		for y: float in [0.33, 0.45]:
			geo.box(stripe, Vector3(0.246, 0.04, 0.094), Vector3(-0.05, HOOK - y, -0.05), Vector3(0, 8, 0), 0.008)
		# Helm oben im Fach, Handschuhe daneben
		geo.sphere(Geo.material(look.hat, 0.35), 0.13, Vector3(-0.02, SHELF + 0.09, 0.02), Vector3(0.92, 0.78, 1.1), 28)
		geo.box(Geo.material(look.hat, 0.35), Vector3(0.2, 0.012, 0.1), Vector3(-0.02, SHELF + 0.065, 0.16), Vector3(8, 0, 0), 0.005)
	else:
		_top(geo, wire, look.top, 0.42)
		# Reißverschluss und Kragen
		geo.box(wire, Vector3(0.008, 0.46, 0.004), Vector3(-0.043, HOOK - 0.34, -0.002), Vector3(0, 8, 0))
		geo.box(Geo.material((look.top as Color).darkened(0.25), 0.95), Vector3(0.12, 0.05, 0.07), Vector3(-0.05, HOOK - 0.07, -0.045), Vector3(0, 8, 0), 0.02)
		# Pullover zusammengelegt im Fach
		for i in 2:
			geo.box(Geo.material((look.sweater as Color).darkened(i * 0.12), 1.0), Vector3(0.3, 0.05, 0.27), Vector3(0.0, SHELF + 0.035 + i * 0.05, 0.03), Vector3(0, i * 4 - 2, 0), 0.022)
		# Rucksack hinten auf dem Boden
		var bag := Geo.material(look.bag, 0.9)
		geo.box(bag, Vector3(0.27, 0.36, 0.15), Vector3(-0.02, 0.25, -0.13), Vector3(-6, 4, 0), 0.05)
		geo.box(bag, Vector3(0.2, 0.17, 0.05), Vector3(-0.02, 0.17, -0.04), Vector3(-6, 4, 0), 0.02)
		geo.box(wire, Vector3(0.17, 0.007, 0.004), Vector3(-0.02, 0.27, -0.028), Vector3(-6, 4, 0))
	# Hose längs gefaltet über einem Haken
	var cloth := Geo.material(look.trousers, 0.95)
	geo.box(cloth, Vector3(0.09, 0.78, 0.06), Vector3(0.13, HOOK - 0.44, 0.02), Vector3(0, 0, 1.5), 0.02)
	geo.box(cloth, Vector3(0.08, 0.7, 0.05), Vector3(0.135, HOOK - 0.4, -0.04), Vector3(0, 0, -1.5), 0.02)
	geo.box(dark, Vector3(0.094, 0.03, 0.064), Vector3(0.12, HOOK - 0.07, 0.02), Vector3(0, 0, 1.5), 0.006)
	# Schuhe vorn, einer ein wenig schief
	for i in 2:
		var at := Vector3(-0.1 + i * 0.12, 0.067, 0.09)
		var turn := Vector3(0, -4.0 + i * 13.0, 0)
		geo.box(Geo.material(look.sole, 0.7), Vector3(0.088, 0.022, 0.26), at + Vector3.UP * 0.011, turn, 0.008)
		geo.box(shoes, Vector3(0.084, 0.055, 0.25), at + Vector3.UP * 0.046, turn, 0.026)
		geo.box(shoes, Vector3(0.078, 0.075, 0.12), at + Basis.from_euler(turn * PI / 180.0) * Vector3(0, 0.09, -0.06), turn, 0.024)
		geo.box(dark, Vector3(0.05, 0.008, 0.07), at + Basis.from_euler(turn * PI / 180.0) * Vector3(0, 0.129, -0.06), turn, 0.003)
	geo.instance(self).layers = Layers.INDOOR


## Jacke oder Weste auf einem Bügel, leicht verdreht. sleeves: Länge der Ärmel.
func _top(geo: Geo, wire: Material, tint: Color, sleeves: float) -> void:
	var cloth := Geo.material(tint, 0.95)
	var turn := Basis(Vector3.UP, deg_to_rad(8))
	var middle := Vector3(-0.05, HOOK, -0.05)
	geo.rod(wire, 0.004, middle + Vector3.UP * 0.05, middle + Vector3.DOWN * 0.03, 6)
	for side: float in [-1.0, 1.0]:
		geo.rod(wire, 0.005, middle + Vector3.DOWN * 0.03, middle + turn * Vector3(side * 0.115, -0.075, 0), 6)
		geo.box(cloth, Vector3(0.13, 0.05, 0.085), middle + turn * Vector3(side * 0.062, -0.08, 0), Vector3(0, 8, side * -20.0), 0.02)
		if sleeves > 0.0:
			geo.box(cloth, Vector3(0.062, sleeves, 0.075), middle + turn * Vector3(side * 0.128, -0.1 - sleeves / 2, -0.01), Vector3(0, 8, side * 3.0), 0.026)
	geo.box(cloth, Vector3(0.24, 0.52, 0.088), middle + Vector3.DOWN * 0.34, Vector3(0, 8, 0), 0.03)
